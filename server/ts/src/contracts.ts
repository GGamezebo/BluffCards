// «Контракты дня»: three goals a day on free public quick tables and a chest for all three. Pure logic,
// no Nakama calls: the day of a player, what one finished game adds to it, what it pays. Storage and money
// are in contracts_store.ts, prices in TUNING, the pool in CONFIG.contracts. The balance run
// (test/contracts_balance.ts) uses this same file.

interface ContractRule {
  id: string;
  /** 0 easy, 1 middle, 2 hard: a day has one of each, in this order. */
  tier: number;
  /** What is counted: bluff | catch | streak | pile | mask | finish | top | clean | win. The client's look and words. */
  kind: string;
  need: number;
  /** > 0: a game counts as one when its number is at least this (pile, streak); 0: the number itself is added. */
  min: number;
}

/** What one finished game gave a player: own accepted moves and the place only. */
interface ContractFacts {
  bluff: number;
  catch: number;
  streak: number;
  pile: number;
  mask: number;
  finish: number;
  top: number;
  clean: number;
  win: number;
}

interface ContractGoal {
  id: string;
  kind: string;
  need: number;
  min: number;
  coins: number;
  have: number;
}

/** A player's day as stored: goals and prices never change until its end. */
interface ContractDay {
  day: string;
  /** Grows with every write: an older answer never replaces a newer one on the client. */
  rev: number;
  goals: ContractGoal[];
  chest: {coins: number; claimed: boolean};
}

/** The newest day a player has and the one before it (its chest may still wait). */
interface ContractPointer {
  day: string;
  prev: string;
}

/** One goal in the result of one game. */
interface ContractStep {
  id: string;
  kind: string;
  need: number;
  min: number;
  coins: number;
  before: number;
  after: number;
}

/** What one game did to the day, for the owner only. */
interface ContractShot {
  day: string;
  steps: ContractStep[];
}

interface ContractPrices {
  tiers: number[];
  chest: number;
}

var DAY_MS = 86400000;
/** Goals of one word: two of them never meet in one day. A win is a top place and a finished game, a run
 *  of catches is catches: one would do the other by itself. */
var CONTRACT_WORDS: {[kind: string]: string[]} = {
  bluff: ['bluff'], 'catch': ['catch'], streak: ['catch'], pile: ['pile'], mask: ['mask'],
  finish: ['place', 'clean'], top: ['place'], win: ['place'], clean: ['clean'],
};

function noFacts(): ContractFacts {
  return {bluff: 0, 'catch': 0, streak: 0, pile: 0, mask: 0, finish: 0, top: 0, clean: 0, win: 0};
}

/** `place` as placeOf gives it (shared places are equal), `clean` = no minuses. No own move = nothing at all. */
function contractFacts(tracker: PersonalTracker, seat: number, place: number, size: number, clean: boolean): ContractFacts {
  var facts = noFacts();
  var deeds = tracker.deeds[seat];
  if (!deeds || !deeds.moved) return facts;
  var stats = tracker.seats[seat];
  if (stats) {
    facts.bluff = stats.passedBluffs;
    facts['catch'] = stats.catches;
    facts.pile = stats.maxPile;
  }
  facts.streak = deeds.bestStreak;
  facts.mask = deeds.masks;
  facts.finish = 1;
  facts.top = place >= 1 && place <= size / 2 ? 1 : 0;
  facts.win = place === 1 ? 1 : 0;
  facts.clean = clean ? 1 : 0;
  return facts;
}

/** Day of a moment (unix ms), UTC. */
function contractDayOf(ms: number): string {
  return new Date(ms).toISOString().slice(0, 10);
}

function contractDayStart(day: string): number {
  return Date.parse(day + 'T00:00:00.000Z');
}

function contractPrices(cfg: Tuning, bonus: number = 0): ContractPrices {
  return bonusPrices({tiers: [cfg.contractEasy, cfg.contractMid, cfg.contractHard], chest: cfg.contractChest}, bonus);
}

function bonusPrices(prices: ContractPrices, bonus: number): ContractPrices {
  var values = clubPrices(prices.tiers.concat([prices.chest]), bonus);
  return {tiers: values.slice(0, -1), chest: values[values.length - 1]};
}

function goalsMeet(a: ContractRule, b: ContractRule): boolean {
  return CONTRACT_WORDS[a.kind].some(function (w) { return CONTRACT_WORDS[b.kind].indexOf(w) >= 0; });
}

/** Every three goals (easy, middle, hard) that may meet in one day. */
function contractTriples(pool: ContractRule[]): ContractRule[][] {
  var out: ContractRule[][] = [];
  var tier = function (n: number) { return pool.filter(function (r) { return r.tier === n; }); };
  tier(0).forEach(function (a) {
    tier(1).forEach(function (b) {
      if (goalsMeet(a, b)) return;
      tier(2).forEach(function (c) {
        if (!goalsMeet(a, c) && !goalsMeet(b, c)) out.push([a, b, c]);
      });
    });
  });
  return out;
}

/** A player's goals for a day. The same on every device: it follows from the player and the day. `last` = ids
 *  of the day before (null = the very first day): at most one of them comes back. */
function pickContracts(pool: ContractRule[], first: string[], userId: string, day: string, last: string[] | null): ContractRule[] {
  if (last === null) {
    var known = first.map(function (id) { return pool.filter(function (r) { return r.id === id; })[0]; });
    if (known.length === 3 && known.every(function (r) { return !!r; })) return known;
  }
  var all = contractTriples(pool);
  var fresh = all.filter(function (t) {
    return t.filter(function (r) { return (last || []).indexOf(r.id) >= 0; }).length < 2;
  });
  var from = fresh.length > 0 ? fresh : all;
  return from[hashString(day + '/' + userId) % from.length];
}

function newContractDay(day: string, rules: ContractRule[], prices: ContractPrices): ContractDay {
  return {
    day: day, rev: 1, chest: {coins: prices.chest, claimed: false},
    goals: rules.map(function (r): ContractGoal {
      return {id: r.id, kind: r.kind, need: r.need, min: r.min, coins: prices.tiers[r.tier], have: 0};
    }),
  };
}

function goalDone(goal: ContractGoal): boolean {
  return goal.have >= goal.need;
}

function contractsDone(day: ContractDay): boolean {
  return day.goals.every(goalDone);
}

/** Adds one game to the day. `coins` = what the goals closed by it pay. */
function playContracts(day: ContractDay, facts: ContractFacts): {shot: ContractShot; coins: number} {
  var coins = 0;
  var steps = day.goals.map(function (goal): ContractStep {
    var before = goal.have;
    var number = Number((facts as any)[goal.kind]) || 0;
    goal.have = Math.min(goal.need, before + (goal.min > 0 ? (number >= goal.min ? 1 : 0) : number));
    if (before < goal.need && goalDone(goal)) coins += goal.coins;
    return {id: goal.id, kind: goal.kind, need: goal.need, min: goal.min, coins: goal.coins, before: before, after: goal.have};
  });
  return {shot: {day: day.day, steps: steps}, coins: coins};
}
