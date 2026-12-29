// «Контракты дня»: the pool and the count, then storage, money, midnight and privacy on the fake server.

var PRICES: ContractPrices = {tiers: [15, 20, 30], chest: 10};
/** All three goals at the default prices of the server. */
var TICKETS = TUNING.contractEasy + TUNING.contractMid + TUNING.contractHard;
var NOON = Date.parse('2026-12-27T12:00:00.000Z');

function factsOf(some: any): ContractFacts {
  var f: any = noFacts();
  for (var k in some) f[k] = some[k];
  return f;
}

/** A game that closes all three goals of the first day with something to spare. */
function bigGame(): ContractFacts { return factsOf({bluff: 9, 'catch': 5, win: 1, top: 1, finish: 1}); }

/** Runs `body` with the server clock at `ms`. */
function atTime(ms: number, body: () => void): void {
  var real = Date.now;
  Date.now = function () { return ms; };
  try {
    body();
  } finally {
    Date.now = real;
  }
}

function contractServer(id: string, chips: number): FakeServer {
  var server = new FakeServer();
  server.chips[id] = chips;
  return server;
}

function storedDay(server: FakeServer, id: string, day: string): ContractDay {
  return server.storage[CONTRACTS + '/' + id + '/' + day].value;
}

function rpcAs(server: FakeServer, id: string, rpc: any, payload: any): any {
  return JSON.parse(rpc({userId: id, env: {}}, server.logger, server.nk, JSON.stringify(payload)));
}

test('contracts pool: one of each tier, no two of one deed, no nested pair, every goal in use', function () {
  var all = contractTriples(CONFIG.contracts);
  expect(all.length > 20, 'enough different days: ' + all.length);
  all.forEach(function (t) {
    expectEq(t.map(function (r) { return r.tier; }), [0, 1, 2], 'easy, middle, hard');
    expect(!goalsMeet(t[0], t[1]) && !goalsMeet(t[0], t[2]) && !goalsMeet(t[1], t[2]), 'no pair of one deed');
  });
  CONFIG.contracts.forEach(function (r) {
    expect(all.some(function (t) { return t.indexOf(r) >= 0; }), r.id + ' has its days');
    expect(r.kind in noFacts(), r.id + ' counts a known deed');
  });
});

test('contracts choice: the first day is fixed, then the same on every device and never close to yesterday', function () {
  var ids = function (rules: ContractRule[]) { return rules.map(function (r) { return r.id; }); };
  expectEq(ids(pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, 'me', '2026-12-27', null)), ['bluff5', 'catch3', 'win1'], 'the first day');
  var last = CONFIG.contractsFirstDay;
  var seen: {[k: string]: boolean} = {};
  for (var d = 0; d < 60; d++) {
    var day = contractDayOf(NOON + d * DAY_MS);
    var next = ids(pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, 'me', day, last));
    expectEq(ids(pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, 'me', day, last)), next, 'the choice repeats');
    expect(next.filter(function (id) { return last.indexOf(id) >= 0; }).length < 2, 'at most one goal of yesterday');
    seen[next.join()] = true;
    last = next;
  }
  expect(Object.keys(seen).length > 15, 'days differ');
});

