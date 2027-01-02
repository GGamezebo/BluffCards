// The built module against a small in-memory Nakama: a paid tournament from the search to the
// leaderboards, neighbours, friends, a new season, a deleted account. No server needed.
// Run: npm test (builds build/module.js first).
'use strict';
const fs = require('fs');
const path = require('path');
const vm = require('vm');

let checks = 0;
const failures = [];
function expect(cond, msg) { checks++; if (!cond) failures.push(msg); }
function expectEq(a, e, msg) { expect(JSON.stringify(a) === JSON.stringify(e), `${msg} (got ${JSON.stringify(a)}, expected ${JSON.stringify(e)})`); }

const clock = {now: Date.UTC(2026, 11, 25)};
class FakeDate extends Date { static now() { return clock.now; } }
const box = {Date: FakeDate, console, Math: Object.create(Math)};
// `Math` methods are not enumerable: copy them by name.
for (const k of Object.getOwnPropertyNames(Math)) if (!(k in box.Math)) box.Math[k] = Math[k];
vm.createContext(box);
vm.runInContext(fs.readFileSync(path.join(__dirname, '..', 'build', 'module.js'), 'utf8'), box);

const store = new Map();
const accounts = new Map();
const boards = new Map();
const friends = new Map();
const added = [];
let addDown = '';
let conflicts = 0;
let profileConflicts = 0;
let ids = 0;
const nk = {
  uuidv4: () => (++ids * 2654435761 % 4294967296).toString(16).padStart(8, '0') + '-0000-4000-8000-' + String(ids).padStart(12, '0'),
  storageRead: (reqs) => reqs.map((r) => ({r, o: store.get([r.collection, r.key, r.userId].join('|'))})).filter((x) => x.o)
    .map((x) => ({collection: x.r.collection, key: x.r.key, userId: x.r.userId, value: JSON.parse(x.o.value), version: x.o.version})),
  storageWrite: (reqs) => reqs.forEach((r) => {
    const key = [r.collection, r.key, r.userId].join('|');
    const old = store.get(key);
    if (r.key === 'progress' && conflicts > 0) { conflicts--; throw new Error('version check failed'); }
    if (r.key === 'profile' && profileConflicts > 0) { profileConflicts--; throw new Error('version check failed'); }
    if (r.version === '*' ? old : r.version !== undefined && (!old || old.version !== r.version)) throw new Error('version check failed');
    store.set(key, {value: JSON.stringify(r.value), version: 'v' + ++ids, read: r.permissionRead});
  }),
  storageDelete: () => {},
  accountGetId: (id) => ({user: {userId: id, displayName: accounts.get(id).name, username: id}, wallet: accounts.get(id).wallet}),
  accountUpdateId: () => {},
  accountDeleteId: (id) => accounts.delete(id),
  usersGetId: (list) => list.filter((id) => accounts.has(id)).map((id) => ({userId: id, displayName: accounts.get(id).name, username: id})),
  walletUpdate: (id, change) => {
    const w = accounts.get(id).wallet;
    for (const k in change) { if ((w[k] || 0) + change[k] < 0) throw new Error('negative'); w[k] = (w[k] || 0) + change[k]; }
    return {updated: Object.assign({}, w)};
  },
  storageList: () => ({objects: []}),
  // Writes first: a failed version check leaves the wallets alone.
  multiUpdate: (_accounts, writes, _deletes, wallets) => {
    nk.storageWrite(writes);
    wallets.forEach((w) => nk.walletUpdate(w.userId, w.changeset));
  },
  notificationSend: () => {},
  leaderboardCreate: (id) => { if (!boards.has(id)) boards.set(id, new Map()); },
  leaderboardRecordWrite: (id, ownerId, username, score, subscore, metadata, op) => {
    const b = board(id);
    const old = b.get(ownerId);
    b.set(ownerId, {ownerId, username, score: op === 'best' && old ? Math.max(old.score, score) : score, metadata, at: old ? old.at : ++ids});
  },
  leaderboardRecordDelete: (id, ownerId) => { board(id).delete(ownerId); },
  leaderboardRecordsList: (id, owners, limit) => {
    const all = ranked(id);
    return {records: all.slice(0, limit), ownerRecords: all.filter((r) => owners.includes(r.ownerId))};
  },
  leaderboardRecordsHaystack: (id, ownerId, limit) => {
    const all = ranked(id);
    const at = all.findIndex((r) => r.ownerId === ownerId);
    const from = Math.max(0, Math.min(at - Math.floor(limit / 2), all.length - limit));
    return {records: all.slice(from, from + limit)};
  },
  // Two a page: the server has to follow the cursor. A plain id = a friend.
  friendsList: (id, _limit, _state, cursor) => {
    const all = (friends.get(id) || []).map((f) => ({user: {userId: f.id || f}, state: f.state || 0}));
    const from = Number(cursor || 0);
    return _limit === 1000 ? {friends: all.slice(from, from + 2), cursor: from + 2 < all.length ? String(from + 2) : ''} : {friends: all};
  },
  friendsAdd: (id, _name, targets) => {
    added.push([id, targets[0]]);
    if (addDown === 'refused') throw new Error('refused');
    const set = (a, b, state) => friends.set(a, (friends.get(a) || []).filter((f) => (f.id || f) !== b).concat([{id: b, state}]));
    const theirs = (friends.get(targets[0]) || []).some((f) => (f.id || f) === id && f.state === 1);
    set(id, targets[0], theirs ? 0 : 1);
    set(targets[0], id, theirs ? 0 : 2);
    if (addDown === 'lost') throw new Error('lost answer');
  },
  matchGet: () => null,
};
function board(id) { if (!boards.has(id)) throw new Error('leaderboard not found ' + id); return boards.get(id); }
function ranked(id) {
  return [...board(id).values()].sort((a, b) => b.score - a.score || a.at - b.at).map((r, i) => Object.assign({rank: i + 1}, r));
}
const errors = [];
const logger = {info() {}, debug() {}, warn() {}, error: (...a) => errors.push(a.join(' '))};

const rpcs = {};
const refusals = {};
const init = {registerMatch: (n, h) => { init.match = h; }, registerRpc: (n, f) => { rpcs[n] = f; }, registerAfterAuthenticateDevice() {},
  registerRtBefore: (n, f) => { refusals['socket ' + n] = f; }};
// Any request to Nakama itself may get a before-hook: remembered by its name.
const initAll = new Proxy(init, {get: (o, n) => String(n).startsWith('registerBefore') ? (f) => { refusals[n.slice('registerBefore'.length)] = f; } : o[n]});
box.InitModule({env: {}}, logger, nk, initAll);
const call = (name, userId, payload) => JSON.parse(rpcs[name]({userId, env: {}}, logger, nk, JSON.stringify(payload || {})));
const addPlayer = (id, name, chips) => {
  accounts.set(id, {name, wallet: {}});
  box.changeChips(nk, logger, id, chips, 'test', {});
};
const give = (id, xp, prestige, game = nk.uuidv4()) => box.awardProgress(nk, logger, {id, name: accounts.get(id).name, avatar: 1}, xp > 0 ? [{id: 'finish', xp}] : [], prestige, game, clock.now);

