// Scenario tests for the rules (concept/rules.md) and bot-vs-bot runs.
// Run: npm test (compiles src + this file into build/test.js and runs it with node).

declare var process: {exit(code: number): void};
declare var console: {log(...args: any[]): void};

var checks = 0;
var failures: string[] = [];
var current = '';

function expect(cond: boolean, msg: string): void {
  checks++;
  if (!cond) failures.push(current + ': ' + msg);
}

function expectEq(actual: any, expected: any, msg: string): void {
  checks++;
  var a = JSON.stringify(actual);
  var e = JSON.stringify(expected);
  if (a !== e) failures.push(current + ': ' + msg + ' (got ' + a + ', expected ' + e + ')');
}

function test(name: string, fn: () => void): void {
  current = name;
  try {
    fn();
  } catch (e) {
    failures.push(name + ': threw ' + e);
  }
}

function cardsInPlay(d: Deal): number {
  var n = d.deck.length + d.pile.length;
  for (var i = 0; i < d.players.length; i++) n += d.players[i].hand.length + d.players[i].minus.length * 4;
  return n;
}

/** Deal with hand-made hands: everything not in a hand / the pile goes to the deck. */
function scripted(hands: number[][], deck?: number[]): Deal {
  var seats: number[] = [];
  for (var i = 0; i < hands.length; i++) seats.push(i);
  var d = new Deal(seats, 0, makeRng(1));
  var used: number[] = [];
  for (var p = 0; p < hands.length; p++) {
    d.players[p].hand = hands[p].slice();
    d.players[p].minus = [];
    used = used.concat(hands[p]);
  }
  d.deck = deck ? deck.slice() : fullDeck().filter(function (c) { return used.indexOf(c) < 0; });
  d.actor = 0;
  d.opener = 0;
  d.takeEvents();
  return d;
}

/** Card of `rank` with suit `s`. */
function c(rank: number, s: number): number {
  return rank * 4 + s;
}

test('hand size depends on players', function () {
  for (var n = 2; n <= 10; n++) {
    var seats: number[] = [];
    for (var i = 0; i < n; i++) seats.push(i);
    var d = new Deal(seats, 0, makeRng(n));
    expectEq(d.handSize, n === 4 ? 6 : n < 4 ? 7 : 5, 'hand size for ' + n);
    for (var p = 0; p < n; p++) expectEq(d.players[p].hand.length, d.handSize, 'full hand p' + p + ' n' + n);
    expectEq(cardsInPlay(d), n === 4 ? 36 : 52, 'all cards accounted n' + n);
  }
});

test('only four-seat tables use a short deck throughout the series', function () {
  var rng = makeRng(92);
  var four = new Series('series', [0,1,2,3]);
  var d = four.nextDeal(rng);
  expect(d.deck.concat(d.players[0].hand).every(function (c) { return c >= 16; }), 'six through ace');
  expectEq(d.play(d.actor, [d.players[d.actor].hand[0]], 3), 'bad_rank', 'cannot claim a five');
  four.alive = [0,1,2];
  d = four.nextDeal(rng);
  expectEq([d.handSize, cardsInPlay(d)], [6,36], 'three survivors keep short deck');
  d.players.forEach(function (p) { p.minus = [4,5,6]; });
  expectEq(four.finishDeal(d).out, [], 'full tie keeps all survivors');
  var six = new Series('series', [0,1,2,3,4,5]);
  six.alive = [0,1,2,3];
  d = six.nextDeal(rng);
  expectEq([d.handSize, cardsInPlay(d)], [7,52], 'four survivors keep full deck');
});

