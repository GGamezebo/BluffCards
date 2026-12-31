// Balance and timing knobs of the server (one place, no literals in handler code).
// CONFIG: fixed by the code. TUNING: defaults of the live settings (tuning.ts), which
// nakama/local.yml `runtime.env` (BC_*) and the `server_config/tuning` storage object override.

interface ServerConfig {
  /** Match loop ticks per second. */
  tickRate: number;
  /** Friends room timer choices (0 = off). */
  roomTimers: number[];
  /** Seats a public table may have; the player picks one for «Быстрая игра» and «На вылет», free or paid. */
  publicSizes: number[];
  /** Seats of a public table when the client sends no size (older clients). */
  defaultSeats: {[mode: string]: number};
  /** Seats a friends room may have (the club table is drawn for 4 and 6); empty ones go to bots at the start. */
  roomSizes: number[];
  /** Fewest seats (players and bots the host added) a friends room starts with. */
  minSeats: number;
  /** Player name length limits (after trimming). */
  nameMinLen: number;
  nameMaxLen: number;
  historySize: number;
  /** Safety net: a deal longer than this many rounds is closed (never seen in 3000 bot deals: max ~110). */
  maxDealRounds: number;
  recentSize: number;
  /** Last games kept for the «Игры» window. */
  gamesKept: number;
  /** `completed_games` stops counting here: from this many finished public quick games a player is no newcomer. */
  completedGamesCap: number;
  /** «Момент партии»: the checked packet needs at least this many cards (one alone is no surprise). */
  momentMinPacket: number;
  /** A prize whose payment failed at the end: the table tries again this often, seconds. */
  prizeRetrySec: number;
  /** After this outage duration slow retries down, keeping unpersisted prizes alive. */
  prizeRetrySlowAfterSec: number;
  /** «Реванш» (rematch.ts): no gathering starts when the finished table lives shorter than this, seconds. */
  rematchMinLeftSec: number;
  /** The new table waits this long for everybody who agreed, then deals. */
  rematchJoinSec: number;
  /** «Бонусы мастерства» (awards.ts). */
  awards: AwardConfig;
  /** «Контракты дня» (contracts.ts): the pool a day's three goals are taken from, one of each tier. */
  contracts: ContractRule[];
  /** Ids of the three goals of a player's very first day. */
  contractsFirstDay: string[];
}

var CONFIG: ServerConfig = {
  tickRate: 5,
  roomTimers: [20, 60, 0],
  publicSizes: [4, 6],
  defaultSeats: {quick: 4, series: 6},
  roomSizes: [4, 6],
  minSeats: 2,
  nameMinLen: 2,
  nameMaxLen: 16,
  historySize: 40,
  maxDealRounds: 1500,
  recentSize: 20,
  gamesKept: 10,
  completedGamesCap: 2,
  momentMinPacket: 2,
  prizeRetrySec: 5,
  prizeRetrySlowAfterSec: 600,
  rematchMinLeftSec: 5,
  rematchJoinSec: 10,
  awards: {
    rules: [
      {id: 'series', coins: 3, limit: 1},
      {id: 'fan', coins: 3, limit: 1},
      {id: 'mask', coins: 2, limit: 1},
      {id: 'nerves', coins: 2, limit: 1},
      {id: 'lens', coins: 1, limit: 3},
      {id: 'shield', coins: 5, limit: 1},
    ],
    seriesLength: 3,
    maskPacket: 2,
    nervesPacket: 4,
    fanPile: 15,
  },
  // npm run balance:contracts: one finished game is no goal at all, two wins a day are out of reach for most.
  contracts: [
    {id: 'bluff5', tier: 0, kind: 'bluff', need: 5, min: 0},
    {id: 'catch1', tier: 0, kind: 'catch', need: 1, min: 0},
    {id: 'pile5', tier: 0, kind: 'pile', need: 1, min: 5},
    {id: 'top1', tier: 0, kind: 'top', need: 1, min: 0},
    {id: 'catch3', tier: 1, kind: 'catch', need: 3, min: 0},
    {id: 'top2', tier: 1, kind: 'top', need: 2, min: 0},
    {id: 'bluff10', tier: 1, kind: 'bluff', need: 10, min: 0},
    {id: 'pile10', tier: 1, kind: 'pile', need: 1, min: 10},
    {id: 'win1', tier: 2, kind: 'win', need: 1, min: 0},
    {id: 'clean1', tier: 2, kind: 'clean', need: 1, min: 0},
    {id: 'streak3', tier: 2, kind: 'streak', need: 1, min: 3},
    {id: 'pile15', tier: 2, kind: 'pile', need: 1, min: 15},
    {id: 'mask1', tier: 2, kind: 'mask', need: 1, min: 0},
  ],
  contractsFirstDay: ['bluff5', 'catch3', 'win1'],
};

