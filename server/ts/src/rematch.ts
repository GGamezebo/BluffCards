// «Реванш»: the people of a finished free public quick game gather for one more, together. The old table only
// collects the votes; the game itself is a new match with seats kept for those who agreed, so the result, the
// held prizes and the respect of the old one stay as they were for everybody else.

interface Rematch {
  /** idle = offered · open = votes are gathered · started = the new match exists · closed. Never goes back. */
  phase: string;
  /** Who may vote: people who played this game to its end themselves. */
  players: string[];
  /** In the order they agreed. After `started`: who was carried over. */
  votes: string[];
  /** Tick of the common deadline. */
  due: number;
  /** The new match. */
  match: string;
  /** Waited to the end alone: told once that nobody came. */
  missed: string[];
}

function newRematch(state: TableState): Rematch | null {
  if (state.kind !== 'public' || state.mode !== 'quick' || state.fee !== 0 || !(state.cfg.rematchSec > 0)) return null;
  var players = state.seats.filter(function (s) { return s.human && !s.left && !s.forfeit && !s.away; }).map(function (s) { return s.id; });
  return {phase: 'idle', players: players, votes: [], due: 0, match: '', missed: []};
}

/** Who can still say yes or no: in the right to vote and at the table now. */
function rematchCandidates(state: TableState): string[] {
  var r = state.rematch;
  if (!r) return [];
  return state.seats.filter(function (s) {
    return s.human && !s.left && s.presence !== null && (r as Rematch).players.indexOf(s.id) >= 0;
  }).map(function (s) { return s.id; });
}

function rematchTimeLeft(state: TableState): number {
  return state.phaseDue - state.tick;
}

function mayOpenRematch(state: TableState): boolean {
  return rematchTimeLeft(state) >= secTicks(CONFIG.rematchMinLeftSec) && rematchCandidates(state).length >= 2;
}

/** The gathering as the player of `seat` may know it: only who agreed, never how many people there are, who said
 *  no or who is a bot. */
function rematchFor(state: TableState, seat: number): any {
  var none = {game: state.gameId, state: 'none'};
  var r = state.rematch;
  if (state.phase !== 'finished' || !r || seat < 0) return none;
  var id = state.seats[seat].id;
  if (r.players.indexOf(id) < 0 || !state.seats[seat].human) return none;
  if (r.phase === 'idle') return mayOpenRematch(state) ? {game: state.gameId, state: 'offer'} : none;
  var mine = r.votes.indexOf(id) >= 0;
  var seats = r.votes.map(function (v) { return seatOfUser(state, v); });
  if (r.phase === 'started' && mine) return {game: state.gameId, state: 'started', match: r.match, voted: true, seats: seats};
  if (r.phase === 'open') {
    return {
      game: state.gameId, state: 'open', voted: mine, seats: seats, total: state.cfg.rematchSec,
      left: Math.max(0, r.due - state.tick) / CONFIG.tickRate,
    };
  }
  return {game: state.gameId, state: 'closed', missed: r.missed.indexOf(id) >= 0 || undefined};
}

/** A message of its own, not a new view: nothing on the result screen has to be drawn again. */
function sendRematch(state: TableState, dispatcher: nkruntime.MatchDispatcher, actor = -1, request?: number): void {
  if (!state.rematch) return;
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    if (!s.human || s.presence === null || state.rematch.players.indexOf(s.id) < 0) continue;
    var info = rematchFor(state, i);
    if (i === actor && typeof request === 'number') info.ack = request;
    dispatcher.broadcastMessage(OP_REMATCH_STATE, JSON.stringify(info), [s.presence]);
  }
}

/** The account plays at another living table right now (a second device): it cannot be carried to a third. */
function playsElsewhere(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, matchId: string): boolean {
  try {
    var active = activeMatchOf(nk, userId);
    return active !== '' && active !== matchId && nk.matchGet(active) !== null;
  } catch (e) {
    logger.warn('rematch active_read_failed user=%s error=%s', userId, String(e));
    return true; // Not known: rather no rematch than two games at once.
  }
}

