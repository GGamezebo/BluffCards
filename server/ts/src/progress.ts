// Player progress (concept/economy.md): seasons, club prestige, experience and levels.
// Pure formulas only, no Nakama calls here: npm test runs this file in node. Numbers: PROGRESS in
// config.ts; storage, leaderboards and the RPC: leaders.ts.

interface Season {
  /** 1 for the first season. */
  number: number;
  /** Epoch milliseconds. */
  endsAt: number;
}

/** The season running at this moment (before the first one starts: season 1). */
function seasonAt(nowMs: number): Season {
  var length = PROGRESS.seasonDays * 86400000;
  var index = Math.max(0, Math.floor((nowMs - PROGRESS.firstSeasonMs) / length));
  return {number: index + 1, endsAt: PROGRESS.firstSeasonMs + (index + 1) * length};
}

/** What one player has earned; stored per player, only server code writes it. */
interface Progress {
  xp: number;
  /** Lifetime prestige: only grows, never spent. */
  prestige: number;
  /** Season the seasonal prestige belongs to. */
  season: number;
  seasonPrestige: number;
}

/** Stored progress as of a season: prestige of an older season does not count any more. */
function progressFrom(value: any, season: number): Progress {
  var v = value || {};
  return {
    xp: Number(v.xp || 0),
    prestige: Number(v.prestige || 0),
    season: season,
    seasonPrestige: Number(v.season || 0) === season ? Number(v.seasonPrestige || 0) : 0,
  };
}

/** Experience from `level` to the next one. */
function xpToNext(level: number): number {
  return PROGRESS.levelBaseXp + PROGRESS.levelStepXp * (Math.min(level, PROGRESS.levelFlatFrom) - 1);
}

interface LevelInfo {
  level: number;
  /** Experience inside the level and what the next one costs (0 at the last level). It may stay
   *  full while the next level waits for prestige. */
  xp: number;
  xpNeed: number;
  /** Lifetime prestige the next level asks for, 0 when none. */
  prestigeNeed: number;
}

/** Last levels ask for lifetime prestige on top of the experience (it is not spent). */
function prestigeForLevel(level: number): number {
  return PROGRESS.levelPrestige[level - (PROGRESS.maxLevel - PROGRESS.levelPrestige.length) - 1] || 0;
}

function levelOf(xp: number, prestige: number): LevelInfo {
  var level = 1;
  var rest = xp;
  while (level < PROGRESS.maxLevel && rest >= xpToNext(level) && prestige >= prestigeForLevel(level + 1)) {
    rest -= xpToNext(level);
    level++;
  }
  if (level >= PROGRESS.maxLevel) return {level: level, xp: 0, xpNeed: 0, prestigeNeed: 0};
  return {level: level, xp: Math.min(rest, xpToNext(level)), xpNeed: xpToNext(level), prestigeNeed: prestigeForLevel(level + 1)};
}

/** Experience of a seat for a finished game: played to the end, place (not for the last one),
 *  liars caught by the player's own checks. */
function xpForGame(placements: number[][], seat: number, caught: number): number {
  var xp = PROGRESS.xpFinish + Math.min(caught, PROGRESS.xpCaughtMax) * PROGRESS.xpCaught;
  var last = placements.length > 1 && placements[placements.length - 1].indexOf(seat) >= 0;
  var place = placeOf(placements, seat);
  if (!last && place > 0) xp += PROGRESS.xpPlaces[place - 1] || 0;
  return xp;
}

/** Prestige per seat: prize places of the paid club only. Tied players share the points of the
 *  places they occupy; the entry fee is a small multiplier. */
function prestigeFor(placements: number[][], kind: string, fee: number, seats: number): {[seat: number]: number} {
  var points: {[seat: number]: number} = {};
  var table = PROGRESS.prestige[seats] || [];
  var scale = kind === 'public' ? PROGRESS.prestigeFee[fee] || 0 : 0;
  var start = 0;
  for (var g = 0; g < placements.length; g++) {
    var group = placements[g];
    var pool = 0;
    for (var k = 0; k < group.length; k++) pool += table[start + k] || 0;
    for (var m = 0; m < group.length; m++) points[group[m]] = Math.round(pool * scale / group.length);
    start += group.length;
  }
  return points;
}

interface LeaderRow {
  rank: number;
  user_id: string;
  name: string;
  avatar: number;
  score: number;
  me: boolean;
}

/** What the player lacks to pass the one right above: {place, need}; null at the top or off the table. */
function nextGoal(rows: LeaderRow[], mine: LeaderRow | null): {place: number; need: number} | null {
  if (!mine || mine.rank <= 1) return null;
  for (var i = 0; i < rows.length; i++) {
    if (rows[i].rank === mine.rank - 1) return {place: rows[i].rank, need: Math.max(1, rows[i].score - mine.score + 1)};
  }
  return null;
}
