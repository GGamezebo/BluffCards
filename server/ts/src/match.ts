// Authoritative table (concept/tech.md «Протокол партии»). One Nakama match = one table:
// public («Быстрая игра» / «На вылет» / клуб профессионалов) or a friends room. The first mission
// is played on the client (src/game/scenes/lesson), no match runs for it.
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
var OP_REMATCH = 13;
/** Server → client. */
var OP_VIEW = 100;
var OP_REACTION = 101;
var OP_ERROR = 102;
var OP_REMATCH_STATE = 103;

interface Seat {
  queuedAt?: number;
  exitKind?: string;
  lostLink?: boolean;
  comparisons?: SkillGame[];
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
  /** Public look for the club card, taken when the game starts. Missing = not known, the client hides it. */
  cups?: {[fee: string]: number};
  level?: number;
  /** Id of the shown title, '' = none. */
  title?: string;
  /** Reactions the player has earned (`kind:id`), known to this table only: never in a view. Missing = not known,
   *  only the free ones work. */
  reactions?: string[];
  /** Liars caught by the player's own checks in this game (experience). */
  caught: number;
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
  /** Everything a seat got, bonuses included. */
  prizes: {[seat: number]: number};
  /** «Бонусы мастерства» by seat, only seats that have some; only in the final result. */
  awards?: {[seat: number]: AwardItem[]};
  final: boolean;
}

interface PendingPrize {
  user: string;
  /** Game id: a friends room may already play the next one. */
  game: string;
  record: GameRecord;
  meta: {[k: string]: any};
  /** Tick of the first failure and of the next try. */
  since: number;
  due: number;
  /** Also kept in storage (PRIZE_PENDING): the table need not stay open for it. */
  parked: boolean;
}

/** A finished game whose contracts storage did not take: tried again, then kept in storage (CONTRACT_PENDING). */
interface PendingContracts {
  user: string;
  game: string;
  seat: number;
  facts: ContractFacts;
  due: number;
  parked: boolean;
}

/** A finished game whose experience or prestige boards storage did not take: tried again with what the game
 *  gave (never recounted), then kept in storage (PROGRESS_PENDING). */
interface PendingProgress {
  user: string;
  game: string;
  seat: number;
  who: ProgressPlayer;
  won?: boolean;
  tournament?: boolean;
  parts: XpPart[];
  prestige: number;
  ended: number;
  due: number;
  parked: boolean;
}

interface TableState {
  kind: string; // public | friends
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
  searchDeadline: number;
  botLevel?: number;
  skills?: {[id: string]: Skill};
  series: Series | null;
  deal: Deal | null;
  rng: SeedRng;
  seed: number;
  /** The game being played (a friends room plays many) and when it started, unix ms. */
  gameId: string;
  startedAt: number;
  /** When it ended, one moment for everybody: it names the day of the contracts. */
  endedAt: number;
  actDue: number;
  turnDeadline: number;
  turnStarted: number;
  revealDue: number;
  phaseDue: number;
  emptySince: number;
  history: any[];
  result: TableResult | null;
  /** «Момент партии» of the running public quick game (moment.ts); reset at every start. */
  moment: MatchMoment | null;
  personal: PersonalTracker;
  /** «Бонусы мастерства» of the running game (awards.ts): each seat's part is told to its owner only. */
  awards: AwardTracker;
  reactQueue: {due: number; seat: number; kind: string; id: number; target: number}[];
  /** Prizes whose payment failed at the end; retried by retryPrizes, never told as paid before. */
  payouts: PendingPrize[];
  /** «Контракты дня»: what the finished game gave to each player, by seat; told to its owner only. */
  shots: {[seat: number]: ContractShot};
  contracts: PendingContracts[];
  /** Experience the finished game gave to each player, by seat; told to its owner only. */
  progress: {[seat: number]: ProgressShot};
  progressPending: PendingProgress[];
  /** «Реванш» of the finished game (rematch.ts); null = not offered at this table. */
  rematch: Rematch | null;
  /** This table is a rematch: its seats belong to those who agreed, no search leads here. */
  reserved: boolean;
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
  if (!state.payouts) state.payouts = [];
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
  if (seat < 0 || state.seats[seat].left) return 'free';
  if (state.phase !== 'playing' && state.phase !== 'interlude') return 'free';
  if (state.mode === 'series') return (state.series as Series).alive.indexOf(seat) >= 0 ? 'surrender' : 'free';
  var deal = state.deal as Deal;
  return deal.phase !== 'done' && deal.players[deal.indexOfSeat(seat)].exit === 0 ? 'forfeit' : 'free';
}

function updateLabel(state: TableState, dispatcher: nkruntime.MatchDispatcher): void {
  var label = JSON.stringify({
    p: state.kind === 'friends' ? state.phase : undefined,
    n: state.kind === 'friends' ? state.seats.length : undefined,
    a: state.kind === 'friends' ? humansSeated(state).map(function (s) { return s.presence ? s.avatar : -1; }) : undefined,
    k: state.kind, m: state.mode, s: state.size, f: state.fee,
    o: state.kind === 'public' && !state.reserved && state.phase === 'waiting' && state.seats.length < state.size ? 1 : 0,
    band: state.kind === 'public' && !state.reserved && state.phase === 'waiting' ? searchBand(state) : undefined,
    u: humansSeated(state).map(function (s) { return s.id; }),
  });
  if (label !== state.label) {
    state.label = label;
    dispatcher.matchLabelUpdate(label);
  }
}

