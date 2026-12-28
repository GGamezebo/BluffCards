// «Подарок клуба»: the cycle and the checks of a claim, then storage, money, the UTC midnight, races and
// privacy on the fake server. Uses atTime from contracts.test.ts.

var GIFT_NOON = Date.parse('2026-12-27T12:00:00.000Z');
var GIFT_ON = {BC_CLUB_GIFT: '1'};

function giftAt(state: ClubGiftState, ms: number): ClubGiftView {
  return giftView(state, ms, CLUB_GIFT_SCHEDULE) as ClubGiftView;
}

/** A claim made from what the player saw at `ms`. */
function claimSeen(state: ClubGiftState, ms: number): ClubGiftClaim {
  var v = giftAt(state, ms);
  return {day: v.day, scheduleId: v.scheduleId, expectedTotal: v.total};
}

function giftRpc(server: FakeServer, id: string, rpc: any, payload: any, env?: any): any {
  return JSON.parse(rpc({userId: id, env: env === undefined ? GIFT_ON : env}, server.logger, server.nk, JSON.stringify(payload)));
}

function giftServer(ids: string[]): FakeServer {
  var server = new FakeServer();
  ids.forEach(function (id) { server.chips[id] = 1000; });
  return server;
}

/** Errors the store logs, instead of failing the test. */
function giftErrors(server: FakeServer): string[] {
  var errors: string[] = [];
  server.logger.error = function (text: string) { errors.push(text); };
  return errors;
}

function giftLedger(server: FakeServer, id: string): any[] {
  return server.ledger.filter(function (w) { return w.userId === id && w.metadata && w.metadata.reason === 'club_gift'; });
}

/** Reads the view and claims it, as the client does. */
function giftTap(server: FakeServer, id: string): any {
  var seen = giftRpc(server, id, rpcClubGift, {});
  return giftRpc(server, id, rpcClubGiftClaim, {day: seen.day, scheduleId: seen.scheduleId, expectedTotal: seen.total});
}

test('club gift: catalogue', function () {
  expect(giftScheduleValid(CLUB_GIFT_SCHEDULE), 'version 1 is valid');
  expectEq(CLUB_GIFT_SCHEDULE.rewards.map(function (r) { return r.amount; }), [5, 5, 10, 10, 15, 15, 40], 'amounts');
  expectEq(CLUB_GIFT_SCHEDULE.rewards.reduce(function (s, r) { return s + r.amount; }, 0), 100, 'a cycle is 100');
  expect(LEVEL_REWARDS.every(function (r) { return r.id.indexOf('gift') < 0; }), 'no level reward');
  expectEq(TUNING.clubGift, 0, 'off by default');
  expect(!giftScheduleValid({id: 'x', rewards: CLUB_GIFT_SCHEDULE.rewards.slice(1)}), 'six rewards');
  expect(!giftScheduleValid({id: 'x', rewards: CLUB_GIFT_SCHEDULE.rewards.slice(0, 6).concat([{kind: 'reaction', amount: 1}])}), 'chips only');
  expect(!giftScheduleValid({id: '', rewards: CLUB_GIFT_SCHEDULE.rewards}), 'an id');
});

test('club gift: start, a full cycle, day 8', function () {
  var s = newGiftState();
  var v = giftAt(s, GIFT_NOON);
  expectEq([v.day, v.total, v.slot, v.claimed, v.amount, v.scheduleId, v.rewards.length], ['2026-12-27', 0, 1, false, 5, 'v1', 7], 'the start');
  expectEq([v.serverNowMs, v.nextUtcMs], [GIFT_NOON, Date.parse('2026-12-28T00:00:00.000Z')], 'clock and next midnight');
  var paid: number[] = [];
  for (var d = 0; d < 7; d++) {
    var at = GIFT_NOON + d * DAY_MS;
    var r = decideGift(s, claimSeen(s, at), at, CLUB_GIFT_SCHEDULE);
    expect(!r.error && !r.repeat && !!r.next, 'day ' + (d + 1) + ' pays');
    paid.push(r.amount);
    s = r.next as ClubGiftState;
    var after = giftAt(s, at);
    expectEq([after.slot, after.claimed, after.amount, after.total], [d + 1, true, r.amount, d + 1], 'after day ' + (d + 1));
  }
  expectEq(paid, [5, 5, 10, 10, 15, 15, 40], 'amounts in order');
  expectEq(paid.reduce(function (a, b) { return a + b; }, 0), 100, '1000 → 1100');
  var seventh = giftAt(s, GIFT_NOON + 6 * DAY_MS + 3600000);
  expectEq([seventh.slot, seventh.claimed], [7, true], 'all seven until midnight');
  var eighth = GIFT_NOON + 7 * DAY_MS;
  expectEq([giftAt(s, eighth).slot, giftAt(s, eighth).amount, giftAt(s, eighth).claimed], [1, 5, false], 'a new cycle from the first');
  expectEq(decideGift(s, claimSeen(s, eighth), eighth, CLUB_GIFT_SCHEDULE).amount, 5, '1100 → 1105');
});

