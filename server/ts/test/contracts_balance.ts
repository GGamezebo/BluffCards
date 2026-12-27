// Balance of «Контракты дня»: whole games on the real rules, counted by the same personal_stats.ts and
// contracts.ts as at the table. The players of a table play several games in a row = one modelled day.
// npm run balance:contracts  (args after --: games per table size, seed). Every modelled player counts as a
// person; nobody leaves, times out or plays for the goals (but for the plans at the end).

interface SimGame {prize: number; facts: ContractFacts; rounds: number}
interface PriceSet {name: string; prices: ContractPrices}

/** The 15 goals of the design (05-balance.md), as they were proposed. */
var CONTRACT_IDEAS: ContractRule[] = [
  {id: 'bluff5', tier: 0, kind: 'bluff', need: 5, min: 0},
  {id: 'finish1', tier: 0, kind: 'finish', need: 1, min: 0},
  {id: 'catch1', tier: 0, kind: 'catch', need: 1, min: 0},
  {id: 'pile5', tier: 0, kind: 'pile', need: 1, min: 5},
  {id: 'top1', tier: 0, kind: 'top', need: 1, min: 0},
  {id: 'catch3', tier: 1, kind: 'catch', need: 3, min: 0},
  {id: 'top2', tier: 1, kind: 'top', need: 2, min: 0},
  {id: 'bluff10', tier: 1, kind: 'bluff', need: 10, min: 0},
  {id: 'pile10', tier: 1, kind: 'pile', need: 1, min: 10},
  {id: 'mask1', tier: 1, kind: 'mask', need: 1, min: 0},
  {id: 'win1', tier: 2, kind: 'win', need: 1, min: 0},
  {id: 'clean1', tier: 2, kind: 'clean', need: 1, min: 0},
  {id: 'streak3', tier: 2, kind: 'streak', need: 1, min: 3},
  {id: 'pile15', tier: 2, kind: 'pile', need: 1, min: 15},
  {id: 'win2', tier: 2, kind: 'win', need: 2, min: 0},
];

var DAY_LENGTHS = [1, 3, 5, 10];
var PRICE_SETS: PriceSet[] = [
  {name: '15/20/30+10', prices: {tiers: [15, 20, 30], chest: 10}},
  {name: '5/10/15+10', prices: {tiers: [5, 10, 15], chest: 10}},
  {name: '5/8/12+5', prices: {tiers: [5, 8, 12], chest: 5}},
];

function playContractGame(styles: SimStyle[], rng: Rng): SimGame[] {
  var order = styles.map(function (s, i) { return i; });
  var series = new Series('quick', order);
  var deal = series.nextDeal(rng);
  var awards = newAwards(TUNING.awardCap);
  var state: any = {kind: 'public', mode: 'quick', deal: deal, personal: newPersonal()};
  while (deal.phase !== 'done' && deal.rounds < CONFIG.maxDealRounds) {
    if (deal.phase === 'reveal') deal.settle();
    else simAct(deal, styles[deal.players[deal.actor].seat], rng);
    var events = deal.takeEvents();
    notePersonalStats(state, events, true);
    noteAwards(awards, deal, events, true, CONFIG.awards);
  }
  series.finishDeal(deal);
  var places = series.placements();
  var prizes = prizesFor(places, 'public', 'quick', 0, styles.length);
  return order.map(function (i): SimGame {
    finishAwards(awards, deal, i, CONFIG.awards);
    var clean = deal.players[deal.indexOfSeat(i)].minus.length === 0;
    return {
      prize: (prizes[i] || 0) + awardTotal(awardSeat(awards, i).items), rounds: deal.rounds,
      facts: contractFacts(state.personal, i, placeOf(places, i), styles.length, clean),
    };
  });
}

function crowdStyle(rng: Rng): SimStyle { return CROWD[randInt(rng, CROWD.length)]; }

/** Groups of `length` games of one player in a row. */
function daysOf(line: SimGame[], length: number): SimGame[][] {
  var out: SimGame[][] = [];
  for (var i = 0; i + length <= line.length; i += length) out.push(line.slice(i, i + length));
  return out;
}

function playDay(rules: ContractRule[], games: SimGame[], prices: ContractPrices): {done: boolean[]; coins: number; chestAt: number} {
  var day = newContractDay('2026-01-01', rules, prices);
  var coins = 0;
  var chestAt = 0;
  games.forEach(function (g, i) {
    coins += playContracts(day, g.facts).coins;
    if (chestAt === 0 && contractsDone(day)) {
      chestAt = i + 1;
      coins += prices.chest;
    }
  });
  return {done: day.goals.map(goalDone), coins: coins, chestAt: chestAt};
}

function rulesOf(ids: string[]): ContractRule[] {
  return ids.map(function (id) { return CONTRACT_TRIAL.filter(function (r) { return r.id === id; })[0]; });
}

/** Every goal of the design (also those the pool has dropped since), for the table of goals. */
var CONTRACT_TRIAL: ContractRule[] = CONTRACT_IDEAS.concat(CONFIG.contracts.filter(function (r) {
  return !CONTRACT_IDEAS.some(function (i) { return i.id === r.id; });
}));

function cell(text: any, width: number): string {
  var s = String(text);
  while (s.length < width) s = ' ' + s;
  return s;
}