// ---- a paid table: two people who play for real, bots on the other seats
function playTable(users, params, leaver) {
  const h = init.match;
  const ctx = {matchId: 'match-' + ++ids, env: {}};
  const inbox = [];
  const dispatcher = {
    matchLabelUpdate() {}, matchKick() {},
    broadcastMessage: (op, data, presences) => { if (op === 100) presences.forEach((p) => { views[p.userId] = JSON.parse(data).view; }); },
  };
  const views = {};
  const presences = users.map((u) => ({userId: u, sessionId: 's-' + u, username: u}));
  let state = JSON.parse(JSON.stringify(h.matchInit(ctx, logger, nk, params).state));
  const wrap = (r) => { state = r ? JSON.parse(JSON.stringify(r.state)) : null; };
  wrap(h.matchJoin(ctx, logger, nk, dispatcher, 1, state, presences));
  let sentAt = {};
  for (let tick = 2; tick < 400000 && state && state.phase !== 'finished'; tick++) {
    inbox.length = 0;
    for (const p of presences) {
      const v = views[p.userId];
      if (!v || v.phase !== 'playing' || !v.deal || v.deal.actor !== v.me || sentAt[p.userId] === tick - 1) continue;
      let op = 0;
      let data = {};
      if (v.deal.phase === 'open' || v.deal.phase === 'reply') {
        // The players think like the server's bots (their own hand and public data only).
        const deal = box.rehydrate(state).deal;
        const move = box.botDecide(box.botViewOf(deal, deal.actor), box.BOT_STYLES[0], brain);
        op = move.kind === 'check' ? 2 : 1;
        data = move.kind === 'check' ? {index: move.pick} : {cards: move.cards, rank: move.rank};
      }
      if (op) { inbox.push({sender: p, opCode: op, data: JSON.stringify(data)}); sentAt[p.userId] = tick; }
    }
    if (leaver && tick === 200) {
      const p = presences.find((x) => x.userId === leaver);
      box.leaveTable(box.rehydrate(state), p, nk, logger, dispatcher, ctx, true);
      state = null;
      return {views};
    }
    wrap(h.matchLoop(ctx, logger, nk, dispatcher, tick, state, inbox));
  }
  return {state, views};
}
const brain = box.makeRng(20261221);
// The runtime hands message data over as bytes.
nk.binaryToString = (b) => (typeof b === 'string' ? b : Buffer.from(b).toString());

addPlayer('ann', 'Анна', 1e6);
addPlayer('bob', 'Боб', 1e6);
box.TUNING.botDelayScale = 0;
box.TUNING.searchSec = 1;
box.TUNING.revealSec = 0.2;
box.TUNING.interludeSec = 0.2;
let expected = {ann: {xp: 0, prestige: 0}, bob: {xp: 0, prestige: 0}};
const games = 6;
let caughtTotal = 0;
for (let g = 0; g < games; g++) {
  const size = 6;
  const {state} = playTable(['ann', 'bob'], {kind: 'public', mode: 'series', size, fee: 500});
  expect(state && state.phase === 'finished', 'table plays to the end');
  if (!state) continue;
  state.seats.forEach((s, i) => {
    if (!s.human) return;
    caughtTotal += s.caught;
    expected[s.id].prestige += box.prestigeFor(state.result.placements, 'public', 500, size)[i];
    if (!s.away) expected[s.id].xp += box.xpForGame(state.result.placements, i, s.caught);
  });
}
expect(caughtTotal > 0, 'real checks catch liars');
for (const id of ['ann', 'bob']) {
  const p = call('bc_profile', id);
  const level = box.levelOf(expected[id].xp, expected[id].prestige);
  expectEq([p.prestige, p.season_prestige, p.level, p.level_xp], [expected[id].prestige, expected[id].prestige, level.level, level.xp], 'profile of ' + id);
  expect(expected[id].xp >= games * 30, 'experience for every game');
}
expect(expected.ann.prestige + expected.bob.prestige > 0, 'prestige was won');

// ---- free tables: experience, no prestige
const before = call('bc_profile', 'ann').prestige;
const xpBefore = box.readProgress(nk, 'ann').xp;
playTable(['ann'], {kind: 'public', mode: 'quick', size: 4, fee: 0});
expectEq(call('bc_profile', 'ann').prestige, before, 'no prestige at a free table');
expect(box.readProgress(nk, 'ann').xp >= xpBefore + 30, 'experience at a free table');

// ---- boards
boards.get('prestige_all').clear();
boards.get('prestige_s1').clear();
for (let i = 1; i <= 30; i++) {
  addPlayer('p' + i, 'Игрок ' + i, 100000 - i);
  give('p' + i, 10, 310 - i * 10); // p1 = 300 … p30 = 10
}
addPlayer('new', 'Новичок', 1000);
{
  const who = {id:'p5',name:'Игрок 5',avatar:3};
  const result = (i, won) => box.publishForm(nk, who, 'round'+i, clock.now+i, won);
  const ranking = (board,scope='all') => call('bc_leaders','p5',{board,scope});
  result(1,true); result(3,true);
  expectEq(ranking('streak').me.score,2,'two wins');
  result(2,false); result(1,true);
  expectEq(ranking('streak').me.score,1,'late loss breaks streak');
  for(let i=4;i<=29;i++) result(i,i%2===1);
  const before = ranking('mastery');
  expectEq([before.me,before.qualification],[null,{games:29,required:30}],'qualification counts each game once');
  result(30,false);
  expectEq(ranking('mastery','friends').me.score,5000,'win rate in basis points');
  result(31,false); result(1,true);
  expectEq(ranking('mastery').me.score,4839,'loss reduces rate and retry keeps latest');
}
const names = (rows) => rows.map((r) => r.rank + r.user_id);
let d = call('bc_leaders', 'p20', {board: 'season', scope: 'all'});
expectEq(names(d.rows), ['1p1', '2p2', '3p3', '4p4', '5p5', '6p6', '7p7', '8p8', '9p9', '10p10'], 'top ten');
expectEq(names(d.near), ['18p18', '19p19', '20p20', '21p21', '22p22'], 'neighbours');
expectEq([d.me.rank, d.me.score, d.me.me, d.goal], [20, 110, true, {place: 19, need: 11}], 'me and the goal');
expectEq([d.season.number, d.season.ends_in_sec], [1, (box.seasonAt(clock.now).endsAt - clock.now) / 1000], 'season');
expectEq(d.rows[0].name, 'Игрок 1', 'names come from the accounts');
d = call('bc_leaders', 'p7', {board: 'hall'});
expectEq([d.rows.length, d.near.length, d.me.rank, d.goal], [12, 0, 7, {place: 6, need: 11}], 'inside the top');
d = call('bc_leaders', 'p30', {board: 'hall'});
expectEq(names(d.near), ['26p26', '27p27', '28p28', '29p29', '30p30'], 'the last player');
d = call('bc_leaders', 'p1', {board: 'hall'});
expectEq([d.me.rank, d.goal], [1, null], 'first place');
d = call('bc_leaders', 'new', {board: 'season'});
expectEq([d.rows.length, d.near, d.me, d.goal], [10, [], null, null], 'no prestige yet');
d = call('bc_leaders', 'new', {board: 'rich'});
expect(d.me && d.near.some((r) => r.me), 'everyone is in the chips table');
d = call('bc_leaders', 'new', {scope: 'friends'});
expectEq([d.board, names(d.rows), d.me.score], ['rich', ['1new'], 1000], 'older clients get chips');

friends.set('p5', ['p3', 'p28', 'new']);
d = call('bc_leaders', 'p5', {board: 'season', scope: 'friends'});
expectEq([names(d.rows), d.near, d.goal], [['1p3', '2p5', '3p28'], [], {place: 1, need: 21}], 'friends are one list with places among friends');

// ---- write conflict, lost for good only after every attempt
conflicts = 2;
give('p28', 0, 5);
expectEq(box.readProgress(nk, 'p28').prestige, 35, 'conflicts are retried');
expectEq(errors, [], 'no errors so far');
conflicts = 5;
give('p28', 0, 5);
conflicts = 0;
expectEq([box.readProgress(nk, 'p28').prestige, errors.length], [35, 1], 'a failed award is logged');

