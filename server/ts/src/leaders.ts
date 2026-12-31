// Player progress in Nakama: the stored totals, the club leaderboards and RPC bc_leaders.
// Formulas: progress.ts. Boards: `prestige_s<N>` (one per season), `prestige_all`, `chips`.
// Prestige records hold the player's running total (BEST), so a missed write heals with the next one.

function seasonBoardId(season: number): string {
  return LEADERBOARD_SEASON + season;
}

function createBoard(nk: nkruntime.Nakama, id: string): void {
  nk.leaderboardCreate(id, true, nkruntime.SortOrder.DESCENDING, nkruntime.Operator.SET, null, {}, true);
}

/** Boards that live through a server start; the season board also appears on its first use
 *  (a season may start while the server runs; creating an existing board does nothing). */
function ensureBoards(nk: nkruntime.Nakama): void {
  createBoard(nk, LEADERBOARD_CHIPS);
  createBoard(nk, LEADERBOARD_PRESTIGE);
  createBoard(nk, seasonBoardId(seasonAt(Date.now()).number));
}

function readProgress(nk: nkruntime.Nakama, userId: string): Progress {
  var obj = readObject(nk, userId, PROGRESS_KEY);
  return progressFrom(obj ? obj.value : null, seasonAt(Date.now()).number);
}

function playerClubPercent(nk: nkruntime.Nakama, userId: string): number {
  var progress = readProgress(nk, userId);
  return clubPercent(levelOf(progress.xp, progress.prestige).level);
}

/** What a player owns (`items`) and which of it no client has shown yet (`unseen`, keys of rewardKey). */
interface RewardsBox {
  items: LevelReward[];
  unseen: string[];
  defaultTitle: string;
}

function rewardKey(item: {kind: string; id: string}): string {
  return item.kind + ':' + item.id;
}

/** The stored object → box. An inventory from before `unseen` existed is known to its owner: nothing is announced again. */
function rewardsBox(value: any): RewardsBox {
  var v = value || {};
  // Freeze the legacy title before granting anything. Viewing a reward never equips it.
  var items: LevelReward[] = (v.items || []).slice();
  var unseen: string[] = (v.unseen || []).slice();
  var previous = items.filter(function (item) { return unseen.indexOf(rewardKey(item)) < 0; });
  return {items: items, unseen: unseen, defaultTitle: typeof v.defaultTitle === 'string' ? v.defaultTitle : eldestTitle(previous)};
}

/** Reconcile permanent items on profile refresh, including releases that add earlier rewards.
 * Save the original grant level so retiring or moving a definition never revokes ownership.
 * A new item and its «not shown yet» are one write; showing it is confirmed by markRewardsSeen. null = not readable now. */
function grantRewards(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, level: number): RewardsBox | null {
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    try {
      var obj = readObject(nk, userId, LEVEL_ITEMS_KEY);
      var box = rewardsBox(obj && obj.value);
      var before = box.items.length;
      var known: {[key: string]: boolean} = {};
      box.items.forEach(function (item) { known[rewardKey(item)] = true; });
      LEVEL_REWARDS.forEach(function (item) {
        var id = rewardKey(item);
        if (isCounted(item) || known[id] || !item.kind || !item.id || item.level < 1 || item.level > level || item.level % 1 !== 0) return;
        known[id] = true;
        box.items.push(item);
        box.unseen.push(id);
      });
      if (box.items.length !== before) {
        writeObject(nk, userId, LEVEL_ITEMS_KEY, box, obj ? obj.version : '*');
        logger.info('progress items_granted user=%s count=%d unseen=%d', userId, box.items.length - before, box.unseen.length);
      }
      return box;
    } catch (e) {
      if (attempt + 1 === PROGRESS.writeAttempts) logger.error('progress items_failed user=%s error=%s', userId, String(e));
    }
  }
  return null;
}

function levelRewards(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, level: number): LevelReward[] | null {
  var box = grantRewards(nk, logger, userId, level);
  return box && box.items;
}

/** These items were on the player's screen. Only the named ones leave `unseen`: what another device or a later
 *  release granted meanwhile keeps waiting. A repeat changes nothing. Returns what still waits, null = not saved. */
function markRewardsSeen(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, keys: string[]): string[] | null {
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    try {
      var obj = readObject(nk, userId, LEVEL_ITEMS_KEY);
      if (!obj) return [];
      var box = rewardsBox(obj.value);
      var left = box.unseen.filter(function (key) { return keys.indexOf(key) < 0; });
      if (left.length === box.unseen.length) return left;
      box.unseen = left;
      writeObject(nk, userId, LEVEL_ITEMS_KEY, box, obj.version);
      return left;
    } catch (e) {
      if (attempt + 1 === PROGRESS.writeAttempts) logger.error('progress seen_failed user=%s error=%s', userId, String(e));
    }
  }
  return null;
}