function newBot(state: TableState, nk: nkruntime.Nakama): Seat {
  var used = state.seats.map(function (s) { return s.name; });
  var free = BOT_NAMES.filter(function (n) { return used.indexOf(n) < 0; });
  var name = (free.length ? free[randInt(state.rng, free.length)] : 'Гость');
  var usedAvatars = state.seats.map(function (s) { return s.avatar; });
  var avatar = randInt(state.rng, AVATAR_COUNT);
  for (var k = 0; k < AVATAR_COUNT && usedAvatars.indexOf(avatar) >= 0; k++) {
    avatar = (avatar + 1) % AVATAR_COUNT;
  }
  var id = nk.uuidv4();
  // Out of the id, not of the table's random numbers: the deals stay as they were.
  var level = 1 + hashString(id) % BOT_LEVELS;
  return {
    id: id, name: name, avatar: avatar, bot: true, human: false, left: false, forfeit: false,
    style: randInt(state.rng, BOT_STYLES.length), presence: null, away: false, skips: 0,
    respect: 3 + randInt(state.rng, 40), paid: 0, ready: true, reacts: [], respected: [], caught: 0,
    level: level, title: eldestTitle(LEVEL_REWARDS.filter(function (item) { return item.level <= level; })),
  };
}

/** Level and title of a person for the others at the table, and the reactions they may send. A storage failure
 *  keeps what was known. */
function refreshLook(nk: nkruntime.Nakama, logger: nkruntime.Logger, seat: Seat): void {
  try {
    var progress = readProgress(nk, seat.id);
    var level = levelOf(progress.xp, progress.prestige).level;
    var profile = readProfile(nk, seat.id);
    var box = grantRewards(nk, logger, seat.id, level);
    if (box) seat.reactions = ownedReactions(box.items);
    seat.reactions = (seat.reactions || []).concat(passReactions(nk, seat.id));
    seat.title = shownTitle(profile, box);
    if (seat.title === KING_TITLE && !ownsSeasonTitle(nk, seat.id)) seat.title = box ? box.defaultTitle : '';
    seat.level = level;
    seat.cups = progress.cups;
  } catch (e) {
    logger.warn('match look_failed user=%s error=%s', seat.id, String(e));
  }
}

/** `presence` null: the seat is kept for somebody on the way (a rematch). */
function humanSeat(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, presence: nkruntime.Presence | null): Seat {
  var profile = readProfile(nk, userId);
  var seat: Seat = {
    id: userId, name: displayNameOf(nk, userId), avatar: profile.avatar, bot: false,
    human: true, left: false, forfeit: false, style: 0, presence: presence, away: false, skips: 0,
    respect: profile.respect, paid: 0, ready: false, reacts: [], respected: [], caught: 0, completed: profile.completedGames,
  };
  refreshLook(nk, logger, seat);
  return seat;
}

