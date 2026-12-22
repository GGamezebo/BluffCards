// Player progress in Nakama: the stored totals, the three club leaderboards and RPC bc_leaders.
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

/** Adds a finished game to the player's totals; prestige also goes to the leaderboards. */
function awardProgress(nk: nkruntime.Nakama, logger: nkruntime.Logger, seat: {id: string; name: string; avatar: number}, xp: number, prestige: number, matchId: string): void {
  var season = seasonAt(Date.now()).number;
  var total: Progress | null = null;
  var error = '';
  for (var attempt = 0; attempt < PROGRESS.writeAttempts && !total; attempt++) {
    var obj = readObject(nk, seat.id, PROGRESS_KEY);
    var next = progressFrom(obj ? obj.value : null, season);
    next.xp += xp;
    next.prestige += prestige;
    next.seasonPrestige += prestige;
    try {
      writeObject(nk, seat.id, PROGRESS_KEY, next, obj ? obj.version : '*');
      total = next;
    } catch (e) {
      error = String(e); // Version conflict: retry with the fresh object.
    }
  }
  if (!total) {
    logger.error('progress award_failed match=%s user=%s xp=%d prestige=%d error=%s', matchId, seat.id, xp, prestige, error);
    return;
  }
  logger.info('progress award match=%s user=%s xp=%d prestige=%d total_xp=%d total_prestige=%d season=%d season_prestige=%d level=%d',
    matchId, seat.id, xp, prestige, total.xp, total.prestige, season, total.seasonPrestige, levelOf(total.xp, total.prestige).level);
  if (prestige <= 0) return;
  createBoard(nk, seasonBoardId(season));
  nk.leaderboardRecordWrite(seasonBoardId(season), seat.id, seat.name, total.seasonPrestige, 0, {avatar: seat.avatar}, nkruntime.OverrideOperator.BEST);
  nk.leaderboardRecordWrite(LEADERBOARD_PRESTIGE, seat.id, seat.name, total.prestige, 0, {avatar: seat.avatar}, nkruntime.OverrideOperator.BEST);
}

/** Every record of a deleted account, past seasons included. */
function deleteLeaderRecords(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): void {
  var boards = [LEADERBOARD_CHIPS, LEADERBOARD_PRESTIGE];
  for (var s = seasonAt(Date.now()).number; s >= 1; s--) boards.push(seasonBoardId(s));
  for (var i = 0; i < boards.length; i++) {
    try {
      nk.leaderboardRecordDelete(boards[i], userId);
    } catch (e) {
      logger.debug('leaders delete_skipped board=%s user=%s error=%s', boards[i], userId, String(e));
    }
  }
}

/** Records → rows. Record usernames and avatars are snapshots; names come from the accounts (renames). */
function leaderRows(nk: nkruntime.Nakama, records: nkruntime.LeaderboardRecord[], userId: string): LeaderRow[] {
  var names: {[id: string]: string} = {};
  if (records.length > 0) {
    var users = nk.usersGetId(records.map(function (r) { return r.ownerId; })) || [];
    for (var u = 0; u < users.length; u++) names[users[u].userId] = users[u].displayName || users[u].username;
  }
  return records.map(function (r) {
    return {rank: Number(r.rank), user_id: r.ownerId, name: names[r.ownerId] || r.username || '', score: Number(r.score),
      avatar: Number((r.metadata || {}).avatar || 0), me: r.ownerId === userId};
  });
}

/** Payload {board: season | hall | rich, scope: all | friends}; no board = rich (older clients).
 *  Answer: rows (the top, or every friend), near (the player and the neighbours, when below the
 *  top), me, goal {place, need}, season {number, ends_in_sec}. */
var rpcLeaders: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var req = parse(payload);
  var scope = req.scope === 'friends' ? 'friends' : 'all';
  var board = req.board === 'season' || req.board === 'hall' ? req.board : 'rich';
  var now = Date.now();
  var season = seasonAt(now);
  var boardId = LEADERBOARD_CHIPS;
  if (board === 'hall') boardId = LEADERBOARD_PRESTIGE;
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
  return ok({
    board: board, scope: scope, rows: rows, near: near, me: mine, goal: nextGoal(near.length > 0 ? near : rows, mine),
    season: {number: season.number, ends_in_sec: Math.max(0, Math.ceil((season.endsAt - now) / 1000))},
  });
};
