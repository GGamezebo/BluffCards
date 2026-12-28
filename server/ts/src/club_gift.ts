// «Подарок клуба»: one envelope per UTC day, seven in a cycle; only a confirmed claim moves the player on,
// missed days add nothing. Pure functions (no Nakama): the state, the view, the check of a claim.
// Storage and money: club_gift_store.ts. The day comes from the server clock only.

interface ClubGiftReward {
  /** Only 'chips' for now: another kind needs its own delivery and duplicate rules. */
  kind: string;
  amount: number;
}

interface ClubGiftSchedule {
  bonus?: number;
  id: string;
  rewards: ClubGiftReward[];
}

/** The one stored object of a player (CLUB_GIFT_KEY). No list of days. */
interface ClubGiftState {
  version: number;
  /** Envelopes received since the start. */
  total: number;
  /** UTC day of the last claim, '' = none yet. */
  lastDay: string;
  lastAmount: number;
  lastScheduleId: string;
  lastBonus?: number;
}

interface ClubGiftView {
  bonus: number;
  day: string;
  serverNowMs: number;
  nextUtcMs: number;
  scheduleId: string;
  rewards: ClubGiftReward[];
  total: number;
  /** 1..7: today's envelope, the received one once claimed. */
  slot: number;
  claimed: boolean;
  amount: number;
}

interface ClubGiftClaim {
  day: string;
  scheduleId: string;
  expectedTotal: number;
}

/** What a claim leads to: an error, a repeat of today's claim (nothing to pay) or a grant. */
interface ClubGiftDecision {
  error: string;
  repeat: boolean;
  amount: number;
  slot: number;
  next: ClubGiftState | null;
}

var CLUB_GIFT_VERSION = 1;
var CLUB_GIFT_DAY = /^\d{4}-\d{2}-\d{2}$/;

function newGiftState(): ClubGiftState {
  return {version: CLUB_GIFT_VERSION, total: 0, lastDay: '', lastAmount: 0, lastScheduleId: ''};
}

function isWhole(n: any, min: number): boolean {
  return typeof n === 'number' && isFinite(n) && n % 1 === 0 && n >= min && n <= 9007199254740991;
}

/** The stored value checked field by field; null = damaged (never read as a fresh start). */
function giftStateOf(value: any): ClubGiftState | null {
  if (!value || typeof value !== 'object') return null;
  if (value.version !== CLUB_GIFT_VERSION || !isWhole(value.total, 0) || !isWhole(value.lastAmount, 0)) return null;
  if (typeof value.lastDay !== 'string' || typeof value.lastScheduleId !== 'string') return null;
  if (value.total === 0) {
    if (value.lastDay !== '' || value.lastAmount !== 0 || value.lastScheduleId !== '') return null;
  } else {
    if (!CLUB_GIFT_DAY.test(value.lastDay) || !value.lastAmount || !value.lastScheduleId) return null;
    var start = contractDayStart(value.lastDay);
    if (!isFinite(start) || contractDayOf(start) !== value.lastDay) return null;
  }
  var stored: ClubGiftState = {version: value.version, total: value.total, lastDay: value.lastDay, lastAmount: value.lastAmount, lastScheduleId: value.lastScheduleId};
  if (isWhole(value.lastBonus, 1)) stored.lastBonus = value.lastBonus;
  return stored;
}

/** Seven chip rewards, each a whole positive amount. */
function giftScheduleValid(schedule: ClubGiftSchedule): boolean {
  if (!schedule || typeof schedule.id !== 'string' || schedule.id === '' || !(schedule.rewards instanceof Array)) return false;
  if (schedule.rewards.length !== CLUB_GIFT_CYCLE) return false;
  return schedule.rewards.every(function (r) { return r && r.kind === 'chips' && isWhole(r.amount, 1); });
}

function giftClaimedOn(state: ClubGiftState, day: string): boolean {
  return state.total > 0 && state.lastDay === day;
}

/** What the player sees now. null = the stored day is after today (the server clock went back). */
function giftView(state: ClubGiftState, nowMs: number, schedule: ClubGiftSchedule): ClubGiftView | null {
  var day = contractDayOf(nowMs);
  if (state.lastDay > day) return null;
  var claimed = giftClaimedOn(state, day);
  var slot = claimed ? (state.total - 1) % CLUB_GIFT_CYCLE + 1 : state.total % CLUB_GIFT_CYCLE + 1;
  return {
    bonus: claimed ? (state.lastBonus || 0) : schedule.bonus || 0,
    day: day, serverNowMs: nowMs, nextUtcMs: contractDayStart(day) + DAY_MS, scheduleId: schedule.id,
    rewards: schedule.rewards.map(function (r) { return {kind: r.kind, amount: r.amount}; }),
    total: state.total, slot: slot, claimed: claimed,
    amount: claimed ? state.lastAmount : schedule.rewards[slot - 1].amount,
  };
}

/** The payload of bc_club_gift_claim, or null when a field is missing or of a wrong type. */
function giftClaimOf(payload: any): ClubGiftClaim | null {
  if (!payload || typeof payload !== 'object') return null;
  if (typeof payload.day !== 'string' || !CLUB_GIFT_DAY.test(payload.day)) return null;
  if (typeof payload.scheduleId !== 'string' || payload.scheduleId === '') return null;
  if (!isWhole(payload.expectedTotal, 0)) return null;
  return {day: payload.day, scheduleId: payload.scheduleId, expectedTotal: payload.expectedTotal};
}

function giftDecision(error: string): ClubGiftDecision {
  return {error: error, repeat: false, amount: 0, slot: 0, next: null};
}

/** Checks a claim against the stored state, in this order: the clock, the day the player saw, a claim made
 *  today already (a repeat, nothing more to pay), the catalogue, the count the player saw. Errors:
 *  busy (stored day after today), old_day, stale. */
function decideGift(state: ClubGiftState, claim: ClubGiftClaim, nowMs: number, schedule: ClubGiftSchedule): ClubGiftDecision {
  var day = contractDayOf(nowMs);
  if (state.lastDay > day) return giftDecision('busy');
  if (claim.day !== day) return giftDecision('old_day');
  if (giftClaimedOn(state, day)) {
    return {error: '', repeat: true, amount: state.lastAmount, slot: (state.total - 1) % CLUB_GIFT_CYCLE + 1, next: null};
  }
  if (claim.scheduleId !== schedule.id || claim.expectedTotal !== state.total) return giftDecision('stale');
  var slot = state.total % CLUB_GIFT_CYCLE + 1;
  var amount = schedule.rewards[slot - 1].amount;
  return {
    error: '', repeat: false, amount: amount, slot: slot,
    next: {version: CLUB_GIFT_VERSION, total: state.total + 1, lastDay: day, lastAmount: amount, lastScheduleId: schedule.id, lastBonus: schedule.bonus},
  };
}