test('opening validates rank and cards', function () {
  var d = scripted([[c(0, 0), c(1, 0)], [c(2, 0), c(3, 0)]], []);
  expectEq(d.play(1, [c(2, 0)], 2), 'not_your_turn', 'only actor');
  expectEq(d.play(0, [], 0), 'no_cards', 'needs cards');
  expectEq(d.play(0, [c(0, 0), c(0, 0)], 0), 'duplicate_card', 'unique cards');
  expectEq(d.play(0, [c(5, 0)], 0), 'card_not_in_hand', 'own cards');
  expectEq(d.play(0, [c(0, 0)], 13), 'bad_rank', 'rank range');
  d.players[1].minus = [7];
  expectEq(d.play(0, [c(0, 0)], 7), 'dead_rank', 'collected rank is closed');
  expectEq(d.play(0, [c(0, 0)], 4), '', 'bluff allowed');
  expectEq(d.phase, 'reply', 'reply phase');
  expectEq(d.actor, 1, 'next player answers');
  expectEq(d.rank, 4, 'claim kept');
});

test('transfer keeps the claim; last cards force a check', function () {
  var d = scripted([[c(0, 0), c(1, 0)], [c(2, 0)], [c(3, 0), c(4, 0)]], []);
  d.play(0, [c(0, 0)], 9);
  expectEq(d.play(1, [c(2, 0)], 3), '', 'transfer');
  expectEq(d.rank, 9, 'claim unchanged by transfer');
  expect(d.mandatory(), 'player 1 has no cards left → mandatory check');
  expectEq(d.play(2, [c(3, 0)], 9), 'must_check', 'no transfer after last cards');
  expectEq(d.check(2, 0), '', 'check allowed');
});

test('caught lie: liar takes the pile, checker opens', function () {
  var d = scripted([[c(0, 0), c(0, 1), c(5, 0)], [c(2, 0), c(6, 0)], [c(3, 0), c(7, 0)]], []);
  d.play(0, [c(0, 0), c(5, 0)], 0); // one true «2», one lie
  d.check(1, 1);
  expect(d.reveal !== null && d.reveal.pick === 1, 'reveal preserves the checked index');
  expectEq(d.events[d.events.length - 1].pick, 1, 'reveal event identifies the same slot');
  expect(d.reveal !== null && !d.reveal.truth, 'lie revealed');
  d.settle();
  expectEq(d.players[0].hand.length, 3, 'liar got the pile back');
  expectEq(d.actor, 1, 'checker opens the next round');
  expectEq(d.phase, 'open', 'new round');
});

test('truth: checker takes the pile, next after checker opens', function () {
  var d = scripted([[c(0, 0), c(0, 1), c(5, 0)], [c(2, 0), c(6, 0)], [c(3, 0), c(7, 0)]], []);
  d.play(0, [c(0, 0), c(5, 0)], 0);
  d.check(1, 0);
  expect(d.reveal !== null && d.reveal.truth, 'truth revealed');
  d.settle();
  expectEq(d.players[1].hand.length, 4, 'checker took the pile');
  expectEq(d.actor, 2, 'next after the checker opens');
});

test('draw starts with the opener of the finished round', function () {
  var d = scripted([[c(0, 0), c(1, 0)], [c(2, 0), c(3, 0)], [c(4, 0), c(5, 0)]],
    [c(9, 0), c(9, 1), c(10, 0), c(10, 1), c(11, 0), c(11, 1)]);
  d.handSize = 2;
  d.actor = 1;
  d.opener = 1;
  d.play(1, [c(2, 0)], 2);
  d.check(2, 0); // truth: player 2 takes 1 card → 3 cards, no draw
  d.settle();
  var draws = d.takeEvents().filter(function (e) { return e.t === 'draw'; });
  expectEq(draws.length, 1, 'only player 1 was short');
  expectEq(draws[0].seat, 1, 'opener draws first');
  expectEq(d.players[1].hand.length, 2, 'refilled to hand size');
  expectEq(d.players[2].hand.length, 3, 'over hand size: no draw');
});