/** `completed_games` of the view: the viewer's own count (frozen at join) at a public quick table,
 *  the cap everywhere else (series, friends: no newcomer treatment). A watcher gets the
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
    // Bots are named only in friends rooms (the host adds them); public bots look like players.
    var shownBot = state.kind !== 'public' && s.bot && !s.human;
    return {
      seat: i, id: s.id, name: s.name, avatar: s.avatar,
      bot: shownBot, cups: s.cups || {}, level: shownBot ? undefined : s.level, title: shownBot ? undefined : s.title,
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
      mandatory: deal.mandatory(), dead: dead, min_rank: deal.minRank, hand_size: deal.handSize, round: deal.rounds,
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
    // Not paid yet: the owner is not told of chips (others see the prize of the place, not a payment).
    if (own >= 0 && state.result.final && prizeWaiting(state, state.seats[own].id)) {
      var shownPrizes: {[seat: number]: number} = {};
      for (var ps in state.result.prizes) shownPrizes[ps as any] = state.result.prizes[ps as any];
      shownPrizes[own] = 0;
      res.prizes = shownPrizes;
      res.coins = 0;
      res.prize_pending = true;
    }
    if (state.result.final) {
      var extra = resultExtra(state, own);
      if (extra.moment) res.moment = extra.moment;
      if (extra.personalStats) res.personalStats = extra.personalStats;
      if (extra.progress) res.progress = extra.progress;
      if (extra.contracts) res.contracts = extra.contracts;
      else if (own >= 0 && state.contracts.some(function (c) { return c.game === state.gameId && c.seat === own; })) res.contracts_pending = true;
      if (state.result.awards) {
        res.awards = {};
        for (var key in state.result.awards) {
          if (res.prize_pending && Number(key) === own) continue;
          res.awards[key] = state.result.awards[key as any];
        }
      }
      for (var f = 0; f < seats.length; f++) (seats[f] as any).forfeit = state.seats[f].forfeit;
    }
  }
  // Own bonuses so far, chips not paid yet: nobody else's view may even hint at them before the end.
  var mine = state.phase === 'playing' && own >= 0 && !state.seats[own].forfeit ? state.awards.seats[own] : null;
  return {
    bonus: mine ? awardTotal(mine.items) : 0,
    game: state.gameId, kind: state.kind, mode: state.mode, fee: state.fee, size: state.size, timer: state.timer,
    phase: state.phase, code: state.code, company: state.company, me: me, own: own,
    leave: leaveCost(state, me),
    decided_place: state.phase === 'playing' && me >= 0 && state.series && deal
      ? state.series.decidedPlace(deal, me) : undefined,
    completed_games: completedGamesFor(state, own),
    search_left: state.phase === 'waiting' && state.kind === 'public' && state.searchDeadline > 0
      ? Math.max(0, (state.searchDeadline - state.tick) / CONFIG.tickRate) : 0,
    search_total: state.cfg.searchSec,
    deal_no: state.series ? state.series.dealNo : 0,
    seats: seats, deal: d, hand: hand, history: state.history.slice(-CONFIG.historySize), result: res,
    watchers: state.watchers.map(function (w) { return w.name; }),
    rematch: state.phase === 'finished' && state.rematch ? rematchFor(state, me) : undefined,
    reserved: (state.reserved && state.phase === 'waiting') || undefined,
    next_left: state.phase === 'interlude' ? Math.max(0, (state.phaseDue - state.tick) / CONFIG.tickRate) : 0,
  };
}

function sendViews(state: TableState, dispatcher: nkruntime.MatchDispatcher, events: DealEvent[]): void {
  if (state.kind === 'friends') updateLabel(state, dispatcher);
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    if (!s.human || s.presence === null) continue;
    var mine = events.filter(function (e) { return e.t !== 'award' || e.seat === i; }).map(function (e) { return publicEvent(e, i); });
    dispatcher.broadcastMessage(OP_VIEW, JSON.stringify({view: viewFor(state, i, i), events: mine}), [s.presence]);
  }
  if (state.watchers.length === 0) return;
  var pub = events.filter(function (e) { return e.t !== 'award'; }).map(function (e) { return publicEvent(e, -1); });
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
  if (state.kind === 'public' && !state.reserved) {
    var ids = humansSeated(state).map(function (s) { return s.id; });
    var skills: {[id: string]: Skill} = {};
    try {
      skills = readSkills(nk, ids);
      if (ids.length > 1) state.skills = skills;
    }
    catch (e) { logger.warn('unrated table: %s', e); }
    state.botLevel = botLevelFor(ids.map(function (id) { return (skills[id] || initialSkill()).rating; }),
      state.mode === 'series' ? state.fee : 0);
  }
  while (state.seats.length < state.size) state.seats.push(newBot(state, nk));
  var order: number[] = [];
  for (var i = 0; i < state.seats.length; i++) order.push(i);
  state.series = new Series(state.mode, order, state.kind === 'public');
  state.result = null;
  state.moment = null;
  state.personal = newPersonal();
  state.shots = {};
  state.progress = {};
  state.endedAt = 0;
  state.rematch = null;
  state.awards = newAwards(state.kind === 'public' && state.mode === 'quick' && state.fee === 0 ? state.cfg.awardCap : 0);
  state.history = [];
  state.gameId = nk.uuidv4();
  state.startedAt = Date.now();
  for (var h = 0; h < state.seats.length; h++) {
    var s = state.seats[h];
    s.caught = 0;
    if (!s.human || s.left) continue;
    refreshLook(nk, logger, s);
    if (state.awards.cap > 0 && s.level) {
      if (!state.awards.bonuses) state.awards.bonuses = [];
      state.awards.bonuses[h] = clubPercent(s.level);
    }
    setActiveMatch(nk, s.id, ctx.matchId as string);
    saveGame(nk, logger, s.id, gameRecord(state, ctx.matchId as string, h, null, {}));
  }
  recordTable(nk, logger, state, false);
  logger.info('match start match=%s kind=%s mode=%s fee=%d seats=%d humans=%d',
    ctx.matchId, state.kind, state.mode, state.fee, state.seats.length, humansSeated(state).length);
  return beginDeal(state, logger, ctx);
}

function beginDeal(state: TableState, logger: nkruntime.Logger, ctx: nkruntime.Context): DealEvent[] {
  state.seed = cryptoSeedFromRng(state);
  var dealRng = makeRng(state.seed);
  var series = state.series as Series;
  state.deal = series.nextDeal(dealRng);
  state.phase = 'playing';
  state.result = null;
  for (var i = 0; i < state.seats.length; i++) state.seats[i].ready = state.seats[i].bot;
  state.history.push({t: 'deal', seat: -1, count: series.dealNo});
  logger.info('match deal match=%s deal=%d seed=%d first=%d players=%d', ctx.matchId, series.dealNo, state.seed, series.firstSeat, state.deal.players.length);
  var events = state.deal.takeEvents();
  events.unshift({t: 'deal', seat: -1, count: series.dealNo});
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
  if (seat.bot || nobody) {
    state.actDue = state.tick + (nobody ? 1 : botDelay(state, state.cfg.botMinSec, state.cfg.botMaxSec));
  } else if (seat.away) {
    state.actDue = state.tick + botDelay(state, state.cfg.autoMinSec, state.cfg.autoMaxSec);
  } else {
    var limit = state.timer > 0 ? state.timer : seat.presence === null ? state.cfg.offlineTurnSec : 0;
    if (limit > 0) state.turnDeadline = state.tick + secTicks(limit + state.cfg.turnGraceSec);
  }
  state.turnStarted = state.tick;
}

/** A bot of the table itself, not one playing for a person who left. */
function isTableBot(s: Seat): boolean {
  return s.bot && !s.human;
}

function afterAction(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context, manual: boolean = false): void {
  var deal = state.deal as Deal;
  if (deal.phase !== 'done' && deal.rounds > CONFIG.maxDealRounds) {
    logger.error('match deal_round_cap match=%s rounds=%d', ctx.matchId, deal.rounds);
    deal.phase = 'done';
  }
  var events = deal.takeEvents();
  notePersonalStats(state, events, manual);
  recordHistory(state, events);
  if (events.some(function (e) { return e.t === 'reveal'; })) noteMoment(state);
  countCaught(state, events, manual);
  queueBotReactions(state, events);
  // After the public log: an award is news for its owner only (sendViews).
  // A table's bot earns signs by its own moves too: a result without them would tell bots from people.
  var own = manual || events.some(function (e) { return (e.t === 'play' || e.t === 'reveal') && isTableBot(state.seats[e.seat]); });
  events = events.concat(noteAwards(state.awards, deal, events, own, CONFIG.awards).map(function (a): DealEvent {
    return {t: 'award', seat: a.seat, no: a.no, awards: a.items};
  }));
  if (deal.phase === 'done') {
    events = events.concat(endDeal(state, nk, logger, dispatcher, ctx));
  } else {
    scheduleTurn(state);
  }
  sendViews(state, dispatcher, events);
}