// ---- a new season
clock.now += 42 * 86400000;
d = call('bc_leaders', 'p5', {board: 'season'});
expectEq([d.season.number, d.rows, d.me], [2, [], null], 'a new season is empty');
give('p5', 0, 8);
d = call('bc_leaders', 'p5', {board: 'season'});
expectEq([names(d.rows), d.me.score], [['1p5'], 8], 'season prestige starts from zero');
const p5 = call('bc_profile', 'p5');
expectEq([p5.prestige, p5.season_prestige], [268, 8], 'lifetime prestige goes on');

// The server can check automatically before the seat is marked away.
const actor = {human: true, away: false, left: false, caught: 0};
const reveal = [{t: 'reveal', truth: false, seat: 0}];
box.countCaught({seats: [actor]}, reveal, false);
expectEq(actor.caught, 0, 'timeout cannot earn check XP');
box.countCaught({seats: [actor]}, reveal, true);
expectEq(actor.caught, 1, 'manual catch earns XP');
const write = nk.storageWrite;
let lost = true;
nk.storageWrite = requests => {
  write(requests);
  if (lost) { lost = false; throw new Error('lost write response'); }
};
give('p5', 30, 5, 'same-game');
nk.storageWrite = write;
give('p5', 30, 5, 'same-game');
const once = box.readProgress(nk, 'p5');
expectEq([once.xp, once.prestige, once.seasonPrestige], [40, 273, 13], 'lost response and replay count once');

// A new release can put several items on a level the player already passed.
const original = box.LEVEL_REWARDS;
box.LEVEL_REWARDS = [{level: 2, kind: 'title', id: 'guest'}];
const items = () => box.levelRewards(nk, logger, 'p5', 10);
expectEq(items().length, 1, 'first grant');
box.LEVEL_REWARDS.push({level: 2, kind: 'reaction', id: 'guest'}, {level: 2, kind: 'reaction', id: 'guest'},
  {level: 11, kind: 'frame', id: 'later'});
expectEq([items().length, items().length], [2, 2], 'retroactive item once, future item locked');
box.LEVEL_REWARDS = [];
expectEq(items().length, 2, 'retiring an item keeps ownership');
box.LEVEL_REWARDS = original;

// ---- the picture of the character
addPlayer('ava', 'Ава', 500);
const face = () => call('bc_profile', 'ava').avatar;
const born = face();
expect(born >= 0 && born < 10, 'a picture from the start');
expectEq([-1, 72, 1.5, '3', null, undefined, NaN, {a: 1}].map((id) => call('bc_set_avatar', 'ava', {id}).error),
  Array(8).fill('bad_avatar'), 'only pictures of the atlas');
expectEq(face(), born, 'a refusal changes nothing');
expectEq(call('bc_set_avatar', 'ava', {id: 71, user_id: 'ann'}), {avatar: 71}, 'the last picture');
expectEq(face(), 71, 'stays after signing in again');
expect(box.readProfile(nk, 'ann').avatar !== 71, 'only the picture of the caller changes');
expectEq(call('bc_leaders', 'ava', {board: 'rich'}).me.avatar, 71, 'the leaders show the new picture');
call('bc_mark_visited', 'ava');
expectEq(face(), 71, 'other changes of the profile keep it');
profileConflicts = 2;
expectEq(call('bc_set_avatar', 'ava', {id: 0}), {avatar: 0}, 'a version conflict is tried again; 0 is a picture too');
profileConflicts = 3;
expectEq(call('bc_set_avatar', 'ava', {id: 5}), {error: 'busy'}, 'not saved is not told as saved');
profileConflicts = 0;
expectEq(face(), 0, 'the old picture is kept');

// ---- the chosen title
addPlayer('tia', 'Тиа', 500);
const title = () => { const p = call('bc_profile', 'tia'); return [p.title, p.title_auto]; };
expectEq(title(), ['', true], 'no title yet');
expectEq(call('bc_set_title', 'tia', {id: 'guest'}), {error: 'locked'}, 'a locked title is refused');
box.writeObject(nk, 'tia', box.PROGRESS_KEY, {xp: 2200, prestige: 0});
const tiaLevel = call('bc_profile', 'tia').level;
expect(tiaLevel >= 5 && tiaLevel < 15, 'some titles owned, not all: ' + tiaLevel);
const owned = call('bc_profile', 'tia').level_items.map((i) => i.id);
expectEq(title(), ['', true], 'earning a title does not put it on');
call('bc_rewards_seen', 'tia', {keys: owned.map(id => 'title:' + id)});
expectEq(title(), ['', true], 'seeing titles does not put them on');
addPlayer('legacy5', 'Legacy', 500);
box.writeObject(nk, 'legacy5', box.LEVEL_ITEMS_KEY, {items: [{kind: 'title', id: 'guest', level: 2}]});
box.writeObject(nk, 'legacy5', box.PROGRESS_KEY, {xp: 2200, prestige: 0});
const legacy5 = call('bc_profile', 'legacy5');
expectEq(legacy5.title, 'guest', 'migration preserves previous title');
call('bc_rewards_seen', 'legacy5', {keys: legacy5.new_rewards});
expectEq(call('bc_profile', 'legacy5').title, 'guest', 'later preserves old title without a save');
const kept = JSON.stringify([box.readProgress(nk, 'tia'), accounts.get('tia').wallet]);
expectEq(call('bc_set_title', 'tia', {id: 'guest', user_id: 'ann'}), {title: 'guest'}, 'an owned title');
expectEq(title(), ['guest', false], 'stays after signing in again');
expect(box.readProfile(nk, 'ann').title === undefined, 'only the caller changes');
expectEq(['virtuoso', 'Король', 5, null, undefined, {a: 1}].map((id) => call('bc_set_title', 'tia', {id}).error),
  ['locked', 'locked', 'bad_title', 'bad_title', 'bad_title', 'bad_title'], 'no foreign or made-up titles');
expectEq(title(), ['guest', false], 'a refusal changes nothing');
profileConflicts = 2;
expectEq(call('bc_set_title', 'tia', {id: 'regular'}), {title: 'regular'}, 'a version conflict is tried again');
profileConflicts = 3;
expectEq(call('bc_set_title', 'tia', {id: 'guest'}), {error: 'busy'}, 'not saved is not told as saved');
profileConflicts = 0;
expectEq(title(), ['regular', false], 'the old choice is kept');
call('bc_mark_visited', 'tia');
expectEq(title(), ['regular', false], 'other changes of the profile keep it');
expectEq(call('bc_set_title', 'tia', {id: ''}), {title: ''}, 'taken off');
expectEq(JSON.stringify([box.readProgress(nk, 'tia'), accounts.get("tia").wallet]), kept, 'experience and chips untouched');
box.writeObject(nk, 'tia', box.PROGRESS_KEY, {xp: 100000, prestige: 100000});
expect(call('bc_profile', 'tia').level_items.length > owned.length || owned.length === 4 || tiaLevel >= 10, 'may own a new one');
expectEq(title(), ['', false], 'a new title does not come on by itself after it');
box.writeObject(nk, 'tia', box.PROGRESS_KEY, JSON.parse(kept)[0]);

