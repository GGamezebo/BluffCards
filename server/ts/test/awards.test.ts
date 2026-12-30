// «Бонусы мастерства»: rules on a scripted deal, then privacy, payout and records on the fake table.

interface AwardStep {seat: number; items: {[id: string]: number}}

/** Drives noteAwards with hand-made packets: only the last packet and the pile size matter to it. */
class AwardBench {
  tracker: AwardTracker;
  deal: any = {rank: 5, packet: [], must: false, mandatory: function () { return this.must; }};

  constructor(cap: number = 10) { this.tracker = newAwards(cap); }

  /** `truths` of `count` cards are of the claimed rank. */
  play(seat: number, count: number, truths: number, manual: boolean = true, open: boolean = false, must: boolean = false): AwardStep[] {
    this.deal.packet = [];
    for (var i = 0; i < count; i++) this.deal.packet.push(i < truths ? 5 * 4 : i);
    this.deal.must = must;
    return this.note({t: 'play', seat: seat, count: count, open: open}, manual);
  }

  check(seat: number, truth: boolean, pile: number, loser: number, manual: boolean = true): AwardStep[] {
    return this.note({t: 'reveal', seat: seat, truth: truth, count: pile, loser: loser}, manual);
  }

  total(seat: number): number { return awardTotal(awardSeat(this.tracker, seat).items); }

  private note(e: DealEvent, manual: boolean): AwardStep[] {
    return noteAwards(this.tracker, this.deal, [e], manual, CONFIG.awards).map(function (a) {
      var items: {[id: string]: number} = {};
      a.items.forEach(function (it) { items[it.id] = it.coins; });
      return {seat: a.seat, items: items};
    });
  }
}

test('awards: thresholds of the mask, the nerves and the fan', function () {
  var b = new AwardBench();
  b.play(1, 1, 1);
  expectEq(b.check(0, true, 3, 0), [], 'a single true card is no mask');
  b.play(1, 2, 1);
  expectEq(b.check(0, true, 3, 0), [{seat: 1, items: {mask: 2}}], 'one truth of two opened');
  b.play(2, 3, 2);
  expectEq(b.check(0, true, 3, 0), [], 'two truths are no mask');
  b.play(1, 3, 0);
  expectEq(b.play(2, 1, 1), [], 'three lies are no nerves');
  b.play(1, 4, 1);
  expectEq(b.play(2, 1, 1), [], 'a truth among four is no nerves');
  b.play(1, 4, 0);
  expectEq(b.play(2, 1, 1), [{seat: 1, items: {nerves: 2}}], 'four lies passed on');
  expectEq(b.check(0, true, 14, 0), [], '14 cards are no fan');
  b.play(2, 1, 1);
  expectEq(b.check(0, true, 15, 0), [{seat: 2, items: {fan: 3}}], '15 cards, the author wins');
  b.play(2, 1, 0, true, false, true);
  expectEq(b.check(3, false, 15, 2), [{seat: 3, items: {fan: 3}}], 'a mandatory check may earn the fan, not the lens');
});

test('awards: the series counts voluntary checks, order of importance, limits and the cap', function () {
  var b = new AwardBench();
  function duel(truth: boolean, must: boolean = false, pile: number = 5, manual: boolean = true): AwardStep[] {
    b.play(1, 1, truth ? 1 : 0, true, false, must);
    return b.check(0, truth, pile, truth ? 0 : 1, manual);
  }
  expectEq(duel(false), [{seat: 0, items: {lens: 1}}], 'a caught lie');
  duel(false);
  duel(true);
  expectEq(duel(false), [{seat: 0, items: {lens: 1}}], 'a miss started the series over');
  expectEq(duel(false), [], 'the fourth lens is over the limit');
  expectEq(duel(true, true), [], 'a mandatory miss does not break the series');
  expectEq(duel(false, true), [], 'a mandatory catch does not extend it');
  expectEq(duel(true, false, 5, false), [], 'nor does an automatic move');
  expectEq(duel(false, false, 20), [{seat: 0, items: {series: 3, fan: 3}}], 'both at once in one event');
  expectEq(b.total(0), 9, 'three lenses, series, fan');
  b.play(0, 2, 1);
  expectEq(b.check(1, true, 3, 1), [{seat: 0, items: {mask: 1}}], 'only what the cap leaves');
  b.play(0, 4, 0);
  expectEq(b.play(1, 1, 1), [], 'nothing left: no award at all');
  expectEq(b.total(0), 10, 'the cap');
  expectEq(awardSeat(b.tracker, 0).items.some(function (it) { return it.id === 'nerves'; }), false, 'and no empty one');
  expectEq(new AwardBench(0).play(1, 4, 0).length, 0, 'cap 0 switches them off');
});

