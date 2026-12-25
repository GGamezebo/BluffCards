// Authoritative table (concept/tech.md «Протокол партии»). One Nakama match = one table:
// public («Быстрая игра» / «На вылет» / клуб профессионалов), a friends room or the lesson.
// Clients send intents only; every client gets its own view (own hand, public data of the rest).

/** Client → server. */
var OP_PLAY = 1;
var OP_CHECK = 2;
var OP_REACT = 3;
var OP_BACK = 4;
var OP_LEAVE = 5;
var OP_CONFIG = 6;
var OP_ADD_BOT = 7;
var OP_START = 8;
var OP_RESPECT = 9;
var OP_AGAIN = 10;
var OP_NEXT = 11;
var OP_REMOVE_BOT = 12;
/** Server → client. */
var OP_VIEW = 100;
var OP_REACTION = 101;
var OP_ERROR = 102;

var REACTION_KINDS: {[kind: string]: number} = {emoji: 8, phrase: 8, 'throw': 5};

interface Seat {
  /** Nakama user id, or a generated id for a bot (bots look like players at public tables). */
  id: string;
  name: string;
  avatar: number;
  /** Seat played by the server: a bot, or a player who left the table. */
  bot: boolean;
  human: boolean;
  /** Went away on purpose: may come back only to watch, and only without forfeit (mayWatch). */
  left: boolean;
  /** Left while still in the game (or surrendered): the place counts, the prize burns. */
  forfeit: boolean;
  style: number;
  presence: nkruntime.Presence | null;
  away: boolean;
  skips: number;
  respect: number;
  paid: number;
  ready: boolean;
  reacts: number[];
  respected: string[];
  /** The player's `completedGames` when they sat down: frozen for this game, so the table keeps one
   *  tone even after the game itself is counted. Humans only; missing (old state) reads as the cap. */
  completed?: number;
}

interface Watcher {
  id: string;
  name: string;
  presence: nkruntime.Presence;
}

interface TableResult {
  standings: {seat: number; minus: number; exit: number}[];
  out: number[];
  placements: number[][];
  prizes: {[seat: number]: number};
  final: boolean;
}

interface TableState {
  kind: string; // public | friends | lesson
  /** Lesson variant: '' = «Три короля» (you check), 'own' = «Мой ход» (you open and declare, the next bot checks), 'transfer' = «Перевод» (you may only transfer your one ace). */
  variant: string;
  story?: boolean;
  /** Number of settled rounds in the scripted endgame. */
  storyStage?: number;
  mode: string; // quick | series
  fee: number;
  size: number;
  timer: number;
  phase: string; // waiting | playing | interlude | finished
  seats: Seat[];
  watchers: Watcher[];
  host: string;
  code: string;
  company: string;
  owner: string;
  searchDeadline: number;
  series: Series | null;
  deal: Deal | null;
  rng: SeedRng;
  seed: number;
  /** The game being played (a friends room plays many) and when it started, unix ms. */
  gameId: string;
  startedAt: number;
  actDue: number;
  turnDeadline: number;
  turnStarted: number;
  revealDue: number;
  phaseDue: number;
  emptySince: number;
  history: any[];
  result: TableResult | null;
  reactQueue: {due: number; seat: number; kind: string; id: number; target: number}[];
  label: string;
  tick: number;
  /** Live settings read when the table was created: a change applies to new tables only. */
  cfg: Tuning;
}

/** Nakama hands the match state back as Go-wrapped data on every call (its arrays are not JS
 *  arrays: concat / sort misbehave). Copy it into plain JS and put the class methods back. */
function rehydrate(raw: TableState): TableState {
  var state = JSON.parse(JSON.stringify(raw)) as TableState;
  Object.setPrototypeOf(state.rng, SeedRng.prototype);
  if (state.deal) Object.setPrototypeOf(state.deal, Deal.prototype);
  if (state.series) Object.setPrototypeOf(state.series, Series.prototype);
  return state;
}

function secTicks(sec: number): number {
  return Math.max(1, Math.round(sec * CONFIG.tickRate));
}

function botDelay(state: TableState, min: number, max: number): number {
  var sec = (min + state.rng.next() * (max - min)) * state.cfg.botDelayScale;
  return Math.max(1, Math.round(sec * CONFIG.tickRate));
}

function humansSeated(state: TableState): Seat[] {
  return state.seats.filter(function (s) { return s.human && !s.left; });
}

function connectedHumans(state: TableState): Seat[] {
  return state.seats.filter(function (s) { return s.human && !s.left && s.presence !== null; });
}

function seatOfUser(state: TableState, userId: string): number {
  for (var i = 0; i < state.seats.length; i++) if (state.seats[i].human && state.seats[i].id === userId) return i;
  return -1;
}

/** Someone sees the table (a player or a watcher), so it keeps a human pace. */
function anyoneAtTable(state: TableState): boolean {
  return connectedHumans(state).length + state.watchers.length > 0;
}

/** A player who left may watch the game only if nothing was left for them there: cards gone or
 *  eliminated fairly. Who quit early or surrendered never comes back to that table. */
function mayWatch(seat: Seat): boolean {
  return seat.left && !seat.forfeit;
}

/** This user is looking at the table now, from their seat or as a watcher. */
function isAtTable(state: TableState, seat: Seat): boolean {
  return seat.presence !== null || state.watchers.some(function (w) { return w.id === seat.id; });
}

/** What leaving costs this seat now. The rule lives here; the client only finds words for it.
 *  free: nothing to lose (cards gone, eliminated, watching) · forfeit: a bot plays the hand out, the
 *  prize burns · surrender: out of the tournament at once, no prize. */
function leaveCost(state: TableState, seat: number): string {
  if (seat < 0 || state.seats[seat].left || state.kind === 'lesson') return 'free';
  if (state.phase !== 'playing' && state.phase !== 'interlude') return 'free';
  if (state.mode === 'series') return (state.series as Series).alive.indexOf(seat) >= 0 ? 'surrender' : 'free';
  var deal = state.deal as Deal;
  return deal.phase !== 'done' && deal.players[deal.indexOfSeat(seat)].exit === 0 ? 'forfeit' : 'free';
}

function updateLabel(state: TableState, dispatcher: nkruntime.MatchDispatcher): void {
  var label = JSON.stringify({
    k: state.kind, m: state.mode, s: state.size, f: state.fee,
    o: state.kind === 'public' && state.phase === 'waiting' && state.seats.length < state.size ? 1 : 0,
    u: humansSeated(state).map(function (s) { return s.id; }),
  });
  if (label !== state.label) {
    state.label = label;
    dispatcher.matchLabelUpdate(label);
  }
}