// ---- new rewards: owned is one thing, shown is another
addPlayer('rey', 'Рей', 500);
const fresh = (id = 'rey') => call('bc_profile', id).new_rewards;
const seen = (keys, id = 'rey') => call('bc_rewards_seen', id, {keys});
const rewardsBox = () => store.get('bluff|level_items|rey');
expectEq(fresh(), [], 'nothing at the first level');
box.writeObject(nk, 'rey', box.PROGRESS_KEY, {xp: 2200, prestige: 0});
const reyLevel = call('bc_profile', 'rey').level;
const earned = original.filter(r => r.level <= reyLevel);
const permanent = earned.filter(r => !box.isCounted(r)).map(box.rewardKey);
const payments = earned.filter(box.isCounted).map(box.rewardKey);
const due = permanent.concat(payments);
expect(due.length >= 2, 'several levels at once');
expectEq([fresh(), fresh()], [due, due], 'they wait until somebody has shown them');
expectEq(JSON.parse(rewardsBox().value).items.length, permanent.length, 'granted and registered in one object');
expectEq(seen([due[0], 'title:virtuoso', 'title:made-up']), {unseen: due.slice(1)}, 'only the shown ones leave');
const saved = rewardsBox().version;
expectEq([seen([due[0]]), rewardsBox().version === saved], [{unseen: due.slice(1)}, true], 'a repeat writes nothing');
expectEq(['x', [], [5], null, Array(box.REWARD_KEYS_MAX + 1).fill('a')].map((keys) => seen(keys).error), Array(5).fill('bad_keys'), 'bad lists');
seen(due, 'tia');
expectEq(fresh(), due.slice(1), 'another player confirms nothing of mine');
// A release adds an item between the reading on one device and its confirmation.
const shownOnA = fresh();
box.LEVEL_REWARDS = original.concat([{level: 3, kind: 'frame', id: 'late'}]);
expectEq(fresh(), permanent.slice(1).concat(['frame:late'], payments), 'a late item of a passed level is announced');
expectEq(seen(shownOnA), {unseen: ['frame:late']}, 'the late one keeps waiting');
box.LEVEL_REWARDS = original;
expectEq(fresh(), ['frame:late'], 'even when it leaves the catalogue');
// Two devices write at once: the one that lost the race reads again.
const storageWrite = nk.storageWrite;
let race = true;
nk.storageWrite = (reqs) => {
  if (race && reqs[0].key === 'level_items') {
    race = false;
    const now = JSON.parse(rewardsBox().value);
    storageWrite([{collection: 'bluff', key: 'level_items', userId: 'rey', value: {items: now.items, unseen: now.unseen.concat(['title:other'])}}]);
  }
  storageWrite(reqs);
};
expectEq(seen(['frame:late']), {unseen: ['title:other']}, 'a grant during the confirmation survives');
nk.storageWrite = (reqs) => { storageWrite(reqs); throw new Error('lost answer'); };
expectEq(seen(['title:other']), {unseen: []}, 'a lost answer: the state is read again');
nk.storageWrite = storageWrite;
expectEq(fresh(), [], 'all shown');
// The inventory of an earlier version has no list of unseen ones: its owner knows it already.
storageWrite([{collection: 'bluff', key: 'level_items', userId: 'rey', value: {items: [original[0]]}}]);
expectEq(fresh(), permanent.slice(1), 'only what is granted now is new');
storageWrite([{collection: 'bluff', key: 'level_items', userId: 'rey', value: {items: earned.filter(r => !box.isCounted(r))}}]);
expectEq(fresh(), [], 'an old inventory is not announced again');
expect(!/new_rewards|unseen/.test(JSON.stringify(call('bc_social', 'rey'))), 'nobody else hears of it');

// ---- prizes of any kinds: several on a level, reactions, counted ones
{
  const start = (level) => { let xp = 0; for (let l = 1; l < level; l++) xp += box.xpToNext(l); return {xp, prestige: box.prestigeForLevel(level)}; };
  const keys = (list) => list.map((i) => i.kind + ':' + i.id);
  const reactions = new Set(Object.values(box.REWARD_REACTIONS));
  const unlocks = original.filter(r => reactions.has(r.kind + ':' + r.id));
  expectEq(unlocks.map(r => r.level).sort((a,b) => a-b), Array.from({length: 99}, (_, i) => i+2), 'one reaction per level after the starter set');
  expectEq(new Set(keys(unlocks)).size, 99, 'each level opens a distinct reaction');
  addPlayer('hundred', 'Champion', 500);
  box.writeObject(nk, 'hundred', box.PROGRESS_KEY, start(100));
  const hundred = call('bc_profile', 'hundred');
  expectEq([hundred.level, box.ownedReactions(hundred.level_items).length], [100, 99], 'all level reactions granted at the cap');
  expectEq([hundred.balance, hundred.level_grants.length], [3725, 99], 'all earlier levels paid');
  expect(hundred.level_grants.every(g => g.amount === (g.level % 10 === 0 ? 100 : 25)), 'milestones replace the ordinary grant');
  expectEq(call('bc_profile', 'hundred').balance, 3725, 'refresh never pays twice');
  const firstBatch = hundred.new_rewards.slice(0, box.REWARD_KEYS_MAX);
  const rest = hundred.new_rewards.slice(box.REWARD_KEYS_MAX);
  expectEq(call('bc_rewards_seen', 'hundred', {keys: firstBatch}).unseen, rest, 'the first client batch leaves the remaining grants');
  expectEq(call('bc_rewards_seen', 'hundred', {keys: rest}).unseen, [], 'all catch-up prizes can be acknowledged');
  addPlayer('ten', 'Десятый', 500);
  box.writeObject(nk, 'ten', box.PROGRESS_KEY, start(10));
  const ten = call('bc_profile', 'ten');
  expectEq([ten.level, keys(ten.level_items)], [10, ['title:guest', 'phrase:your_move', 'title:regular', 'emoji:wink', 'title:sharper', 'throw:cake', 'phrase:line_10', 'throw:u2615', 'emoji:u1f60e', 'phrase:line_11', 'throw:u1f9fd', 'emoji:u1f914', 'club:10', 'club:20']], 'all prizes of the tenth level');
  const grants = Array.from({length: 9}, (_, i) => 'chips:level_' + (i + 2));
  expectEq([ten.balance, keys(ten.level_grants), ten.new_rewards], [800, grants, keys(ten.level_items).concat(grants)], 'eight ordinary grants and the tenth level');
  // An account of the version with titles only: the missing ones once, its title and choice stay.
  addPlayer('vet', 'Ветеран', 500);
  box.writeObject(nk, 'vet', box.PROGRESS_KEY, start(10));
  box.writeObject(nk, 'vet', box.LEVEL_ITEMS_KEY, {items: ['guest', 'regular', 'sharper'].map((id, i) => ({level: [2, 5, 10][i], kind: 'title', id})), unseen: [], defaultTitle: 'sharper'});
  const vet = call('bc_profile', 'vet');
  expectEq([vet.new_rewards, vet.title], [['phrase:your_move', 'emoji:wink', 'throw:cake', 'phrase:line_10', 'throw:u2615', 'emoji:u1f60e', 'phrase:line_11', 'throw:u1f9fd', 'emoji:u1f914', 'club:10', 'club:20'].concat(grants), 'sharper'], 'an old player gets what was missed');
  expectEq(call('bc_profile', 'vet').level_items.length, 14, 'and only once');
  // Moved up beyond the player and then retired: still theirs.
  box.LEVEL_REWARDS = original.map((r) => r.id === 'cake' ? {...r, level: 40} : r).filter((r) => r.id !== 'wink');
  expectEq(call('bc_profile', 'vet').level_items.length, 14, 'a moved or retired prize is kept');
  addPlayer('later', 'Позже', 500);
  box.writeObject(nk, 'later', box.PROGRESS_KEY, start(10));
  expect(!keys(call('bc_profile', 'later').level_items).includes('throw:cake'), 'a newcomer gets it on the new level');
  box.LEVEL_REWARDS = original;

  // Additional grants alongside the normal level payments.
  call('bc_rewards_seen', 'vet', {keys: grants});
  box.LEVEL_REWARDS = original.concat([{level: 4, kind: 'chips', id: 'test_a', amount: 70}, {level: 9, kind: 'chips', id: 'test_b', amount: 30},
    {level: 11, kind: 'chips', id: 'test_c', amount: 1000}, {level: 2, kind: 'ticket', id: 'later', amount: 1}, {level: 2, kind: 'chips', id: 'broken'}]);
  const paid = call('bc_profile', 'vet');
  expectEq([paid.balance, keys(paid.level_grants), paid.level_items.length], [900, grants.concat(['chips:test_a', 'chips:test_b']), 14], 'paid by the server and kept apart from the items');
  expect(paid.new_rewards.includes('chips:test_a') && !paid.new_rewards.includes('ticket:later'), 'announced; an unknown counted kind is neither given nor announced');
  expectEq([call('bc_profile', 'vet').balance, call('bc_profile', 'vet').balance], [900, 900], 'once');
  expectEq(call('bc_rewards_seen', 'vet', {keys: ['chips:test_a', 'emoji:wink']}).unseen, ['phrase:your_move', 'throw:cake', 'phrase:line_10', 'throw:u2615', 'emoji:u1f60e', 'phrase:line_11', 'throw:u1f9fd', 'emoji:u1f914', 'club:10', 'club:20', 'chips:test_b'], 'shown one by one');
  expectEq(call('bc_profile', 'vet').balance, 900, 'showing pays nothing');
  box.LEVEL_REWARDS = box.LEVEL_REWARDS.map((r) => r.id === 'test_a' ? {...r, level: 8, amount: 500} : r);
  expectEq(call('bc_profile', 'vet').balance, 900, 'moved and changed: not paid again');
  const multi = nk.multiUpdate;
  nk.multiUpdate = (...args) => { multi(...args); throw new Error('lost answer'); };
  expectEq(call('bc_profile', 'later').balance, 1330, 'a lost answer of the payment');
  nk.multiUpdate = () => { throw new Error('refused'); };
  addPlayer('unlucky', 'Невезучий', 500);
  box.writeObject(nk, 'unlucky', box.PROGRESS_KEY, start(10));
  expectEq([call('bc_profile', 'unlucky').balance, call('bc_profile', 'unlucky').level_items.length], [500, 14], 'a failed payment leaves the rest working');
  nk.multiUpdate = multi;
  expectEq(call('bc_profile', 'unlucky').balance, 1330, 'and is made next time');
  box.LEVEL_REWARDS = original;
  expectEq(keys(call('bc_profile', 'vet').level_grants), grants.concat(['chips:test_a', 'chips:test_b']), 'the mark outlives the catalogue');
  expectEq(errors.filter((e) => /grant_unknown|grants_failed/.test(String(e))).length > 0, true, 'what cannot be paid is logged');
}