test('a short deck is shared one card at a time', function () {
  var d = scripted([[c(4, 0)], [c(5, 0), c(5, 1)], [c(6, 0)], [c(7, 0), c(7, 1), c(7, 2), c(8, 0)]],
    [c(12, 1), c(11, 1), c(10, 1), c(9, 1), c(8, 1)]);
  d.handSize = 4;
  d.actor = 1;
  d.opener = 1;
  d.play(1, [c(5, 0)], 5);
  d.check(2, 0); // truth: player 2 takes the card → 1, 1, 2, 4 cards
  d.takeEvents();
  d.settle();
  var draws = d.takeEvents().filter(function (e) { return e.t === 'draw'; });
  expectEq(draws.map(function (e) { return e.seat; }), [1, 2, 0, 1, 2], 'in turn from the opener, past the full hand');
  expect(draws.every(function (e) { return e.count === 1 && (e.cards || []).length === 1; }), 'one card at a time');
  expectEq(d.players.map(function (p) { return p.hand.length; }), [2, 3, 4, 4], 'nobody takes the whole deck');
  expectEq(d.deck.length, 0, 'the deck is out');
});

test('fours burn from the pile and during the draw', function () {
  var d = scripted([[c(8, 0), c(8, 1), c(8, 2), c(1, 0)], [c(8, 3), c(2, 0)], [c(3, 0), c(4, 0)]], []);
  d.play(0, [c(1, 0)], 8); // lie
  d.check(1, 0);
  d.settle(); // player 0 takes back the lie, still 3 eights
  expectEq(d.players[0].minus.length, 0, 'no four yet');
  d.actor = 1;
  d.opener = 1;
  d.play(1, [c(8, 3)], 8);
  d.check(2, 0); // truth → player 2 takes the eight
  d.settle();
  expectEq(d.players[2].minus.length, 0, 'one eight is not a four');
  // Deck top is the last element, player 1 ends with a full hand: player 0 draws four sixes, they burn, then 7♣ fills the hand.
  var e = scripted([[c(1, 0)], [c(2, 0), c(3, 0), c(4, 0)]], [c(7, 0), c(6, 0), c(6, 1), c(6, 2), c(6, 3)]);
  e.handSize = 4;
  e.play(0, [c(1, 0)], 1);
  e.check(1, 0);
  e.settle(); // truth: checker takes the card; opener 0 draws first
  expectEq(e.players[0].minus, [6], 'drawn four burns at once');
  expectEq(e.players[0].hand, [c(7, 0)], 'keeps drawing after the burn');
  expectEq(cardsInPlay(e), 9, 'cards conserved');
});

test('leaving the deal with the last cards when the deck is empty', function () {
  var d = scripted([[c(0, 0)], [c(1, 0), c(1, 1)], [c(2, 0), c(2, 1)]], []);
  d.play(0, [c(0, 0)], 0); // true
  expect(d.mandatory(), 'mandatory');
  d.check(1, 0);
  d.settle();
  expectEq(d.players[0].exit, 1, 'player 0 is out first');
  expectEq(d.actor, 2, 'turn skips the player who left');
});

test('bot deals always end and keep invariants', function () {
  var rng = makeRng(2024);
  var longest = 0;
  for (var run = 0; run < 3000; run++) {
    var n = 2 + (run % 9);
    var seats: number[] = [];
    for (var i = 0; i < n; i++) seats.push(i);
    var d = new Deal(seats, randInt(rng, n), rng);
    var steps = 0;
    while (d.phase !== 'done' && steps < 20000) {
      steps++;
      if (d.phase === 'reveal') d.settle();
      else botAct(d, BOT_STYLES[(d.actor + run) % BOT_STYLES.length], rng);
      if (cardsInPlay(d) !== (n === 4 ? 36 : 52)) {
        expect(false, 'cards lost in run ' + run);
        break;
      }
    }
    longest = Math.max(longest, d.rounds);
    expectEq(d.phase, 'done', 'deal ended (run ' + run + ')');
    expectEq(d.dead().length, n === 4 ? 9 : 13, 'all fours collected');
    var exits = d.players.map(function (p) { return p.exit; }).sort(function (a, b) { return a - b; });
    var distinct = exits.filter(function (x, k) { return exits.indexOf(x) === k; }).length;
    expectEq(distinct, n, 'distinct exit order');
  }
  console.log('[rules] longest bot deal: ' + longest + ' rounds');
});