/** Live settings: an admin changes them without a deploy (RPC bc_admin_tuning, manager panel,
 *  Nakama console → Storage). A table reads them once, when it is created (TableState.cfg).
 *  Bounds and captions: TUNING_FIELDS in tuning.ts. */
interface Tuning {
  /** Public table: seconds of waiting before bots take the free seats. */
  searchSec: number;
  /** Turn timer of public tables. */
  turnSec: number;
  /** Extra seconds on top of the turn timer for the client's animations. */
  turnGraceSec: number;
  /** A disconnected player with the timer off still gets replaced after this many seconds. */
  offlineTurnSec: number;
  /** Consecutive timeouts before the player is marked «отошёл». */
  awaySkips: number;
  /** Pause on the revealed card before the pile moves. */
  revealSec: number;
  /** Human-like bot thinking time, seconds. */
  botMinSec: number;
  botMaxSec: number;
  /** Bot moves for an away / left player. */
  autoMinSec: number;
  autoMaxSec: number;
  /** Multiplier for all bot delays (tests set it near 0). */
  botDelayScale: number;
  /** Chance a bot reacts to a reveal that involves it. */
  botReactChance: number;
  /** Series: pause between deals unless everybody pressed «Дальше». */
  interludeSec: number;
  /** Finished public table stays open for respect and results. */
  finishedSec: number;
  /** «Реванш» after a free public quick game: seconds to gather, 0 switches it off. */
  rematchSec: number;
  /** Empty friends room (or lobby) closes after this many seconds. */
  emptyRoomSec: number;
  /** Reactions anti-spam: min gap and max count in a window. */
  reactGapSec: number;
  reactWindowSec: number;
  reactMax: number;
  /** Chips of a new account. */
  startingChips: number;
  /** «Бонусы мастерства»: most bonus chips of a player per free quick game; 0 switches them off. */
  awardCap: number;
  /** «Контракты дня»: 1 = on, 0 = off (no new progress, the client hides them). */
  contracts: number;
  /** Chips for the easy, the middle and the hard goal and for the chest; a day keeps the prices it began with. */
  contractEasy: number;
  contractMid: number;
  contractHard: number;
  contractChest: number;
  /** «Подарок клуба»: 1 = on, 0 = off (both RPCs answer `off`, the client hides it). */
  clubGift: number;
}

var TUNING: Tuning = {
  searchSec: 20,
  turnSec: 20,
  turnGraceSec: 2,
  offlineTurnSec: 20,
  awaySkips: 2,
  revealSec: 2.5,
  botMinSec: 1,
  botMaxSec: 6,
  autoMinSec: 1,
  autoMaxSec: 2,
  botDelayScale: 1,
  botReactChance: 0.3,
  interludeSec: 15,
  finishedSec: 90,
  rematchSec: 15,
  emptyRoomSec: 30,
  reactGapSec: 3,
  reactWindowSec: 10,
  reactMax: 3,
  startingChips: 1000,
  awardCap: 10,
  contracts: 1,
  contractEasy: 5,
  contractMid: 10,
  contractHard: 15,
  contractChest: 10,
  // Off until accepted; a local server switches it on with BC_CLUB_GIFT=1 or bc_admin_tuning.
  clubGift: 0,
};