function newBot(state: TableState, nk: nkruntime.Nakama, fixedName?: string, fixedAvatar?: number): Seat {
  var used = state.seats.map(function (s) { return s.name; });
  var free = BOT_NAMES.filter(function (n) { return used.indexOf(n) < 0; });
  var name = fixedName || (free.length ? free[randInt(state.rng, free.length)] : 'Гость');
  var usedAvatars = state.seats.map(function (s) { return s.avatar; });
  var avatar = fixedAvatar !== undefined ? fixedAvatar : randInt(state.rng, AVATAR_COUNT);
  for (var k = 0; k < AVATAR_COUNT && fixedAvatar === undefined && usedAvatars.indexOf(avatar) >= 0; k++) {
    avatar = (avatar + 1) % AVATAR_COUNT;
  }
  return {
    id: nk.uuidv4(), name: name, avatar: avatar, bot: true, human: false, left: false, forfeit: false,
    style: randInt(state.rng, BOT_STYLES.length), presence: null, away: false, skips: 0,
    respect: 3 + randInt(state.rng, 40), paid: 0, ready: true, reacts: [], respected: [],
  };
}

function humanSeat(nk: nkruntime.Nakama, presence: nkruntime.Presence): Seat {
  var profile = readProfile(nk, presence.userId);
  return {
    id: presence.userId, name: displayNameOf(nk, presence.userId), avatar: profile.avatar, bot: false,
    human: true, left: false, forfeit: false, style: 0, presence: presence, away: false, skips: 0,
    respect: profile.respect, paid: 0, ready: false, reacts: [], respected: [], completed: profile.completedGames,
  };
}

/** `completed_games` of the view: the viewer's own count (frozen at join) at a public quick table,
 *  the cap everywhere else (series, friends, lessons: no newcomer treatment). A watcher gets the
 *  count of their former seat. */
function completedGamesFor(state: TableState, own: number): number {
  var cap = CONFIG.completedGamesCap;
  if (state.kind !== 'public' || state.mode !== 'quick' || own < 0 || !state.seats[own]) return cap;
  var n = state.seats[own].completed;
  return n === undefined ? cap : Math.max(0, Math.min(cap, n));
}

// ---------------------------------------------------------------- views

function dealIndex(state: TableState, seat: number): number {
  return state.deal ? state.deal.indexOfSeat(seat) : -1;
}

function seatOfIndex(state: TableState, index: number): number {
  return state.deal && index >= 0 ? state.deal.players[index].seat : -1;
}

function publicEvent(e: DealEvent, mySeat: number): any {
  var copy: any = {};
  for (var k in e) copy[k] = (e as any)[k];
  if (e.seat !== mySeat || mySeat < 0) delete copy.cards;
  return copy;
}

/** `me` = the seat that plays (-1 for a watcher), `own` = the seat whose result this is (a watcher's
 *  former seat, -1 for a friend who only waits). */
function viewFor(state: TableState, me: number, own: number): any {
  var deal = state.deal;
  var alive = state.series ? state.series.alive : [];
  var seats = state.seats.map(function (s, i) {
    var idx = dealIndex(state, i);
    var p = idx >= 0 && deal ? deal.players[idx] : null;
    return {
      seat: i, id: s.id, name: s.name, avatar: s.avatar,
      // Bots are named only in friends rooms (the host adds them); public bots look like players.
      bot: state.kind !== 'public' && s.bot && !s.human,
      host: state.kind === 'friends' && s.id === state.host,
      connected: !s.human || s.presence !== null,
      away: s.away, left: s.left, respect: s.respect, ready: s.ready,
      alive: state.series ? alive.indexOf(i) >= 0 : true,
      cards: p ? p.hand.length : 0,
      minus: p ? p.minus.slice() : [],
      out: p ? p.exit > 0 : false,
    };
  });
  var d: any = null;
  if (deal) {
    var dead: any[] = [];
    for (var j = 0; j < deal.players.length; j++) {
      for (var m = 0; m < deal.players[j].minus.length; m++) dead.push({rank: deal.players[j].minus[m], seat: deal.players[j].seat});
    }
    var r = deal.reveal;
    var acting = deal.phase === 'open' || deal.phase === 'reply';
    // Automatic moves use their scheduled delay, without the human network grace period.
    var automatic = acting && state.actDue > 0;
    var timed = acting && state.turnDeadline > 0;
    d = {
      phase: deal.phase, deck: deal.deck.length, pile: deal.pile.length, packets: deal.packets.slice(),
      packet: deal.packet.length, claim: deal.rank, actor: seatOfIndex(state, deal.actor),
      last: seatOfIndex(state, deal.last), opener: seatOfIndex(state, deal.opener),
      mandatory: deal.mandatory(), dead: dead, hand_size: deal.handSize, round: deal.rounds,
      reveal: r ? {pick: r.pick, card: r.card, truth: r.truth, loser: seatOfIndex(state, r.loser), checker: seatOfIndex(state, r.checker), rank: r.rank, count: r.count} : null,
      turn_total: automatic ? (state.actDue - state.turnStarted) / CONFIG.tickRate : timed ? state.timer : 0,
      turn_left: automatic ? Math.max(0, state.actDue - state.tick) / CONFIG.tickRate
        : timed ? Math.max(0, (state.turnDeadline - state.tick) / CONFIG.tickRate - state.cfg.turnGraceSec) : 0,
    };
  }
  var hand: number[] = [];
  var mi = dealIndex(state, me);
  if (deal && mi >= 0) hand = deal.players[mi].hand.slice().sort(function (a, b) { return a - b; });
  var res: any = null;
  if (state.result) {
    res = {
      standings: state.result.standings, out: state.result.out, placements: state.result.placements,
      prizes: state.result.prizes, final: state.result.final,
      coins: own >= 0 ? state.result.prizes[own] || 0 : 0,
      place: own >= 0 ? placeOf(state.result.placements, own) : 0,
    };
  }
  return {
    storyCards: state.story && me === 0 && state.deal ? storyCards(state.variant, state.deal) : undefined,
    kind: state.kind, variant: state.variant, story: state.story === true, mode: state.mode, fee: state.fee, size: state.size, timer: state.timer,
    phase: state.phase, code: state.code, company: state.company, me: me, own: own,
    leave: leaveCost(state, me),
    completed_games: completedGamesFor(state, own),
    search_left: state.phase === 'waiting' && state.kind === 'public' && state.searchDeadline > 0
      ? Math.max(0, (state.searchDeadline - state.tick) / CONFIG.tickRate) : 0,
    search_total: state.cfg.searchSec,
    deal_no: state.series ? state.series.dealNo : 0,
    seats: seats, deal: d, hand: hand, history: state.history.slice(-CONFIG.historySize), result: res,
    watchers: state.watchers.map(function (w) { return w.name; }),
    next_left: state.phase === 'interlude' ? Math.max(0, (state.phaseDue - state.tick) / CONFIG.tickRate) : 0,
  };
}

function sendViews(state: TableState, dispatcher: nkruntime.MatchDispatcher, events: DealEvent[]): void {
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    if (!s.human || s.presence === null) continue;
    var mine = events.map(function (e) { return publicEvent(e, i); });
    dispatcher.broadcastMessage(OP_VIEW, JSON.stringify({view: viewFor(state, i, i), events: mine}), [s.presence]);
  }
  if (state.watchers.length === 0) return;
  var pub = events.map(function (e) { return publicEvent(e, -1); });
  for (var k = 0; k < state.watchers.length; k++) {
    var w = state.watchers[k];
    dispatcher.broadcastMessage(OP_VIEW, JSON.stringify({view: viewFor(state, -1, seatOfUser(state, w.id)), events: pub}), [w.presence]);
  }
}

