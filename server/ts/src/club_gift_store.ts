// Storage and money of «Подарок клуба»: one object per player, written with its chips in one nk.multiUpdate,
// version-checked ('*' when new). A conflict reads again and checks the claim again, so two sessions, a double
// tap or a lost answer pay one envelope; a day change between attempts ends in old_day, never in tomorrow's.

interface GiftRead {
  state: ClubGiftState;
  /** '*' = nothing stored yet. */
  version: string;
}

interface GiftClaimResult {
  error: string;
  view: ClubGiftView | null;
  /** Chips this call added; 0 on a repeat or when an earlier lost answer had paid. */
  credited: number;
}

/** The player's object; a missing one is the start. null = unreadable or damaged (busy, never a new cycle). */
function readGift(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): GiftRead | null {
  var objects: nkruntime.StorageObject[];
  try {
    objects = nk.storageRead([{collection: COLLECTION, key: CLUB_GIFT_KEY, userId: userId}]) || [];
  } catch (e) {
    logger.error('club_gift read_failed user=%s error=%s', userId, String(e));
    return null;
  }
  if (objects.length === 0) return {state: newGiftState(), version: '*'};
  var state = giftStateOf(objects[0].value);
  if (!state) {
    logger.error('club_gift damaged user=%s', userId);
    return null;
  }
  return {state: state, version: objects[0].version};
}

/** The state and the chips together or not at all; throws when the object changed since it was read. */
function commitGift(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, next: ClubGiftState, version: string, slot: number): void {
  var changeset: {[key: string]: number} = {};
  changeset[WALLET_KEY] = next.lastAmount;
  nk.multiUpdate([], [{
    collection: COLLECTION, key: CLUB_GIFT_KEY, userId: userId, value: next, permissionRead: 0, permissionWrite: 0, version: version,
  }], [], [{userId: userId, changeset: changeset, metadata: {reason: 'club_gift', day: next.lastDay, slot: slot, scheduleId: next.lastScheduleId}}], true);
  // Committed: a failure of the report below must not look like a failure of the payment.
  try {
    var balance = chipsOf(nk, userId);
    logger.info('wallet change user=%s delta=%d balance=%d reason=club_gift', userId, next.lastAmount, balance);
    writeChipsRecord(nk, userId, balance);
  } catch (e) {
    logger.error('wallet leaderboard_failed user=%s error=%s', userId, String(e));
  }
}

function giftFailed(error: string): GiftClaimResult {
  return {error: error, view: null, credited: 0};
}

/** Today's envelope for the claim the player saw. Errors: busy, old_day, stale. */
function claimGift(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, claim: ClubGiftClaim, schedule: ClubGiftSchedule): GiftClaimResult {
  var problem = '';
  for (var attempt = 0; attempt < CLUB_GIFT_ATTEMPTS; attempt++) {
    var now = Date.now();
    var got = readGift(nk, logger, userId);
    if (!got) return giftFailed('busy');
    var decision = decideGift(got.state, claim, now, schedule);
    if (decision.error === 'busy') logger.error('club_gift future_day user=%s stored=%s', userId, got.state.lastDay);
    if (decision.error) {
      logger.info('club_gift refused user=%s error=%s', userId, decision.error);
      return giftFailed(decision.error);
    }
    if (decision.repeat || !decision.next) return {error: '', view: giftView(got.state, now, schedule), credited: 0};
    try {
      commitGift(nk, logger, userId, decision.next, got.version, decision.slot);
    } catch (e) {
      problem = String(e); // A newer object, a refusal or a lost answer: the next read tells which.
      continue;
    }
    logger.info('club_gift claim user=%s day=%s slot=%d amount=%d total=%d', userId, decision.next.lastDay, decision.slot, decision.amount, decision.next.total);
    return {error: '', view: giftView(decision.next, now, schedule), credited: decision.amount};
  }
  logger.error('club_gift claim_failed user=%s error=%s', userId, problem);
  return giftFailed('busy');
}
