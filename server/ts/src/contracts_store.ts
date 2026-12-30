// Storage and money of «Контракты дня». Every change of a day goes with its chips in one nk.multiUpdate:
// the day object is version-checked, the game receipt is create-only, so whatever repeats or meets (two
// tables ending together, a double tap, a lost answer) counts a game once and pays a goal or a chest once.

interface OpenedContracts {
  today: ContractDay;
  /** Chips of yesterday's chest given right now, 0 = none. */
  late: number;
}

function readContracts(nk: nkruntime.Nakama, userId: string, keys: string[]): {[key: string]: {value: any; version: string}} {
  var out: {[key: string]: {value: any; version: string}} = {};
  var objects = nk.storageRead(keys.filter(function (k) { return k !== ''; }).map(function (k) {
    return {collection: CONTRACTS, key: k, userId: userId};
  })) || [];
  for (var i = 0; i < objects.length; i++) out[objects[i].key] = {value: objects[i].value, version: objects[i].version};
  return out;
}

function contractWrite(userId: string, collection: string, key: string, value: any, version: string): nkruntime.StorageWriteRequest {
  return {collection: collection, key: key, userId: userId, value: value, permissionRead: 0, permissionWrite: 0, version: version};
}

/** Writes and chips together or not at all; throws when something is newer than what was read. */
function commitContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, writes: nkruntime.StorageWriteRequest[], coins: number, meta: {[k: string]: any}): void {
  var changeset: {[key: string]: number} = {};
  changeset[WALLET_KEY] = coins;
  nk.multiUpdate([], writes, [], coins > 0 ? [{userId: userId, changeset: changeset, metadata: meta}] : [], true);
  if (coins <= 0) return;
  // Committed: a failure of the report below must not look like a failure of the payment.
  try {
    var balance = chipsOf(nk, userId);
    logger.info('wallet change user=%s delta=%d balance=%d reason=%s', userId, coins, balance, meta.reason);
    writeChipsRecord(nk, userId, balance);
  } catch (e) {
    logger.error('wallet leaderboard_failed user=%s error=%s', userId, String(e));
  }
}

/** The pointer as stored: `owed` (absent in old pointers) = older days whose chest is ready and still shut,
 *  so a chest whose payout failed survives any number of new days. */
interface ContractPointerStored extends ContractPointer {
  owed?: string[];
}

/** Days of the pointer whose chest may still wait: its `prev` and its `owed`. */
function owedDays(pointer: ContractPointerStored | null): string[] {
  if (!pointer) return [];
  var days = (pointer.owed || []).concat(pointer.prev ? [String(pointer.prev)] : []);
  return days.filter(function (d, i) { return !!d && days.indexOf(d) === i; });
}

/** The day `key` as stored, or a new one with the write that names it the player's newest (`pointer`). */
function dayOrNew(nk: nkruntime.Nakama, userId: string, key: string, prices: ContractPrices): {day: ContractDay; version: string; writes: nkruntime.StorageWriteRequest[]} {
  var got = readContracts(nk, userId, [key, 'latest']);
  if (got[key]) return {day: got[key].value, version: got[key].version, writes: []};
  var pointer: ContractPointerStored | null = got['latest'] ? got['latest'].value : null;
  var last: string[] | null = null;
  var writes: nkruntime.StorageWriteRequest[] = [];
  if (pointer) {
    var waiting = owedDays(pointer).filter(function (d) { return d !== pointer!.day; });
    var olds = readContracts(nk, userId, [pointer.day].concat(waiting));
    var before = olds[pointer.day];
    last = before ? (before.value as ContractDay).goals.map(function (g) { return g.id; }) : [];
    // A game counted late may belong to a day before the newest one: the pointer never goes back.
    if (pointer.day < key) {
      // The new day pushes the old prev out of `prev`: a ready chest still shut there moves into `owed`.
      var owed = waiting.filter(function (d) {
        var old = olds[d];
        return !!old && contractsDone(old.value) && !old.value.chest.claimed;
      });
      var next: ContractPointerStored = {day: key, prev: pointer.day};
      if (owed.length > 0) next.owed = owed;
      writes.push(contractWrite(userId, CONTRACTS, 'latest', next, got['latest'].version));
    }
  } else {
    writes.push(contractWrite(userId, CONTRACTS, 'latest', {day: key, prev: ''}, '*'));
  }
  // Freeze the offer on creation. Already shown days keep their original prices.
  prices = bonusPrices(prices, playerClubPercent(nk, userId));
  return {day: newContractDay(key, pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, userId, key, last), prices), version: '*', writes: writes};
}