test('contracts count: capped by the goal, a threshold is one game, no own move gives nothing', function () {
  var day = newContractDay('2026-12-27', pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, 'me', 'x', null), PRICES);
  day.goals[0].have = 4;
  day.goals[1].have = 2;
  var got = playContracts(day, bigGame());
  expectEq(got.shot.steps.map(function (s) { return [s.before, s.after, s.need]; }), [[4, 5, 5], [2, 3, 3], [0, 1, 1]], 'from 4/5, 2/3, 0/1 to all three');
  expectEq([got.coins, contractsDone(day)], [65, true], 'three tickets at once');
  expectEq(playContracts(day, bigGame()).coins, 0, 'a closed goal pays no more');
  var pile = newContractDay('d', CONFIG.contracts.filter(function (r) { return r.id === 'pile10'; }), PRICES);
  playContracts(pile, factsOf({pile: 9}));
  expectEq(pile.goals[0].have, 0, '9 cards are not 10');
  playContracts(pile, factsOf({pile: 23}));
  expectEq(pile.goals[0].have, 1, 'one big pile is one');
  var tracker = newPersonal();
  tracker.seats[0] = {passedBluffs: 2, catches: 0, maxPile: 0};
  expectEq(contractFacts(tracker, 0, 1, 4, true), noFacts(), 'autopilot wins nothing');
  deedsAt(tracker, 0).moved = true;
  expectEq(contractFacts(tracker, 0, 2, 4, true), factsOf({bluff: 2, finish: 1, top: 1, clean: 1}), '2nd of 4 is the upper half');
  expectEq([contractFacts(tracker, 0, 3, 4, false).top, contractFacts(tracker, 0, 3, 6, false).top], [0, 1], '3rd: of 4 no, of 6 yes');
  expectEq(contractFacts(tracker, 0, 1, 6, false).win, 1, 'a shared first place is a win: placeOf gives 1 to each');
});

test('contracts deeds: runs of catches, the mask, forced checks and bots', function () {
  var s: any = {kind: 'public', mode: 'quick', personal: newPersonal(), deal: {rank: 5, packet: [20, 0], must: false, mandatory: function () { return this.must; }}};
  var round = function (truth: boolean, manual: boolean, must: boolean) {
    s.deal.must = must;
    notePersonalStats(s, [{t: 'play', seat: 1, open: true}], true);
    notePersonalStats(s, [{t: 'reveal', seat: 0, truth: truth, loser: truth ? 0 : 1, count: 4}], manual);
  };
  round(false, true, false);
  round(false, true, false);
  round(true, true, true); // Forced: neither breaks nor makes a run.
  round(false, false, false); // A bot for the player.
  expectEq(s.personal.deeds[0].bestStreak, 2, 'two in a row');
  round(false, true, false);
  round(false, true, false);
  round(true, true, false);
  round(false, true, false);
  expectEq([s.personal.deeds[0].bestStreak, s.personal.deeds[0].streak], [4, 1], 'the longest run stays, not cut at three');
  expectEq(s.personal.deeds[1].masks, 2, 'the only truth of two opened, twice');
});

test('contracts money: a game is counted once, whatever repeats, and each goal pays once', function () {
  atTime(NOON, function () {
    var server = contractServer('me', 100);
    var shot = applyContracts(server.nk, server.logger, 'me', 'g1', NOON, factsOf({bluff: 4, 'catch': 2}), PRICES);
    expectEq((shot as ContractShot).steps.map(function (s) { return s.after; }), [4, 2, 0], 'progress without a closed goal');
    expectEq([server.chips['me'], server.ledger.length], [100, 0], 'and without chips');
    for (var i = 0; i < 3; i++) expectEq(applyContracts(server.nk, server.logger, 'me', 'g1', NOON, factsOf({bluff: 4, 'catch': 2}), PRICES), shot, 'a repeat tells the same');
    expectEq(storedDay(server, 'me', '2026-12-27').goals.map(function (g) { return g.have; }), [4, 2, 0], 'and adds nothing');

    var multi = server.nk.multiUpdate;
    server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
      multi(a, w, d, wallets);
      throw new Error('connection lost'); // Committed, but the answer never came.
    };
    var second = applyContracts(server.nk, server.logger, 'me', 'g2', NOON, bigGame(), PRICES) as ContractShot;
    server.nk.multiUpdate = multi;
    expectEq(second.steps.map(function (s) { return [s.before, s.after]; }), [[4, 5], [2, 3], [0, 1]], 'the retry finds the receipt');
    expectEq(server.chips['me'], 165, 'three tickets, once');
    applyContracts(server.nk, server.logger, 'me', 'g3', NOON, bigGame(), PRICES);
    expectEq(server.chips['me'], 165, 'a third game adds nothing to closed goals');
    expect(!storedDay(server, 'me', '2026-12-27').chest.claimed, 'the chest waits for its owner');
  });
});