function sendError(dispatcher: nkruntime.MatchDispatcher, presence: nkruntime.Presence, code: string): void {
  dispatcher.broadcastMessage(OP_ERROR, JSON.stringify({error: code}), [presence]);
}

/** Public history for the move log («История ходов»): no hidden cards. */
function recordHistory(state: TableState, events: DealEvent[]): void {
  for (var i = 0; i < events.length; i++) {
    var e = events[i];
    if (e.t === 'turn' || e.t === 'draw' || e.t === 'collect' || e.t === 'done') continue;
    var entry: any = {t: e.t, seat: e.seat};
    if (e.count !== undefined) entry.count = e.count;
    if (e.rank !== undefined) entry.rank = e.rank;
    if (e.t === 'reveal') {
      entry.card = e.card;
      entry.truth = e.truth;
      entry.loser = e.loser;
    }
    if (e.t === 'play') entry.open = e.open;
    state.history.push(entry);
  }
  if (state.history.length > CONFIG.historySize * 2) state.history = state.history.slice(-CONFIG.historySize);
}

// ---------------------------------------------------------------- flow

function startTable(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): DealEvent[] {
  if (state.kind !== 'lesson') {
    while (state.seats.length < state.size) state.seats.push(newBot(state, nk));
  }
  var order: number[] = [];
  for (var i = 0; i < state.seats.length; i++) order.push(i);
  state.series = new Series(state.mode, order);
  state.result = null;
  state.history = [];
  state.gameId = nk.uuidv4();
  state.startedAt = Date.now();
  for (var h = 0; h < state.seats.length; h++) {
    var s = state.seats[h];
    if (!s.human || s.left || state.kind === 'lesson') continue;
    setActiveMatch(nk, s.id, ctx.matchId as string);
    saveGame(nk, logger, s.id, gameRecord(state, ctx.matchId as string, h, null, {}));
  }
  logger.info('match start match=%s kind=%s mode=%s fee=%d seats=%d humans=%d',
    ctx.matchId, state.kind, state.mode, state.fee, state.seats.length, humansSeated(state).length);
  return beginDeal(state, logger, ctx);
}

function beginDeal(state: TableState, logger: nkruntime.Logger, ctx: nkruntime.Context): DealEvent[] {
  state.seed = cryptoSeedFromRng(state);
  var dealRng = makeRng(state.seed);
  var series = state.series as Series;
  state.deal = state.story ? storyDeal() : state.kind === 'lesson' ? (state.variant === 'own' ? practiceDeal(dealRng) : state.variant === 'transfer' ? transferDeal() : lessonDeal()) : series.nextDeal(dealRng);
  if (state.kind === 'lesson') series.dealNo = 1;
  state.phase = 'playing';
  state.result = null;
  for (var i = 0; i < state.seats.length; i++) state.seats[i].ready = state.seats[i].bot;
  state.history.push({t: 'deal', seat: -1, count: series.dealNo});
  logger.info('match deal match=%s deal=%d seed=%d first=%d players=%d', ctx.matchId, series.dealNo, state.seed, series.firstSeat, state.deal.players.length);
  var events = state.deal.takeEvents();
  if (!state.story) events.unshift({t: 'deal', seat: -1, count: series.dealNo});
  scheduleTurn(state);
  return events;
}

/** The match RNG is seeded from a crypto source at init; every deal draws a fresh seed from it. */
function cryptoSeedFromRng(state: TableState): number {
  return Math.floor(state.rng.next() * 4294967296) >>> 0;
}

/** Arm the timer / bot move for whoever acts now. */
function scheduleTurn(state: TableState): void {
  state.actDue = 0;
  state.turnDeadline = 0;
  state.revealDue = 0;
  var deal = state.deal;
  if (!deal || state.phase !== 'playing') return;
  if (deal.phase === 'reveal') {
    state.revealDue = state.tick + secTicks(state.cfg.revealSec);
    return;
  }
  if (deal.phase !== 'open' && deal.phase !== 'reply') return;
  var seat = state.seats[deal.players[deal.actor].seat];
  var nobody = !anyoneAtTable(state);
  if (state.story && seat.human && !seat.left) return;
  if (seat.bot || nobody) {
    // «Мой ход»: the bot after the player checks at once (the client queues the events in order).
    var at_once = nobody || (lessonBotChecksAtOnce(state) && deal.phase === 'reply');
    if (at_once) state.actDue = state.tick + 1;
    else if (state.story) state.actDue = state.tick + secTicks(state.storyStage === 0 ? CONFIG.storyFirstWaitSec : CONFIG.storyStepSec);
    else state.actDue = state.tick + botDelay(state, state.cfg.botMinSec, state.cfg.botMaxSec);
  } else if (seat.away) {
    state.actDue = state.tick + botDelay(state, state.cfg.autoMinSec, state.cfg.autoMaxSec);
  } else {
    // The story lesson never hurries the player.
    var limit = state.timer > 0 ? state.timer : seat.presence === null && !state.story ? state.cfg.offlineTurnSec : 0;
    if (limit > 0) state.turnDeadline = state.tick + secTicks(limit + state.cfg.turnGraceSec);
  }
  state.turnStarted = state.tick;
}

function afterAction(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var deal = state.deal as Deal;
  if (deal.phase !== 'done' && deal.rounds > CONFIG.maxDealRounds) {
    logger.error('match deal_round_cap match=%s rounds=%d', ctx.matchId, deal.rounds);
    deal.phase = 'done';
  }
  var events = deal.takeEvents();
  recordHistory(state, events);
  if (!state.story) queueBotReactions(state, events);
  if (deal.phase === 'done') {
    events = events.concat(endDeal(state, nk, logger, dispatcher, ctx));
  } else {
    scheduleTurn(state);
  }
  sendViews(state, dispatcher, events);
}

function endDeal(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): DealEvent[] {
  var series = state.series as Series;
  var deal = state.deal as Deal;
  if (state.kind === 'lesson') {
    state.phase = 'finished';
    state.phaseDue = state.tick + secTicks(state.cfg.finishedSec);
    state.result = {standings: deal.standings(), out: [], placements: [], prizes: {}, final: true};
    var owner = state.seats[0];
    if (owner.human) updateProfile(nk, owner.id, function (p) { p.lessonDone = true; p.visited = true; });
    logger.info('match lesson_done match=%s user=%s', ctx.matchId, owner.id);
    return [];
  }
  var res = series.finishDeal(deal);
  logger.info('match deal_end match=%s deal=%d rounds=%d out=%s minus=%s', ctx.matchId, series.dealNo, deal.rounds,
    JSON.stringify(res.out), JSON.stringify(res.standings.map(function (s) { return [s.seat, s.minus]; })));
  for (var i = 0; i < res.out.length; i++) state.history.push({t: 'eliminated', seat: res.out[i]});
  if (series.isOver()) return finishTable(state, nk, logger, ctx);
  state.phase = 'interlude';
  state.phaseDue = state.tick + secTicks(state.cfg.interludeSec);
  state.result = {standings: res.standings, out: res.out, placements: series.placements(), prizes: {}, final: false};
  for (var k = 0; k < state.seats.length; k++) state.seats[k].ready = state.seats[k].bot || series.alive.indexOf(k) < 0;
  return [];
}