// ---- friendship: the answer is the real relation
addPlayer('uma', 'Ума', 500);
for (const id of ['f1', 'f2', 'f3']) { addPlayer(id, id, 500); }
friends.set('tia', ['f1', 'f2', 'f3']);
const relation = (a, b) => call('bc_relation', a, {user_id: b});
expectEq([relation('tia', 'uma'), relation('tia', 'f3')], [{state: 'none'}, {state: 'friend'}], 'the list is read to its end');
addDown = 'refused';
expectEq(call('bc_add_friend', 'tia', {user_id: 'uma'}), {error: 'busy'}, 'a refusal is no success');
expectEq(relation('tia', 'uma'), {state: 'none'}, 'and may be tried again');
addDown = 'lost';
expectEq(call('bc_add_friend', 'tia', {user_id: 'uma'}), {ok: true, state: 'sent'}, 'an unclear answer: the relation is read');
addDown = '';
added.length = 0;
expectEq([call('bc_add_friend', 'tia', {user_id: 'uma'}).state, added.length], ['sent', 0], 'a waiting request is not sent again');
expectEq(relation('uma', 'tia'), {state: 'incoming'}, 'the other side sees it');
expectEq([call('bc_add_friend', 'uma', {user_id: 'tia'}), added], [{ok: true, state: 'friend'}, [['uma', 'tia']]], 'accepted');
expectEq([relation('tia', 'uma').state, relation('uma', 'tia').state], ['friend', 'friend'], 'both ways');
added.length = 0;
expectEq([call('bc_add_friend', 'tia', {user_id: 'uma'}).state, added.length], ['friend', 0], 'a friend is not asked again');
expectEq([call('bc_add_friend', 'tia', {user_id: 'tia'}), call('bc_add_friend', 'tia', {}), relation('tia', 'tia')], Array(3).fill({error: 'bad_user'}), 'no request to oneself or nobody');
// A bot of a public table answers like a player who has not accepted yet, and nobody can read otherwise.
expectEq(relation('tia', 'bot-id'), {state: 'none'}, 'a bot is a stranger');
expectEq([call('bc_add_friend', 'tia', {user_id: 'bot-id'}), relation('tia', 'bot-id'), added.length], [{ok: true, state: 'sent'}, {state: 'sent'}, 0], 'and then a request that waits');
expectEq(relation('uma', 'bot-id'), {state: 'none'}, 'for the sender only');
expectEq([...store].filter(([k]) => k.includes('unanswered')).map(([, o]) => o.read), [0], 'kept where the client cannot look');
expectEq([call('bc_report', 'tia', {reason: 'spam'}), call('bc_block', 'tia', {user_id: 'tia'}), call('bc_block', 'tia', {user_id: 'f1'})],
  [{error: 'bad_user'}, {error: 'bad_user'}, {ok: true}], 'moderation needs somebody else');
{
  const reports = () => [...store].filter(([k]) => k.startsWith('reports|')).map(([, o]) => JSON.parse(o.value));
  const blocked = () => call('bc_blocked', 'tia').players;
  expectEq(blocked().map((p) => [p.id, p.name]), [['f1', 'f1']], 'the list names them');
  box.setActiveMatch(nk, 'tia', 'match-7');
  expectEq(call('bc_report', 'tia', {user_id: 'uma', reason: 'Играют в сговоре', name: 'не то имя'}), {ok: true}, 'reported');
  const last = reports().pop();
  expectEq([last.from, last.target, last.name, last.reason, last.match], ['tia', 'uma', 'Ума', 'Играют в сговоре', 'match-7'], 'with the real name and the game');
  expectEq(blocked().length, 1, 'a report alone blocks nobody');
  call('bc_report', 'tia', {user_id: 'hidden-bot', reason: 'Другое', block: true, name: 'Хитрый Лис', avatar: 12});
  call('bc_report', 'tia', {user_id: 'uma', reason: 'Другое', block: true, name: 'Ума', avatar: 3});
  call('bc_report', 'tia', {user_id: 'uma', reason: 'Другое', block: true, name: 'Ума', avatar: 3});
  expectEq(blocked().map((p) => [p.id, p.name]), [['uma', 'Ума'], ['hidden-bot', 'Хитрый Лис'], ['f1', 'f1']], 'the latest first, once; a bot looks like anybody');
  expectEq(blocked()[1].avatar, 12, 'with the face that was seen');
  box.writeObject(nk, 'f2', 'blocked', {ids: ['gone']});
  expectEq(call('bc_blocked', 'f2').players, [{id: 'gone', name: 'Игрок', avatar: 0}], 'a list from before the names');
  const write = nk.storageWrite;
  let clash = 2;
  nk.storageWrite = (reqs) => { if (clash-- > 0) throw new Error('version check failed'); return write(reqs); };
  expectEq(call('bc_unblock', 'tia', {user_id: 'uma'}), {ok: true}, 'a clash of two writes is tried again');
  nk.storageWrite = write;
  expectEq(call('bc_unblock', 'tia', {user_id: 'hidden-bot'}), {ok: true}, 'unblocked');
  expectEq(call('bc_unblock', 'tia', {user_id: 'nobody'}), {ok: true}, 'twice is fine');
  expectEq([blocked().map((p) => p.id), call('bc_unblock', 'tia', {}), call('bc_blocked', 'uma').players], [['f1'], {error: 'bad_user'}, []], 'only the others stay');
  nk.storageWrite = () => { throw new Error('down'); };
  expectEq(call('bc_report', 'tia', {user_id: 'uma', reason: 'Другое', block: true}), {error: 'busy'}, 'not saved: said so');
  nk.storageWrite = write;
}