test('club gift: repeats, gaps, protocol example', function () {
  var s = newGiftState();
  s = decideGift(s, claimSeen(s, GIFT_NOON), GIFT_NOON, CLUB_GIFT_SCHEDULE).next as ClubGiftState;
  s = decideGift(s, claimSeen(s, GIFT_NOON + DAY_MS), GIFT_NOON + DAY_MS, CLUB_GIFT_SCHEDULE).next as ClubGiftState;
  var day3 = GIFT_NOON + 2 * DAY_MS;
  var before = giftAt(s, day3);
  expectEq([before.total, before.slot, before.amount, before.claimed], [2, 3, 10, false], 'before the tap');
  var claim = claimSeen(s, day3);
  var r = decideGift(s, claim, day3, CLUB_GIFT_SCHEDULE);
  s = r.next as ClubGiftState;
  expectEq([giftAt(s, day3).total, giftAt(s, day3).slot, giftAt(s, day3).amount, giftAt(s, day3).claimed], [3, 3, 10, true], 'after');
  var again = decideGift(s, claim, day3 + 1000, CLUB_GIFT_SCHEDULE);
  expectEq([again.error, again.repeat, again.amount, again.slot, again.next], ['', true, 10, 3, null], 'the same tap again: nothing more');
  var fresh = decideGift(s, claimSeen(s, day3), day3, CLUB_GIFT_SCHEDULE);
  expectEq([fresh.repeat, fresh.next], [true, null], 'a new read the same day: still nothing');
  var weeks = day3 + 23 * DAY_MS;
  var later = giftAt(s, weeks);
  expectEq([later.total, later.slot, later.amount, later.claimed], [3, 4, 10, false], 'weeks away: the same next envelope, no catch-up');
});

test('club gift: UTC midnight and an old tap', function () {
  var last = Date.parse('2026-12-27T23:59:59.999Z');
  var next = Date.parse('2026-12-28T00:00:00.000Z');
  var s = newGiftState();
  var seenLate = claimSeen(s, last);
  s = decideGift(s, seenLate, last, CLUB_GIFT_SCHEDULE).next as ClubGiftState;
  expectEq(s.lastDay, '2026-12-27', 'the last millisecond is the old day');
  expectEq([giftAt(s, next).day, giftAt(s, next).claimed, giftAt(s, next).slot], ['2026-12-28', false, 2], 'the first one is the new day');
  expectEq(decideGift(s, seenLate, next, CLUB_GIFT_SCHEDULE).error, 'old_day', 'yesterday\'s tap repeated after midnight spends nothing');
  var unsent = newGiftState();
  expectEq(decideGift(unsent, claimSeen(unsent, last), next, CLUB_GIFT_SCHEDULE).error, 'old_day', 'a tap sent before midnight, met after');
  expectEq(decideGift(unsent, claimSeen(unsent, next), last, CLUB_GIFT_SCHEDULE).error, 'old_day', 'a day of the future is no day');
});