test('series eliminates the worst until one winner', function () {
  var rng = makeRng(7);
  var s = new Series('series', [0, 1, 2, 3, 4, 5]);
  var firstSeats: number[] = [];
  var guard = 0;
  while (!s.isOver() && guard++ < 50) {
    var d = s.nextDeal(rng);
    firstSeats.push(s.firstSeat);
    while (d.phase !== 'done') {
      if (d.phase === 'reveal') d.settle();
      else botAct(d, BOT_STYLES[0], rng);
    }
    var res = s.finishDeal(d);
    expect(res.out.length > 0, 'someone leaves after each deal');
  }
  expectEq(s.alive.length, 1, 'one winner');
  var flat = s.placements().reduce(function (a: number[], g: number[]) { return a.concat(g); }, []);
  expectEq(flat.slice().sort(), [0, 1, 2, 3, 4, 5], 'every seat placed once');
  for (var k = 1; k < firstSeats.length; k++) expect(firstSeats[k] !== firstSeats[k - 1], 'starter moves on');
});

test('surrender: out at once, below everyone still in; the series always ends', function () {
  var rng = makeRng(11);
  for (var run = 0; run < 300; run++) {
    var seats: number[] = [];
    for (var i = 0; i < 2 + (run % 5); i++) seats.push(i);
    var s = new Series('series', seats);
    var guard = 0;
    while (!s.isOver() && guard++ < 50) {
      var d = s.nextDeal(rng);
      while (d.phase !== 'done' && !s.isOver()) {
        if (rng.next() < 0.01) {
          var quitter = s.alive[randInt(rng, s.alive.length)];
          var below = s.alive.length;
          expect(s.surrender(quitter), 'who plays may surrender');
          expect(!s.surrender(quitter), 'only once');
          expectEq(placeOf(s.placements(), quitter), below, 'last of those still in');
        }
        if (d.phase === 'reveal') d.settle();
        else botAct(d, BOT_STYLES[0], rng);
      }
      if (!s.isOver()) s.finishDeal(d);
    }
    expectEq(s.alive.length, 1, 'one winner (run ' + run + ')');
    var flat = s.placements().reduce(function (a: number[], g: number[]) { return a.concat(g); }, []);
    expectEq(flat.sort(), seats, 'every seat placed once');
  }
});

test('quick game places by minuses then exit order', function () {
  var s = new Series('quick', [0, 1, 2, 3]);
  var d = s.nextDeal(makeRng(3));
  d.players[0].minus = [0, 1, 2, 3];
  d.players[1].minus = [4, 5, 6];
  d.players[2].minus = [7, 8, 9];
  d.players[3].minus = [10, 11, 12];
  d.players[0].exit = 1;
  d.players[1].exit = 4;
  d.players[2].exit = 2;
  d.players[3].exit = 3;
  s.finishDeal(d);
  expectEq(s.placements(), [[2], [3], [1], [0]], 'fewer minuses, then earlier exit');
  expect(s.isOver(), 'quick game is one deal');
});

test('prizes: free, paid, ties, friends', function () {
  expectEq(prizesFor([[2], [0], [1], [3]], 'public', 'quick', 0, 4), {2: 30, 0: 15, 1: 5, 3: 5}, 'free quick 4');
  expectEq(prizesFor([[5], [4], [3], [2], [1], [0]], 'public', 'quick', 0, 6),
    {5: 40, 4: 20, 3: 10, 2: 5, 1: 5, 0: 5}, 'free quick 6');
  expectEq(prizesFor([[1], [0], [3], [2]], 'public', 'series', 0, 4), {1: 120, 0: 60, 3: 20, 2: 10}, 'free series 4');
  expectEq(prizesFor([[0], [1], [2], [3, 4, 5]], 'public', 'series', 0, 6),
    {0: 180, 1: 90, 2: 45, 3: 15, 4: 15, 5: 15}, 'free series 6, last three share');
  var paid = prizesFor([[4], [1, 2], [0], [3], [5]], 'public', 'series', 100, 6);
  expectEq(paid[4], 300, 'paid 6: first = 50% of 600');
  expectEq(paid[1] + paid[2], 180 + 120, 'tie shares 2nd and 3rd');
  expectEq(paid[0] || 0, 0, '4th gets nothing');
  var paid4 = prizesFor([[2], [0], [1, 3]], 'public', 'series', 500, 4);
  expectEq(paid4, {2: 1400, 0: 600, 1: 0, 3: 0}, 'paid 4: bank 2000 split 70/30');
  expectEq(prizesFor([[0], [1]], 'friends', 'quick', 0, 4), {0: 0, 1: 0}, 'friends play for free');
  expectEq(prizesFor([[0], [1]], 'public', 'quick', 0, 5), {0: 0, 1: 0}, 'unknown size pays nothing');
  expectEq(placeOf([[4], [1, 2], [0]], 2), 2, 'shared place');
});