// ---- dev tools: only on a server with BC_DEV=1
{
  const env = {BC_DEV: '1'};
  const dev = (op, value, e = env) => JSON.parse(box.rpcDev({userId: 'dev', env: e}, logger, nk, JSON.stringify({op, value})));
  const profile = () => JSON.parse(rpcs.bc_profile({userId: 'dev', env}, logger, nk, ''));
  addPlayer('dev', 'Дев', 100);
  expectEq([call('bc_dev', 'dev', {op: 'chips', value: 5}), 'dev' in call('bc_profile', 'dev')], [{error: 'forbidden'}, false], 'without the flag: refused, no word in the profile');
  expectEq([{}, null, {BC_DEV: '0'}, {BC_DEV: 'true'}].map((e) => dev('chips', 5, e).error), Array(4).fill('forbidden'), 'refused inside too');
  expectEq(profile().dev, true, 'with the flag the profile tells');
  expectEq([dev('fly').error, dev('chips', 1.5).error, dev('chips', '5').error, dev('chips', 1e9).error], ['bad_op', 'bad_value', 'bad_value', 'bad_value'], 'bad commands');
  dev('chips', 1000);
  expectEq(profile().balance, 1100, 'chips given');
  dev('chips', -10000000);
  expectEq(profile().balance, 0, 'taken to zero, never below');
  const wrong = [];
  for (let l = 1; l <= 100; l++) { dev('level', l); if (profile().level !== l || profile().level_xp !== 0) wrong.push(l); }
  expectEq(wrong, [], 'every level can be set, at its start');
  dev('prestige', -10000000);
  expectEq([profile().prestige, board('prestige_all').has('dev')], [0, false], 'prestige taken off the boards too');
  dev('prestige', 40);
  expectEq([profile().prestige, board('prestige_all').get('dev').score], [40, 40], 'prestige given');
  dev('level', 4);
  dev('level_add', 1);
  expectEq([profile().level, profile().title, profile().level_items.some(i => i.id === 'virtuoso')], [5, '', true], 'a level more; owned items never go away');
  dev('level_edge');
  expectEq([profile().level, profile().level_xp_need - profile().level_xp], [5, 1], 'one point short');
  dev('xp', 1);
  expectEq(profile().level, 6, 'and the next game raises it');
  const pending = profile().new_rewards;
  for (let i = 0; i < pending.length; i += box.REWARD_KEYS_MAX) {
    call('bc_rewards_seen', 'dev', {keys: pending.slice(i, i + box.REWARD_KEYS_MAX)});
  }
  call('bc_set_title', 'dev', {id: ''});
  dev('rewards');
  expectEq([profile().new_rewards, profile().title_auto], [['title:guest', 'phrase:your_move', 'title:regular', 'phrase:line_10', 'throw:u2615', 'emoji:u1f60e', 'phrase:line_11', 'club:10'], true], 'rewards of the level are new again');
  const day = () => call('bc_contracts', 'dev');
  const start = day();
  dev('contracts_done');
  const full = day();
  expectEq([full.chest.state, full.rev > start.rev, full.balance], ['ready', true, start.balance + start.goals.reduce((s, g) => s + g.coins, 0)], 'goals reached and paid');
  dev('contracts_done');
  expectEq(day().balance, full.balance, 'reached goals are not paid again');
  call('bc_contracts_claim', 'dev', {day: full.day});
  dev('contracts_reset');
  expectEq([day().chest.state, day().goals.map((g) => [g.id, g.have]), day().rev > full.rev], ['closed', start.goals.map((g) => [g.id, 0]), true], 'the same goals from zero, the chest closed');
  dev('contracts_new');
  expectEq([day().chest.state, day().goals.every((g) => g.have === 0), day().rev > full.rev], ['closed', true, true], 'new goals of the same day');
  expect(JSON.stringify(day().goals.map((g) => g.id)) !== JSON.stringify(start.goals.map((g) => g.id)), 'other goals');
  call('bc_lesson_done', 'dev');
  dev('newcomer');
  expectEq([profile().lesson_done, profile().visited, profile().named, profile().completed_games], [false, false, false, 0], 'a newcomer again');
  dev('games_add', 1);
  expectEq([profile().completed_games, profile().lesson_done], [1, false], 'one game with hints less, the lesson still waits');
  dev('games_add', 2);
  expectEq([profile().completed_games, profile().lesson_done, profile().visited], [2, true, true], 'both skipped, never more: the onboarding is over');
  nk.leaderboardRecordDelete('prestige_all', 'dev');
}

// ---- «Подарок клуба» in the built module: off by default, two sessions of one account, a week, day 8
{
  addPlayer('gift', 'Подарок', 1000);
  expectEq([call('bc_club_gift', 'gift'), call('bc_club_gift_claim', 'gift')], [{error: 'off'}, {error: 'off'}], 'off until switched on');
  box.TUNING.clubGift = 1;
  const saved = clock.now;
  clock.now = Date.UTC(2027, 0, 4, 12);
  const multi = nk.multiUpdate;
  const paid = [];
  nk.multiUpdate = (a, w, d, wallets) => { multi(a, w, d, wallets); wallets.forEach((x) => { if (x.metadata.reason === 'club_gift') paid.push(x.changeset.chips); }); };
  const seen = () => call('bc_club_gift', 'gift');
  const claimOf = (v) => ({day: v.day, scheduleId: v.scheduleId, expectedTotal: v.total});
  const a = seen();
  const b = seen(); // the same account on a second device
  const first = call('bc_club_gift_claim', 'gift', claimOf(a));
  const second = call('bc_club_gift_claim', 'gift', claimOf(b));
  expectEq([first.credited, second.credited, second.claimed, second.balance], [5, 0, true, 1005], 'two sessions: one envelope');
  for (let day = 1; day < 8; day++) {
    clock.now += 86400000;
    call('bc_club_gift_claim', 'gift', claimOf(seen()));
  }
  expectEq([paid, accounts.get('gift').wallet.chips], [[5, 5, 10, 10, 15, 15, 40, 5], 1105], 'a week is 100, day 8 is 5 more');
  clock.now += 3 * 86400000;
  expectEq([seen().slot, seen().amount, accounts.get('gift').wallet.chips], [2, 5, 1105], 'days away cost nothing and add nothing');
  expect(store.get('bluff|club_gift_v1|gift').read === 0, 'server-only');
  nk.multiUpdate = multi;
  expectEq([1, 2, 3, 9, 10, 19, 20, 29, 30, 49, 50, 100].map(box.clubPercent),
    [0, 0, 10, 10, 20, 20, 30, 30, 40, 40, 50, 50], 'club tiers replace one another');
  const original = seen();
  for (const tier of box.CLUB_TIERS) {
    let xp = 0;
    for (let l = 1; l < tier.level; l++) xp += box.xpToNext(l);
    box.writeObject(nk, 'gift', box.PROGRESS_KEY, {xp, prestige: 100000});
    const view = seen();
    expectEq([view.bonus, view.rewards.reduce((s,r) => s + r.amount, 0), view.rewards[6].amount],
      [tier.percent, 100 + tier.percent, 40 + tier.percent * 0.4], 'cycle total and gold ' + tier.level);
  }
  expectEq(call('bc_club_gift_claim', 'gift', claimOf(original)).error, 'stale', 'level changed before press');
  const offer = seen();
  const paidGift = call('bc_club_gift_claim', 'gift', {...claimOf(offer), bonus: 900});
  expectEq([paidGift.credited, paidGift.balance], [offer.amount, 1105 + offer.amount], 'only server price');
  box.writeObject(nk, 'gift', box.PROGRESS_KEY, {xp: 0, prestige: 0});
  expectEq([seen().amount, seen().bonus], [offer.amount, 50], 'claimed gift keeps original percentage');
  const prices = box.contractPrices(box.TUNING, 10);
  expectEq([prices.tiers, prices.chest], [[6, 11, 16], 11], 'daily offer rounds once');
  const seat = box.awardSeat(box.newAwards(10), 0);
  seat.bonus = 50;
  const cfg = {rules: [{id:'one', coins: 3, limit: 10}]};
  const events = Array.from({length: 5}, () => box.giveAwards(seat, ['one'], 10, cfg));
  expectEq([box.awardTotal(seat.items), events.flat().reduce((s,i)=>s+i.coins,0)], [15,15], 'live increments equal capped settlement');
  clock.now = saved;
  box.TUNING.clubGift = 0;
}

