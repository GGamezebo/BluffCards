// Per-seat counters for the result of one public quick game. No card IDs are retained.
interface PersonalStats {
  passedBluffs: number;
  catches: number;
  maxPile: number;
}

/** What «Контракты дня» need beyond the shown numbers; never sent to anyone as it is. */
interface PersonalDeeds {
  /** Made at least one own move. */
  moved: boolean;
  /** Voluntary catches in a row: now and the longest run. */
  streak: number;
  bestStreak: number;
  /** Checks that opened the only true card of the player's packet («Аферист»). */
  masks: number;
}

interface PersonalTracker {
  seats: {[seat: number]: PersonalStats};
  deeds: {[seat: number]: PersonalDeeds};
  pending: {author: number; bluff: boolean; mandatory: boolean; count: number; truths: number} | null;
}

function newPersonal(): PersonalTracker {
  return {seats: {}, deeds: {}, pending: null};
}

function statsAt(tracker: PersonalTracker, seat: number): PersonalStats {
  if (!tracker.seats[seat]) tracker.seats[seat] = {passedBluffs: 0, catches: 0, maxPile: 0};
  return tracker.seats[seat];
}

function deedsAt(tracker: PersonalTracker, seat: number): PersonalDeeds {
  if (!tracker.deeds[seat]) tracker.deeds[seat] = {moved: false, streak: 0, bestStreak: 0, masks: 0};
  return tracker.deeds[seat];
}

// Called only after accepted actions. A timeout is automatic even before the seat is marked away.
function notePersonalStats(state: TableState, events: DealEvent[], manual: boolean): void {
  var deal = state.deal;
  if (!deal || state.kind !== 'public' || state.mode !== 'quick') return;
  var tracker = state.personal;
  for (var i = 0; i < events.length; i++) {
    var e = events[i];
    var prev = tracker.pending;
    if (manual && (e.t === 'play' || e.t === 'reveal')) deedsAt(tracker, e.seat).moved = true;
    if (e.t === 'play') {
      if (!e.open && prev && prev.bluff && prev.author >= 0 && prev.author !== e.seat) {
        statsAt(tracker, prev.author).passedBluffs++;
      }
      // play() already replaced the packet. Capture its properties for the next response.
      var rank = deal.rank;
      var truths = deal.packet.filter(function (card) { return rankOf(card) === rank; }).length;
      tracker.pending = {
        author: manual ? e.seat : -1, bluff: truths < deal.packet.length, mandatory: deal.mandatory(),
        count: deal.packet.length, truths: truths,
      };
    } else if (e.t === 'reveal' && prev) {
      tracker.pending = null;
      if (!e.truth && manual && !prev.mandatory) statsAt(tracker, e.seat).catches++;
      if (manual && !prev.mandatory) {
        var checker = deedsAt(tracker, e.seat);
        checker.streak = e.truth ? 0 : checker.streak + 1;
        checker.bestStreak = Math.max(checker.bestStreak, checker.streak);
      }
      if (e.truth && prev.author >= 0 && prev.author !== e.seat && prev.truths === 1 && prev.count >= CONFIG.awards.maskPacket) {
        deedsAt(tracker, prev.author).masks++;
      }
      var winner = e.truth ? prev.author : (manual ? e.seat : -1);
      if (winner >= 0 && winner !== e.loser) {
        var stats = statsAt(tracker, winner);
        stats.maxPile = Math.max(stats.maxPile, e.count || 0);
      }
    }
  }
}