test('awards: only own moves count, the answer of a bot does not take the merit away', function () {
  var b = new AwardBench();
  b.play(1, 4, 0, false);
  expectEq(b.play(0, 2, 1), [], 'lies of a bot');
  expectEq(b.check(1, true, 20, 1, false), [{seat: 0, items: {fan: 3, mask: 2}}], 'a bot checked my packet');
  b.play(0, 1, 0);
  expectEq(b.check(1, false, 20, 0, false), [], 'a bot catches for nothing');
  expectEq(b.tracker.seats[1], undefined, 'a bot has no account at all');
  b.play(0, 4, 0);
  expectEq(b.play(0, 1, 0), [], 'nobody passes his own lie');
  expectEq(b.check(0, false, 20, 0), [], 'nor wins from himself');
});

test('awards: numbers of the events run per seat, so a gap never tells of another\'s award', function () {
  var tracker = newAwards(10);
  var deal: any = {rank: 5, packet: [0], mandatory: function () { return false; }};
  function caught(by: number, author: number): AwardEvent[] {
    noteAwards(tracker, deal, [{t: 'play', seat: author, count: 1, open: true}], true, CONFIG.awards);
    return noteAwards(tracker, deal, [{t: 'reveal', seat: by, truth: false, count: 1, loser: author}], true, CONFIG.awards);
  }
  expectEq([caught(0, 1), caught(1, 0), caught(1, 0), caught(0, 1)].map(function (e) { return [e[0].seat, e[0].no]; }), [[0, 1], [1, 1], [1, 2], [0, 2]], 'own count of each');
});

test('awards: each sees only their own before the end, all of them after it; chips, record and view agree', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  t.state.cfg.contracts = 0; // Their chips have their own tests.
  setUpCheck(t, 1, 0, 16);
  t.state.personal.pending = null;
  t.state.awards.pending = {author: 1, manual: true, count: 1, truths: 0, mandatory: false};
  t.server.sent = {};
  t.send('me', OP_CHECK, {index: 0});
  expectEq([t.server.views['me'].bonus, t.server.views['pal'].bonus], [4, 0], 'own sum only');
  var told = JSON.parse(t.server.sent['me'][0]).events.filter(function (e: any) { return e.t === 'award'; });
  expectEq(told, [{t: 'award', seat: 0, no: 1, awards: [{id: 'fan', count: 1, coins: 3}, {id: 'lens', count: 1, coins: 1}]}], 'the owner hears of it');
  expect(t.server.sent['pal'].join('').indexOf('award') < 0, 'nothing about it reaches the other');
  t.server.sent['me'] = [];
  t.state = (matchLeave(t.ctx, t.server.logger, t.server.nk, t.server.dispatcher, t.tick, t.state, [t.presence('me')]) as any).state;
  t.join('me');
  expectEq(t.server.views['me'].bonus, 4, 'the sum is back after a reconnect');
  expect(t.server.sent['me'].join('').indexOf('"award"') < 0, 'without the old event');
  expect(JSON.stringify(t.game('me')).indexOf('awards') < 0 && JSON.stringify(t.game('pal')).indexOf('awards') < 0, 'a running record is silent');
  t.state.seats[0].away = t.state.seats[1].away = true;
  t.runToEnd();
  var res = t.server.views['me'].result;
  expectEq(res.awards, t.server.views['pal'].result.awards, 'the same awards for both');
  var place = placeOf(res.placements, 0);
  var bonus = awardTotal(res.awards[0]);
  expect(bonus >= 4, 'the earned ones are there');
  expectEq([t.server.chips['me'], res.coins, res.prizes[0]], [1000 + FREE_PRIZES['quick'][4][place - 1] + bonus, FREE_PRIZES['quick'][4][place - 1] + bonus, res.coins], 'wallet = place + bonuses');
  ['me', 'pal'].forEach(function (id) {
    t.game(id).players.forEach(function (p) { expectEq(p.awards, res.awards[p.seat as number], 'the record of ' + id + ' tells the same of ' + p.name); });
  });
  var entry = t.server.ledger.filter(function (w) { return w.userId === 'me'; });
  expectEq([entry.length, entry[0].metadata.bonus, entry[0].metadata.reason], [1, bonus, 'table_prize'], 'one payment');
  finishTable(t.state, t.server.nk, t.server.logger, t.ctx);
  t.state.phase = 'playing';
  finishTable(t.state, t.server.nk, t.server.logger, t.ctx);
  expectEq([t.server.chips['me'], t.server.ledger.length], [1000 + res.coins, 2], 'finishing again pays nothing');
});