/** local.yml `runtime.env` names of the live settings it may preset. */
var TUNING_ENV: {[name: string]: string} = {
  BC_SEARCH_SEC: 'searchSec',
  BC_BOT_DELAY_SCALE: 'botDelayScale',
  BC_REVEAL_SEC: 'revealSec',
  BC_CLUB_GIFT: 'clubGift',
};

/** Seats of a public table: the requested size if allowed, the mode default if none (or 0) was sent, 0 if not allowed. */
function publicSizeFor(mode: string, size: any): number {
  if (!size) return CONFIG.defaultSeats[mode] || CONFIG.publicSizes[0];
  var seats = Number(size);
  if (mode === 'series' && seats !== 6) return 0;
  return CONFIG.publicSizes.indexOf(seats) >= 0 ? seats : 0;
}

/** Bot names look like players' names: bots are not marked at public tables (concept/formats.md). */
var BOT_NAMES = ['Ира', 'Макс', 'Маша', 'Глеб', 'Лена', 'Саша', 'Ника', 'Олег', 'Яна', 'Вера',
  'Тимур', 'Аня', 'Боря', 'Зоя', 'Кирилл', 'Лиза', 'Миша', 'Нина', 'Паша', 'Рита'];
/** Avatar ids given by the server itself: to bots and to players who have not chosen a picture. */
var AVATAR_COUNT = 10;
/** Pictures a player may choose from: every cell of the portrait atlas (src/ui/components/portrait). */
var AVATAR_CHOICE = 72;

/** Levels, prestige and seasons (concept/economy.md; formulas in progress.ts). */
var PROGRESS = {
  /** Season 1 starts on 21.12.2026 00:00 Moscow time; seasons follow each other without a gap. */
  firstSeasonMs: Date.UTC(2026, 11, 20, 21),
  // Keep the announced end of season 1. From February 2027 use Moscow calendar months.
  firstSeasonEndMs: Date.UTC(2027, 0, 31, 21),
  seasonOffsetMs: 3 * 3600000,
  /** Experience: a game played to the end, places 1..3, a liar caught (counted up to the max per game). */
  xpFinish: 30,
  masteryGames: 30,
  prizeFirstSeason: 2,
  prizeMinTournaments: 10,
  prizeGraceMs: 15 * 60000,
  prizeTiers: [{top: 1, chips: 5000}, {top: 5, chips: 2500}, {top: 10, chips: 1500},
    {top: 20, chips: 800}, {top: 35, chips: 400}, {top: 50, chips: 200}],
  xpPlaces: [40, 20, 10],
  xpCaught: 5,
  xpCaughtMax: 3,
  /** Level L to L+1 costs base + step * (L - 1); from `levelFlatFrom` on the cost stays the same. */
  levelBaseXp: 100,
  levelStepXp: 25,
  levelFlatFrom: 40,
  maxLevel: 100,
  /** Lifetime prestige for the last levels (91..100). */
  levelPrestige: [50, 125, 225, 350, 500, 675, 875, 1100, 1350, 1625],
  /** Prestige by place per table size, and its multiplier by entry fee (paid club only). */
  prestige: {4: [8, 3], 6: [12, 6, 3]} as {[seats: number]: number[]},
  prestigeFee: {100: 1, 500: 1.5, 2500: 2, 10000: 2.5, 50000: 3} as {[fee: number]: number},
  /** Leaders screen: rows of the top; rows when the player is among them; neighbours above and below. */
  topRows: 10,
  topRowsInside: 12,
  neighbours: 2,
  writeAttempts: 5,
};

var WALLET_KEY = 'chips';
var LEADERBOARD_CHIPS = 'chips';
/** Lifetime prestige; the seasonal boards are LEADERBOARD_SEASON + season number. */
var LEADERBOARD_PRESTIGE = 'prestige_all';
var LEADERBOARD_SEASON = 'prestige_s';
/** Storage key of a player's Progress. */
var PROGRESS_KEY = 'progress';
/** Per user, key = game id: the experience of that game was given (create-only, with what it gave). Server-only. */
var PROGRESS_RECEIPTS = 'progress_receipts';
/** Per user, key = game id: a game whose experience or prestige boards are not written yet,
 *  {seat, parts, prestige, ended}; finished by settlePendingProgress. Server-only. */