test('lobby catalog lists every public table', function () {
  var catalog = tableCatalog([4, 6]);
  expectEq(catalog.free_tables, [
    {mode: 'quick', size: 4, prize: 30}, {mode: 'quick', size: 6, prize: 40},
    {mode: 'series', size: 6, prize: 180},
  ], 'first prizes of free tables');
  expectEq(catalog.paid_tables, [{size: 6, shares: [50, 30, 20]}], 'paid shares in percent');
});

test('player names: limits, characters, moderation', function () {
  var min = CONFIG.nameMinLen;
  var max = CONFIG.nameMaxLen;
  expectEq(checkName('  Маша   из  Твери ', min, max), {name: 'Маша из Твери', error: ''}, 'trims and joins spaces');
  expectEq(checkName('Ivan_77', min, max).error, '', 'latin, digits, underscore');
  expectEq(checkName('Ёжик', min, max).error, '', 'ё is a letter');
  expectEq(checkName('Я', min, max).error, 'name_short', 'one letter is too short');
  expectEq(checkName(undefined, min, max).error, 'name_short', 'missing name');
  expectEq(checkName('Очень длинное имя игрока', min, max).error, 'name_long', 'over the limit');
  expectEq(checkName('Маша<3', min, max).error, 'name_chars', 'symbols are refused');
  expectEq(checkName('12345', min, max).error, 'name_chars', 'needs a letter');
  expectEq(checkName('Admin', min, max).error, 'name_banned', 'no staff impersonation');
  expectEq(checkName('Х.у.й', min, max).error, 'name_banned', 'separators do not hide a banned word');
  expectEq(checkName('Хлебушек', min, max).error, '', 'harmless words with banned letters inside pass');
});

test('random names agree in gender and pass the check', function () {
  for (var a = 0; a < NAME_ADJECTIVES.length; a++) {
    for (var m = 0; m < NAME_NOUNS_M.length; m++) {
      expectEq(checkName(NAME_ADJECTIVES[a] + ' ' + NAME_NOUNS_M[m], CONFIG.nameMinLen, CONFIG.nameMaxLen).error, '', 'masculine pair');
    }
    for (var w = 0; w < NAME_NOUNS_F.length; w++) {
      var name = feminine(NAME_ADJECTIVES[a]) + ' ' + NAME_NOUNS_F[w];
      expectEq(checkName(name, CONFIG.nameMinLen, CONFIG.nameMaxLen).error, '', 'feminine pair ' + name);
      expect(/ая /.test(name), 'feminine adjective ' + name);
    }
  }
  expectEq(feminine('Тихий'), 'Тихая', 'soft stem');
  var rng = makeRng(7);
  for (var i = 0; i < 50; i++) expect(randomName(function () { return rng.next(); }).indexOf(' ') > 0, 'two words');
});

