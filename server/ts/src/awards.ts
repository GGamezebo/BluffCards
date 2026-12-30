// «Бонусы мастерства»: chips for good decisions in a public free quick game. Pure logic over the deal;
// prices, limits and thresholds are in CONFIG.awards. Only the seat's own player earns (`manual`): a person by
// their own moves, a table's bot by its moves (shown like a player's, never paid); never a timeout, an
// autopilot or a bot that plays for a person. The balance run (test/awards_balance.ts) uses this same file.

interface AwardRule {
  id: string;
  /** Chips for one. */
  coins: number;
  /** How many of these a player may get in one game. */
  limit: number;
}

interface AwardConfig {
  /** In order of importance: awards earned at once take what is left of the cap in this order. */
  rules: AwardRule[];
  /** series: voluntary catches in a row. */
  seriesLength: number;
  /** mask: fewest cards in the packet with one true card. */
  maskPacket: number;
  /** nerves: fewest cards in a packet of lies only. */
  nervesPacket: number;
  /** fan: fewest cards the loser of a check takes. */
  fanPile: number;
}

/** One kind of award of one player: how many times and the chips it really brought. */
interface AwardItem {
  id: string;
  count: number;
  coins: number;
}

interface AwardSeat {
  bonus?: number;
  basePaid?: number;
  /** Voluntary successful checks in a row. */
  streak: number;
  /** Made at least one own move. */
  moved: boolean;
  items: AwardItem[];
  /** Number of the last event told. Per seat: a gap would tell of somebody else's award. */
  no: number;
}

/** New awards of one seat, told to its owner only. `no` grows by one within a game: the client plays each once. */
interface AwardEvent {
  no: number;
  seat: number;
  items: AwardItem[];
}

interface AwardTracker {
  bonuses?: number[];
  /** Most bonus chips of one player in this game (live setting `awardCap`); 0 = no bonuses. */
  cap: number;
  seats: {[seat: number]: AwardSeat};
  /** The packet waiting for an answer, kept because the next move replaces it. */
  pending: {author: number; manual: boolean; count: number; truths: number; mandatory: boolean} | null;
}

function newAwards(cap: number): AwardTracker {
  return {cap: cap, seats: {}, pending: null};
}

function awardSeat(tracker: AwardTracker, seat: number): AwardSeat {
  if (!tracker.seats[seat]) tracker.seats[seat] = {streak: 0, moved: false, items: [], no: 0};
  if (tracker.bonuses && tracker.bonuses[seat]) tracker.seats[seat].bonus = tracker.bonuses[seat];
  return tracker.seats[seat];
}

function awardTotal(items: AwardItem[]): number {
  return items.reduce(function (sum, it) { return sum + it.coins; }, 0);
}

/** Give the earned kinds in order of importance, within limits and the cap. Returns what was really given. */
function giveAwards(who: AwardSeat, earned: string[], cap: number, cfg: AwardConfig): AwardItem[] {
  var given: AwardItem[] = [];
  for (var i = 0; i < cfg.rules.length; i++) {
    var rule = cfg.rules[i];
    if (earned.indexOf(rule.id) < 0) continue;
    var has: AwardItem | null = null;
    for (var k = 0; k < who.items.length; k++) if (who.items[k].id === rule.id) has = who.items[k];
    if (has && has.count >= rule.limit) continue;
    var base = who.basePaid === undefined ? awardTotal(who.items) : who.basePaid;
    var earnedBase = Math.min(rule.coins, cap - base);
    if (earnedBase <= 0) continue;
    var coins = earnedBase;
    if (who.bonus) {
      who.basePaid = base + earnedBase;
      coins = clubAmount(who.basePaid, who.bonus) - clubAmount(base, who.bonus);
    }
    if (!has) {
      has = {id: rule.id, count: 0, coins: 0};
      who.items.push(has);
    }
    has.count++;
    has.coins += coins;
    given.push({id: rule.id, count: 1, coins: coins});
  }
  return given;
}

/** Events of one accepted action. `manual`: the seat's own player made it, nobody for them. Call before the deal moves on. */
function noteAwards(tracker: AwardTracker, deal: Deal, events: DealEvent[], manual: boolean, cfg: AwardConfig): AwardEvent[] {
  var out: AwardEvent[] = [];
  function award(seat: number, earned: string[]): void {
    var given = giveAwards(awardSeat(tracker, seat), earned, tracker.cap, cfg);
    if (given.length > 0) out.push({no: ++awardSeat(tracker, seat).no, seat: seat, items: given});
  }
  for (var i = 0; i < events.length; i++) {
    var e = events[i];
    var prev = tracker.pending;
    if (e.t === 'play') {
      if (manual) awardSeat(tracker, e.seat).moved = true;
      if (!e.open && prev && prev.manual && prev.author !== e.seat && prev.truths === 0 && prev.count >= cfg.nervesPacket) {
        award(prev.author, ['nerves']);
      }
      // play() has already replaced the packet: keep what the answer to it needs.
      var rank = deal.rank;
      tracker.pending = {
        author: e.seat, manual: manual, count: deal.packet.length,
        truths: deal.packet.filter(function (c) { return rankOf(c) === rank; }).length, mandatory: deal.mandatory(),
      };
    } else if (e.t === 'reveal' && prev) {
      tracker.pending = null;
      if (manual) awardSeat(tracker, e.seat).moved = true;
      var earned: string[] = [];
      var big = (e.count || 0) >= cfg.fanPile && prev.author !== e.seat;
      if (e.truth) {
        if (manual && !prev.mandatory) awardSeat(tracker, e.seat).streak = 0;
        if (!prev.manual || prev.author === e.seat) continue;
        if (big) earned.push('fan');
        if (prev.count >= cfg.maskPacket && prev.truths === 1) earned.push('mask');
        award(prev.author, earned);
      } else if (manual && prev.author !== e.seat) {
        if (!prev.mandatory) {
          earned.push('lens');
          var who = awardSeat(tracker, e.seat);
          if (++who.streak === cfg.seriesLength) earned.push('series');
          who.streak = who.streak % cfg.seriesLength;
        }
        if (big) earned.push('fan');
        award(e.seat, earned);
      }
    }
  }
  return out;
}

/** «Безупречно», once the deal is over: no minuses, moved in person. */
function finishAwards(tracker: AwardTracker, deal: Deal, seat: number, cfg: AwardConfig): void {
  var who = tracker.seats[seat];
  var index = deal.indexOfSeat(seat);
  if (who && who.moved && index >= 0 && deal.players[index].minus.length === 0) giveAwards(who, ['shield'], tracker.cap, cfg);
}
