// «Игры»: the record of a game every player keeps (the last CONFIG.gamesKept ones). Pure data, no
// Nakama calls: npm test runs this file in node. Written by match.ts at the start and at the end of
// a game, read by RPC bc_games. Bots are not marked here either (concept/formats.md).

interface GamePlayer {
  name: string;
  avatar: number;
  /** 1-based, shared by tied players; 0 while the game runs. */
  place: number;
  /** Minuses of a quick game; -1 in a series, where they change every deal. */
  minus: number;
  me: boolean;
  /** Left with cards in hand / surrendered: no prize. */
  forfeit: boolean;
  /** Chips the place brought (0 while running, after a forfeit, at free tables); a bot shows the
   *  prize of its place too, so bots still look like players. Missing in records before 2026-12-17. */
  coins: number;
  /** Seat at the table: the list is sorted by place, `extra.moment` names seats. Missing in old records. */
  seat?: number;
  card?: {cups?: {[fee: string]: number}; level?: number; title?: string; respect: number};
  /** «Бонусы мастерства» already inside `coins` (place prize = coins − their sum), with the chips really
   *  given. Only in a finished game; missing = none, or a record from before the bonuses. */
  awards?: AwardItem[];
}

/** What the result shows beyond places and chips; every part is optional. */
interface ResultExtra {
  moment?: MatchMoment;
  /** Numbers of the owner only. */
  personalStats?: PersonalStats;
  /** What the game gave to the owner's «Контракты дня»; missing = none, or not counted yet (bc_games adds it). */
  contracts?: ContractShot;
  /** Experience and prestige the game gave to the owner, in any mode; missing = none, or not known to be saved. */
  progress?: ProgressShot;
}

interface GameRecord {
  id: string;
  match: string;
  kind: string;
  mode: string;
  size: number;
  fee: number;
  /** Unix ms; `ended` 0 = still running. */
  started: number;
  ended: number;
  place: number;
  coins: number;
  forfeit: boolean;
  /** Best place first once the game is over, else in seat order. */
  players: GamePlayer[];
  /** Server-only targets in seat order. Never include this field in bc_games. */
  contacts?: string[];
  /** Only in a finished game: written before the end it would give hidden cards away. */
  extra?: ResultExtra;
  /** false = the owner has not opened this result yet. Missing (running or old games) = nothing to see. */
  seen?: boolean;
}

/** The list with this game added or replaced (same id), newest first, at most `keep` long. */
function putGame(list: GameRecord[], record: GameRecord, keep: number): GameRecord[] {
  return [record].concat(list.filter(function (g) { return g.id !== record.id; }))
    .sort(function (a, b) { return b.started - a.started; })
    .slice(0, keep);
}

/** Finished games whose result the player has not opened yet. */
function unseenGames(list: GameRecord[]): number {
  return list.filter(function (g) { return g.ended > 0 && g.seen === false; }).length;
}