test('live settings: every field has a default inside its bounds', function () {
  var keys: string[] = [];
  for (var key in TUNING) keys.push(key);
  expectEq(TUNING_FIELDS.map(function (f) { return f.key; }).sort(), keys.sort(), 'one field per TUNING key');
  for (var i = 0; i < TUNING_FIELDS.length; i++) {
    var f = TUNING_FIELDS[i];
    expectEq(tuningValueError(f, (TUNING as any)[f.key]), '', 'default of ' + f.key);
    expect(f.min <= f.max, 'bounds of ' + f.key);
  }
  expectEq(tuningOrderBroken(TUNING), null, 'defaults keep min <= max');
});

test('live settings: env presets, stored overrides, patches', function () {
  var problems: string[] = [];
  var base = tuningBase({BC_SEARCH_SEC: '5', BC_REVEAL_SEC: 'abc', BC_BOT_DELAY_SCALE: '0.01'}, problems);
  expectEq(base.searchSec, 5, 'env preset');
  expectEq(base.botDelayScale, 0.01, 'env scale');
  expectEq(base.revealSec, TUNING.revealSec, 'bad env value keeps the default');
  expectEq(problems, ['BC_REVEAL_SEC'], 'bad env value is reported');
  expectEq(tuningBase(undefined, []).turnSec, TUNING.turnSec, 'no env');

  var clean = cleanTuning(TUNING, {searchSec: 12, turnSec: 'x', nope: 3, reactMax: 2.5, botMinSec: 9, botMaxSec: 8});
  expectEq(clean.overrides, {searchSec: 12}, 'stored: only fitting values stay');
  expectEq(clean.dropped.sort(), ['botMaxSec', 'botMinSec', 'nope', 'reactMax', 'turnSec'], 'stored: the rest is named');
  expectEq(cleanTuning(TUNING, null).overrides, {}, 'nothing stored');
  expectEq(mergeTuning(TUNING, {searchSec: 12}).searchSec, 12, 'merge takes the override');
  expectEq(TUNING.searchSec, 20, 'merge leaves the defaults alone');

  var p = patchTuning(TUNING, {searchSec: 12}, {turnSec: 30, searchSec: null});
  expectEq([p.error, p.overrides], ['', {turnSec: 30}], 'set one, drop one');
  expectEq(patchTuning(TUNING, {}, {turnSec: TUNING.turnSec}).overrides, {}, 'the default value is no override');
  expectEq(patchTuning(TUNING, {}, {turnSec: 500}).error, 'out_of_range', 'range');
  expectEq(patchTuning(TUNING, {}, {awaySkips: 1.5}).error, 'not_integer', 'whole numbers');
  expectEq(patchTuning(TUNING, {}, {turnSec: '30'}).error, 'not_number', 'type');
  expectEq(patchTuning(TUNING, {}, {turnSecs: 30}).key, 'turnSecs', 'unknown key');
  var order = patchTuning(TUNING, {searchSec: 12}, {botMinSec: 10});
  expectEq([order.error, order.key, order.overrides], ['min_over_max', 'botMinSec', {searchSec: 12}], 'all or nothing');
  expectEq(patchTuning(TUNING, {}, {botMinSec: 10, botMaxSec: 12}).error, '', 'both ends together');
  expectEq(patchTuning(TUNING, {}, [1]).error, 'bad_patch', 'patch is an object');

  expectEq(tuningChanges(TUNING, {searchSec: 12}, {turnSec: 30}), [['searchSec', 12, 20], ['turnSec', 20, 30]], 'changes');
  var row = tuningReport(TUNING, {turnSec: 30}).filter(function (r) { return r.key === 'turnSec'; })[0];
  expectEq([row['default'], row.base, row.override, row.value], [20, 20, 30, 30], 'report row');
});

