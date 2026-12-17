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
}

/** The list with this game added or replaced (same id), newest first, at most `keep` long. */
function putGame(list: GameRecord[], record: GameRecord, keep: number): GameRecord[] {
  return [record].concat(list.filter(function (g) { return g.id !== record.id; }))
    .sort(function (a, b) { return b.started - a.started; })
    .slice(0, keep);
}