var PROGRESS_PENDING = 'progress_pending';

/** What levels give: any number of prizes of any kinds per level (kinds: rewards.ts). Keep kind + id stable across
 *  moves between levels: a prize is given once by that key. */
interface LevelReward {
  level: number;
  kind: string;
  id: string;
  /** Counted prizes only (chips…): how much. Permanent items have none. */
  amount?: number;
}
// Permanent tiers replace one another. Only the server prices rewards.
var CLUB_TIERS = [{level: 3, percent: 10}, {level: 10, percent: 20}, {level: 20, percent: 30},
  {level: 30, percent: 40}, {level: 50, percent: 50}];

function clubPercent(level: number): number {
  var percent = 0;
  CLUB_TIERS.forEach(function (tier) { if (level >= tier.level) percent = tier.percent; });
  return percent;
}

// Round the running total, so two 5-chip envelopes at +10% pay 11, not 12.
function clubAmount(base: number, percent: number): number {
  return base + Math.round(base * percent / 100);
}

function clubPrices(values: number[], percent: number): number[] {
  var sum = 0;
  return values.map(function (value) {
    var before = clubAmount(sum, percent);
    sum += value;
    return clubAmount(sum, percent) - before;
  });
}

var LEVEL_REWARDS: LevelReward[] = [
  {level: 2, kind: 'title', id: 'guest'},
  {level: 3, kind: 'phrase', id: 'your_move'},
  {level: 5, kind: 'title', id: 'regular'},
  {level: 7, kind: 'emoji', id: 'wink'},
  {level: 10, kind: 'title', id: 'sharper'},
  {level: 10, kind: 'throw', id: 'cake'},
  {level: 15, kind: 'title', id: 'virtuoso'},
  {level: 2, kind: 'phrase', id: 'line_10'},
  {level: 4, kind: 'throw', id: 'u2615'},
  {level: 5, kind: 'emoji', id: 'u1f60e'},
  {level: 6, kind: 'phrase', id: 'line_11'},
  {level: 8, kind: 'throw', id: 'u1f9fd'},
  {level: 9, kind: 'emoji', id: 'u1f914'},
  {level: 11, kind: 'phrase', id: 'line_12'},
  {level: 12, kind: 'throw', id: 'u1f36b'},
  {level: 13, kind: 'emoji', id: 'u1f607'},
  {level: 14, kind: 'phrase', id: 'line_13'},
  {level: 15, kind: 'throw', id: 'u1f34c'},
  {level: 16, kind: 'emoji', id: 'u1f643'},
  {level: 17, kind: 'phrase', id: 'line_14'},
  {level: 18, kind: 'throw', id: 'u1f33b'},
  {level: 19, kind: 'emoji', id: 'u1f92b'},
  {level: 20, kind: 'phrase', id: 'line_15'},
  {level: 21, kind: 'throw', id: 'u1f954'},
  {level: 22, kind: 'emoji', id: 'u1f60f'},
  {level: 23, kind: 'phrase', id: 'line_16'},
  {level: 24, kind: 'throw', id: 'u1f340'},
  {level: 25, kind: 'emoji', id: 'u1f973'},
  {level: 26, kind: 'phrase', id: 'line_17'},
  {level: 27, kind: 'throw', id: 'u1f9c5'},
  {level: 28, kind: 'emoji', id: 'u1f62c'},
  {level: 29, kind: 'phrase', id: 'line_18'},
  {level: 30, kind: 'throw', id: 'u1f369'},
  {level: 31, kind: 'emoji', id: 'u1f9d0'},
  {level: 32, kind: 'phrase', id: 'line_19'},
  {level: 33, kind: 'throw', id: 'u1f34b'},
  {level: 34, kind: 'emoji', id: 'u1f92f'},
  {level: 35, kind: 'phrase', id: 'line_20'},
  {level: 36, kind: 'throw', id: 'u1f388'},
  {level: 37, kind: 'emoji', id: 'u1f634'},
  {level: 38, kind: 'phrase', id: 'line_21'},
  {level: 39, kind: 'throw', id: 'u1fa74'},
  {level: 40, kind: 'emoji', id: 'u1f631'},
  {level: 41, kind: 'phrase', id: 'line_22'},
  {level: 42, kind: 'throw', id: 'u1f353'},
  {level: 43, kind: 'emoji', id: 'u1f92d'},
  {level: 44, kind: 'phrase', id: 'line_23'},
  {level: 45, kind: 'throw', id: 'u1f9e6'},
  {level: 46, kind: 'emoji', id: 'u1f624'},
  {level: 47, kind: 'phrase', id: 'line_24'},
  {level: 48, kind: 'throw', id: 'u1f379'},
  {level: 49, kind: 'emoji', id: 'u1f929'},
  {level: 50, kind: 'phrase', id: 'line_25'},
  {level: 51, kind: 'throw', id: 'u1f336'},
  {level: 52, kind: 'emoji', id: 'u1f910'},
  {level: 53, kind: 'phrase', id: 'line_26'},
  {level: 54, kind: 'throw', id: 'u1f490'},
  {level: 55, kind: 'emoji', id: 'u1f635'},
  {level: 56, kind: 'phrase', id: 'line_27'},
  {level: 57, kind: 'throw', id: 'u1f9fb'},
  {level: 58, kind: 'emoji', id: 'u1f97a'},
  {level: 59, kind: 'phrase', id: 'line_28'},
  {level: 60, kind: 'throw', id: 'u1f9f8'},
  {level: 61, kind: 'emoji', id: 'u1f925'},
  {level: 62, kind: 'phrase', id: 'line_29'},
  {level: 63, kind: 'throw', id: 'u1f96c'},
  {level: 64, kind: 'emoji', id: 'u1f913'},
  {level: 65, kind: 'phrase', id: 'line_30'},
  {level: 66, kind: 'throw', id: 'u1f381'},
  {level: 67, kind: 'emoji', id: 'u1f608'},
  {level: 68, kind: 'phrase', id: 'line_31'},
  {level: 69, kind: 'throw', id: 'u1f967'},
  {level: 70, kind: 'emoji', id: 'u1f920'},
  {level: 71, kind: 'phrase', id: 'line_32'},
  {level: 72, kind: 'throw', id: 'u1f942'},
  {level: 73, kind: 'emoji', id: 'u1f633'},
  {level: 74, kind: 'phrase', id: 'line_33'},
  {level: 75, kind: 'throw', id: 'u1f41f'},
  {level: 76, kind: 'emoji', id: 'u1f976'},
  {level: 77, kind: 'phrase', id: 'line_34'},
  {level: 78, kind: 'throw', id: 'u1f48e'},
  {level: 79, kind: 'emoji', id: 'u1f921'},
  {level: 80, kind: 'phrase', id: 'line_35'},
  {level: 81, kind: 'throw', id: 'u1f9ca'},
  {level: 82, kind: 'emoji', id: 'u1f62e'},
  {level: 83, kind: 'phrase', id: 'line_36'},
  {level: 84, kind: 'throw', id: 'u1f3c6'},
  {level: 85, kind: 'emoji', id: 'u1fae3'},
  {level: 86, kind: 'phrase', id: 'line_37'},
  {level: 87, kind: 'throw', id: 'u1f349'},
  {level: 88, kind: 'emoji', id: 'u1f917'},
  {level: 89, kind: 'phrase', id: 'line_38'},
  {level: 90, kind: 'throw', id: 'u1f396'},
  {level: 91, kind: 'emoji', id: 'u1fae1'},
  {level: 92, kind: 'phrase', id: 'line_39'},
  {level: 93, kind: 'throw', id: 'u1f9a8'},
  {level: 94, kind: 'emoji', id: 'u1f63c'},
  {level: 95, kind: 'phrase', id: 'line_40'},
  {level: 96, kind: 'emoji', id: 'u1f911'},
  {level: 97, kind: 'emoji', id: 'u1f978'},
  {level: 98, kind: 'phrase', id: 'line_41'},
  {level: 99, kind: 'throw', id: 'u1f4a3'},
  {level: 100, kind: 'throw', id: 'u1f451'},
];
// Stable grant keys keep already paid levels paid across balance changes.
for (var rewardLevel = 2; rewardLevel <= PROGRESS.maxLevel; rewardLevel++) {
  LEVEL_REWARDS.push({level: rewardLevel, kind: 'chips', id: 'level_' + rewardLevel, amount: rewardLevel % 10 === 0 ? 100 : 25});
}
CLUB_TIERS.forEach(function (tier) {
  LEVEL_REWARDS.push({level: tier.level, kind: 'club', id: String(tier.percent)});
});
/** Per user: the owned items and those not shown yet, {items, unseen} (`RewardsBox`). */
var LEVEL_ITEMS_KEY = 'level_items';
/** Per user: counted prizes already paid and those not shown yet, {paid, unseen} (`GrantsBox`). */
var LEVEL_GRANTS_KEY = 'level_grants';
/** Keys one bc_rewards_seen may carry. */
var REWARD_KEYS_MAX = 200;
/** A public table's bot shows a level of 1..this, like a regular of the club. */
var BOT_LEVELS = 12;
var COLLECTION = 'bluff';
/** Per user, key = game id: the prize of that game was given (written with the chips, create-only). Server-only. */
var PRIZE_RECEIPTS = 'prize_receipts';
/** Per user, key = game id: a prize the table could not pay, {record, meta}; paid by settlePendingPrizes. Server-only. */
var PRIZE_PENDING = 'prize_pending';
/** Per user: key = day (UTC, `2026-12-27`) → ContractDay; key `latest` → ContractPointer. Server-only. */
var CONTRACTS = 'contracts';
/** Per user, key = game id: what this game gave to the contracts (create-only, whatever it gave). Server-only. */
var CONTRACT_RECEIPTS = 'contract_receipts';
/** Per user, key = game id: a game whose contracts could not be counted yet, {facts, ended}. Server-only. */
var CONTRACT_PENDING = 'contract_pending';
/** «Подарок клуба» (club_gift.ts): envelopes in a cycle and the catalogue of version 1. A claim names the id it
 *  saw; a received envelope keeps the amount it was paid with. Not a level reward, opens no reaction. */