test('club gift: stale claims, damaged records, bad payloads', function () {
  var s = newGiftState();
  var c = claimSeen(s, GIFT_NOON);
  expectEq(decideGift(s, {day: c.day, scheduleId: 'v0', expectedTotal: 0}, GIFT_NOON, CLUB_GIFT_SCHEDULE).error, 'stale', 'another catalogue');
  expectEq(decideGift(s, {day: c.day, scheduleId: c.scheduleId, expectedTotal: 4}, GIFT_NOON, CLUB_GIFT_SCHEDULE).error, 'stale', 'another count');
  var other: ClubGiftSchedule = {id: 'v2', rewards: CLUB_GIFT_SCHEDULE.rewards.map(function () { return {kind: 'chips', amount: 99}; })};
  s = decideGift(s, c, GIFT_NOON, CLUB_GIFT_SCHEDULE).next as ClubGiftState;
  expectEq([giftView(s, GIFT_NOON, other)!.amount, giftView(s, GIFT_NOON + DAY_MS, other)!.amount], [5, 99], 'a received envelope keeps its amount');
  var future: ClubGiftState = {version: 1, total: 1, lastDay: '2027-01-05', lastAmount: 5, lastScheduleId: 'v1'};
  expectEq([giftView(future, GIFT_NOON, CLUB_GIFT_SCHEDULE), decideGift(future, c, GIFT_NOON, CLUB_GIFT_SCHEDULE).error], [null, 'busy'], 'a stored day after today');
  var good = {version: 1, total: 3, lastDay: '2026-12-26', lastAmount: 10, lastScheduleId: 'v1'};
  expectEq(giftStateOf(good), good, 'a sound record');
  var broken: any[] = [
    {version: 1, total: 1, lastDay: '2026-02-30', lastAmount: 5, lastScheduleId: 'v1'},
    {version: 1, total: 1, lastDay: '2026-12-26', lastAmount: 0, lastScheduleId: 'v1'},
    {version: 1, total: 0, lastDay: '', lastAmount: 5, lastScheduleId: 'v1'},
    null, 5, 'x', {}, {version: 2, total: 0, lastDay: '', lastAmount: 0, lastScheduleId: ''},
    {version: 1, total: -1, lastDay: '', lastAmount: 0, lastScheduleId: ''}, {version: 1, total: 1.5, lastDay: '2026-12-26', lastAmount: 5, lastScheduleId: 'v1'},
    {version: 1, total: 2, lastDay: '', lastAmount: 5, lastScheduleId: 'v1'}, {version: 1, total: 0, lastDay: '2026-12-26', lastAmount: 0, lastScheduleId: ''},
    {version: 1, total: 2, lastDay: 'yesterday', lastAmount: 5, lastScheduleId: 'v1'}, {version: 1, total: 2, lastDay: '2026-12-26', lastAmount: '5', lastScheduleId: 'v1'},
    {version: 1, total: 2, lastDay: '2026-12-26', lastAmount: 5}];
  expectEq(broken.map(giftStateOf), broken.map(function () { return null; }), 'damaged records are never a fresh start');
  var payloads: any[] = [null, {}, {day: 5, scheduleId: 'v1', expectedTotal: 0}, {day: '2026-12-27', scheduleId: '', expectedTotal: 0},
    {day: '2026-12-27', scheduleId: 'v1', expectedTotal: '0'}, {day: '2026-12-27', scheduleId: 'v1', expectedTotal: -1},
    {day: '2026-12-27', scheduleId: 'v1', expectedTotal: 1.5}, {day: '27.12.2026', scheduleId: 'v1', expectedTotal: 0}];
  expectEq(payloads.map(giftClaimOf), payloads.map(function () { return null; }), 'bad payloads');
  expectEq(giftClaimOf({day: '2026-12-27', scheduleId: 'v1', expectedTotal: 0, amount: 1e6, slot: 7}), {day: '2026-12-27', scheduleId: 'v1', expectedTotal: 0}, 'amount and slot are not read');
});

test('club gift: rpc off by default, a read gives nothing', function () {
  var server = giftServer(['ann']);
  atTime(GIFT_NOON, function () {
    expectEq([giftRpc(server, 'ann', rpcClubGift, {}, {}), giftRpc(server, 'ann', rpcClubGiftClaim, {}, {})], [{error: 'off'}, {error: 'off'}], 'off');
    var v = giftRpc(server, 'ann', rpcClubGift, {});
    expectEq([v.slot, v.amount, v.claimed, v.total, v.balance, v.day], [1, 5, false, 0, 1000, '2026-12-27'], 'today');
    giftRpc(server, 'ann', rpcClubGift, {});
    expectEq([Object.keys(server.storage).length, server.ledger.length, server.chips.ann], [0, 0, 1000], 'reading writes and pays nothing');
    expectEq(giftRpc(server, 'ann', rpcClubGiftClaim, {day: v.day}), {error: 'bad_request'}, 'a claim names what it saw');
  });
});

