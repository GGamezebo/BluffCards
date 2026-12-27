// The modelled crowd of the balance runs (awards_balance.ts, contracts_balance.ts): how its players move.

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

function mean(list: number[]): number {
  return list.length ? list.reduce(function (a, b) { return a + b; }, 0) / list.length : 0;
}

function quantile(list: number[], q: number): number {
  var sorted = list.slice().sort(function (a, b) { return a - b; });
  return sorted[Math.min(sorted.length - 1, Math.floor(q * sorted.length))];
}

function pct(part: number): string { return (100 * part).toFixed(1) + '%'; }