/** `lines` = all games of every player of the crowd in order. */
function contractReport(size: number, lines: SimGame[][], seed: number): void {
  var all: SimGame[] = [];
  lines.forEach(function (l) { all = all.concat(l); });
  var prize = mean(all.map(function (g) { return g.prize; }));
  console.log('\n== ' + size + ' seats: ' + all.length / size + ' games, seed ' + seed + ', prizes with mastery ' + prize.toFixed(2) + ' per game');
  console.log('goal done in a day of N games   ' + DAY_LENGTHS.map(function (n) { return cell(n, 8); }).join(''));
  CONTRACT_TRIAL.forEach(function (rule) {
    var on = CONFIG.contracts.some(function (r) { return r.id === rule.id && r.need === rule.need && r.min === rule.min && r.tier === rule.tier; });
    console.log('  ' + (on ? '+ ' : '- ') + 'tier ' + rule.tier + ' ' + (rule.id + '                    ').slice(0, 20) + DAY_LENGTHS.map(function (n) {
      var days = 0;
      var hit = 0;
      lines.forEach(function (l) {
        daysOf(l, n).forEach(function (d) {
          days++;
          if (playDay([rule], d, {tiers: [0, 0, 0], chest: 0}).done[0]) hit++;
        });
      });
      return cell(pct(hit / days), 8);
    }).join(''));
  });
  var first = rulesOf(CONFIG.contractsFirstDay);
  [{name: 'first day', triple: first}, {name: 'other days', triple: null as ContractRule[] | null}].forEach(function (kind) {
    console.log('  -- ' + kind.name);
    DAY_LENGTHS.forEach(function (n) {
      var none = 0;
      var full = 0;
      var chests: number[] = [];
      var days = 0;
      var coins = PRICE_SETS.map(function () { return 0; });
      lines.forEach(function (l, who) {
        var last: string[] = CONFIG.contractsFirstDay;
        daysOf(l, n).forEach(function (d, k) {
          var rules = kind.triple || pickContracts(CONFIG.contracts, [], 'p' + who, 'd' + k, last);
          last = rules.map(function (r) { return r.id; });
          days++;
          PRICE_SETS.forEach(function (set, s) {
            var got = playDay(rules, d, set.prices);
            coins[s] += got.coins;
            if (s > 0) return;
            if (got.done.every(function (x) { return !x; })) none++;
            if (got.chestAt > 0) {
              full++;
              chests.push(got.chestAt);
            }
          });
        });
      });
      console.log('  day of ' + cell(n, 2) + ': 0/3 ' + cell(pct(none / days), 6) + '  3/3 ' + cell(pct(full / days), 6) + '  chest at game ' +
        (chests.length ? quantile(chests, 0.5) : '-') + ' | ' + PRICE_SETS.map(function (set, s) {
          var daily = coins[s] / days;
          return set.name + ': ' + daily.toFixed(1) + ' (+' + pct(daily / (prize * n)) + ')';
        }).join(' | '));
    });
  });
}

/** One player with a plan among the crowd: does a bad game pay better because of the goals? */
function contractPlans(size: number, games: number, seed: number): void {
  console.log('\n== one player with a plan, ' + size + ' seats, days of 3 games, price ' + PRICE_SETS[1].name);
  CROWD.concat(EXPLOITS).forEach(function (style) {
    var rng = makeRng(seed + size * 7);
    var line: SimGame[] = [];
    for (var g = 0; g < games; g++) {
      var styles = [style];
      for (var i = 1; i < size; i++) styles.push(crowdStyle(rng));
      line.push(playContractGame(styles, rng)[0]);
    }
    var prize = mean(line.map(function (x) { return x.prize; }));
    var rounds = mean(line.map(function (x) { return x.rounds; }));
    var last = CONFIG.contractsFirstDay;
    var days = daysOf(line, 3);
    var daily = mean(days.map(function (d, k) {
      var rules = pickContracts(CONFIG.contracts, [], 'plan', 'd' + k, last);
      last = rules.map(function (r) { return r.id; });
      return playDay(rules, d, PRICE_SETS[1].prices).coins;
    }));
    console.log('  ' + (style.id + '              ').slice(0, 15) + ' prizes a day ' + cell((prize * 3).toFixed(1), 5) + '  contracts ' + cell(daily.toFixed(1), 5) +
      '  sum ' + cell((prize * 3 + daily).toFixed(1), 5) + '  rounds a game ' + rounds.toFixed(0) + '  sum per 100 rounds ' + ((prize * 3 + daily) / rounds / 3 * 100).toFixed(1));
  });
}

var contractGames = Number(process.argv[2]) || 6000;
var contractSeed = Number(process.argv[3]) || 20261227;
CONFIG.publicSizes.forEach(function (size) {
  var rng = makeRng(contractSeed + size);
  var lines: SimGame[][] = [];
  // Companies of 30 games: a multiple of every day length, so no day mixes two players.
  for (var c = 0; c < contractGames / 30; c++) {
    var styles: SimStyle[] = [];
    for (var i = 0; i < size; i++) styles.push(crowdStyle(rng));
    var company: SimGame[][] = styles.map(function () { return []; });
    for (var g = 0; g < 30; g++) playContractGame(styles, rng).forEach(function (r, seat) { company[seat].push(r); });
    lines = lines.concat(company);
  }
  contractReport(size, lines, contractSeed + size);
  contractPlans(size, Math.min(contractGames, 3000), contractSeed);
});