/** Liars caught: only checks the player made, not the server's moves for an absent one. */
function countCaught(state: TableState, events: DealEvent[], manual: boolean): void {
  if (!manual) return;
  for (var i = 0; i < events.length; i++) {
    var e = events[i];
    if (e.t !== 'reveal' || e.truth) continue;
    var s = state.seats[e.seat];
    if (s && s.human && !s.left && !s.away) s.caught++;
  }
}

function endDeal(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): DealEvent[] {
  var series = state.series as Series;
  var deal = state.deal as Deal;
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

/** The moment, the player's own numbers and experience, the same for the final view and for «Игры». Call it only
 *  once the game is over: the moment holds cards nobody has seen. */
function resultExtra(state: TableState, own: number): ResultExtra {
  var extra: ResultExtra = {};
  if (own < 0) return extra;
  if (state.progress[own]) extra.progress = state.progress[own];
  if (state.kind !== 'public' || state.mode !== 'quick') return extra;
  if (state.moment) extra.moment = state.moment;
  var stats = state.personal.seats[own];
  if (stats) extra.personalStats = {passedBluffs: stats.passedBluffs, catches: stats.catches, maxPile: stats.maxPile};
  if (state.shots[own]) extra.contracts = state.shots[own];
  return extra;
}

/** What the player of seat `me` keeps about this game in «Игры»; `placements` null while it runs.
 *  `prizes` = what each seat gets, bonuses (`awards`) included; a forfeit burns it. */
function gameRecord(state: TableState, matchId: string, me: number, placements: number[][] | null, prizes: {[seat: number]: number}, awards: {[seat: number]: AwardItem[]} = {}): GameRecord {
  var deal = state.deal;
  var players: GamePlayer[] = state.seats.map(function (s, i) {
    var index = placements && state.mode === 'quick' ? dealIndex(state, i) : -1;
    var player: GamePlayer = {
      name: s.name, avatar: s.avatar, place: placements ? placeOf(placements, i) : 0,
      minus: deal && index >= 0 ? deal.players[index].minus.length : -1, me: i === me, forfeit: s.forfeit,
      coins: s.forfeit ? 0 : prizes[i] || 0, seat: i,
    };
    if (placements && i !== me && (state.kind === 'public' || s.human)) {
      player.card = {cups: s.cups, level: s.level, title: s.title, respect: s.respect};
    }
    if (awards[i]) player.awards = awards[i];
    return player;
  });
  var coins = state.seats[me].forfeit ? 0 : prizes[me] || 0;
  players.sort(function (a, b) { return a.place - b.place; });
  return {
    id: state.gameId, match: matchId, kind: state.kind, mode: state.mode, size: state.seats.length, fee: state.fee,
    started: state.startedAt, ended: placements ? state.endedAt || Date.now() : 0,
    place: placements ? placeOf(placements, me) : 0, coins: coins, forfeit: state.seats[me].forfeit, players: players,
  };
}

/** The chips and the result into everybody's «Игры», unseen until the client opens it (bc_game_seen); who is not looking at the table also gets a message in the app. */
function reportResults(state: TableState, placements: number[][], prizes: {[seat: number]: number}, awards: {[seat: number]: AwardItem[]}, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    if (!s.human) continue;
    // One player's storage failure never stops the others' results.
    try {
      var record = gameRecord(state, ctx.matchId as string, i, placements, prizes, awards);
      record.contacts = state.seats.map(function (player, seat) {
        return seat !== i && (state.kind === 'public' || player.human) ? player.id : '';
      });
      record.extra = resultExtra(state, i);
      record.seen = false;
      if (record.coins > 0) {
        var meta = {match: ctx.matchId, place: record.place, bonus: awardTotal(awards[i] || [])};
        if (!payAndSaveGame(nk, logger, s.id, record, meta)) {
          holdPrize(state, s.id, record, meta, logger, ctx);
          continue; // Not paid: no message of a prize.
        }
      } else {
        saveGame(nk, logger, s.id, record);
      }
      if (!isAtTable(state, s)) notifyResult(nk, logger, ctx, s.id, record);
    } catch (e) {
      logger.error('match report_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
    }
  }
}

function notifyResult(nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context, userId: string, record: GameRecord): void {
  try {
    nk.notificationSend(userId, 'game_result', {
      kind: record.kind, mode: record.mode, fee: record.fee, place: record.place, coins: record.coins, forfeit: record.forfeit,
    }, NOTIFY_GAME_RESULT, null, false);
  } catch (e) {
    logger.error('match notify_failed match=%s user=%s error=%s', ctx.matchId, userId, String(e));
  }
}

/** A prize the end could not pay: the table tries again (retryPrizes) and says nothing of it meanwhile. */
function holdPrize(state: TableState, userId: string, record: GameRecord, meta: {[k: string]: any}, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  state.payouts.push({user: userId, game: record.id, record: record, meta: meta, since: state.tick, due: state.tick + secTicks(CONFIG.prizeRetrySec), parked: false});
  logger.warn('match prize_pending match=%s user=%s game=%s coins=%d', ctx.matchId, userId, record.id, record.coins);
}

/** «Контракты дня» of everybody at a finished free quick table, apart from the prizes: neither stops the other. */
function countContracts(state: TableState, placements: number[][], nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  if (state.kind !== 'public' || state.mode !== 'quick' || state.fee > 0 || !state.cfg.contracts) return;
  var deal = state.deal as Deal;
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    if (!s.human) continue;
    var facts = s.forfeit ? noFacts()
      : contractFacts(state.personal, i, placeOf(placements, i), state.seats.length, deal.players[deal.indexOfSeat(i)].minus.length === 0);
    var shot = applyContracts(nk, logger, s.id, state.gameId, state.endedAt, facts, contractPrices(state.cfg));
    if (shot) {
      state.shots[i] = shot;
      continue;
    }
    state.contracts.push({user: s.id, game: state.gameId, seat: i, facts: facts, due: state.tick + secTicks(CONFIG.prizeRetrySec), parked: false});
    logger.warn('match contracts_pending match=%s user=%s game=%s', ctx.matchId, s.id, state.gameId);
  }
}