// ---- shared companies (two members are not friends with each other)
{
  for (const id of ['host', 'one', 'two', 'other']) addPlayer(id, id, 100);
  friends.set('host', ['one', 'two', 'other']);
  for (const id of ['one', 'two', 'other']) friends.set(id, ['host']);
  const create = (members) => call('bc_create_company', 'host', {name: 'Friday', members});
  expect(create(['one', 'one']).error === 'bad_members' && create(['stranger']).error === 'bad_members', 'only distinct friends');
  const c = create(['one', 'two']).company;
  const list = (id) => call('bc_social', id).companies;
  expect(list('one')[0].members.join(',') === 'host,two' && list('host')[0].members.join(',') === 'one,two', 'membership relative to viewer');
  const open = (id) => call('bc_open_company', id, {company_id: c.id});
  expect(!list('other').length && open('other').error === 'company_not_found', 'an unselected friend cannot open by id');
  const active = new Map();
  nk.matchGet = (id) => active.get(id) || null;
  nk.matchCreate = (_, params) => { const id = nk.uuidv4(); active.set(id, params); return id; };
  const peers = ['p1','p2','p3','p4','p5','p6'];
  for (const id of ['captain', ...peers]) addPlayer(id, id, 100);
  friends.set('captain', peers);
  const make = n => call('bc_create_company', 'captain', {name:'Team', members:peers.slice(0,n)});
  expect(make(6).error === 'full', 'owner counts toward six');
  for (const n of [3,4,5]) {
    const team = make(n).company;
    const opened = call('bc_open_company', 'captain', {company_id:team.id});
    expect(active.get(opened.match_id).size === (n === 3 ? '4' : '6'), 'size for ' + n + ' guests');
    active.clear();
    const again = call('bc_join_room','captain',{code:team.code});
    expect(active.get(again.match_id).size === (n === 3 ? '4' : '6'), 'size by code');
    if (n === 5) expect(call('bc_edit_company','captain',{company_id:team.id,action:'add',revision:0,target:'p6'}).error === 'full','no seventh player');
  }
  const first = open('one');
  const live = active.get(first.match_id);
  live.label = JSON.stringify({k:'friends', p:'waiting', n:2, s:4, u:['one','guest'], a:[7,8]});
  const table = call('bc_social','two').tables[0];
  expect(table && table.join && table.avatars.join() === '7' && table.match_id === first.match_id,'only seated company faces');
  expect(!call('bc_social','other').tables.length,'no table outside company');
  live.label = JSON.stringify({k:'friends', p:'playing', n:4, s:4, u:['one'], a:[7]});
  expect(!call('bc_social','two').tables[0].join,'watch running table');
  expect(first.code === c.code && active.get(first.match_id).host === 'one' && open('two').match_id === first.match_id, 'shared table without owner');
  active.clear();
  box.clearRoomMatch(nk, c.code, first.match_id);
  const second = call('bc_join_room', 'two', {code: c.code});
  expect(second.match_id !== first.match_id && open('one').match_id === second.match_id, 'permanent code survives reopening');
  active.clear();
  expect(call('bc_join_room', 'one', {code: c.code}).code === c.code, 'joining by code preserves the company');
  active.clear();
  const spawn = nk.matchCreate;
  let winner;
  nk.matchCreate = (module, params) => {
    nk.matchCreate = spawn;
    winner = open('two');
    return spawn(module, params);
  };
  expect(open('one').match_id === winner.match_id && open('host').match_id === winner.match_id, 'concurrent open uses one winning code mapping');
  const group = create(['one']).company;
  const edit = (user, action, revision, target, name) => call('bc_edit_company', user, {company_id: group.id, action, revision, target, name});
  const mine = (id) => list(id).find(x => x.id === group.id);
  expect(edit('one', 'rename', 0, '', 'Hi').error === 'not_owner', 'guest cannot rename');
  expect(edit('other', 'leave', 0).error === 'company_not_found', 'nonmember has no edit access');
  expect(edit('host', 'transfer', 0, 'other').error === 'bad_members', 'no transfer outside roster');
  expect(edit('host', 'rename', 0, '', '  ').error === 'bad_name', 'no empty name');
  expect(edit('host', 'add', 0, 'two').ok && mine('two').members.join() === 'host,one', 'friend added atomically');
  expect(edit('host', 'add', 1, 'two').error === 'bad_members', 'no duplicate member');
  expect(edit('host', 'rename', 0, '', 'old').error === 'stale', 'reject stale revision');
  expect(edit('host', 'rename', 1, '', ' New ').ok && mine('two').name === 'New', 'renamed for everyone');
  expect(edit('host', 'leave', 2).error === 'transfer_first' && edit('host', 'close', 2).error === 'transfer_first', 'no orphaned group');
  expect(edit('host', 'transfer', 2, 'one').ok && mine('two').owner === 'one' && mine('host').members.includes('one'), 'transfer preserves nonfriends');
  expect(edit('host', 'add', 3, 'other').error === 'not_owner', 'old permissions revoked');
  expect(edit('host', 'leave', 3).ok && !mine('host') && mine('two').members.join() === 'one', 'former owner left');
  expect(call('bc_open_company', 'two', {company_id: group.id}).code === group.code, 'original code survives');
  expect(edit('two', 'leave', 4).ok && !mine('two'), 'guest leaves');
  expect(edit('one', 'close', 5).ok && !mine('one') && call('bc_join_room','one',{code:group.code}).error, 'empty group closed');
  call('bc_block', 'two', {user_id: 'one'});
  expect(list('one')[0].members.join() === 'host' && list('two')[0].members.join() === 'host', 'a block hides both peers');
  expect(call('bc_invite', 'one', {code: c.code, user_ids: ['two']}).sent === 0, 'a stale invite respects a new block');
  friends.set('one', []);
  expect(!list('one').length && open('one').error === 'company_not_found', 'former friend loses membership');
}

