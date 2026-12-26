// Balance of «Бонусы мастерства»: whole deals on the real rules with awards.ts, no Nakama.
// npm run balance  (args after --: games per table size, seed). Every modelled player counts as a person.

declare var console: any;
declare var process: any;

interface SimStyle extends BotStyle {
  /** Chance to dump a packet of `lies` false cards instead of the usual move. */
  dump: number;
  lies: number;
}

function sim(id: string, suspicion: number, padding: number, pureBluff: number, pileFear: number, dump: number): SimStyle {
  return {id: id, suspicion: suspicion, padding: padding, pureBluff: pureBluff, pileFear: pileFear, dump: dump, lies: 4};
}

var CROWD: SimStyle[] = [
  sim('careful', 0.3, 0.12, 0.05, 0.02, 0),
  sim('bold', 0.22, 0.45, 0.2, 0.008, 0.06),
  sim('detective', 0.42, 0.25, 0.1, 0.012, 0.02),
  sim('honest', 0.2, 0.05, 0.02, 0.015, 0),
  sim('risky', 0.35, 0.5, 0.35, 0.004, 0.12),
];
/** What a player might do on purpose to farm the bonuses. */
var EXPLOITS: SimStyle[] = [
  sim('checks always', 9, 0.12, 0.05, 0, 0),
  sim('never checks', -9, 0.3, 0.1, 0, 0),
  sim('waits for 15+', 0.02, 0.6, 0.3, -0.05, 0),
  sim('dumps lies', 0.3, 0.3, 0.3, 0.01, 0.5),
];

function simAct(deal: Deal, style: SimStyle, rng: Rng): void {
  var hand = deal.players[deal.actor].hand;
  if (!deal.mandatory() && style.dump > 0 && hand.length > style.lies && rng.next() < style.dump) {
    var rank = deal.rank;
    if (deal.phase === 'open') {
      var dead = deal.dead();
      var free: number[] = [];
      for (var r = 0; r < RANK_COUNT; r++) if (dead.indexOf(r) < 0) free.push(r);
      rank = free[randInt(rng, free.length)];
    }
    var junk = botJunk(hand, rank, style.lies, rng);
    if (junk.length === style.lies && deal.play(deal.actor, junk, rank) === '') return;
  }
  botAct(deal, style, rng);
}

interface SimSeat {style: string; place: number; prize: number; items: AwardItem[]; bonus: number; raw: {[id: string]: number}}

function wideConfig(cfg: AwardConfig): AwardConfig {
  var wide = JSON.parse(JSON.stringify(cfg)) as AwardConfig;
  wide.rules.forEach(function (r) { r.limit = 1e9; });
  return wide;
}

function playGame(styles: SimStyle[], rng: Rng, cfg: AwardConfig): {seats: SimSeat[]; rounds: number} {
  var order = styles.map(function (s, i) { return i; });
  var series = new Series('quick', order);
  var deal = series.nextDeal(rng);
  var wide = wideConfig(cfg);
  var tracker = newAwards(TUNING.awardCap);
  var raw = newAwards(1e9);
  while (deal.phase !== 'done' && deal.rounds < CONFIG.maxDealRounds) {
    if (deal.phase === 'reveal') deal.settle();
    else simAct(deal, styles[deal.players[deal.actor].seat], rng);
    var events = deal.takeEvents();
    noteAwards(tracker, deal, events, true, cfg);
    noteAwards(raw, deal, events, true, wide);
  }
  series.finishDeal(deal);
  var places = series.placements();
  var prizes = prizesFor(places, 'public', 'quick', 0, styles.length);
  return {rounds: deal.rounds, seats: order.map(function (i) {
    finishAwards(tracker, deal, i, cfg);
    finishAwards(raw, deal, i, wide);
    var items = awardSeat(tracker, i).items;
    var counts: {[id: string]: number} = {};
    awardSeat(raw, i).items.forEach(function (it) { counts[it.id] = it.count; });
    var place = 0;
    places.forEach(function (g, k) { if (g.indexOf(i) >= 0) place = k + 1; });
    return {style: styles[i].id, place: place, prize: prizes[i], items: items, bonus: awardTotal(items), raw: counts};
  })};
}

function mean(list: number[]): number {
  return list.length ? list.reduce(function (a, b) { return a + b; }, 0) / list.length : 0;
}

function quantile(list: number[], q: number): number {
  var sorted = list.slice().sort(function (a, b) { return a - b; });
  return sorted[Math.min(sorted.length - 1, Math.floor(q * sorted.length))];
}

function pct(part: number): string { return (100 * part).toFixed(1) + '%'; }