/** Adds a finished game to the day it ended in and pays the goals it closed. Once per game: a repeat returns
 *  what the first time gave. The chest of a day already over opens by itself. null = nothing was written. */
function applyContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, gameId: string, ended: number, facts: ContractFacts, prices: ContractPrices): ContractShot | null {
  var problem = '';
  for (var attempt = 0; attempt < 5; attempt++) {
    try {
      var receipt = nk.storageRead([{collection: CONTRACT_RECEIPTS, key: gameId, userId: userId}]);
      if (receipt && receipt.length > 0) return receipt[0].value.shot as ContractShot;
      var key = contractDayOf(ended);
      var found = dayOrNew(nk, userId, key, prices);
      var day = found.day;
      var played = playContracts(day, facts);
      var coins = played.coins;
      var chest = contractsDone(day) && !day.chest.claimed && key < contractDayOf(Date.now()) ? day.chest.coins : 0;
      if (chest > 0) day.chest.claimed = true;
      if (found.version !== '*') day.rev++;
      var completed = played.shot.steps.filter(function (step) { return step.before < step.need && step.after >= step.need; });
      commitContracts(nk, logger, userId, found.writes.concat(passWrites(nk, userId, ended, completed.length * 2), [
        contractWrite(userId, CONTRACTS, key, day, found.version),
        contractWrite(userId, CONTRACT_RECEIPTS, gameId, {shot: played.shot, coins: coins, chest: chest}, '*'),
      ]), coins + chest, {reason: 'contracts', game: gameId, day: key, chest: chest});
      logger.info('contracts game user=%s game=%s day=%s coins=%d chest=%d done=%s', userId, gameId, key, coins, chest, String(contractsDone(day)));
      if (found.writes.length > 0) {
        try {
          claimDayBefore(nk, logger, userId); // This game began a new day before the lobby did.
        } catch (e) {
          logger.warn('contracts day_before_failed user=%s error=%s', userId, String(e)); // The lobby asks again.
        }
      }
      return played.shot;
    } catch (e) {
      problem = String(e); // A newer day, an existing receipt or a lost answer: the next read tells which.
    }
  }
  logger.error('contracts game_failed user=%s game=%s error=%s', userId, gameId, problem);
  return null;
}

/** Opens the chest of a stored day; `coins` 0 = it was open. null = storage failed, or the goals are not done. */
function claimChest(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, key: string): {day: ContractDay; coins: number} | null {
  var problem = '';
  for (var attempt = 0; attempt < 5; attempt++) {
    try {
      var got = readContracts(nk, userId, [key])[key];
      if (!got) return null;
      var day = got.value as ContractDay;
      if (!contractsDone(day)) return null;
      if (day.chest.claimed) return {day: day, coins: 0};
      day.chest.claimed = true;
      day.rev++;
      commitContracts(nk, logger, userId, [contractWrite(userId, CONTRACTS, key, day, got.version)], day.chest.coins, {reason: 'contracts_chest', day: key});
      logger.info('contracts chest user=%s day=%s coins=%d', userId, key, day.chest.coins);
      return {day: day, coins: day.chest.coins};
    } catch (e) {
      problem = String(e);
    }
  }
  logger.error('contracts chest_failed user=%s day=%s error=%s', userId, key, problem);
  return null;
}

/** Days before the player's newest one (its `prev` and every `owed` one) that ended with the chest ready and
 *  shut: give them. A failed one stays owed for the next call. Returns the chips. */