test('club gift: rpc claim, repeat, privacy, a full cycle', function () {
  var server = giftServer(['ann', 'bob']);
  var writes: any[] = [];
  var multi = server.nk.multiUpdate;
  server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) { writes = writes.concat(w); multi(a, w, d, wallets); };
  atTime(GIFT_NOON, function () {
    var seen = giftRpc(server, 'ann', rpcClubGift, {});
    var got = giftRpc(server, 'ann', rpcClubGiftClaim, {day: seen.day, scheduleId: seen.scheduleId, expectedTotal: 0, user_id: 'bob', amount: 999});
    expectEq([got.credited, got.claimed, got.slot, got.amount, got.total, got.balance], [5, true, 1, 5, 1, 1005], 'paid');
    var again = giftRpc(server, 'ann', rpcClubGiftClaim, {day: seen.day, scheduleId: seen.scheduleId, expectedTotal: 0});
    expectEq([again.credited, again.claimed, again.balance], [0, true, 1005], 'a repeat today');
    expectEq(giftLedger(server, 'ann').map(function (w) { return [w.changeset.chips, w.metadata]; }),
      [[5, {reason: 'club_gift', day: '2026-12-27', slot: 1, scheduleId: 'v1'}]], 'one change in the wallet history');
    expectEq(writes.map(function (w) { return [w.collection, w.key, w.userId, w.permissionRead, w.permissionWrite]; }),
      [[COLLECTION, CLUB_GIFT_KEY, 'ann', 0, 0]], 'one server-only object of its owner');
    var bob = giftRpc(server, 'bob', rpcClubGift, {});
    expectEq([bob.total, bob.claimed, server.chips.bob], [0, false, 1000], 'another player is untouched');
  });
  for (var d = 1; d < 8; d++) atTime(GIFT_NOON + d * DAY_MS, function () { giftTap(server, 'ann'); });
  expectEq([server.chips.ann, giftLedger(server, 'ann').length], [1105, 8], '1000 → 1100 → 1105 on day 8');
});

test('club gift: two sessions at once', function () {
  [false, true].forEach(function (existing) {
    var server = giftServer(['ann']);
    var start = existing ? GIFT_NOON - DAY_MS : GIFT_NOON;
    if (existing) atTime(start, function () { giftTap(server, 'ann'); });
    var multi = server.nk.multiUpdate;
    var inner = true;
    var other: any = null;
    server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
      if (inner) {
        inner = false;
        other = giftTap(server, 'ann'); // The second device writes first.
      }
      multi(a, w, d, wallets);
    };
    atTime(GIFT_NOON, function () {
      var mine = giftTap(server, 'ann');
      var label = existing ? ' (existing record)' : ' (empty record)';
      expectEq([other.credited, mine.credited, mine.claimed], [5, 0, true], 'one pays, the other sees it' + label);
      expectEq([server.chips.ann, giftLedger(server, 'ann').length], [existing ? 1010 : 1005, existing ? 2 : 1], 'one envelope' + label);
    });
  });
});