test('contracts: two tables ending at once lose nothing and pay a goal once', function () {
  atTime(NOON, function () {
    var server = contractServer('me', 0);
    openContracts(server.nk, server.logger, 'me', NOON, PRICES);
    var multi = server.nk.multiUpdate;
    var nested = false;
    server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
      if (!nested) {
        nested = true; // The other table commits between the read and the write of this one.
        applyContracts(server.nk, server.logger, 'me', 'other', NOON, factsOf({bluff: 3, 'catch': 1}), PRICES);
      }
      multi(a, w, d, wallets);
    };
    var shot = applyContracts(server.nk, server.logger, 'me', 'this', NOON, factsOf({bluff: 3, 'catch': 1}), PRICES) as ContractShot;
    expectEq(shot.steps.map(function (s) { return [s.before, s.after]; }), [[3, 5], [1, 2], [0, 0]], 'the second one stands on the first');
    expectEq(server.chips['me'], 15, 'the closed ticket is paid once');
  });
});

test('contracts RPC: the same day on two devices, the chest once, no old day, prices kept', function () {
  atTime(NOON, function () {
    var server = contractServer('me', 0);
    var one = rpcAs(server, 'me', rpcContracts, {});
    expectEq(rpcAs(server, 'me', rpcContracts, {}), one, 'the second device sees the same');
    expectEq([one.day, one.ends - one.now, one.chest, one.late], ['2026-12-27', DAY_MS / 2, {coins: 10, state: 'closed'}, 0], 'day, time left, chest');
    expectEq(rpcAs(server, 'me', rpcContractsClaim, {day: one.day}).error, 'not_ready', 'shut before 3/3');
    applyContracts(server.nk, server.logger, 'me', 'g', NOON, bigGame(), {tiers: [1, 1, 1], chest: 1});
    var ready = rpcAs(server, 'me', rpcContracts, {});
    expectEq([ready.chest, ready.balance, ready.rev > one.rev], [{coins: 10, state: 'ready'}, TICKETS, true], 'a day keeps the prices it began with');
    var opened = rpcAs(server, 'me', rpcContractsClaim, {day: one.day});
    expectEq([opened.coins, opened.chest.state, opened.balance], [10, 'claimed', TICKETS + 10], 'opened');
    var again = rpcAs(server, 'me', rpcContractsClaim, {day: one.day});
    expectEq([again.coins, again.balance], [0, TICKETS + 10], 'the other device gets no second chest');
    expectEq(rpcAs(server, 'me', rpcContractsClaim, {}).error, 'old_day', 'a request must name its day');
  });
});

