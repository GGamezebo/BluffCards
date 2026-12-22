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
  /** Empty friends room (or lobby) closes after this many seconds. */
  emptyRoomSec: number;
  /** Reactions anti-spam: min gap and max count in a window. */
  reactGapSec: number;
  reactWindowSec: number;
  reactMax: number;
  /** Chips of a new account. */
  startingChips: number;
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
  emptyRoomSec: 30,
  reactGapSec: 3,
  reactWindowSec: 10,
  reactMax: 3,
  startingChips: 1000,
};

/** local.yml `runtime.env` names of the live settings it may preset. */
var TUNING_ENV: {[name: string]: string} = {
  BC_SEARCH_SEC: 'searchSec',
  BC_BOT_DELAY_SCALE: 'botDelayScale',
  BC_REVEAL_SEC: 'revealSec',
};

/** Seats of a public table: the requested size if allowed, the mode default if none (or 0) was sent, 0 if not allowed. */
function publicSizeFor(mode: string, size: any): number {
  if (!size) return CONFIG.defaultSeats[mode] || CONFIG.publicSizes[0];
  var seats = Number(size);
  return CONFIG.publicSizes.indexOf(seats) >= 0 ? seats : 0;
}

/** Bot names look like players' names: bots are not marked at public tables (concept/formats.md). */
var BOT_NAMES = ['Ира', 'Макс', 'Маша', 'Глеб', 'Лена', 'Саша', 'Ника', 'Олег', 'Яна', 'Вера',
  'Тимур', 'Аня', 'Боря', 'Зоя', 'Кирилл', 'Лиза', 'Миша', 'Нина', 'Паша', 'Рита'];
/** Avatar ids known to the client (src/ui/components/avatar). */
var AVATAR_COUNT = 10;

/** Levels, prestige and seasons (concept/economy.md; formulas in progress.ts). */
var PROGRESS = {
  /** Season 1 starts on 21.12.2026 00:00 Moscow time; seasons follow each other without a gap. */
  firstSeasonMs: Date.UTC(2026, 11, 20, 21),
  seasonDays: 42,
  /** Experience: a game played to the end, places 1..3, a liar caught (counted up to the max per game). */
  xpFinish: 30,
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
  prestige: {4: [8, 3], 6: [10, 5, 2]} as {[seats: number]: number[]},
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
var COLLECTION = 'bluff';
var ROOM_CODES = 'room_codes';
var ROOM_CODE_ALPHABET = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
var ROOM_CODE_LENGTH = 6;
var MATCH_MODULE = 'bluff_table';
/** Owner of global storage (room codes, reports). */
var SYSTEM_USER = '00000000-0000-0000-0000-000000000000';
/** Storage object (owner SYSTEM_USER) with the live settings that differ from their defaults. */
var TUNING_COLLECTION = 'server_config';
var TUNING_KEY = 'tuning';