/** The eldest title among these items, '' when there is none. */
function eldestTitle(items: LevelReward[]): string {
  var best: LevelReward | null = null;
  items.forEach(function (item) { if (item.kind === 'title' && (!best || item.level > best.level)) best = item; });
  return best ? (best as LevelReward).id : '';
}

/** The explicit choice wins, including an intentionally empty title. */
function shownTitle(profile: Profile, box: RewardsBox | null): string {
  return profile.title !== undefined ? profile.title : (box ? box.defaultTitle : '');
}

/** Receipt of a game: the totals right after it and what it gave. No `shot` = written before snapshots
 *  existed; it still means the game is counted. */
interface ProgressReceipt extends Progress {
  shot?: ProgressShot;
}

/** What one try of a game's progress did. `saved` = its receipt exists (written now or before);
 *  `boards` = the prestige boards took its totals (true when it gave no prestige); `shot` as awardProgress. */
interface ProgressOutcome {
  saved: boolean;
  boards: boolean;
  shot: ProgressShot | null;
}

/** Adds a finished game to the player's totals, once per game; prestige also goes to the leaderboards.
 *  Returns what the game gave, taken from the write that was really kept (a repeat returns the same);
 *  null = nothing is known to be written, or an old receipt: tell the player nothing. */
function awardProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, seat: {id: string; name: string; avatar: number}, parts: XpPart[], prestige: number, gameId: string, endedAt: number): ProgressShot | null {
  return applyProgress(nk, logger, seat, parts, prestige, gameId, endedAt).shot;
}

// Signed end timestamps by game id. Late losses can split a previously reported streak.
// Always publish the current season snapshot, including on retries of old receipts.
function publishForm(nk: nkruntime.Nakama, seat: ProgressPlayer, game: string, ended: number, won: boolean, tournamentPoints?: number): void {
  var season = seasonAt(ended).number;
  var key = 'form_s' + season;
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    var obj = readObject(nk, seat.id, key);
    var games: {[id: string]: number} = obj ? obj.value.games : {};
    if (!games[game]) {
      games[game] = won ? ended : -ended;
      try {
        var form = obj ? obj.value : {};
        form.games = games;
        var writes: nkruntime.StorageWriteRequest[] = [{collection: COLLECTION, key: key, userId: seat.id, value: form,
          version: obj ? obj.version : '*', permissionRead: 0, permissionWrite: 0}];
        if (tournamentPoints !== undefined) countTournament(writes, form, seat.id, ended, tournamentPoints);
        // Same versioned transaction as the game marker, including for forfeits and retries.
        if (seat.comparisons && seat.comparisons.length) writes.push(skillWrite(nk, seat.id, seat.comparisons));
        nk.storageWrite(writes);
      } catch (e) {
        if (attempt + 1 === PROGRESS.writeAttempts) throw e;
        continue;
      }
    }
    var ids = Object.keys(games).sort(function (a, b) {
      return Math.abs(games[a]) - Math.abs(games[b]) || (a < b ? -1 : a === b ? 0 : 1);
    });
    var wins = 0, run = 0, best = 0;
    ids.forEach(function (id) {
      if (games[id] > 0) { wins++; run++; } else run = 0;
      best = Math.max(best, run);
    });
    if (best) {
      createBoard(nk, 'streak_s' + season);
      nk.leaderboardRecordWrite('streak_s' + season, seat.id, seat.name, best, 0, {avatar: seat.avatar});
    }
    if (ids.length >= PROGRESS.masteryGames) {
      createBoard(nk, 'mastery_s' + season);
      nk.leaderboardRecordWrite('mastery_s' + season, seat.id, seat.name, Math.round(10000 * wins / ids.length), 0, {avatar: seat.avatar});
    }
    // A concurrent writer might have published before our older write.
    var latest = readObject(nk, seat.id, key);
    if (latest && Object.keys(latest.value.games).length === ids.length) return;
  }
  throw new Error('form_write_conflict');
}

function applyProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, seat: ProgressPlayer, parts: XpPart[], prestige: number, gameId: string, endedAt: number, won?: boolean, tournament?: boolean, cupFee?: number): ProgressOutcome {
  var result: ProgressOutcome = parts.length || prestige || won === undefined
    ? applyTotals(nk, logger, seat, parts, prestige, gameId, endedAt, won ? cupFee : undefined, won !== undefined)
    : {saved: true, boards: true, shot: null};
  if (won !== undefined) {
    try { publishForm(nk, seat, gameId, endedAt, won, tournament ? prestige : undefined); }
    catch (e) {
      result.boards = false;
      logger.error('form failed game=%s user=%s error=%s', gameId, seat.id, String(e));
    }
  }
  return result;
}