test('contracts at midnight: the end of the table names the day, a forgotten chest opens by itself', function () {
  var night = Date.parse('2026-12-28T00:00:00.000Z');
  var server = contractServer('me', 0);
  atTime(night - 1000, function () {
    rpcAs(server, 'me', rpcContracts, {});
    applyContracts(server.nk, server.logger, 'me', 'late', night - 1, bigGame(), PRICES);
  });
  atTime(night + 1000, function () {
    var old = rpcAs(server, 'me', rpcContractsClaim, {day: '2026-12-27'});
    expectEq(old.error, 'old_day', 'yesterday\'s press opens nothing of today');
    expectEq(server.chips['me'], TICKETS + 10, 'yet the ready chest of yesterday is paid');
    var today = rpcAs(server, 'me', rpcContracts, {});
    expectEq([today.day, today.goals.map(function (g: any) { return g.have; }), today.balance], ['2026-12-28', [0, 0, 0], TICKETS + 10], 'a new empty day, nothing twice');
  });
  // A game of the old day counted only now: into its own day, its chest with it.
  var slow = contractServer('me', 0);
  atTime(night - 5000, function () { rpcAs(slow, 'me', rpcContracts, {}); });
  atTime(night + 5000, function () {
    rpcAs(slow, 'me', rpcContracts, {});
    applyContracts(slow.nk, slow.logger, 'me', 'slow', night - 100, bigGame(), PRICES);
    expectEq(slow.chips['me'], TICKETS + 10, 'tickets and the chest of a day that is over');
    expectEq(storedDay(slow, 'me', '2026-12-28').goals.map(function (g) { return g.have; }), [0, 0, 0], 'today is untouched');
    expectEq(slow.storage[CONTRACTS + '/me/latest'].value.day, '2026-12-28', 'the newest day stays the newest');
  });
  // The first thing of the new day is a game, not the lobby.
  var straight = contractServer('me', 0);
  atTime(night - 5000, function () { applyContracts(straight.nk, straight.logger, 'me', 'a', night - 5000, bigGame(), PRICES); });
  atTime(night + 5000, function () { applyContracts(straight.nk, straight.logger, 'me', 'b', night + 5000, noFacts(), PRICES); });
  expectEq(straight.chips['me'], 75, 'the chest of yesterday comes with it');
});

/** Makes every paid write of `day`'s object fail, as storage down for it; returns the undo. */
function breakChestOf(server: FakeServer, day: string): () => void {
  var multi = server.nk.multiUpdate;
  server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
    if (wallets && wallets.length > 0 && w.some(function (x) { return x.collection === CONTRACTS && x.key === day; })) throw new Error('db down');
    return multi(a, w, d, wallets);
  };
  return function () { server.nk.multiUpdate = multi; };
}

test('contracts: a chest whose payout failed survives later days, paid once, by the lobby or by a game', function () {
  var dayA = '2026-12-27';
  var at = function (d: number) { return NOON + d * DAY_MS; };
  // The lobby opens every day.
  var server = contractServer('me', 0);
  server.logger.error = function () { return; };
  atTime(at(0), function () {
    rpcAs(server, 'me', rpcContracts, {});
    applyContracts(server.nk, server.logger, 'me', 'a', at(0), bigGame(), PRICES);
  });
  var chest = storedDay(server, 'me', dayA).chest.coins;
  var before = server.chips['me'];
  var undo = breakChestOf(server, dayA);
  atTime(at(1), function () { expectEq(rpcAs(server, 'me', rpcContracts, {}).late, 0, 'day B: the payout fails'); });
  undo();
  expectEq([server.chips['me'], storedDay(server, 'me', dayA).chest.claimed], [before, false], 'nothing paid, nothing lost');
  atTime(at(2), function () {
    var c = rpcAs(server, 'me', rpcContracts, {});
    expectEq([c.day, c.late], ['2026-12-29', chest], 'day C: the chest of day A comes, though prev is B');
  });
  expectEq([server.chips['me'], storedDay(server, 'me', dayA).chest.claimed], [before + chest, true], 'paid');
  atTime(at(3), function () { expectEq(rpcAs(server, 'me', rpcContracts, {}).late, 0, 'day D: not twice'); });
  expectEq(server.chips['me'], before + chest, 'once');

  // Games open the new days, the lobby never comes; two days pass while storage is down.
  var games = contractServer('me', 0);
  games.logger.error = function () { return; };
  games.logger.warn = function () { return; };
  atTime(at(0), function () { applyContracts(games.nk, games.logger, 'me', 'g0', at(0), bigGame(), PRICES); });
  var paid = games.chips['me'];
  var gChest = storedDay(games, 'me', dayA).chest.coins;
  var undoGames = breakChestOf(games, dayA);
  atTime(at(1), function () { applyContracts(games.nk, games.logger, 'me', 'g1', at(1), noFacts(), PRICES); });
  atTime(at(2), function () { applyContracts(games.nk, games.logger, 'me', 'g2', at(2), noFacts(), PRICES); });
  undoGames();
  expectEq(games.storage[CONTRACTS + '/me/latest'].value.owed, [dayA], 'still owed after B and C');
  expectEq(games.chips['me'], paid, 'nothing yet');
  atTime(at(3), function () { applyContracts(games.nk, games.logger, 'me', 'g3', at(3), noFacts(), PRICES); });
  expectEq([games.chips['me'], storedDay(games, 'me', dayA).chest.claimed], [paid + gChest, true], 'day D: the game pays it');
  atTime(at(3), function () { applyContracts(games.nk, games.logger, 'me', 'g4', at(3), noFacts(), PRICES); });
  atTime(at(4), function () { rpcAs(games, 'me', rpcContracts, {}); });
  expectEq(games.chips['me'], paid + gChest, 'and never again');
});