function claimDayBefore(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): number {
  var latest = readContracts(nk, userId, ['latest'])['latest'];
  var days = latest ? owedDays(latest.value as ContractPointerStored).filter(function (d) { return d !== latest.value.day; }) : [];
  if (days.length === 0) return 0;
  var olds = readContracts(nk, userId, days);
  var coins = 0;
  for (var i = 0; i < days.length; i++) {
    var old = olds[days[i]];
    if (!old || !contractsDone(old.value) || old.value.chest.claimed) continue;
    var claim = claimChest(nk, logger, userId, days[i]);
    if (claim) coins += claim.coins;
  }
  return coins;
}

/** Today's goals, made on the first call of the day. A chest left ready on the day before is given at once. */
function openContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, now: number, prices: ContractPrices): OpenedContracts | null {
  var key = contractDayOf(now);
  var problem = '';
  for (var attempt = 0; attempt < 5; attempt++) {
    try {
      var found = dayOrNew(nk, userId, key, prices);
      if (found.version === '*') {
        commitContracts(nk, logger, userId, found.writes.concat([contractWrite(userId, CONTRACTS, key, found.day, '*')]), 0, {});
        logger.info('contracts day user=%s day=%s goals=%s', userId, key, found.day.goals.map(function (g) { return g.id; }).join(','));
      }
      return {today: found.day, late: claimDayBefore(nk, logger, userId)};
    } catch (e) {
      problem = String(e);
    }
  }
  logger.error('contracts open_failed user=%s error=%s', userId, problem);
  return null;
}

function parkContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, gameId: string, ended: number, facts: ContractFacts): boolean {
  try {
    nk.storageWrite([{collection: CONTRACT_PENDING, key: gameId, userId: userId, value: {facts: facts, ended: ended}, permissionRead: 0, permissionWrite: 0}]);
    return true;
  } catch (e) {
    logger.error('contracts park_failed user=%s game=%s error=%s', userId, gameId, String(e));
    return false;
  }
}

function dropParkedContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, gameId: string): void {
  try {
    nk.storageDelete([{collection: CONTRACT_PENDING, key: gameId, userId: userId}]);
  } catch (e) {
    logger.warn('contracts unpark_failed user=%s game=%s error=%s', userId, gameId, String(e));
  }
}

/** Count the games kept by parkContracts, by the day they ended in. Never throws. */
function settlePendingContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, cfg: Tuning): void {
  var objects: nkruntime.StorageObject[] = [];
  try {
    objects = nk.storageList(userId, CONTRACT_PENDING, 100, '').objects || [];
  } catch (e) {
    logger.error('contracts pending_read_failed user=%s error=%s', userId, String(e));
  }
  for (var i = 0; i < objects.length; i++) {
    var value = objects[i].value || {};
    if (!value.facts || !value.ended) continue;
    if (applyContracts(nk, logger, userId, objects[i].key, Number(value.ended), value.facts, contractPrices(cfg))) {
      dropParkedContracts(nk, logger, userId, objects[i].key);
    }
  }
}

/** «Игры» with what each finished game gave: a record written before its contracts were counted takes it
 *  from the receipt. */
function withContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, games: GameRecord[]): GameRecord[] {
  var bare = games.filter(function (g) { return countsForContracts(g) && !(g.extra && g.extra.contracts); });
  if (bare.length === 0) return games;
  try {
    var shots: {[id: string]: ContractShot} = {};
    nk.storageRead(bare.map(function (g) { return {collection: CONTRACT_RECEIPTS, key: g.id, userId: userId}; }))
      .forEach(function (o) { shots[o.key] = o.value.shot; });
    bare.forEach(function (g) {
      if (!shots[g.id]) return;
      g.extra = g.extra || {};
      g.extra.contracts = shots[g.id];
    });
  } catch (e) {
    logger.warn('contracts receipts_read_failed user=%s error=%s', userId, String(e));
  }
  return games;
}

function countsForContracts(g: GameRecord): boolean {
  return g.kind === 'public' && g.mode === 'quick' && !(g.fee > 0) && g.ended > 0;
}