function cupRank(nk: nkruntime.Nakama, season: number, id: string): number {
  try {
    var mine = nk.leaderboardRecordsList(seasonBoardId(season), [id], 1).ownerRecords || [];
    return mine.length ? Number(mine[0].rank) : 0;
  } catch (_) { return 0; }
}

function applyTotals(nk: nkruntime.Nakama, logger: nkruntime.Logger, seat: {id: string; name: string; avatar: number}, parts: XpPart[], prestige: number, gameId: string, endedAt: number, cupFee?: number, publicGame: boolean = false): ProgressOutcome {
  var xp = xpSum(parts);
  // Always the season the game ended in: a receipt of a late game names the newer season of the totals.
  var season = seasonAt(endedAt).number;
  var receipt = {collection: PROGRESS_RECEIPTS, key: gameId, userId: seat.id};
  var total: ProgressReceipt | null = null;
  var repeat = false;
  var error = '';
  // One read more than writes: the answer of the last write may be lost too.
  for (var attempt = 0; attempt <= PROGRESS.writeAttempts && !total; attempt++) {
    try {
      // Room ids are reused. A receipt per game also covers a lost write acknowledgement.
      var saved = nk.storageRead([receipt]);
      if (saved.length) {
        total = saved[0].value as ProgressReceipt;
        repeat = true;
        break;
      }
      if (attempt === PROGRESS.writeAttempts) break;
      var obj = readObject(nk, seat.id, PROGRESS_KEY);
      var inSeason = Math.max(season, Number(obj && obj.value.season || 0));
      var before = progressFrom(obj ? obj.value : null, inSeason);
      var next = progressFrom(before, inSeason);
      if (cupFee !== undefined && next.cups) {
        var key = String(cupFee);
        next.cups[key] = (next.cups[key] || 0) + 1;
      }
      next.xp += xp;
      next.prestige += prestige;
      if (next.season === season) next.seasonPrestige += prestige;
      var kept: ProgressReceipt = {
        xp: next.xp, prestige: next.prestige, season: next.season, seasonPrestige: next.seasonPrestige,
        shot: progressShot(before, next, parts),
      };
      nk.storageWrite(passWrites(nk, seat.id, endedAt, publicGame && xp > 0 ? 1 : 0).concat([
        {collection: COLLECTION, key: PROGRESS_KEY, userId: seat.id, value: next,
          version: obj ? obj.version : '*', permissionRead: 1, permissionWrite: 0},
        {collection: receipt.collection, key: gameId, userId: seat.id, value: kept,
          version: '*', permissionRead: 0, permissionWrite: 0},
      ]));
      total = kept;
    } catch (e) {
      error = String(e); // Version conflict: retry with the fresh object.
    }
  }
  if (!total) {
    logger.error('progress award_failed game=%s user=%s xp=%d prestige=%d error=%s', gameId, seat.id, xp, prestige, error);
    return {saved: false, boards: false, shot: null};
  }
  logger.info('progress award game=%s user=%s xp=%d prestige=%d total_xp=%d total_prestige=%d season=%d season_prestige=%d level=%d repeat=%s',
    gameId, seat.id, xp, prestige, total.xp, total.prestige, season, total.seasonPrestige, levelOf(total.xp, total.prestige).level, String(repeat));
  var boards = true;
  if (prestige > 0) {
    // Committed: a board that fails must not hide what was earned; the caller tries the game again.
    try {
      var prior = !repeat ? cupRank(nk, season, seat.id) : 0;
      writePrestigeRecords(nk, seat, total, season);
      if (!repeat && total.shot) {
        var current = cupRank(nk, season, seat.id);
        if (current > 0) {
          total.shot.rankBefore = prior;
          total.shot.rankAfter = current;
        }
      }
    } catch (e) {
      boards = false;
      logger.error('progress board_failed game=%s user=%s error=%s', gameId, seat.id, String(e));
    }
  }
  return {saved: true, boards: boards, shot: total.shot || null};
}