/** Contracts the end could not count: again (a repeat adds nothing: receipt), and into storage when it fails. */
function retryContracts(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  if (state.contracts.length === 0) return;
  var counted = false;
  state.contracts = state.contracts.filter(function (c) {
    if (state.tick < c.due) return true;
    var shot = applyContracts(nk, logger, c.user, c.game, state.endedAt, c.facts, contractPrices(state.cfg));
    if (shot) {
      logger.info('match contracts_late match=%s user=%s game=%s', ctx.matchId, c.user, c.game);
      if (c.game === state.gameId) state.shots[c.seat] = shot;
      counted = true;
      if (c.parked) dropParkedContracts(nk, logger, c.user, c.game);
      return false;
    }
    if (!c.parked) c.parked = parkContracts(nk, logger, c.user, c.game, state.endedAt, c.facts);
    c.due = state.tick + secTicks(CONFIG.prizeRetrySec);
    return true;
  });
  if (counted) sendViews(state, dispatcher, []);
}

/** A game's experience or boards the end could not write: kept with what it gave, for retryProgress. */
function holdProgress(state: TableState, seat: number, parts: XpPart[], prestige: number, won: boolean | undefined, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  var s = state.seats[seat];
  if (!state.progressPending) state.progressPending = [];
  var tournament = prizeTournament(state, s);
  state.progressPending.push({tournament: tournament, user: s.id, game: state.gameId, seat: seat, who: {id: s.id, name: s.name, avatar: s.avatar, comparisons: s.comparisons},
    parts: parts, prestige: prestige, won: won, ended: state.endedAt, due: state.tick + secTicks(CONFIG.prizeRetrySec),
    parked: parkProgress(nk, logger, s, state.gameId, parts, prestige, state.endedAt, won, tournament, state.mode === 'series' ? state.fee : undefined)});
  logger.warn('match progress_pending match=%s user=%s game=%s', ctx.matchId, s.id, state.gameId);
}

/** Progress the end could not finish: again (a repeat adds nothing: receipt; boards are BEST of the totals),
 *  and into storage when it fails, so bc_profile finishes it even after the table closed. Told once saved. */
function retryProgress(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  if (!state.progressPending || state.progressPending.length === 0) return;
  var told = false;
  state.progressPending = state.progressPending.filter(function (p) {
    if (state.tick < p.due) return true;
    var done: ProgressOutcome = {saved: false, boards: false, shot: null};
    try {
      done = applyProgress(nk, logger, p.who, p.parts, p.prestige, p.game, p.ended, p.won, p.tournament, state.mode === 'series' ? state.fee : undefined);
    } catch (e) {
      logger.error('match progress_retry_failed match=%s user=%s game=%s error=%s', ctx.matchId, p.user, p.game, String(e));
    }
    if (done.shot && p.game === state.gameId && !state.progress[p.seat]) {
      state.progress[p.seat] = done.shot;
      told = true;
    }
    if (done.saved && done.boards) {
      logger.info('match progress_late match=%s user=%s game=%s', ctx.matchId, p.user, p.game);
      if (p.parked) dropParkedProgress(nk, logger, p.user, p.game);
      return false;
    }
    if (!p.parked) p.parked = parkProgress(nk, logger, p.who, p.game, p.parts, p.prestige, p.ended, p.won, p.tournament, state.mode === 'series' ? state.fee : undefined);
    p.due = state.tick + secTicks(CONFIG.prizeRetrySec);
    return true;
  });
  if (told) sendViews(state, dispatcher, []);
}

/** Whether this user's prize of the game on the table still waits for its payment. */
function prizeWaiting(state: TableState, userId: string): boolean {
  return state.payouts.some(function (p) { return p.user === userId && p.game === state.gameId; });
}

/** A held prize, uncounted contracts or unsaved progress not yet in storage: the table must not close and lose it. */
function holdsPrizes(state: TableState): boolean {
  return state.payouts.some(function (p) { return !p.parked; }) || state.contracts.some(function (c) { return !c.parked; })
    || (state.progressPending || []).some(function (p) { return !p.parked; });
}

/** Whoever deleted the account has nothing to be written to: storage refuses it for good, and the table would
 *  try and stay open for ever. Asked only when a retry is due; no answer = nobody is dropped. */
function dropDeletedPlayers(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): void {
  var held: {user: string; due: number}[] = [];
  held = held.concat(state.payouts, state.contracts, state.progressPending || []);
  var ids: string[] = [];
  held.forEach(function (p) { if (state.tick >= p.due && ids.indexOf(p.user) < 0) ids.push(p.user); });
  if (ids.length === 0) return;
  var gone: string[] = [];
  try {
    var users = nk.usersGetId(ids);
    if (!users) return;
    var known: string[] = [];
    for (var i = 0; i < users.length; i++) known.push(users[i].userId);
    gone = ids.filter(function (id) { return known.indexOf(id) < 0; });
  } catch (e) {
    logger.warn('match users_read_failed match=%s error=%s', ctx.matchId, String(e));
  }
  if (gone.length === 0) return;
  var stays = function (p: {user: string}) { return gone.indexOf(p.user) < 0; };
  state.payouts = state.payouts.filter(stays);
  state.contracts = state.contracts.filter(stays);
  state.progressPending = (state.progressPending || []).filter(stays);
  gone.forEach(function (id) { logger.info('match pending_dropped match=%s user=%s reason=account_deleted', ctx.matchId, id); });
}

/** Pay held prizes again (a repeat pays nothing: receipt); keep one in storage when it fails, so it is
 *  paid later even if the table closes. Told to the player only once paid. */