function report(size: number, games: number, seed: number, cfg: AwardConfig, note: string): void {
  var rng = makeRng(seed + size);
  var all: SimSeat[] = [];
  var rounds: number[] = [];
  for (var g = 0; g < games; g++) {
    var styles: SimStyle[] = [];
    for (var i = 0; i < size; i++) styles.push(CROWD[randInt(rng, CROWD.length)]);
    var game = playGame(styles, rng, cfg);
    rounds.push(game.rounds);
    all = all.concat(game.seats);
  }
  var bonus = all.map(function (s) { return s.bonus; });
  var base = mean(all.map(function (s) { return s.prize; }));
  console.log('\n== ' + note + ': ' + size + ' seats, ' + games + ' games, seed ' + (seed + size) + ', rounds ' + mean(rounds).toFixed(1));
  console.log('prize ' + base.toFixed(2) + ' bonus ' + mean(bonus).toFixed(2) + ' (+' + pct(mean(bonus) / base) + ') median ' +
    quantile(bonus, 0.5) + ' p95 ' + quantile(bonus, 0.95) + ' none ' + pct(bonus.filter(function (b) { return b === 0; }).length / bonus.length) +
    ' at cap ' + pct(bonus.filter(function (b) { return b >= TUNING.awardCap; }).length / bonus.length));
  for (var p = 1; p <= size; p++) {
    var at = all.filter(function (s) { return s.place === p; });
    console.log('  place ' + p + ': prize ' + mean(at.map(function (s) { return s.prize; })).toFixed(1) + ' bonus ' + mean(at.map(function (s) { return s.bonus; })).toFixed(2));
  }
  cfg.rules.forEach(function (rule) {
    var got = all.filter(function (s) { return s.items.some(function (it) { return it.id === rule.id; }); }).length / all.length;
    var rawGot = all.filter(function (s) { return (s.raw[rule.id] || 0) > 0; }).length / all.length;
    var rawMean = mean(all.map(function (s) { return s.raw[rule.id] || 0; }));
    var coins = mean(all.map(function (s) { return awardTotal(s.items.filter(function (it) { return it.id === rule.id; })); }));
    console.log('  ' + rule.id + ': earned by ' + pct(rawGot) + ' (' + rawMean.toFixed(2) + ' per game before limits), paid to ' + pct(got) + ', ' + coins.toFixed(2) + ' chips');
  });
}

function exploits(size: number, games: number, seed: number, cfg: AwardConfig): void {
  console.log('\n== one player with a plan among the crowd, ' + size + ' seats, ' + games + ' games each');
  CROWD.concat(EXPLOITS).forEach(function (style) {
    var rng = makeRng(seed + size);
    var mine: SimSeat[] = [];
    var rounds: number[] = [];
    for (var g = 0; g < games; g++) {
      var styles = [style];
      for (var i = 1; i < size; i++) styles.push(CROWD[randInt(rng, CROWD.length)]);
      var game = playGame(styles, rng, cfg);
      mine.push(game.seats[0]);
      rounds.push(game.rounds);
    }
    var prize = mean(mine.map(function (s) { return s.prize; }));
    var bonus = mean(mine.map(function (s) { return s.bonus; }));
    var sum = prize + bonus;
    console.log('  ' + style.id + ': place ' + mean(mine.map(function (s) { return s.place; })).toFixed(2) + ' prize ' + prize.toFixed(1) +
      ' bonus ' + bonus.toFixed(2) + ' sum ' + sum.toFixed(1) + ' rounds ' + mean(rounds).toFixed(1) + ' chips/round ' + (sum / mean(rounds)).toFixed(2));
  });
}


/** Signs of a table's bots beside those of the modelled people: too far apart = the result tells who is a bot. */
function botsBesidePeople(size: number, games: number, seed: number, cfg: AwardConfig): void {
  console.log('\n== bots beside people at one table, ' + size + ' seats, ' + games + ' games');
  var rng = makeRng(seed + size);
  var groups: {[who: string]: SimSeat[]} = {people: [], bots: []};
  for (var g = 0; g < games; g++) {
    var styles: SimStyle[] = [];
    for (var i = 0; i < size; i++) {
      var b = BOT_STYLES[randInt(rng, BOT_STYLES.length)];
      styles.push(i < size / 2 ? CROWD[randInt(rng, CROWD.length)] : sim('bot', b.suspicion, b.padding, b.pureBluff, b.pileFear, 0));
    }
    playGame(styles, rng, cfg).seats.forEach(function (s, k) { groups[k < size / 2 ? 'people' : 'bots'].push(s); });
  }
  ['people', 'bots'].forEach(function (who) {
    var all = groups[who];
    function share(test: (s: SimSeat) => boolean): string { return pct(all.filter(test).length / all.length); }
    console.log('  ' + who + ': bonus ' + mean(all.map(function (s) { return s.bonus; })).toFixed(2) + ', no signs ' + share(function (s) { return s.items.length === 0; }) +
      cfg.rules.map(function (r) { return ', ' + r.id + ' ' + share(function (s) { return s.items.some(function (it) { return it.id === r.id; }); }); }).join(''));
  });
}

var simGames = Number(process.argv[2]) || 5000;
var simSeed = Number(process.argv[3]) || 20261226;
CONFIG.publicSizes.forEach(function (size) {
  report(size, simGames, simSeed, CONFIG.awards, 'crowd');
  exploits(size, Math.min(simGames, 2000), simSeed, CONFIG.awards);
  botsBesidePeople(size, simGames, simSeed, CONFIG.awards);
});
