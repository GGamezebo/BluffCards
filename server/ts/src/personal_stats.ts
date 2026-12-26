// Per-seat counters for the result of one public quick game. No card IDs are retained.
interface PersonalStats {
  passedBluffs: number;
  catches: number;
  maxPile: number;
}

interface PersonalTracker {
  seats: {[seat: number]: PersonalStats};
  pending: {author: number; bluff: boolean; mandatory: boolean} | null;
}

function statsAt(tracker: PersonalTracker, seat: number): PersonalStats {
  if (!tracker.seats[seat]) tracker.seats[seat] = {passedBluffs: 0, catches: 0, maxPile: 0};
  return tracker.seats[seat];
}

// Called only after accepted actions. A timeout is automatic even before the seat is marked away.
function notePersonalStats(state: TableState, events: DealEvent[], manual: boolean): void {
  var deal = state.deal;
  if (!deal || state.kind !== 'public' || state.mode !== 'quick') return;
  var tracker = state.personal;
  for (var i = 0; i < events.length; i++) {
    var e = events[i];
    var prev = tracker.pending;
    if (e.t === 'play') {
      if (!e.open && prev && prev.bluff && prev.author >= 0 && prev.author !== e.seat) {
        statsAt(tracker, prev.author).passedBluffs++;
      }
      // play() already replaced the packet. Capture its properties for the next response.
      var rank = deal.rank;
      tracker.pending = {
        author: manual ? e.seat : -1,
        bluff: deal.packet.some(function (card) { return rankOf(card) !== rank; }),
        mandatory: deal.mandatory(),
      };
    } else if (e.t === 'reveal' && prev) {
      tracker.pending = null;
      if (!e.truth && manual && !prev.mandatory) statsAt(tracker, e.seat).catches++;
      var winner = e.truth ? prev.author : (manual ? e.seat : -1);
      if (winner >= 0 && winner !== e.loser) {
        var stats = statsAt(tracker, winner);
        stats.maxPile = Math.max(stats.maxPile, e.count || 0);
      }
    }
  }
}