test('awards: an early quit burns them, a free exit keeps them', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['out', 'early']);
  [0, 1].forEach(function (s) { giveAwards(awardSeat(t.state.awards, s), ['mask'], 10, CONFIG.awards); });
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[0].hand.concat(deal.deck);
  deal.players[0].hand = [];
  deal.players[0].exit = 1;
  t.leave('out');
  t.leave('early');
  t.runToEnd();
  var res = t.state.result as TableResult;
  expectEq([(res.awards as any)[0], (res.awards as any)[1]], [[{id: 'mask', count: 1, coins: 2}], undefined], 'only who left with nothing in hand; no shield without a move');
  expectEq([t.game('out').coins, t.server.chips['out'] - 1000], [res.prizes[0], res.prizes[0]], 'paid later');
  expectEq([t.game('early').coins, t.server.chips['early']], [0, 1000], 'nothing');
});

test('awards: a bot of the table gets signs and a shown sum, never chips; its autoplay for a person earns nothing', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'gone']);
  setUpCheck(t, 1, 0, 16);
  t.state.awards.pending = {author: 1, manual: true, count: 1, truths: 0, mandatory: false};
  t.server.sent = {};
  var deal = t.state.deal as Deal;
  deal.actor = deal.indexOfSeat(2);
  expectEq(deal.check(deal.actor, 0), '', 'the bot checks');
  afterAction(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expectEq(t.state.awards.seats[2].items.map(function (it) { return it.id; }).sort(), ['fan', 'lens'], 'the bot has caught a lie');
  expect(JSON.stringify(t.server.sent).indexOf('award') < 0, 'nobody hears of it before the end');
  t.leave('gone');
  t.state.seats[0].away = true;
  t.runToEnd();
  var res = t.state.result as TableResult;
  var bot = (res.awards as any)[2] as AwardItem[];
  expect(awardTotal(bot) >= 4, 'on the result like a player');
  expectEq(res.prizes[2], FREE_PRIZES['quick'][4][placeOf(res.placements, 2) - 1] + awardTotal(bot), 'the shown sum has them');
  expectEq(t.game('me').players.filter(function (p) { return p.seat === 2; })[0].awards, bot, 'and so has the record');
  expectEq([(res.awards as any)[0], (res.awards as any)[1]], [undefined, undefined], 'moves made for people earn nothing');
  var bots = t.state.seats.filter(function (s) { return !s.human; }).map(function (s) { return s.id; });
  expectEq(t.server.ledger.filter(function (w) { return bots.indexOf(w.userId) >= 0; }), [], 'no payment to a bot');
  expectEq(bots.filter(function (id) { return readGames(t.server.nk, id).length > 0; }), [], 'and nothing stored for it');
});

test('awards: the shield needs an own move and no minuses', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me']);
  var deal = t.state.deal as Deal;
  finishAwards(t.state.awards, deal, 0, CONFIG.awards);
  expectEq(t.state.awards.seats[0], undefined, 'no own move');
  awardSeat(t.state.awards, 0).moved = true;
  deal.players[0].minus = [3];
  finishAwards(t.state.awards, deal, 0, CONFIG.awards);
  expectEq(awardTotal(awardSeat(t.state.awards, 0).items), 0, 'a minus');
  deal.players[0].minus = [];
  finishAwards(t.state.awards, deal, 0, CONFIG.awards);
  finishAwards(t.state.awards, deal, 0, CONFIG.awards);
  expectEq(awardSeat(t.state.awards, 0).items, [{id: 'shield', count: 1, coins: 5}], 'once');
});

test('awards: not in series and friends rooms; a failed payment leaves neither chips nor a record', function () {
  var s = new FakeTable({kind: 'public', mode: 'series', size: 6}, ['me']);
  expectEq(s.state.awards.cap, 0, 'a tournament');
  s.state.kind = 'friends';
  s.state.mode = 'quick';
  startTable(s.state, s.server.nk, s.server.logger, s.server.dispatcher, s.ctx);
  expectEq(s.state.awards.cap, 0, 'a friends room');

  var server = new FakeServer();
  server.chips['me'] = 0;
  var record: GameRecord = {id: 'g', match: 'm', kind: 'public', mode: 'quick', size: 4, fee: 0, started: 1, ended: 2, place: 1, coins: 38, forfeit: false, players: []};
  var write = server.nk.storageWrite;
  var fails = 2;
  server.nk.storageWrite = function (reqs: any[]) { if (fails-- > 0) throw new Error('version'); write(reqs); };
  expect(payAndSaveGame(server.nk, server.logger, 'me', record, {}), 'two conflicts are survived');
  expect(payAndSaveGame(server.nk, server.logger, 'me', record, {}), 'a repeat is fine');
  expectEq([server.chips['me'], readGames(server.nk, 'me').length], [38, 1], 'and pays once');
  fails = 99;
  var errors = 0;
  server.logger.error = function () { errors++; };
  record.id = 'h';
  expectEq(payAndSaveGame(server.nk, server.logger, 'me', record, {}), false, 'storage is down');
  expectEq([server.chips['me'], errors], [38, 1], 'no chips without a record, and the log says so');
});