var CLUB_GIFT_CYCLE = 7;
var CLUB_GIFT_SCHEDULE: ClubGiftSchedule = {
  id: 'v1',
  rewards: [5, 5, 10, 10, 15, 15, 40].map(function (n) { return {kind: 'chips', amount: n}; }),
};
/** Per user, in COLLECTION: the one ClubGiftState. Server-only. */
var CLUB_GIFT_KEY = 'club_gift_v1';
/** Claim attempts after a version conflict. */
var CLUB_GIFT_ATTEMPTS = 3;
var ROOM_CODES = 'room_codes';
var ROOM_CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
var ROOM_CODE_LENGTH = 6;
var MATCH_MODULE = 'bluff_table';
/** Owner of global storage (room codes, reports). */
var SYSTEM_USER = '00000000-0000-0000-0000-000000000000';
/** Storage object (owner SYSTEM_USER) with the live settings that differ from their defaults. */
var TUNING_COLLECTION = 'server_config';
var TUNING_KEY = 'tuning';

// Probability of using the tactical policy. Each paid tier adds one step.
var BOT_TACTICAL_CHANCE = [0, 0.10, 0.22, 0.34, 0.46, 0.58, 0.70, 0.82, 0.92, 1];
var BOT_RATING_CUTS = [1250, 1400, 1600, 1750];

// Fractions of this table's configured search duration. Never exclude a human by rating.
var SKILL = {
  initial: 1500, deviation: 350, volatility: 0.06, tau: 0.5,
  bands: [{from: 0, gap: 100}, {from: 0.4, gap: 200}, {from: 0.7, gap: 400}, {from: 0.9, gap: Infinity}]
};
