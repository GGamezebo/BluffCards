// «Момент партии»: one public episode of a finished public quick game, shown under its result.
// A check opened the only card of the claimed rank in a mixed packet. Pure logic over the deal;
// the match keeps the biggest such episode and puts it into the final view of a participant only.

/** What the result shows: the whole checked packet, the opened card, the claim and the pile taken. */
interface MatchMoment {
  /** Cards of the checked packet in the order they were put. */
  packet: number[];
  /** Index of the opened card in `packet`. */
  pick: number;
  /** Claimed rank of the round. */
  rank: number;
  /** Cards the checker took (the whole pile). */
  taken: number;
  /** Seat that put the packet. */
  author: number;
  /** Seat that checked and took the pile. */
  checker: number;
}

/** The moment of the reveal now on the table, or null when it is no moment. */
function momentOf(deal: Deal): MatchMoment | null {
  var r = deal.reveal;
  if (deal.phase !== 'reveal' || !r || deal.last < 0) return null;
  var packet = deal.packet;
  if (packet.length < CONFIG.momentMinPacket) return null;
  var matches = 0;
  for (var i = 0; i < packet.length; i++) if (rankOf(packet[i]) === r.rank) matches++;
  if (matches !== 1 || rankOf(packet[r.pick]) !== r.rank) return null;
  return {
    packet: packet.slice(), pick: r.pick, rank: r.rank, taken: r.count,
    author: deal.players[deal.last].seat, checker: deal.players[r.checker].seat,
  };
}

/** Public quick tables only: keep the biggest moment, a later one wins a tie. */
function noteMoment(state: TableState): void {
  if (state.kind !== 'public' || state.mode !== 'quick' || !state.deal) return;
  var m = momentOf(state.deal);
  if (!m) return;
  if (state.moment && m.taken < state.moment.taken) return;
  state.moment = m;
}

/** `result.moment` of the view: only the final result, only for someone who played at the table. */
function momentForView(state: TableState, own: number): MatchMoment | null {
  if (!state.moment || !state.result || !state.result.final || own < 0) return null;
  if (state.kind !== 'public' || state.mode !== 'quick') return null;
  return state.moment;
}