test('club gift: refused, lost answer, leaderboard, storage down', function () {
  var server = giftServer(['ann']);
  var errors = giftErrors(server);
  var multi = server.nk.multiUpdate;
  atTime(GIFT_NOON, function () {
    var seen = giftRpc(server, 'ann', rpcClubGift, {});
    var payload = {day: seen.day, scheduleId: seen.scheduleId, expectedTotal: 0};
    server.nk.multiUpdate = function () { throw new Error('db refused'); };
    expectEq(giftRpc(server, 'ann', rpcClubGiftClaim, payload), {error: 'busy'}, 'refused before the write');
    expectEq([Object.keys(server.storage).length, server.chips.ann, errors.length], [0, 1000, 1], 'nothing written, logged');
    server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
      multi(a, w, d, wallets);
      server.nk.multiUpdate = multi;
      throw new Error('lost answer');
    };
    var lost = giftRpc(server, 'ann', rpcClubGiftClaim, payload);
    expectEq([lost.credited, lost.claimed, lost.balance, giftLedger(server, 'ann').length], [0, true, 1005, 1], 'a lost answer: read again, paid once');
  });
  atTime(GIFT_NOON + DAY_MS, function () {
    server.nk.leaderboardRecordWrite = function () { throw new Error('board down'); };
    var board = giftTap(server, 'ann');
    expectEq([board.credited, server.chips.ann, giftLedger(server, 'ann').length], [5, 1010, 2], 'a board failure after the write is no payment failure');
    expect(errors.some(function (e) { return e.indexOf('leaderboard_failed') >= 0; }), 'the board failure is logged');
    var read = server.nk.storageRead;
    server.nk.storageRead = function () { throw new Error('db down'); };
    expectEq([giftRpc(server, 'ann', rpcClubGift, {}), giftRpc(server, 'ann', rpcClubGiftClaim, {day: '2026-12-28', scheduleId: 'v1', expectedTotal: 2})],
      [{error: 'busy'}, {error: 'busy'}], 'unreadable storage');
    server.nk.storageRead = read;
    expectEq(server.chips.ann, 1010, 'nothing paid while down');
  });
});

test('club gift: damaged record, clock back, old day, deleted account', function () {
  var server = giftServer(['ann', 'gone']);
  var errors = giftErrors(server);
  atTime(GIFT_NOON, function () {
    server.storage[COLLECTION + '/ann/' + CLUB_GIFT_KEY] = {value: {version: 1, total: 'many'}, version: 'x1'};
    expectEq([giftRpc(server, 'ann', rpcClubGift, {}), giftRpc(server, 'ann', rpcClubGiftClaim, {day: '2026-12-27', scheduleId: 'v1', expectedTotal: 0})],
      [{error: 'busy'}, {error: 'busy'}], 'a damaged record is busy');
    expectEq([server.storage[COLLECTION + '/ann/' + CLUB_GIFT_KEY].value.total, server.chips.ann], ['many', 1000], 'never reset to day one');
    server.storage[COLLECTION + '/ann/' + CLUB_GIFT_KEY] = {value: {version: 1, total: 1, lastDay: '2027-02-01', lastAmount: 5, lastScheduleId: 'v1'}, version: 'x2'};
    expectEq([giftRpc(server, 'ann', rpcClubGift, {}), giftRpc(server, 'ann', rpcClubGiftClaim, {day: '2026-12-27', scheduleId: 'v1', expectedTotal: 1})],
      [{error: 'busy'}, {error: 'busy'}], 'a stored day after today is refused');
    expect(errors.some(function (e) { return e.indexOf('future_day') >= 0; }), 'and logged');
    delete server.storage[COLLECTION + '/ann/' + CLUB_GIFT_KEY];
    expectEq(giftRpc(server, 'ann', rpcClubGiftClaim, {day: '2026-12-26', scheduleId: 'v1', expectedTotal: 0}), {error: 'old_day'}, 'yesterday');
    expectEq(giftRpc(server, 'ann', rpcClubGiftClaim, {day: '2026-12-27', scheduleId: 'v1', expectedTotal: 3}), {error: 'stale'}, 'another count');
    server.deleted.push('gone');
    expectEq([giftTap(server, 'gone'), server.chips.gone], [{error: 'busy'}, 1000], 'a deleted account gets nothing');
  });
});

test('club gift: another wallet change in between', function () {
  var server = giftServer(['ann']);
  var multi = server.nk.multiUpdate;
  var once = true;
  server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
    if (once && wallets.length > 0 && wallets[0].metadata.reason === 'club_gift') {
      once = false;
      multi([], [], [], [{userId: 'ann', changeset: {chips: 10}, metadata: {reason: 'contracts_chest'}}]); // a chest pays meanwhile
    }
    multi(a, w, d, wallets);
  };
  atTime(GIFT_NOON, function () {
    var got = giftTap(server, 'ann');
    expectEq([got.credited, got.balance, giftLedger(server, 'ann').length], [5, 1015, 1], 'both paid, each once');
  });
});