/** A game the table could not finish (totals or boards): kept for settlePendingProgress. False = storage refused it. */
function parkProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, seat: ProgressPlayer, gameId: string, parts: XpPart[], prestige: number, ended: number, won?: boolean, tournament?: boolean, cupFee?: number): boolean {
  try {
    nk.storageWrite([{collection: PROGRESS_PENDING, key: gameId, userId: seat.id, permissionRead: 0, permissionWrite: 0,
      value: {seat: {id: seat.id, name: seat.name, avatar: seat.avatar, comparisons: seat.comparisons}, parts: parts, prestige: prestige, ended: ended, won: won, tournament: tournament, cupFee: cupFee}}]);
    return true;
  } catch (e) {
    logger.error('progress park_failed game=%s user=%s error=%s', gameId, seat.id, String(e));
    return false;
  }
}

function dropParkedProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, gameId: string): void {
  try {
    nk.storageDelete([{collection: PROGRESS_PENDING, key: gameId, userId: userId}]);
  } catch (e) {
    logger.warn('progress unpark_failed game=%s user=%s error=%s', gameId, userId, String(e));
  }
}

/** Finish the games kept by parkProgress with what each one kept (reasons, prestige, end): the season and
 *  the amounts are the game's, never recounted. Only the owner's own. Never throws. */
function settlePendingProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): void {
  var objects: nkruntime.StorageObject[] = [];
  try {
    objects = nk.storageList(userId, PROGRESS_PENDING, 100, '').objects || [];
  } catch (e) {
    logger.error('progress pending_read_failed user=%s error=%s', userId, String(e));
  }
  for (var i = 0; i < objects.length; i++) {
    var value = objects[i].value || {};
    if (!value.ended || !value.parts) continue;
    var who = value.seat || {};
    try {
      var done = applyProgress(nk, logger, {id: userId, name: String(who.name || ''), avatar: Number(who.avatar || 0), comparisons: who.comparisons},
        value.parts as XpPart[], Number(value.prestige || 0), objects[i].key, Number(value.ended), value.won, value.tournament, value.cupFee);
      if (!done.saved || !done.boards) continue;
      logger.info('progress pending_done game=%s user=%s', objects[i].key, userId);
      dropParkedProgress(nk, logger, userId, objects[i].key);
    } catch (e) {
      logger.error('progress pending_failed game=%s user=%s error=%s', objects[i].key, userId, String(e));
    }
  }
}

/** «Игры» with what each finished game gave to the level: a record written before its experience was saved
 *  takes the snapshot from the owner's receipt. An old receipt has none: nothing to show. */
function withProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, games: GameRecord[]): GameRecord[] {
  var bare = games.filter(function (g) { return g.ended > 0 && !g.forfeit && !(g.extra && g.extra.progress); });
  if (bare.length === 0) return games;
  try {
    var shots: {[id: string]: ProgressShot} = {};
    nk.storageRead(bare.map(function (g) { return {collection: PROGRESS_RECEIPTS, key: g.id, userId: userId}; }))
      .forEach(function (o) { if (o.value && o.value.shot) shots[o.key] = o.value.shot; });
    bare.forEach(function (g) {
      if (!shots[g.id]) return;
      g.extra = g.extra || {};
      g.extra.progress = shots[g.id];
    });
  } catch (e) {
    logger.warn('progress receipts_read_failed user=%s error=%s', userId, String(e));
  }
  return games;
}

function writePrestigeRecords(nk: nkruntime.Nakama, seat: {id: string; name: string; avatar: number}, total: Progress, season: number): void {
  if (total.season === season) {
    createBoard(nk, seasonBoardId(season));
    nk.leaderboardRecordWrite(seasonBoardId(season), seat.id, seat.name, total.seasonPrestige, 0, {avatar: seat.avatar}, nkruntime.OverrideOperator.BEST);
  }
  nk.leaderboardRecordWrite(LEADERBOARD_PRESTIGE, seat.id, seat.name, total.prestige, 0, {avatar: seat.avatar}, nkruntime.OverrideOperator.BEST);
}

/** Every record of a deleted account, past seasons included. */
function deleteLeaderRecords(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): void {
  var boards = [LEADERBOARD_CHIPS, LEADERBOARD_PRESTIGE];
  for (var s = seasonAt(Date.now()).number; s >= 1; s--) boards.push(seasonBoardId(s), 'streak_s' + s, 'mastery_s' + s);
  for (var i = 0; i < boards.length; i++) {
    try {
      nk.leaderboardRecordDelete(boards[i], userId);
    } catch (e) {
      logger.debug('leaders delete_skipped board=%s user=%s error=%s', boards[i], userId, String(e));
    }
  }
}

/** Records → rows. Record usernames and avatars are snapshots; names come from the accounts, pictures from the
 *  profiles: both may have been changed since. */