function retryPrizes(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  if (state.payouts.length === 0) return;
  var keep: PendingPrize[] = [];
  var paid = false;
  for (var i = 0; i < state.payouts.length; i++) {
    var p = state.payouts[i];
    if (state.tick < p.due) {
      keep.push(p);
      continue;
    }
    if (payAndSaveGame(nk, logger, p.user, p.record, p.meta)) {
      logger.info('match prize_paid_late match=%s user=%s game=%s coins=%d', ctx.matchId, p.user, p.game, p.record.coins);
      paid = true;
      if (p.parked) {
        try {
          nk.storageDelete([{collection: PRIZE_PENDING, key: p.game, userId: p.user}]);
        } catch (e) {
          logger.warn('match prize_unpark_failed match=%s user=%s game=%s error=%s', ctx.matchId, p.user, p.game, String(e));
        }
      }
      var seat = seatOfUser(state, p.user);
      if (seat < 0 || !isAtTable(state, state.seats[seat])) notifyResult(nk, logger, ctx, p.user, p.record);
      continue;
    }
    if (!p.parked) {
      try {
        parkPrize(nk, p.user, p.record, p.meta);
        p.parked = true;
        logger.warn('match prize_parked match=%s user=%s game=%s coins=%d', ctx.matchId, p.user, p.game, p.record.coins);
      } catch (e) {
        logger.error('match prize_park_failed match=%s user=%s game=%s error=%s', ctx.matchId, p.user, p.game, String(e));
      }
    }
    var prolonged = state.tick - p.since > secTicks(CONFIG.prizeRetrySlowAfterSec);
    p.due = state.tick + secTicks(prolonged ? 60 : CONFIG.prizeRetrySec);
    keep.push(p);
  }
  state.payouts = keep;
  if (paid) sendViews(state, dispatcher, []);
}

/** Placements, experience, prestige, prizes (public tables only; bots and players who left a running game get nothing),
 *  records for «Игры», recent players. */
function finishTable(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger, ctx: nkruntime.Context): DealEvent[] {
  if (state.phase === 'finished') return [];
  state.endedAt = Date.now();
  var series = state.series as Series;
  var placements = series.placements();
  compareSeats(state, placements);
  var prizes = prizesFor(placements, state.kind, state.mode, state.fee, state.size);
  // What the result shows: the prize of every place, a bot's too (bots look like players), 0 after a forfeit.
  var shown: {[seat: number]: number} = {};
  var awards: {[seat: number]: AwardItem[]} = {};
  var prestige = prestigeFor(placements, state.kind, state.fee, state.size);
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    var coins = prizes[i] || 0;
    shown[i] = s.forfeit ? 0 : coins;
    if ((!s.human || s.forfeit) && coins > 0) logger.info('match prize_burned match=%s seat=%d coins=%d', ctx.matchId, i, coins);
    var won = state.kind === 'public' && s.human
      ? !s.forfeit && !s.away && placements[0].length === 1 && placements[0][0] === i : undefined;
    if (s.forfeit) {
      if (won !== undefined && !applyProgress(nk, logger, s, [], 0, state.gameId, state.endedAt, won).boards)
        holdProgress(state, i, [], 0, won, nk, logger, ctx);
      continue;
    }
    finishAwards(state.awards, state.deal as Deal, i, CONFIG.awards);
    var earned = state.awards.seats[i] ? state.awards.seats[i].items : [];
    if (earned.length > 0) {
      awards[i] = earned;
      shown[i] += awardTotal(earned);
    }
    if (!s.human) continue; // Shown only: reportResults pays people alone.
    try {
      clearActiveMatch(nk, s.id, ctx.matchId as string);
    } catch (e) {
      logger.error('match active_clear_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
    }
    // An absent player keeps what the seat won, but earns no experience for the server's moves.
    var parts = s.away ? [] : xpParts(placements, i, s.caught);
    if (parts.length > 0 || prestige[i] > 0 || won !== undefined) {
      var done: ProgressOutcome = {saved: false, boards: false, shot: null};
      try {
        done = applyProgress(nk, logger, s, parts, prestige[i] || 0, state.gameId, state.endedAt, won, prizeTournament(state, s), state.mode === 'series' ? state.fee : undefined);
        if (done.shot) state.progress[i] = done.shot;
      } catch (e) {
        logger.error('match progress_failed match=%s user=%s error=%s', ctx.matchId, s.id, String(e));
      }
      if (!done.saved || !done.boards) holdProgress(state, i, parts, prestige[i] || 0, won, nk, logger, ctx);
    }
  }
  // Before reportResults: a legacy profile's count is derived from «Игры», which must not hold this game yet.
  if (state.kind === 'public' && state.mode === 'quick' && state.fee === 0) {
    for (var c = 0; c < state.seats.length; c++) {
      var cs = state.seats[c];
      if (!cs.human || cs.presence === null || cs.left || cs.forfeit) continue;
      try {
        addCompletedGame(nk, cs.id);
      } catch (e) {
        logger.error('match completed_failed match=%s user=%s error=%s', ctx.matchId, cs.id, String(e));
      }
    }
  }
  if (state.kind === 'public' && state.mode === 'series') {
    logger.info('cup finished fee=%d durationMs=%d rounds=%d humans=%d forfeits=%d', state.fee,
      state.endedAt - state.startedAt, series.dealNo, state.seats.filter(function (p) { return p.human; }).length,
      state.seats.filter(function (p) { return p.forfeit; }).length);
  }
  countContracts(state, placements, nk, logger, ctx); // First: the records keep what it gave. It never throws.
  reportResults(state, placements, shown, awards, nk, logger, ctx);
  var humans = humansSeated(state);
  for (var h = 0; h < humans.length; h++) {
    var others: RecentPlayer[] = humans.filter(function (o) { return o.id !== humans[h].id; })
      .map(function (o) { return {id: o.id, name: o.name, avatar: o.avatar, time: Date.now()}; });
    try {
      if (others.length > 0) addRecent(nk, humans[h].id, others);
    } catch (e) {
      logger.error('match recent_failed match=%s user=%s error=%s', ctx.matchId, humans[h].id, String(e));
    }
  }
  recordTable(nk, logger, state, true);
  state.phase = 'finished';
  state.phaseDue = state.tick + secTicks(state.cfg.finishedSec);
  state.rematch = newRematch(state);
  var last = series.lastResult;
  state.result = {
    standings: last ? last.standings : [], out: last ? last.out : [], placements: placements, prizes: shown, awards: awards, final: true,
  };
  logger.info('match finish match=%s placements=%s prizes=%s awards=%s', ctx.matchId, JSON.stringify(placements), JSON.stringify(shown), JSON.stringify(awards));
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
      handleReact(state, seat, m.sender, data, nk, logger, dispatcher, ctx);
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
        resetRoom(state, nk, logger);
        logger.info('match again match=%s seats=%d', ctx.matchId, state.seats.length);
        sendViews(state, dispatcher, []);
      }
      return;
    case OP_REMATCH:
      voteRematch(state, seat, m.sender, data, nk, logger, dispatcher, ctx);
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
    var cards = Array.isArray(data.cards) ? data.cards.map(Number) : [];
    err = deal.play(index, cards, Number(data.rank));
    logger.info('match move match=%s seat=%d kind=%s count=%d claim=%d err=%s', ctx.matchId, seat,
      deal.phase === 'reply' && err === '' && deal.packets.length === 1 ? 'open' : 'play', cards.length, deal.rank, err || 'ok');
  } else {
    err = deal.check(index, Number(data.index));
    logger.info('match check match=%s seat=%d pick=%d err=%s', ctx.matchId, seat, Number(data.index), err || 'ok');
  }
  if (err) return sendError(dispatcher, m.sender, err);
  state.seats[seat].skips = 0;
  afterAction(state, nk, logger, dispatcher, ctx, true);
}