test('seasons: keep launch season then Moscow calendar months', function () {
  var day = 86400000;
  var start = PROGRESS.firstSeasonMs;
  expectEq(seasonAt(start - day).number, 1, 'before the first season');
  expectEq(seasonAt(start), {number: 1, endsAt: start + 42 * day}, 'first moment');
  expectEq(seasonAt(start + 42 * day - 1).number, 1, 'last moment');
  var feb = Date.UTC(2027, 0, 31, 21);
  expectEq(seasonAt(feb), {number: 2, endsAt: feb + 28 * day}, 'Moscow midnight starts February');
  expectEq(seasonAt(feb + 28 * day - 1).number, 2, 'last millisecond');
  expectEq(seasonAt(feb + 28 * day), {number: 3, endsAt: Date.UTC(2027, 2, 31, 21)}, 'March');
  expectEq(seasonAt(Date.UTC(2027, 11, 31, 21)), {number: 13, endsAt: Date.UTC(2028, 0, 31, 21)}, 'new year');
  expectEq(seasonAt(Date.UTC(2028, 1, 29, 20)), {number: 14, endsAt: Date.UTC(2028, 1, 29, 21)}, 'leap day');
  expectEq(progressFrom({xp: 5, prestige: 40, season: 1, seasonPrestige: 12}, 1).seasonPrestige, 12, 'same season');
  expectEq(progressFrom({xp: 5, prestige: 40, season: 1, seasonPrestige: 12}, 2), {cups: {}, xp: 5, prestige: 40, season: 2, seasonPrestige: 0},
    'a new season starts from zero, the lifetime total stays');
  expectEq(progressFrom(null, 3), {cups: {}, xp: 0, prestige: 0, season: 3, seasonPrestige: 0}, 'new player');
});

test('levels: cost, prestige for the last ten, the top', function () {
  expectEq([xpToNext(1), xpToNext(2), xpToNext(39), xpToNext(40), xpToNext(90)], [100, 125, 1050, 1075, 1075], 'cost');
  expectEq(levelOf(0, 0), {level: 1, xp: 0, xpNeed: 100, prestigeNeed: 0}, 'start');
  expectEq(levelOf(99, 0).level, 1, 'one short');
  expectEq(levelOf(100, 0), {level: 2, xp: 0, xpNeed: 125, prestigeNeed: 0}, 'exact');
  expectEq([prestigeForLevel(90), prestigeForLevel(91), prestigeForLevel(100)], [0, 50, 1625], 'prestige thresholds');
  var to90 = 0;
  for (var l = 1; l < 90; l++) to90 += xpToNext(l);
  expectEq(levelOf(to90 - 1, 9999).level, 89, 'prestige does not replace experience');
  expectEq(levelOf(to90, 0), {level: 90, xp: 0, xpNeed: 1075, prestigeNeed: 50}, 'level 90 needs no prestige');
  expectEq(levelOf(to90 + 5000, 49), {level: 90, xp: 1075, xpNeed: 1075, prestigeNeed: 50}, 'full bar waits for prestige');
  expectEq(levelOf(to90 + 5000, 50).level, 91, 'saved experience counts, 92 asks for more prestige');
  expectEq(levelOf(1e9, 1624).level, 99, 'one prestige short of the top');
  expectEq(levelOf(1e9, 1625), {level: 100, xp: 0, xpNeed: 0, prestigeNeed: 0}, 'top');
});

test('experience for a game', function () {
  var four = [[2], [0], [3], [1]];
  expectEq([2, 0, 3, 1].map(function (s) { return xpForGame(four, s, 0); }), [70, 50, 40, 30], 'places');
  expectEq([xpForGame(four, 1, 2), xpForGame(four, 1, 9)], [40, 45], 'caught liars, three at most');
  expectEq([xpForGame([[0], [1]], 0, 0), xpForGame([[0], [1]], 1, 0)], [70, 30], 'the last of two gets no place bonus');
  expectEq(xpForGame([[0, 1]], 1, 0), 70, 'everybody tied');
});