/** What the player of seat `me` keeps about this game in «Игры»; `placements` null while it runs.
 *  `prizes` = what each place pays (prizesFor); a forfeit burns it. */
function gameRecord(state: TableState, matchId: string, me: number, placements: number[][] | null, prizes: {[seat: number]: number}): GameRecord {
  var deal = state.deal;
  var players: GamePlayer[] = state.seats.map(function (s, i) {
    var index = placements && state.mode === 'quick' ? dealIndex(state, i) : -1;
    return {
      name: s.name, avatar: s.avatar, place: placements ? placeOf(placements, i) : 0,
      minus: deal && index >= 0 ? deal.players[index].minus.length : -1, me: i === me, forfeit: s.forfeit,
      coins: s.forfeit ? 0 : prizes[i] || 0,
    };
  });
  var coins = state.seats[me].forfeit ? 0 : prizes[me] || 0;
  players.sort(function (a, b) { return a.place - b.place; });
  return {
    id: state.gameId, match: matchId, kind: state.kind, mode: state.mode, size: state.seats.length, fee: state.fee,
    started: state.startedAt, ended: placements ? Date.now() : 0,
    place: placements ? placeOf(placements, me) : 0, coins: coins, forfeit: state.seats[me].forfeit, players: players,
  };
}

/** The result into everybody's «Игры»; who is not looking at the table also gets a message in the app. */
function reportResults(state: TableState, placements: number[][], prizes: {[seat: number]: number}, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    if (!s.human) continue;
    var record = gameRecord(state, ctx.matchId as string, i, placements, prizes);
    saveGame(nk, logger, s.id, record);
    if (isAtTable(state, s)) continue;
    try {
      nk.notificationSend(s.id, 'game_result', {
        kind: record.kind, mode: record.mode, fee: record.fee, place: record.place, coins: record.coins, forfeit: record.forfeit,
      }, NOTIFY_GAME_RESULT, null, false);
    } catch (e) {
      logger.error('match notify_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
    }
  }
}

/** Placements, prizes (public tables only; bots and players who left a running game get nothing),
 *  records for «Игры», recent players. */
function finishTable(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): DealEvent[] {
  var series = state.series as Series;
  var placements = series.placements();
  var prizes = prizesFor(placements, state.kind, state.mode, state.fee, state.size);
  var paid: {[seat: number]: number} = {};
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    var coins = prizes[i] || 0;
    if (!s.human || s.forfeit) {
      if (coins > 0) logger.info('match prize_burned match=%s seat=%d coins=%d', ctx.matchId, i, coins);
      continue;
    }
    paid[i] = coins;
    if (coins > 0) {
      try {
        changeChips(nk, logger, s.id, coins, 'table_prize', {match: ctx.matchId, place: placeOf(placements, i)});
      } catch (e) {
        logger.error('match prize_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
      }
    }
    clearActiveMatch(nk, s.id, ctx.matchId as string);
  }
  // Before reportResults: a legacy profile's count is derived from «Игры», which must not hold this game yet.
  if (state.kind === 'public' && state.mode === 'quick' && state.fee === 0) {
    for (var c = 0; c < state.seats.length; c++) {
      var cs = state.seats[c];
      if (cs.human && cs.presence !== null && !cs.left && !cs.forfeit) addCompletedGame(nk, cs.id);
    }
  }
  reportResults(state, placements, prizes, nk, logger, ctx);
  var humans = humansSeated(state);
  for (var h = 0; h < humans.length; h++) {
    var others: RecentPlayer[] = humans.filter(function (o) { return o.id !== humans[h].id; })
      .map(function (o) { return {id: o.id, name: o.name, avatar: o.avatar, time: Date.now()}; });
    if (others.length > 0 && state.kind !== 'lesson') addRecent(nk, humans[h].id, others);
  }
  state.phase = 'finished';
  state.phaseDue = state.tick + secTicks(state.cfg.finishedSec);
  var last = series.lastResult;
  state.result = {
    standings: last ? last.standings : [], out: last ? last.out : [], placements: placements, prizes: paid, final: true,
  };
  logger.info('match finish match=%s placements=%s prizes=%s', ctx.matchId, JSON.stringify(placements), JSON.stringify(paid));
  return [];
}

function queueBotReactions(state: TableState, events: DealEvent[]): void {
  for (var i = 0; i < events.length; i++) {
    var e = events[i];
    if (e.t !== 'reveal' || e.loser === undefined) continue;
    var checker = state.seats[e.seat];
    var loser = state.seats[e.loser];
    if (checker && checker.bot && !checker.human && state.rng.next() < state.cfg.botReactChance) {
      // phrase 4 «Блефуешь!» when catching, emoji 4 😎 when the check went wrong.
      state.reactQueue.push(e.truth
        ? {due: state.tick + botDelay(state, 1, 3), seat: e.seat, kind: 'emoji', id: 2, target: -1}
        : {due: state.tick + botDelay(state, 1, 3), seat: e.seat, kind: 'phrase', id: 4, target: -1});
    } else if (loser && loser.bot && !loser.human && (e.count || 0) >= 8 && state.rng.next() < state.cfg.botReactChance) {
      state.reactQueue.push({due: state.tick + botDelay(state, 1, 3), seat: e.loser, kind: 'emoji', id: 2, target: -1});
    }
  }
}

/** Lesson «Мой ход»: a plain shuffled deal, the player (seat 0) opens, nobody is eliminated. */
function practiceDeal(rng: Rng): Deal {
  return new Deal([0, 1, 2, 3], 0, rng);
}

/** Lesson (concept/formats.md «Учебная миссия»): Маша claims three kings, you open one card. */
function lessonDeal(): Deal {
  var d = new Deal([0, 1, 2, 3], 0, makeRng(42));
  var take: number[] = [];
  var keep = function (cards: number[]): number[] { take = take.concat(cards); return cards; };
  d.players[0].minus = [0];
  d.players[1].minus = [1];
  keep([0, 1, 2, 3, 4, 5, 6, 7]);
  d.packet = keep([44, 21, 46]);
  d.pile = keep([12, 15, 23, 28, 30, 32, 36, 41]).concat(d.packet);
  d.packets = [5, 3, 3];
  d.players[0].hand = keep([8, 17, 27, 38, 48, 34, 43]);
  var rest = fullDeck().filter(function (c) { return take.indexOf(c) < 0; });
  for (var p = 1; p < 4; p++) {
    var hand: number[] = [];
    for (var i = 0; i < rest.length && hand.length < 5; i++) {
      var rank = rankOf(rest[i]);
      if (hand.filter(function (c) { return rankOf(c) === rank; }).length < 2) {
        hand.push(rest[i]);
        rest.splice(i, 1);
        i--;
      }
    }
    d.players[p].hand = hand;
  }
  d.deck = rest;
  d.actor = 0;
  d.opener = 1;
  d.last = 3;
  d.rank = 11;
  d.phase = 'reply';
  d.takeEvents();
  return d;
}