function handleReact(state: TableState, seat: number, sender: nkruntime.Presence, data: any, nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, ctx: nkruntime.Context): void {
  if (seat < 0) return;
  var kind = String(data.kind);
  var id = Number(data.id);
  var reward = reactionReward(kind, id);
  if (reward === null) return sendError(dispatcher, sender, 'bad_reaction');
  var s = state.seats[seat];
  var now = state.tick;
  var windowTicks = secTicks(state.cfg.reactWindowSec);
  s.reacts = s.reacts.filter(function (t) { return now - t < windowTicks; });
  var lastAt = s.reacts.length ? s.reacts[s.reacts.length - 1] : -1000000;
  if (now - lastAt < secTicks(state.cfg.reactGapSec) || s.reacts.length >= state.cfg.reactMax) return sendError(dispatcher, sender, 'reaction_rate');
  s.reacts.push(now);
  var target = kind === 'throw' ? Number(data.target) : -1;
  if (kind === 'throw' && (!state.seats[target] || target === seat)) return sendError(dispatcher, sender, 'bad_target');
  if (reward && !mayReact(s, reward, nk, logger)) {
    logger.info('match reaction_locked match=%s seat=%d reward=%s', ctx.matchId, seat, reward);
    return sendError(dispatcher, sender, 'reaction_locked');
  }
  broadcastReaction(state, dispatcher, seat, kind, id, target);
}

/** The sender owns the prize that opens this reaction. One not known here may have been given since the game began
 *  (on another device): it is looked up once more, as often as the pause between reactions allows. */