// ---- deleted account
call('bc_delete_account', 'p5');
expect(['chips', 'prestige_all', 'prestige_s1', 'prestige_s2'].every((b) => !board(b).has('p5')), 'no records of a deleted account');

// ---- Monthly prizes: build a real qualified field, then replay a lost wallet acknowledgement.
{
  const before=clock.now;
  clock.now=Date.UTC(2027,1,5);
  const list=nk.storageList, del=nk.storageDelete, multi=nk.multiUpdate;
  nk.storageList=(id,collection,limit,cursor)=>{
    const requests=[...store.keys()].map(k=>k.split('|')).filter(([c,k,u])=>c===collection&&(!id||u===id))
      .map(([collection,key,userId])=>({collection,key,userId}));
    const start=Number(cursor||0),end=start+7;
    return {objects:nk.storageRead(requests.slice(start,end)),cursor:end<requests.length?String(end):''};
  };
  nk.storageDelete=rs=>rs.forEach(r=>store.delete([r.collection,r.key,r.userId].join('|')));
  for(let i=1;i<=100;i++){
    const id='cup'+i;
    addPlayer(id,id,1000);
    const who={id,name:id,avatar:0};
    for(let j=1;j<=10;j++){
      box.publishForm(nk,who,'cup'+j,clock.now+j,true,i===2?100:101-i);
      if(i===1&&j===9)expectEq(call('bc_leaders',id,{board:'season'}).prize.standing,null,'nine is not enough');
    }
    box.publishForm(nk,who,'cup10',clock.now+10,true,100);
  }
  const preview=(id,scope)=>call('bc_leaders',id,{board:'season',scope}).prize;
  expectEq(preview('cup1','all').paid,10,'retry not counted');
  expectEq(preview('cup2','friends').standing.chips,5000,'ties get the same global reward');
  expectEq(preview('cup51','all').standing.need,10,'points needed to tie the threshold');
  for(const [r,v] of [[1,5000],[3,2500],[5,2500],[6,1500],[10,1500],[11,800],[20,800],[21,400],[35,400],[36,200],[50,200],[51,0]])
    expectEq(preview('cup'+r,'all').standing.chips,v,'tier '+r);
  const state={kind:'public',mode:'series',fee:100};
  expect(box.prizeTournament(state,{human:true,forfeit:false}),'paid knockout');
  expect(!box.prizeTournament(state,{human:true,forfeit:true}) &&
    !box.prizeTournament({...state,fee:0},{human:true}) &&
    !box.prizeTournament({...state,kind:'friends'},{human:true}) &&
    !box.prizeTournament(state,{human:false}),'no surrenders, free, private or bots');
  const op = JSON.stringify({op:'season_test'});
  const testDev = () => JSON.parse(box.rpcDev({userId:'cup10',env:{BC_DEV:'1'}},logger,nk,op));
  expectEq(call('bc_dev','cup10',{op:'season_test'}).error,'forbidden','dev gate');
  expect(testDev().ok && testDev().error==='already_paid','only one dev prize');
  expectEq(box.chipsOf(nk,'cup10'),1200,'separate dev receipt');
  expectEq(preview('cup10','all').history,[],'dev excluded from history');
  const oldEnd=clock.now;
  clock.now=box.seasonAt(clock.now).endsAt;
  expect(!box.settleSeason(nk,logger,'cup1'),'settlement grace');
  clock.now+=900000;
  box.publishForm(nk,{id:'cup3',name:'cup3',avatar:0},'late',oldEnd,true,9999);
  expectEq(box.readObject(nk,'cup3','form_s2').value.paid,10,'closed season rejects delayed prize changes');
  nk.multiUpdate=(...args)=>{multi(...args);throw new Error('lost acknowledgement');};
  box.settleSeason(nk,logger,'cup1');
  nk.multiUpdate=multi;
  const result=box.settleSeason(nk,logger,'cup1');
  expectEq([result.chips,result.king,box.chipsOf(nk,'cup1')],[5000,true,6000],'exactly once');
  expectEq(call('bc_set_title','cup1',{id:'season_king'}).title,'season_king','winner can wear title');
  expectEq(call('bc_set_title','cup2',{id:'season_king'}).error,'locked','one title even on tie');
  expectEq(preview('cup1','all').history[0],{season:2,games:10,points:1000,rank:1,total:100,top:1,chips:5000,king:true,pending:false},'personal history');
  expect(preview('cup2','friends').history[0].pending,'history does not settle a prize');
  call('bc_season_seen','cup1',{season:2});
  expect(!box.settleSeason(nk,logger,'cup1'),'acknowledged');
  clock.now=box.seasonAt(clock.now).endsAt;
  expect(!box.ownsSeasonTitle(nk,'cup1'),'title expires');
  expectEq(box.settleSeason(nk,logger,'cup2').chips,5000,'late login pays original season');
  nk.storageList=list;nk.storageDelete=del;clock.now=before;
}

// ---- Nakama's own client API: whatever the game does not use is refused (live: test/direct_api.js)
{
  const types = fs.readFileSync(path.join(__dirname, '..', 'node_modules', 'nakama-runtime', 'index.d.ts'), 'utf8');
  const names = [...new Set(types.match(/registerBefore\w+/g))].map((n) => n.slice('registerBefore'.length));
  const sockets = types.match(/type RtHookMessage = (.*)/)[1].match(/\w+/g).map((n) => 'socket ' + n);
  expect(names.length > 70 && sockets.length > 20, 'the requests are read from the types');
  const used = ['AuthenticateDevice', 'socket MatchJoin', 'socket MatchLeave', 'socket MatchDataSend', 'socket StatusFollow', 'socket StatusUnfollow',
    'socket Ping', 'socket Pong'];
  // The types are newer than the server (docker-compose.yml, 3.37.0): registering these there stops its start.
  // A server that has them has to refuse them too.
  const notYet = ['AuthenticateProvider', 'Link', 'Unlink', 'ValidatePurchaseSamsung'];
  expectEq(names.concat(sockets).filter((n) => !refusals[n]).sort(), used.concat(notYet).sort(), 'open = what the game uses, nothing else');
  // In the server, not in the types.
  for (const n of ['GetSubscription', 'ListSubscriptions', 'ValidatePurchaseFacebookInstant', 'socket PartyUpdate']) expect(refusals[n], n + ' is refused');
  expect(!refusals.SessionRefresh, 'a session may be refreshed');
  const answer = (n, ...data) => { try { return ['let through', refusals[n]({userId: 'tia', env: {}}, logger, nk, ...data)]; } catch (e) { return [e.message, e.code]; } };
  for (const n in refusals) expectEq(answer(n, {objects: []}), ['forbidden', 7], n);
  // Requests without a body go on after a null: only a throw stops them.
  expectEq([answer('DeleteAccount'), answer('GetAccount')], [['forbidden', 7], ['forbidden', 7]], 'without a body too');
  // Nakama finds the hook by the name written in InitModule: a global function, a call on its own line.
  const source = fs.readFileSync(path.join(__dirname, '..', 'build', 'module.js'), 'utf8');
  expectEq((source.match(/^ {4}initializer\.register(Before\w+\(|RtBefore\('\w+', )refuseDirect\);$/gm) || []).length, Object.keys(refusals).length, 'each is a plain call');
  expect(/^var refuseDirect = function/m.test(source), 'and a global');
}

failures.forEach((f) => console.log('[FAIL] ' + f));
console.log(`[module] ${checks} checks, ${failures.length} failures`);
if (failures.length) process.exit(1);