/** Lessons where the bot after the player checks the only card of the packet at once. */
function lessonBotChecksAtOnce(state: TableState): boolean {
  if (!state.story) return state.variant === 'own' || state.variant === 'transfer';
  var d = state.deal;
  return !!d && (d.mandatory() || (d.last === 0 && (state.variant === 'transfer' || (state.variant === 'bluff' && d.packets.length === 4))));
}

// Seven ranks have already burned. The three kings packet can end up in either hand.
function storyDeal(): Deal {
  var d = new Deal([0, 1, 2, 3], 3, makeRng(42));
  d.deck = [];
  d.takeEvents();
  var hands = [[48, 0, 1, 4, 5, 6, 20, 45], [49, 50, 51, 8, 11], [9, 7], [44, 21, 46, 2, 3, 10, 22, 23, 47]];
  var burned = [[3], [4, 6], [7, 8], [9, 10]];
  d.players.forEach(function (p, i) { p.hand = hands[i]; p.minus = burned[i]; });
  return d;
}

function storyCards(step: string, d: Deal): number[] {
  if (d.actor !== 0 || (d.phase !== 'open' && d.phase !== 'reply')) return [];
  if (step === 'transfer') return [48];
  if (step === 'small') return [4];
  if (step === 'bluff') return d.players[0].hand.filter(function (c) { return rankOf(c) !== 0; });
  if (step === 'final') return [0, 1];
  return [];
}

function storyBotMove(state: TableState, deal: Deal): {cards: number[]; rank: number} | null {
  var seat = deal.players[deal.actor].seat;
  if (lessonBotChecksAtOnce(state)) return null;
  switch (state.variant) {
    case '': return {cards: [44, 21, 46], rank: 11};
    case 'transfer': return {cards: [7 + seat], rank: 12};
    case 'exit': return {cards: [7], rank: 1};
    case 'small': return {cards: [22], rank: 5};
    case 'bluff': return deal.last === 0 && deal.packets.length === 2 ? {cards: [23], rank: 5} : null;
  }
  return null;
}

function storyAdvance(state: TableState, deal: Deal): void {
  var stage = (state.storyStage || 0) + 1;
  state.storyStage = stage;
  state.variant = ['', 'transfer', 'exit', 'small', 'final'][stage];
  var from = -1;
  for (var i = deal.events.length - 1; i >= 0; i--) {
    if (deal.events[i].t === 'turn') {
      from = deal.events[i].seat;
      deal.events.splice(i, 1);
      break;
    }
  }
  deal.actor = deal.indexOfSeat([3, 1, 2, 3, 0][stage]);
  deal.opener = deal.actor;
  deal.rank = -1;
  deal.last = -1;
  deal.phase = 'open';
  deal.events.push({t: 'turn', seat: from, to: deal.players[deal.actor].seat});
}

/** Lesson «Перевод»: `cards` is exactly the player's cards of the claimed rank. */
function isOnlyClaimedRank(deal: Deal, index: number, cards: number[]): boolean {
  var allowed = deal.players[index].hand.filter(function (c) { return rankOf(c) === deal.rank; });
  return cards.length === allowed.length && allowed.every(function (c) { return cards.indexOf(c) >= 0; });
}

/** Lesson «Перевод» (late stage, ranks 0-3 already burned): Маша (seat 3) claims aces with one card (a bluff);
 *  the player holds one ace (48) and may only transfer it; Ира (seat 1) holds the other three aces, checks at once,
 *  the packet is an ace, so she takes the pile and burns four aces. No other four forms in the resolution. */
function transferDeal(): Deal {
  var d = new Deal([0, 1, 2, 3], 0, makeRng(42));
  d.players[0].minus = [0];
  d.players[1].minus = [1];
  d.players[2].minus = [2];
  d.players[3].minus = [3];
  d.players[0].hand = [48];
  d.players[1].hand = [16, 20, 24, 28, 49, 50, 51];
  d.players[2].hand = [18, 22, 26, 30, 34];
  d.players[3].hand = [19, 23, 27, 31, 35, 38];
  d.pile = [32, 36, 40];
  d.packet = [40];
  d.packets = [2, 1];
  d.deck = [41, 42, 43, 39, 17, 21, 25, 29, 33, 37, 44, 45, 46, 47];
  d.actor = 0;
  d.opener = 2;
  d.last = 3;
  d.rank = 12;
  d.phase = 'reply';
  d.takeEvents();
  return d;
}

// ---------------------------------------------------------------- intents

function handleMessage(state: TableState, m: nkruntime.MatchMessage, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var data: any = {};
  try {
    var text = nk.binaryToString(m.data);
    data = text ? JSON.parse(text) : {};
  } catch (e) {
    sendError(dispatcher, m.sender, 'bad_payload');
    return;
  }
  var own = seatOfUser(state, m.sender.userId);
  // Who left the table and came back only watches: a bot plays that seat.
  var seat = own >= 0 && state.seats[own].left ? -1 : own;
  var isHost = state.kind === 'friends' && m.sender.userId === state.host;
  logger.debug('match intent match=%s user=%s seat=%d op=%d', ctx.matchId, m.sender.userId, seat, m.opCode);
  switch (m.opCode) {
    case OP_PLAY:
    case OP_CHECK:
      handleMove(state, seat, m, data, nk, logger, dispatcher, ctx);
      return;
    case OP_REACT:
      handleReact(state, seat, m.sender, data, dispatcher);
      return;
    case OP_BACK:
      if (seat >= 0 && state.seats[seat].away) {
        state.seats[seat].away = false;
        state.seats[seat].skips = 0;
        logger.info('match back match=%s seat=%d', ctx.matchId, seat);
        scheduleTurn(state);
        sendViews(state, dispatcher, []);
      }
      return;
    case OP_LEAVE:
      leaveTable(state, m.sender, nk, logger, dispatcher, ctx, true);
      return;
    case OP_CONFIG:
      if (!isHost || state.phase !== 'waiting') return sendError(dispatcher, m.sender, 'not_host');
      if (data.mode === 'quick' || data.mode === 'series') state.mode = data.mode;
      if (CONFIG.roomSizes.indexOf(data.size) >= 0 && data.size >= state.seats.length) state.size = data.size;
      if (CONFIG.roomTimers.indexOf(data.timer) >= 0) state.timer = data.timer;
      sendViews(state, dispatcher, []);
      return;
    case OP_ADD_BOT:
      if (!isHost || state.phase !== 'waiting') return sendError(dispatcher, m.sender, 'not_host');
      if (state.seats.length >= state.size) return sendError(dispatcher, m.sender, 'room_full');
      state.seats.push(newBot(state, nk));
      sendViews(state, dispatcher, []);
      return;
    case OP_REMOVE_BOT:
      if (!isHost || state.phase !== 'waiting') return sendError(dispatcher, m.sender, 'not_host');
      var b = Number(data.seat);
      if (state.seats[b] && state.seats[b].bot && !state.seats[b].human) state.seats.splice(b, 1);
      sendViews(state, dispatcher, []);
      return;
    case OP_START:
      if (!isHost || state.phase !== 'waiting') return sendError(dispatcher, m.sender, 'not_host');
      if (state.seats.length < CONFIG.minSeats) return sendError(dispatcher, m.sender, 'need_players');
      sendViews(state, dispatcher, startTable(state, nk, logger, dispatcher, ctx));
      return;
    case OP_RESPECT:
      giveRespect(state, own, Number(data.seat), nk, logger, ctx);
      return;
    case OP_AGAIN:
      if (state.kind === 'friends' && state.phase === 'finished') {
        resetRoom(state, nk);
        logger.info('match again match=%s seats=%d', ctx.matchId, state.seats.length);
        sendViews(state, dispatcher, []);
      }
      return;
    case OP_NEXT:
      if (state.phase === 'interlude' && seat >= 0) {
        state.seats[seat].ready = true;
        sendViews(state, dispatcher, []);
      }
      return;
  }
}