function mayReact(seat: Seat, reward: string, nk: nkruntime.Nakama, logger: nkruntime.Logger): boolean {
  if (seat.reactions && seat.reactions.indexOf(reward) >= 0) return true;
  try {
    var obj = readObject(nk, seat.id, LEVEL_ITEMS_KEY);
    seat.reactions = ownedReactions(rewardsBox(obj && obj.value).items).concat(passReactions(nk, seat.id));
  } catch (e) {
    logger.warn('match reactions_unknown user=%s error=%s', seat.id, String(e));
    return false;
  }
  return seat.reactions.indexOf(reward) >= 0;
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
function resetRoom(state: TableState, nk: nkruntime.Nakama, logger: nkruntime.Logger): void {
  state.seats = state.seats.filter(function (s) { return !s.human || (!s.left && s.presence !== null); });
  for (var i = 0; i < state.seats.length; i++) {
    var s = state.seats[i];
    s.away = false;
    s.skips = 0;
    s.ready = false;
    s.respected = [];
  }
  // Keep seated players first, then waiting friends, then fill remaining places with existing bots.
  var bots = state.seats.filter(function (s) { return !s.human; });
  var excess = Math.min(bots.length, Math.max(0, state.seats.length + state.watchers.length - state.size));
  if (excess) state.seats = state.seats.filter(function (s) { return s.human || excess-- <= 0; });
  while (state.watchers.length > 0 && state.seats.length < state.size) {
    var w = state.watchers.shift() as Watcher;
    state.seats.push(humanSeat(nk, logger, w.id, w.presence));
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
  s.exitKind = cost;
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
  if (state.phase === 'waiting' && state.reserved && !voluntary) {
    s.presence = null; // Agreed to this game: the seat waits for the way back.
    logger.info('match reserved_lost match=%s seat=%d', ctx.matchId, seat);
  } else if (state.phase === 'waiting') {
    if (state.reserved) clearActiveMatch(nk, s.id, ctx.matchId as string);
    if (s.paid > 0) {
      try {
        changeChips(nk, logger, s.id, s.paid, 'fee_refund', {match: ctx.matchId});
      } catch (e) {
        logger.error('match refund_failed user=%s error=%s', s.id, String(e));
      }
    }
    if (s.queuedAt) recordCancellation(nk, logger, s, state, voluntary);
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
    if (!voluntary && state.phase !== 'finished') s.lostLink = true;
    dropRematchVote(state, s.id);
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
  var size = kind === 'public' ? publicSizeFor(mode, params.size) || CONFIG.defaultSeats[mode] : CONFIG.roomSizes.indexOf(Number(params.size)) >= 0 ? Number(params.size) : CONFIG.roomSizes[0];
  var tuning = loadTuning(ctx, nk, logger);
  var reserved = kind === 'public' ? reservedUsers(params) : [];
  var state: TableState = {
    kind: kind, mode: mode, fee: fee,
    size: size,
    timer: kind === 'public' ? tuning.values.turnSec : CONFIG.roomTimers[0],
    phase: 'waiting', seats: reserved.map(function (id) { return humanSeat(nk, logger, id, null); }), watchers: [], host: String(params.host || ''), code: String(params.code || ''),
    company: String(params.company || ''),
    searchDeadline: reserved.length > 0 ? secTicks(CONFIG.rematchJoinSec) : 0, series: null, deal: null, rng: new SeedRng(cryptoSeed(nk)), seed: 0, gameId: '', startedAt: 0, endedAt: 0,
    actDue: 0, turnDeadline: 0, turnStarted: 0, revealDue: 0, phaseDue: 0, emptySince: 0,
    history: [], result: null, moment: null, personal: newPersonal(), awards: newAwards(0), reactQueue: [], payouts: [], shots: {}, contracts: [], progress: {}, progressPending: [], rematch: null, reserved: reserved.length > 0, label: '', tick: 0, cfg: tuning.values,
  };
  state.label = JSON.stringify({k: kind, m: mode, s: size, f: fee, o: kind === 'public' && !state.reserved ? 1 : 0, u: reserved});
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
  if (state.kind === 'public') {
    if (state.reserved || state.phase !== 'waiting' || state.seats.length >= state.size) return {state: state, accept: false, rejectMessage: 'table_full'};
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
      dropRematchVote(state, s.id); // Agreed before the connection was lost: that is not a yes now.
      refreshLook(nk, logger, s);
      logger.info('match rejoin match=%s seat=%d', ctx.matchId, seat);
      scheduleTurnIfActor(state, seat);
      continue;
    }
    if (state.phase === 'waiting' && state.seats.length < state.size) {
      var ns = humanSeat(nk, logger, p.userId, p);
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
      if (state.kind === 'public' && !state.reserved) ns.queuedAt = Date.now();
      state.seats.push(ns);
      if (state.kind === 'public' && state.searchDeadline === 0) state.searchDeadline = tick + secTicks(state.cfg.searchSec);
      logger.info('match seat match=%s user=%s seat=%d paid=%d', ctx.matchId, p.userId, state.seats.length - 1, ns.paid);
    } else {
      state.watchers.push({id: p.userId, name: displayNameOf(nk, p.userId), presence: p});
      logger.info('match watcher match=%s user=%s', ctx.matchId, p.userId);
    }
  }
  var events: DealEvent[] = [];
  if (state.phase === 'waiting' && state.kind === 'public' && (state.reserved ? everybodyCame(state) : state.seats.length >= state.size)) {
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

  stepRematch(state, nk, logger, dispatcher, ctx);
  dropDeletedPlayers(state, nk, logger, ctx);
  retryPrizes(state, nk, logger, dispatcher, ctx);
  retryContracts(state, nk, logger, dispatcher, ctx);
  retryProgress(state, nk, logger, dispatcher, ctx);
  // A prize not yet paid nor kept in storage lives only here: the table stays until it is one or the other.
  var holding = holdsPrizes(state);

  switch (state.phase) {
    case 'waiting':
      if (state.kind === 'public' && !state.reserved && tick < state.searchDeadline) updateLabel(state, dispatcher);
      // A new table waits for its first player; an abandoned lobby closes.
      if (!state.reserved && !holding && !anyone && state.emptySince > 0 && tick - state.emptySince > secTicks(state.cfg.emptyRoomSec)) return null;
      if (state.kind === 'public' && (state.reserved || state.seats.length > 0) && state.searchDeadline > 0
        && (tick >= state.searchDeadline || (state.reserved && anyone && everybodyCame(state)))) {
        if (state.reserved && connectedHumans(state).length < 2) {
          connectedHumans(state).forEach(function (s) {
            sendError(dispatcher, s.presence as nkruntime.Presence, 'rematch_empty');
          });
          state.seats.forEach(function (s) { clearActiveMatch(nk, s.id, ctx.matchId as string); });
          logger.info('rematch too_few match=%s seats=%d', ctx.matchId, state.seats.length);
          return null;
        }
        sendViews(state, dispatcher, startTable(state, nk, logger, dispatcher, ctx));
        updateLabel(state, dispatcher);
      }
      break;
    case 'playing':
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
      if (holding) break;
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
      (state.series as Series).stopIfDecided(deal);
      afterAction(state, nk, logger, dispatcher, ctx);
    }
    return;
  }
  if (deal.phase !== 'open' && deal.phase !== 'reply') return;
  var seatIndex = deal.players[deal.actor].seat;
  var seat = state.seats[seatIndex];
  if (state.actDue > 0 && tick >= state.actDue) {
    botAct(deal, BOT_STYLES[seat.style % BOT_STYLES.length], state.rng, isTableBot(seat) ? state.botLevel : 0);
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
  if (data === 'refresh_company' && state.kind === 'friends' && state.code) {
    var row = nk.storageRead([{collection: ROOM_CODES, key: state.code, userId: SYSTEM_USER}])[0];
    if (row && row.value.matchId === ctx.matchId && row.value.company) {
      state.company = row.value.company;
      if (state.phase === 'waiting') {
        if (row.value.size > state.size && CONFIG.roomSizes.indexOf(row.value.size) >= 0) {
          state.size = row.value.size;
          updateLabel(state, dispatcher);
        }
        sendViews(state, dispatcher, []);
      }
    }
    return {state: state, data: ''};
  }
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