function leaderRows(nk: nkruntime.Nakama, records: nkruntime.LeaderboardRecord[], userId: string): LeaderRow[] {
  var names: {[id: string]: string} = {};
  if (records.length > 0) {
    var users = nk.usersGetId(records.map(function (r) { return r.ownerId; })) || [];
    for (var u = 0; u < users.length; u++) names[users[u].userId] = users[u].displayName || users[u].username;
  }
  var avatars: {[id: string]: number} = {};
  if (records.length > 0) {
    try {
      nk.storageRead(records.map(function (r) { return {collection: COLLECTION, key: 'profile', userId: r.ownerId}; })).forEach(function (o) {
        if (o.value.avatar !== undefined) avatars[o.userId as string] = Number(o.value.avatar);
      });
    } catch (e) {
      // The snapshot in the record is good enough.
    }
  }
  return records.map(function (r) {
    return {rank: Number(r.rank), user_id: r.ownerId, name: names[r.ownerId] || r.username || '', score: Number(r.score),
      avatar: avatars[r.ownerId] !== undefined ? avatars[r.ownerId] : Number((r.metadata || {}).avatar || 0), me: r.ownerId === userId};
  });
}

/** Payload {board: season | streak | mastery | hall | rich, scope: all | friends}; no board = rich (older clients).
 *  Answer: rows (the top, or every friend), near (the player and the neighbours, when below the
 *  top), me, goal {place, need}, season {number, ends_in_sec}. */
var rpcLeaders: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var req = parse(payload);
  var scope = req.scope === 'friends' ? 'friends' : 'all';
  var board = req.board === 'season' || req.board === 'hall' || req.board === 'streak' || req.board === 'mastery' ? req.board : 'rich';
  var now = Date.now();
  var season = seasonAt(now);
  var boardId = LEADERBOARD_CHIPS;
  if (board === 'hall') boardId = LEADERBOARD_PRESTIGE;
  var qualification: {games: number; required: number} | undefined;
  if (board === 'streak' || board === 'mastery') {
    settlePendingProgress(nk, logger, userId);
    boardId = board + '_s' + season.number;
    createBoard(nk, boardId);
    if (board === 'mastery') {
      var form = readObject(nk, userId, 'form_s' + season.number);
      qualification = {games: form ? Object.keys(form.value.games).length : 0, required: PROGRESS.masteryGames};
    }
  }
  if (board === 'season') {
    boardId = seasonBoardId(season.number);
    createBoard(nk, boardId);
  }
  var rows: LeaderRow[] = [];
  var near: LeaderRow[] = [];
  var mine: LeaderRow | null = null;
  if (scope === 'all') {
    var list = nk.leaderboardRecordsList(boardId, [userId], PROGRESS.topRowsInside);
    var own = leaderRows(nk, list.ownerRecords || [], userId);
    mine = own.length > 0 ? own[0] : null;
    var inside = mine !== null && mine.rank <= PROGRESS.topRows;
    rows = leaderRows(nk, (list.records || []).slice(0, inside ? PROGRESS.topRowsInside : PROGRESS.topRows), userId);
    if (mine && !inside) {
      try {
        near = leaderRows(nk, nk.leaderboardRecordsHaystack(boardId, userId, PROGRESS.neighbours * 2 + 1, '', 0).records || [], userId);
      } catch (e) {
        logger.error('leaders neighbours_failed board=%s user=%s error=%s', boardId, userId, String(e));
        near = [mine];
      }
    }
  } else {
    var owners = [userId];
    var friends = nk.friendsList(userId, 100, 0).friends || [];
    for (var i = 0; i < friends.length; i++) if (friends[i].user) owners.push((friends[i].user as nkruntime.User).userId);
    rows = leaderRows(nk, nk.leaderboardRecordsList(boardId, owners, 1).ownerRecords || [], userId);
    rows.sort(function (a, b) { return b.score - a.score || a.rank - b.rank; });
    for (var k = 0; k < rows.length; k++) {
      rows[k].rank = k + 1;
      if (rows[k].me) mine = rows[k];
    }
  }
  logger.debug('rpc leaders user=%s board=%s scope=%s rows=%d near=%d', userId, board, scope, rows.length, near.length);
  var prize;
  if (board === 'season') {
    try { prize = seasonForecast(nk, userId, season); }
    catch (e) { logger.warn('season forecast_failed error=%s', String(e)); }
  }
  return ok({
    prize: prize, board: board, scope: scope, qualification: qualification, rows: rows, near: near, me: mine, goal: nextGoal(near.length > 0 ? near : rows, mine),
    season: {number: season.number, ends_in_sec: Math.max(0, Math.ceil((season.endsAt - now) / 1000))},
  });
};