function handleMove(state: TableState, seat: number, m: nkruntime.MatchMessage, data: any, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var deal = state.deal;
  if (state.phase !== 'playing' || !deal || seat < 0) return sendError(dispatcher, m.sender, 'bad_phase');
  var index = deal.indexOfSeat(seat);
  if (index < 0 || index !== deal.actor) return sendError(dispatcher, m.sender, 'not_your_turn');
  if (state.seats[seat].away) return sendError(dispatcher, m.sender, 'away');
  var err: string;
  if (m.opCode === OP_PLAY) {
    if (state.kind === 'lesson' && state.variant === '') return sendError(dispatcher, m.sender, 'lesson_check_only');
    var cards = Array.isArray(data.cards) ? data.cards.map(Number) : [];
    if (state.kind === 'lesson' && state.variant === 'transfer' && !isOnlyClaimedRank(deal, index, cards)) return sendError(dispatcher, m.sender, 'lesson_transfer_only');
    if (state.story) {
      var required = storyCards(state.variant, deal);
      if (!required.length || cards.length !== required.length || required.some(function (c) { return cards.indexOf(c) < 0; }) ||
          (state.variant === 'final' && Number(data.rank) !== 0)) return sendError(dispatcher, m.sender, 'lesson_transfer_only');
    }
    err = deal.play(index, cards, Number(data.rank));
    if (!err && state.story && state.variant === 'small') state.variant = 'bluff';
    logger.info('match move match=%s seat=%d kind=%s count=%d claim=%d err=%s', ctx.matchId, seat,
      deal.phase === 'reply' && err === '' && deal.packets.length === 1 ? 'open' : 'play', cards.length, deal.rank, err || 'ok');
  } else {
    if (state.kind === 'lesson' && (state.variant === 'transfer' || (state.story && state.variant !== ''))) return sendError(dispatcher, m.sender, 'lesson_transfer_only');
    err = deal.check(index, Number(data.index));
    logger.info('match check match=%s seat=%d pick=%d err=%s', ctx.matchId, seat, Number(data.index), err || 'ok');
  }
  if (err) return sendError(dispatcher, m.sender, err);
  state.seats[seat].skips = 0;
  afterAction(state, nk, logger, dispatcher, ctx);
}

function handleReact(state: TableState, seat: number, sender: nkruntime.Presence, data: any, dispatcher: nkruntime.MatchDispatcher): void {
  if (seat < 0) return;
  var kind = String(data.kind);
  var id = Number(data.id);
  if (!(kind in REACTION_KINDS) || id % 1 !== 0 || id < 0 || id >= REACTION_KINDS[kind]) return sendError(dispatcher, sender, 'bad_reaction');
  var s = state.seats[seat];
  var now = state.tick;
  var windowTicks = secTicks(state.cfg.reactWindowSec);
  s.reacts = s.reacts.filter(function (t) { return now - t < windowTicks; });
  var lastAt = s.reacts.length ? s.reacts[s.reacts.length - 1] : -1000000;
  if (now - lastAt < secTicks(state.cfg.reactGapSec) || s.reacts.length >= state.cfg.reactMax) return sendError(dispatcher, sender, 'reaction_rate');
  s.reacts.push(now);
  var target = kind === 'throw' ? Number(data.target) : -1;
  if (kind === 'throw' && (!state.seats[target] || target === seat)) return sendError(dispatcher, sender, 'bad_target');
  broadcastReaction(state, dispatcher, seat, kind, id, target);
}

function broadcastReaction(state: TableState, dispatcher: nkruntime.MatchDispatcher, seat: number, kind: string, id: number, target: number): void {
  var presences = connectedHumans(state).map(function (s) { return s.presence as nkruntime.Presence; })
    .concat(state.watchers.map(function (w) { return w.presence; }));
  if (presences.length) dispatcher.broadcastMessage(OP_REACTION, JSON.stringify({seat: seat, kind: kind, id: id, target: target}), presences);
}

function giveRespect(state: TableState, seat: number, target: number, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  if (state.phase !== 'finished' || seat < 0 || target === seat || !state.seats[target]) return;
  var giver = state.seats[seat];
  var to = state.seats[target];
  if (giver.respected.indexOf(to.id) >= 0) return;
  giver.respected.push(to.id);
  to.respect++;
  if (to.human) updateProfile(nk, to.id, function (p) { p.respect++; });
  logger.info('match respect match=%s from=%d to=%d', ctx.matchId, seat, target);
}

/** Friends room «Ещё раз»: same company back to the room, queued friends take free seats. */
function resetRoom(state: TableState, nk: nkruntime.Nakama): void {
  state.seats = state.seats.filter(function (s) { return !s.human || (!s.left && s.presence !== null); });
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    s.away = false;
    s.skips = 0;
    s.ready = false;
    s.respected = [];
  }
  while (state.watchers.length > 0 && state.seats.length < state.size) {
    var w = state.watchers.shift() as Watcher;
    state.seats.push(humanSeat(nk, w.presence));
  }
  // The host may have left during the game: somebody has to be able to start the next one.
  var humans = humansSeated(state);
  if (humans.length > 0 && !humans.some(function (s) { return s.id === state.host; })) state.host = humans[0].id;
  state.phase = 'waiting';
  state.deal = null;
  state.series = null;
  state.result = null;
  state.history = [];
}

/** «Выйти» / «Покинуть стол» / «Сдаться» in a running game. A bot plays the cards still in the hand;
 *  the result reaches the player later («Игры»). See leaveCost for what is lost. */
function quitGame(state: TableState, seat: number, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): DealEvent[] {
  var s = state.seats[seat];
  var cost = leaveCost(state, seat);
  s.left = true;
  s.bot = true;
  s.forfeit = cost !== 'free';
  s.presence = null;
  clearActiveMatch(nk, s.id, ctx.matchId as string);
  logger.info('match left match=%s seat=%d cost=%s fee=%d', ctx.matchId, seat, cost, s.paid);
  if (cost !== 'surrender') {
    scheduleTurnIfActor(state, seat);
    return [];
  }
  var series = state.series as Series;
  series.surrender(seat);
  s.ready = true;
  state.history.push({t: 'surrender', seat: seat});
  if (series.isOver()) return finishTable(state, nk, logger, ctx);
  if (state.result) state.result.placements = series.placements();
  scheduleTurnIfActor(state, seat);
  return [];
}

/** Leave: in the lobby the seat frees (paid fee back); a voluntary one in a game ends it for the
 *  player (quitGame); a lost connection keeps the seat. */