/** OP_REMATCH {game, on}: the own vote, given or taken back. */
function voteRematch(state: TableState, seat: number, sender: nkruntime.Presence, data: any, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var r = state.rematch;
  var s = seat >= 0 ? state.seats[seat] : null;
  // Only the session that holds the seat now: an older device of the same account speaks for nobody.
  if (state.phase !== 'finished' || !r || !s || !data || data.game !== state.gameId || typeof data.on !== 'boolean'
    || !s.presence || s.presence.sessionId !== sender.sessionId || r.players.indexOf(s.id) < 0) {
    return sendError(dispatcher, sender, 'rematch_closed');
  }
  var at = r.votes.indexOf(s.id);
  var gathering = r.phase === 'open' && state.tick < r.due;
  if (data.on && at < 0 && (gathering || (r.phase === 'idle' && mayOpenRematch(state)))) {
    if (playsElsewhere(nk, logger, s.id, ctx.matchId as string)) return sendError(dispatcher, sender, 'rematch_closed');
    if (r.phase === 'idle') {
      r.phase = 'open';
      r.due = state.tick + Math.min(secTicks(state.cfg.rematchSec), rematchTimeLeft(state));
      logger.info('rematch open match=%s game=%s seat=%d ticks=%d', ctx.matchId, state.gameId, seat, r.due - state.tick);
    }
    r.votes.push(s.id);
    logger.info('rematch vote match=%s seat=%d votes=%d', ctx.matchId, seat, r.votes.length);
    sendRematch(state, dispatcher);
  } else if (!data.on && at >= 0 && gathering) {
    logger.info('rematch cancel match=%s seat=%d', ctx.matchId, seat);
    dropRematchVote(state, s.id);
    sendRematch(state, dispatcher, seat, data.request);
  } else {
    // A repeat, or too late: the answer is how things stand (for who was carried over, the new match).
    var answer = rematchFor(state, seat);
    if (!data.on && typeof data.request === 'number') answer.ack = data.request;
    dispatcher.broadcastMessage(OP_REMATCH_STATE, JSON.stringify(answer), [sender]);
  }
}

/** The vote of who left, lost the connection or came back as a new session. Nothing brings it back but a new tap. */
function dropRematchVote(state: TableState, userId: string): void {
  var r = state.rematch;
  if (!r || r.phase !== 'open') return;
  r.votes = r.votes.filter(function (v) { return v !== userId; });
  if (r.votes.length === 0) r.phase = 'closed';
}

function closeRematch(state: TableState, reason: string, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var r = state.rematch as Rematch;
  r.phase = 'closed';
  r.missed = r.votes;
  r.votes = [];
  logger.info('rematch closed match=%s reason=%s waited=%d', ctx.matchId, reason, r.missed.length);
  sendRematch(state, dispatcher);
}

/** Every tick of a finished table, after the messages: starts, waits or gives up. */
function stepRematch(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var r = state.rematch;
  if (!r || state.phase !== 'finished') return;
  if (r.phase === 'idle' && rematchTimeLeft(state) < secTicks(CONFIG.rematchMinLeftSec)) closeRematch(state, 'table_closing', logger, dispatcher, ctx);
  if (r.phase !== 'open') return;
  var here = rematchCandidates(state);
  if (here.length < 2) return closeRematch(state, 'alone', logger, dispatcher, ctx);
  if (state.tick < r.due && r.votes.length < here.length) return;
  if (r.votes.length < 2) return closeRematch(state, 'timeout', logger, dispatcher, ctx);
  startRematch(state, r, nk, logger, dispatcher, ctx);
}

/** One new match for all who agreed. `started` is final: a repeat can only learn its id. */
function startRematch(state: TableState, r: Rematch, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  if (r.votes.some(function (id) { return playsElsewhere(nk, logger, id, ctx.matchId as string); })) {
    return closeRematch(state, 'plays_elsewhere', logger, dispatcher, ctx);
  }
  try {
    r.match = nk.matchCreate(MATCH_MODULE, {kind: 'public', mode: state.mode, size: state.size, fee: 0, rematch: JSON.stringify(r.votes)});
  } catch (e) {
    logger.warn('rematch create_failed match=%s error=%s', ctx.matchId, String(e));
    return closeRematch(state, 'create_failed', logger, dispatcher, ctx);
  }
  r.phase = 'started';
  r.votes.forEach(function (id) {
    try {
      setActiveMatch(nk, id, r.match); // Who loses the connection right now comes back to this game.
    } catch (e) {
      logger.warn('rematch active_failed match=%s user=%s error=%s', r.match, id, String(e));
    }
  });
  logger.info('rematch start match=%s next=%s size=%d votes=%d', ctx.matchId, r.match, state.size, r.votes.length);
  sendRematch(state, dispatcher);
}

// ---------------------------------------------------------------- the new table

/** Users a new match keeps its seats for; [] = an ordinary table. */
function reservedUsers(params: {[key: string]: any}): string[] {
  if (!params.rematch) return [];
  var ids = JSON.parse(String(params.rematch));
  return Array.isArray(ids) ? ids.map(String) : [];
}

function everybodyCame(state: TableState): boolean {
  return connectedHumans(state).length >= 2 && state.seats.every(function (s) { return !s.human || s.presence !== null; });
}