test('contracts: an owed chest met by two calls opening the same day is paid once', function () {
  var dayA = '2026-12-27';
  var server = contractServer('me', 0);
  server.logger.error = function () { return; };
  server.logger.warn = function () { return; };
  atTime(NOON, function () {
    rpcAs(server, 'me', rpcContracts, {});
    applyContracts(server.nk, server.logger, 'me', 'a', NOON, bigGame(), PRICES);
  });
  var chest = storedDay(server, 'me', dayA).chest.coins;
  var before = server.chips['me'];
  var undo = breakChestOf(server, dayA);
  atTime(NOON + DAY_MS, function () { rpcAs(server, 'me', rpcContracts, {}); });
  undo();
  var multi = server.nk.multiUpdate;
  var nested = false;
  server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
    if (!nested) {
      nested = true; // The other device opens day C and takes the chest between this one's read and write.
      rpcAs(server, 'me', rpcContracts, {});
    }
    return multi(a, w, d, wallets);
  };
  atTime(NOON + 2 * DAY_MS, function () {
    applyContracts(server.nk, server.logger, 'me', 'c', NOON + 2 * DAY_MS, noFacts(), PRICES);
  });
  server.nk.multiUpdate = multi;
  expectEq([server.chips['me'], storedDay(server, 'me', dayA).chest.claimed], [before + chest, true], 'one chest, whoever won');
  expectEq(server.storage[CONTRACTS + '/me/latest'].value.day, '2026-12-29', 'one newest day');
});

test('contracts at the table: own view and own record only, prizes apart, chips add up', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  setUpCheck(t, 1, 0, 16);
  t.state.personal.pending = {author: -1, bluff: true, mandatory: false, count: 1, truths: 0};
  t.send('me', OP_CHECK, {index: 0});
  t.state.personal.seats[0].catches = 3;
  t.state.seats[0].away = t.state.seats[1].away = true;
  expect(JSON.stringify(t.server.views['me']).indexOf('contracts') < 0, 'nothing before the end');
  t.server.sent = {};
  t.runToEnd();
  var mine = t.server.views['me'].result;
  var pals = t.server.views['pal'].result;
  expectEq(mine.contracts.steps[1], {id: 'catch3', kind: 'catch', need: 3, min: 0, coins: TUNING.contractMid, before: 0, after: 3}, 'the owner sees the step');
  expectEq(pals.contracts.steps.map(function (s: any) { return s.after; }), [0, 0, 0], 'the other one sees their own');
  expect(t.server.sent['pal'].join('').indexOf('"after":3') < 0, 'and never mine');
  expectEq([t.game('me').extra!.contracts, t.game('pal').extra!.contracts], [mine.contracts, pals.contracts], 'each record keeps its own');
  var fromGoals = mine.contracts.steps.reduce(function (sum: number, s: any) { return sum + (s.after >= s.need && s.before < s.need ? s.coins : 0); }, 0);
  expectEq(t.server.chips['me'], 1000 + mine.coins + fromGoals, 'the game shows its prize, the wallet has the ticket too');
  expectEq(t.game('me').coins, mine.coins, 'the record too');
  var wallets = t.server.ledger.length;
  t.state.phase = 'playing';
  finishTable(t.state, t.server.nk, t.server.logger, t.ctx);
  expectEq(t.server.ledger.length, wallets, 'finishing again pays nothing');
});

