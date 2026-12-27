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
let conflicts = 0;
let ids = 0;
const nk = {
  uuidv4: () => (++ids * 2654435761 % 4294967296).toString(16).padStart(8, '0') + '-0000-4000-8000-' + String(ids).padStart(12, '0'),
  storageRead: (reqs) => reqs.map((r) => ({r, o: store.get([r.collection, r.key, r.userId].join('|'))})).filter((x) => x.o)
    .map((x) => ({collection: x.r.collection, key: x.r.key, userId: x.r.userId, value: JSON.parse(x.o.value), version: x.o.version})),
  storageWrite: (reqs) => reqs.forEach((r) => {
    const key = [r.collection, r.key, r.userId].join('|');
    const old = store.get(key);
    if (r.key === 'progress' && conflicts > 0) { conflicts--; throw new Error('version check failed'); }
    if (r.version === '*' ? old : r.version !== undefined && (!old || old.version !== r.version)) throw new Error('version check failed');
    store.set(key, {value: JSON.stringify(r.value), version: 'v' + ++ids});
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
  friendsList: (id) => ({friends: (friends.get(id) || []).map((f) => ({user: {userId: f}, state: 0}))}),
  matchGet: () => null,
};
function board(id) { if (!boards.has(id)) throw new Error('leaderboard not found ' + id); return boards.get(id); }
function ranked(id) {
  return [...board(id).values()].sort((a, b) => b.score - a.score || a.at - b.at).map((r, i) => Object.assign({rank: i + 1}, r));
}
const errors = [];
const logger = {info() {}, debug() {}, warn() {}, error: (...a) => errors.push(a.join(' '))};

const rpcs = {};
const init = {registerMatch: (n, h) => { init.match = h; }, registerRpc: (n, f) => { rpcs[n] = f; }, registerAfterAuthenticateDevice() {}};
box.InitModule({env: {}}, logger, nk, init);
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
  const size = g % 2 ? 4 : 6;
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

// ---- deleted account
call('bc_delete_account', 'p5');
expect(['chips', 'prestige_all', 'prestige_s1', 'prestige_s2'].every((b) => !board(b).has('p5')), 'no records of a deleted account');

failures.forEach((f) => console.log('[FAIL] ' + f));
console.log(`[module] ${checks} checks, ${failures.length} failures`);
if (failures.length) process.exit(1);