test('prestige: paid prize places only, ties share', function () {
  expectEq(prestigeFor([[3], [0], [1], [2]], 'public', 100, 4), {3: 8, 0: 3, 1: 0, 2: 0}, 'four seats');
  expectEq(prestigeFor([[0], [1], [2], [3], [4], [5]], 'public', 50000, 6), {0: 36, 1: 18, 2: 9, 3: 0, 4: 0, 5: 0}, 'six seats, top table');
  expectEq(prestigeFor([[0], [1, 2], [3], [4], [5]], 'public', 100, 6), {0: 12, 1: 5, 2: 5, 3: 0, 4: 0, 5: 0}, 'tie shares 6 + 3');
  expectEq(prestigeFor([[0], [1], [2], [3]], 'public', 0, 4), {0: 0, 1: 0, 2: 0, 3: 0}, 'free table');
  expectEq(prestigeFor([[0], [1], [2], [3]], 'friends', 100, 4), {0: 0, 1: 0, 2: 0, 3: 0}, 'friends room');
  for (var i = 0; i < PAID_FEES.length; i++) expect(PROGRESS.prestigeFee[PAID_FEES[i]] > 0, 'multiplier of fee ' + PAID_FEES[i]);
  for (var j = 0; j < CONFIG.publicSizes.length; j++) {
    var size = CONFIG.publicSizes[j];
    expectEq(PROGRESS.prestige[size].length, PAID_SHARES[size].length, 'prestige places = prize places on ' + size);
  }
});

test('goal: one more than the row above', function () {
  var row = function (rank: number, score: number): LeaderRow {
    return {rank: rank, user_id: 'u' + rank, name: '', avatar: 0, score: score, me: false};
  };
  var rows = [row(1, 90), row(2, 50), row(3, 50), row(4, 7)];
  expectEq(nextGoal(rows, rows[3]), {place: 3, need: 44}, 'usual');
  expectEq(nextGoal(rows, rows[2]), {place: 2, need: 1}, 'equal scores');
  expectEq([nextGoal(rows, rows[0]), nextGoal(rows, null)], [null, null], 'top, not in the table');
});

test('public cup: six start, four play one short final, only settled certainty can stop it', function () {
  var seats = [0, 1, 2, 3, 4, 5];
  var cup = new Series('series', seats, true);
  var d = cup.nextDeal(makeRng(73));
  expectEq([publicSizeFor('series', 4), publicSizeFor('quick', 4), d.minRank], [0, 4, 0], 'only public cups require six');
  d.rounds = 1;
  // One remaining minus. Fourth may still tie fifth and lose on exit.
  d.players.forEach(function (p, i) { p.minus = new Array([0,1,1,2,3,5][i]); });
  expect(!cup.stopIfDecided(d), 'possible tie blocks early finish');
  d.players[3].exit = 1;
  expect(!new Series('quick', seats, true).stopIfDecided(d), 'no quick shortcut');
  expect(!new Series('series', seats).stopIfDecided(d), 'no private shortcut');
  d.phase = 'reveal';
  expect(!cup.stopIfDecided(d), 'pending reveal');
  d.phase = 'open';
  expect(cup.stopIfDecided(d), 'both losing positions locked');
  expectEq(cup.finishDeal(d).out, [5,4], 'only bottom two leave');
  var f = cup.nextDeal(makeRng(74));
  expectEq([f.players.length, f.minRank, f.handSize], [4, SIX_RANK, 6], 'short final');
  f.rounds = 1;
  f.players.forEach(function (p,i) { p.minus = new Array([1,1,2,4][i]); });
  expect(!cup.stopIfDecided(f), 'last is known but podium can change');
  f.players[1].exit = 1;
  f.players[0].exit = 2;
  expect(cup.stopIfDecided(f), 'entire podium locked');
  cup.finishDeal(f);
  expectEq(cup.placements(), [[1],[0],[2],[3],[4],[5]], 'earliest exit breaks tie');
  expect(cup.isOver(), 'no duel');
});

test('cup preview shows net chips and prestige', function () {
  var rows = tournamentRewards();
  expectEq(rows.map(function (r) { return r.fee; }), [0].concat(PAID_FEES), 'all entries');
  expectEq(rows[0].places[0], {net:180, prestige:0}, 'free');
  expectEq(rows[1].places[1], {net:80, prestige:6}, 'second after fee');
  expectEq(rows[1].places[5], {net:-100, prestige:0}, 'lost entry');
});