function leaveTable(state: TableState, presence: nkruntime.Presence, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context, voluntary: boolean): void {
  state.watchers = state.watchers.filter(function (w) { return w.presence.sessionId !== presence.sessionId; });
  var seat = seatOfUser(state, presence.userId);
  if (seat < 0 || state.seats[seat].left) return;
  var s = state.seats[seat];
  var events: DealEvent[] = [];
  if (s.presence && s.presence.sessionId !== presence.sessionId) return;
  if (state.phase === 'waiting') {
    if (s.paid > 0) {
      try {
        changeChips(nk, logger, s.id, s.paid, 'fee_refund', {match: ctx.matchId});
      } catch (e) {
        logger.error('match refund_failed user=%s error=%s', s.id, String(e));
      }
    }
    state.seats.splice(seat, 1);
    if (state.kind === 'friends' && s.id === state.host) {
      var next = humansSeated(state);
      state.host = next.length ? next[0].id : '';
    }
    logger.info('match seat_free match=%s user=%s', ctx.matchId, s.id);
  } else if (voluntary && state.phase !== 'finished') {
    events = quitGame(state, seat, nk, logger, ctx);
  } else {
    s.presence = null;
    if (voluntary) clearActiveMatch(nk, s.id, ctx.matchId as string);
    logger.info('match disconnect match=%s seat=%d', ctx.matchId, seat);
    scheduleTurnIfActor(state, seat);
  }
  updateLabel(state, dispatcher);
  sendViews(state, dispatcher, events);
}

function scheduleTurnIfActor(state: TableState, seat: number): void {
  var deal = state.deal;
  if (state.phase === 'playing' && deal && (deal.phase === 'open' || deal.phase === 'reply') && deal.players[deal.actor].seat === seat) {
    scheduleTurn(state);
  }
}

// ---------------------------------------------------------------- handler

var matchInit: nkruntime.MatchInitFunction<TableState> = function (ctx, logger, nk, params) {
  var kind = String(params.kind || 'public');
  var mode = params.mode === 'series' ? 'series' : 'quick';
  var fee = Number(params.fee || 0);
  if (kind === 'public' && fee > 0) mode = 'series';
  var size = kind === 'public' ? publicSizeFor(mode, params.size) || CONFIG.defaultSeats[mode] : kind === 'lesson' ? 4 : CONFIG.roomSizes.indexOf(Number(params.size)) >= 0 ? Number(params.size) : CONFIG.roomSizes[0];
  var tuning = loadTuning(ctx, nk, logger);
  var state: TableState = {
    kind: kind, variant: kind === 'lesson' && (params.variant === 'own' || params.variant === 'transfer') ? params.variant : '',
    story: kind === 'lesson' && params.variant === 'story', storyStage: 0, mode: mode, fee: fee,
    size: size,
    timer: kind === 'public' ? tuning.values.turnSec : kind === 'lesson' ? 0 : CONFIG.roomTimers[0],
    phase: 'waiting', seats: [], watchers: [], host: String(params.host || ''), code: String(params.code || ''),
    company: String(params.company || ''), owner: String(params.owner || ''),
    searchDeadline: 0, series: null, deal: null, rng: new SeedRng(cryptoSeed(nk)), seed: 0, gameId: '', startedAt: 0,
    actDue: 0, turnDeadline: 0, turnStarted: 0, revealDue: 0, phaseDue: 0, emptySince: 0,
    history: [], result: null, reactQueue: [], label: '', tick: 0, cfg: tuning.values,
  };
  state.label = JSON.stringify({k: kind, m: mode, s: size, f: fee, o: kind === 'public' ? 1 : 0, u: []});
  logger.info('match init kind=%s mode=%s size=%d fee=%d code=%s tuning=%s', kind, mode, size, fee, state.code, JSON.stringify(tuning.overrides));
  return {state: state, tickRate: CONFIG.tickRate, label: state.label};
};

var matchJoinAttempt: nkruntime.MatchJoinAttemptFunction<TableState> = function (ctx, logger, nk, dispatcher, tick, state, presence) {
  state = rehydrate(state);
  var own = seatOfUser(state, presence.userId);
  if (own >= 0) {
    var left = state.seats[own].left && !mayWatch(state.seats[own]);
    return {state: state, accept: !left, rejectMessage: left ? 'left_early' : ''};
  }
  if (state.kind === 'lesson') return {state: state, accept: presence.userId === state.owner, rejectMessage: 'lesson'};
  if (state.kind === 'public') {
    if (state.phase !== 'waiting' || state.seats.length >= state.size) return {state: state, accept: false, rejectMessage: 'table_full'};
    if (state.fee > 0 && chipsOf(nk, presence.userId) < state.fee) return {state: state, accept: false, rejectMessage: 'not_enough_chips'};
  }
  return {state: state, accept: true};
};

var matchJoin: nkruntime.MatchJoinFunction<TableState> = function (ctx, logger, nk, dispatcher, tick, state, presences) {
  state = rehydrate(state);
  state.tick = tick;
  for (var i = 0; i < presences.length; i++) {
    var p = presences[i];
    var seat = seatOfUser(state, p.userId);
    if (seat >= 0) {
      var s = state.seats[seat];
      if (s.left) {
        // Left the table on purpose: the bot keeps the seat, the player only watches (if allowed).
        if (!mayWatch(s)) {
          dispatcher.matchKick([p]);
          continue;
        }
        state.watchers.push({id: p.userId, name: s.name, presence: p});
        continue;
      }
      s.presence = p;
      logger.info('match rejoin match=%s seat=%d', ctx.matchId, seat);
      scheduleTurnIfActor(state, seat);
      continue;
    }
    if (state.phase === 'waiting' && state.seats.length < state.size) {
      var ns = humanSeat(nk, p);
      if (state.kind === 'public' && state.fee > 0) {
        try {
          changeChips(nk, logger, p.userId, -state.fee, 'table_fee', {match: ctx.matchId});
          ns.paid = state.fee;
        } catch (e) {
          sendError(dispatcher, p, 'not_enough_chips');
          dispatcher.matchKick([p]);
          continue;
        }
      }
      if (state.kind === 'friends' && !state.host) state.host = p.userId;
      state.seats.push(ns);
      if (state.kind === 'public' && state.searchDeadline === 0) state.searchDeadline = tick + secTicks(state.cfg.searchSec);
      logger.info('match seat match=%s user=%s seat=%d paid=%d', ctx.matchId, p.userId, state.seats.length - 1, ns.paid);
    } else {
      state.watchers.push({id: p.userId, name: displayNameOf(nk, p.userId), presence: p});
      logger.info('match watcher match=%s user=%s', ctx.matchId, p.userId);
    }
  }
  var events: DealEvent[] = [];
  if (state.phase === 'waiting' && (state.kind === 'lesson' || (state.kind === 'public' && state.seats.length >= state.size))) {
    if (state.kind === 'lesson') {
      state.seats.push(newBot(state, nk, 'Ира', 0), newBot(state, nk, 'Макс', 2), newBot(state, nk, 'Маша', 1));
    }
    events = startTable(state, nk, logger, dispatcher, ctx);
  }
  updateLabel(state, dispatcher);
  sendViews(state, dispatcher, events);
  return {state: state};
};