test('contracts at the table: surrender gives nothing, a free exit keeps its deeds, other tables have none', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['out', 'early']);
  [0, 1].forEach(function (s) {
    statsAt(t.state.personal, s).passedBluffs = 5;
    deedsAt(t.state.personal, s).moved = true;
  });
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[0].hand.concat(deal.deck);
  deal.players[0].hand = [];
  deal.players[0].exit = 1;
  t.leave('out');
  t.leave('early');
  t.runToEnd();
  expectEq(storedDay(t.server, 'out', contractDayOf(t.state.endedAt)).goals[0].have, 5, 'left with empty hands: counted');
  expectEq(storedDay(t.server, 'early', contractDayOf(t.state.endedAt)).goals[0].have, 0, 'left with cards: burned');
  [{kind: 'public', mode: 'series', size: 6, fee: 100}, {kind: 'public', mode: 'series', size: 6}].forEach(function (params) {
    var other = new FakeTable(params, ['a']);
    other.leave('a');
    other.runToEnd();
    expect(Object.keys(other.server.storage).every(function (k) { return k.indexOf('contract') < 0; }), 'no contracts at a tournament');
  });
});

test('contracts: a failure keeps the prize, waits, is kept in storage and settled once, «Игры» gets it later', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me']);
  statsAt(t.state.personal, 0).passedBluffs = 5;
  deedsAt(t.state.personal, 0).moved = true;
  t.state.seats[0].away = true;
  var multi = t.server.nk.multiUpdate;
  t.server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
    if (w.some(function (x) { return x.collection === CONTRACTS; })) throw new Error('db down');
    multi(a, w, d, wallets);
  };
  t.server.logger.error = function () { return; };
  t.runToEnd();
  var res = t.server.views['me'].result;
  expectEq([res.contracts, res.contracts_pending], [undefined, true], 'the result says it is not counted yet');
  expectEq(t.server.chips['me'], 1000 + res.coins, 'the prize came anyway');
  expect(res.coins > 0 && t.game('me').coins === res.coins, 'with its record');
  expect(holdsPrizes(t.state), 'the table stays for it');
  t.state.contracts[0].due = t.tick;
  retryContracts(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expect(t.state.contracts[0].parked && !holdsPrizes(t.state), 'kept in storage: the table may close');
  t.server.nk.multiUpdate = multi;
  expect(!t.game('me').extra!.contracts, 'the record has none yet');
  var games = rpcAs(t.server, 'me', rpcGames, {}).games;
  expectEq(games[0].extra.contracts.steps[0].after, 5, '«Игры» counts it and shows it');
  var chips = t.server.chips['me'];
  expect(chips >= 1000 + res.coins + TUNING.contractEasy, 'the ticket is paid');
  t.state.contracts[0].due = t.tick;
  retryContracts(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expectEq([t.server.chips['me'], t.state.contracts.length], [chips, 0], 'the table finds it done');
  expect(!!t.server.views['me'].result.contracts, 'and shows it');
});

test('contracts: an old record stays bare, the switch hides everything', function () {
  var server = contractServer('me', 0);
  saveGame(server.nk, server.logger, 'me', prizeRecord('old', 1, 40, 'quick'));
  expect(!(rpcAs(server, 'me', rpcGames, {}).games[0].extra || {}).contracts, 'nothing is made up');
  server.nk.storageWrite([{collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER, value: {contracts: 0}}]);
  expectEq([rpcAs(server, 'me', rpcContracts, {}).error, rpcAs(server, 'me', rpcContractsClaim, {}).error], ['off', 'off'], 'off');
});
