// Asks a RUNNING server for what the game never asks for, straight over its client API: everything has to be
// refused, and what the game does use has to work. Makes two guests and deletes them. Only for a local server.
// Run: node test/direct_api.js [http://127.0.0.1:7350] [server key]     (after `docker compose up -d`)
'use strict';
const base = (process.argv[2] || 'http://127.0.0.1:7350').replace(/\/$/, '');
const key = process.argv[3] || process.env.NAKAMA_SERVER_KEY || 'bluffcards_dev_key';
if (!/^http:\/\/(127\.0\.0\.1|localhost)(:|$)/.test(base)) { console.error('only for a local server'); process.exit(2); }

const failures = [];
let checks = 0;
const expect = (cond, msg) => { checks++; if (!cond) failures.push(msg); };
const basic = 'Basic ' + Buffer.from(key + ':').toString('base64');
const id = () => 'direct-' + Date.now().toString(36) + Math.random().toString(36).slice(2, 12);

async function ask(method, path, body, auth) {
  const res = await fetch(base + path, {method, headers: {Authorization: auth, 'Content-Type': 'application/json'},
    body: body === undefined ? undefined : JSON.stringify(body), signal: AbortSignal.timeout(5000)});
  let data = {};
  try { data = await res.json(); } catch (e) { /* an empty answer */ }
  return {status: res.status, code: data.code, data};
}
const rpc = async (user, name, payload) => {
  const res = await ask('POST', '/v2/rpc/' + name, JSON.stringify(payload || {}), user.auth);
  return res.status === 200 ? JSON.parse(res.data.payload) : {error: 'http ' + res.status};
};
async function guest() {
  const res = await ask('POST', '/v2/account/authenticate/device?create=true', {id: id()}, basic);
  expect(res.status === 200 && res.data.token, 'a guest signs in: ' + res.status);
  return {auth: 'Bearer ' + res.data.token, token: res.data.token, refresh: res.data.refresh_token};
}
/** A socket of its own per message: a broken one must not hide the next. */
function say(user, message) {
  return new Promise((resolve) => {
    const ws = new WebSocket(base.replace('http', 'ws') + '/ws?lang=en&status=true&token=' + user.token);
    const done = (answer) => { clearTimeout(timer); ws.close(); resolve(answer); };
    const timer = setTimeout(() => done({silent: true}), 3000);
    ws.onopen = () => ws.send(JSON.stringify(Object.assign({cid: '7'}, message)));
    ws.onmessage = (e) => { const data = JSON.parse(e.data); if (data.cid === '7') done(data); };
    ws.onerror = () => done({broken: true});
  });
}

(async () => {
  const [me, other] = await Promise.all([guest(), guest()]);
  const before = await rpc(me, 'bc_profile');
  const uid = JSON.parse(Buffer.from(me.token.split('.')[1], 'base64').toString()).uid;
  const otherId = JSON.parse(Buffer.from(other.token.split('.')[1], 'base64').toString()).uid;
  expect(before.balance > 0, 'the profile tells the chips: ' + JSON.stringify(before).slice(0, 200));

  const planted = {objects: [{collection: 'prize_pending', key: 'planted', value: JSON.stringify({record: {id: 'planted', coins: 777777}, meta: {}}),
    permission_read: 1, permission_write: 0}]};
  const refused = [
    ['PUT', '/v2/storage', planted], ['PUT', '/v2/storage/delete', {object_ids: [{collection: 'bluff', key: 'profile'}]}],
    ['POST', '/v2/storage', {object_ids: [{collection: 'bluff', key: 'profile', user_id: uid}]}], ['GET', '/v2/storage/bluff?limit=10'],
    ['GET', '/v2/account'], ['PUT', '/v2/account', {display_name: 'past the filter'}],
    ['GET', '/v2/match?limit=10'], ['GET', '/v2/user?ids=' + otherId], ['GET', '/v2/notification?limit=10'],
    ['GET', '/v2/friend'], ['POST', '/v2/friend?ids=' + otherId], ['POST', '/v2/friend/block?ids=' + otherId],
    ['GET', '/v2/group'], ['POST', '/v2/group', {name: id(), open: true}], ['GET', '/v2/leaderboard/prestige_s1'],
    ['POST', '/v2/leaderboard/prestige_s1', {score: '5'}], ['GET', '/v2/tournament'],
    ['POST', '/v2/account/link/custom', {id: 'tg_1234567'}], ['POST', '/v2/account/link/device', {id: id()}],
    ['POST', '/v2/account/link/email', {email: 'a@example.com', password: 'longenough'}],
  ];
  const refuses = async ([method, path, body]) => {
    const res = await ask(method, path, body, me.auth);
    expect(res.status === 403 && res.code === 7, `${method} ${path} is refused: ${res.status} ${JSON.stringify(res.data).slice(0, 120)}`);
  };
  await Promise.all(refused.map(refuses));
  await Promise.all([['custom', {id: 'tg_' + id()}], ['email', {email: id() + '@example.com', password: 'longenough'}], ['google', {token: 'x'}],
    ['apple', {token: 'x'}], ['steam', {token: 'x'}], ['facebook', {token: 'x'}]].map(async ([kind, body]) => {
    const res = await ask('POST', `/v2/account/authenticate/${kind}?create=true`, body, basic);
    expect(res.status === 403 && res.code === 7, `no sign-in by ${kind}: ${res.status} ${JSON.stringify(res.data).slice(0, 120)}`);
  }));
  await Promise.all([{match_create: {}}, {channel_join: {target: 'hall', type: 1}}, {party_create: {open: true, max_size: 4}},
    {matchmaker_add: {min_count: 2, max_count: 2, query: '*'}}, {status_update: {status: 'hi'}}].map(async (message) => {
    const res = await say(me, message);
    expect(res.error && res.error.message === 'forbidden', `socket ${Object.keys(message)[0]} is refused: ${JSON.stringify(res).slice(0, 120)}`);
  }));

  // What the game does use.
  const after = await rpc(me, 'bc_profile');
  expect(after.balance === before.balance, `no planted chips: ${before.balance} -> ${after.balance}`);
  expect(after.name === before.name, 'the name stayed');
  const follow = await say(me, {status_follow: {user_ids: [otherId]}});
  expect(follow.status, 'a friend may be followed: ' + JSON.stringify(follow));
  const room = await rpc(me, 'bc_create_room', {size: 4});
  const join = await say(me, {match_join: {match_id: room.match_id}});
  expect(join.match && join.match.authoritative, 'an own room opens: ' + JSON.stringify([room, join]).slice(0, 300));
  const again = await ask('POST', '/v2/account/session/refresh', {token: me.refresh}, basic);
  expect(again.status === 200, 'a session is refreshed: ' + again.status);
  await refuses(['DELETE', '/v2/account']); // The last: on an open server it would hide the rest.
  for (const user of [me, other]) expect((await rpc(user, 'bc_delete_account')).ok, 'the account is deleted by the game');

  failures.forEach((f) => console.log('[FAIL] ' + f));
  console.log(`[direct api] ${checks} checks, ${failures.length} failures`);
  process.exit(failures.length ? 1 : 0);
})().catch((e) => { console.error(e); process.exit(1); });