var matchLeave: nkruntime.MatchLeaveFunction<TableState> = function (ctx, logger, nk, dispatcher, tick, state, presences) {
  state = rehydrate(state);
  state.tick = tick;
  for (var i = 0; i < presences.length; i++) leaveTable(state, presences[i], nk, logger, dispatcher, ctx, false);
  return {state: state};
};

var matchLoop: nkruntime.MatchLoopFunction<TableState> = function (ctx, logger, nk, dispatcher, tick, state, messages) {
  state = rehydrate(state);
  state.tick = tick;
  for (var i = 0; i < messages.length; i++) handleMessage(state, messages[i], nk, logger, dispatcher, ctx);

  var anyone = anyoneAtTable(state);
  if (!anyone) {
    if (state.emptySince === 0) state.emptySince = tick;
  } else {
    state.emptySince = 0;
  }

  // Reactions of bots, after a human-like pause.
  var due = state.reactQueue.filter(function (r) { return r.due <= tick; });
  state.reactQueue = state.reactQueue.filter(function (r) { return r.due > tick; });
  for (var q = 0; q < due.length; q++) broadcastReaction(state, dispatcher, due[q].seat, due[q].kind, due[q].id, due[q].target);

  switch (state.phase) {
    case 'waiting':
      // A new table waits for its first player; an abandoned lobby closes.
      if (!anyone && state.emptySince > 0 && tick - state.emptySince > secTicks(state.cfg.emptyRoomSec)) return null;
      if (state.kind === 'public' && state.seats.length > 0 && state.searchDeadline > 0 && tick >= state.searchDeadline) {
        sendViews(state, dispatcher, startTable(state, nk, logger, dispatcher, ctx));
        updateLabel(state, dispatcher);
      }
      break;
    case 'playing':
      // A disconnected learner can resume, but an abandoned story must not auto-play to completion.
      if (state.story && !anyone) {
        if (tick - state.emptySince > secTicks(state.cfg.emptyRoomSec)) return null;
        break;
      }
      loopPlaying(state, nk, logger, dispatcher, ctx);
      break;
    case 'interlude':
      var alive = (state.series as Series).alive;
      var allReady = state.seats.every(function (s, k) { return s.ready || s.presence === null || alive.indexOf(k) < 0; });
      if (tick >= state.phaseDue || allReady || !anyone) {
        sendViews(state, dispatcher, beginDeal(state, logger, ctx));
      }
      break;
    case 'finished':
      if (state.kind === 'friends') {
        if (!anyone && tick - state.emptySince > secTicks(state.cfg.emptyRoomSec)) return null;
      } else if (tick >= state.phaseDue || (!anyone && tick - state.emptySince > secTicks(2))) {
        return null;
      }
      break;
  }
  return {state: state};
};

function loopPlaying(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  var deal = state.deal as Deal;
  var tick = state.tick;
  if (deal.phase === 'reveal') {
    if (state.revealDue > 0 && tick >= state.revealDue) {
      deal.settle();
      // The lesson is one check: once the pile has moved, the mission is over (the story goes on to its next stage).
      if (state.story && state.variant !== 'final') storyAdvance(state, deal);
      else if (state.kind === 'lesson') deal.phase = 'done';
      afterAction(state, nk, logger, dispatcher, ctx);
    }
    return;
  }
  if (deal.phase !== 'open' && deal.phase !== 'reply') return;
  var seatIndex = deal.players[deal.actor].seat;
  var seat = state.seats[seatIndex];
  if (state.actDue > 0 && tick >= state.actDue) {
    var scripted = state.story && seat.bot && !seat.human ? storyBotMove(state, deal) : null;
    if (scripted) {
      var scriptErr = deal.play(deal.actor, scripted.cards, scripted.rank);
      logger.info('match story_move match=%s seat=%d stage=%d count=%d err=%s', ctx.matchId, seatIndex, state.storyStage as number, scripted.cards.length, scriptErr || 'ok');
      if (scriptErr) logger.error('match story_broken match=%s seat=%d err=%s', ctx.matchId, seatIndex, scriptErr);
      afterAction(state, nk, logger, dispatcher, ctx);
      return;
    }
    if (lessonBotChecksAtOnce(state) && deal.phase === 'reply' && seat.bot && !seat.human) {
      // «Мой ход»: the bot opens one random card of the player's packet.
      // Check the planted seven at its actual shuffled position.
      var pick = state.story && state.variant === 'bluff' ? deal.packet.indexOf(20) : randInt(state.rng, deal.packet.length);
      var err = deal.check(deal.actor, pick);
      logger.info('match practice_check match=%s seat=%d pick=%d err=%s', ctx.matchId, seatIndex, pick, err || 'ok');
      afterAction(state, nk, logger, dispatcher, ctx);
      return;
    }
    botAct(deal, BOT_STYLES[seat.style % BOT_STYLES.length], state.rng);
    logger.info('match auto match=%s seat=%d reason=%s', ctx.matchId, seatIndex, seat.bot ? 'bot' : seat.away ? 'away' : 'offline');
    afterAction(state, nk, logger, dispatcher, ctx);
    return;
  }
  if (state.turnDeadline > 0 && tick >= state.turnDeadline) {
    seat.skips++;
    if (seat.skips >= state.cfg.awaySkips) seat.away = true;
    logger.info('match timeout match=%s seat=%d skips=%d away=%s', ctx.matchId, seatIndex, seat.skips, String(seat.away));
    botAct(deal, BOT_STYLES[0], state.rng);
    afterAction(state, nk, logger, dispatcher, ctx);
  }
}

var matchTerminate: nkruntime.MatchTerminateFunction<TableState> = function (ctx, logger, nk, dispatcher, tick, state) {
  state = rehydrate(state);
  if (state.code) clearRoomMatch(nk, state.code, ctx.matchId as string);
  for (var i = 0; i < state.seats.length; i++) {
    if (state.seats[i].human) clearActiveMatch(nk, state.seats[i].id, ctx.matchId as string);
  }
  logger.info('match terminate match=%s phase=%s', ctx.matchId, state.phase);
  return {state: state};
};

/** Signals: `seated:<userId>` → "yes" while that player still has a seat (rejoin after restart);
 *  `game:<gameId>:<userId>` → what the player can do in that running game: "seated" | "watch" |
 *  "playing" (left early: no way back, the result comes later) | "gone". */
var matchSignal: nkruntime.MatchSignalFunction<TableState> = function (ctx, logger, nk, dispatcher, tick, state, data) {
  state = rehydrate(state);
  var parts = String(data).split(':');
  if (parts[0] === 'seated') {
    var seat = seatOfUser(state, parts[1]);
    var ok = seat >= 0 && !state.seats[seat].left && state.phase !== 'finished';
    return {state: state, data: ok ? 'yes' : 'no'};
  }
  if (parts[0] === 'game') {
    var own = seatOfUser(state, parts[2]);
    var running = state.gameId === parts[1] && (state.phase === 'playing' || state.phase === 'interlude');
    if (!running || own < 0) return {state: state, data: 'gone'};
    var s = state.seats[own];
    return {state: state, data: !s.left ? 'seated' : mayWatch(s) ? 'watch' : 'playing'};
  }
  return {state: state, data: ''};
};
