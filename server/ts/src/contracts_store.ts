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

/** The day `key` as stored, or a new one with the write that names it the player's newest (`pointer`). */
function dayOrNew(nk: nkruntime.Nakama, userId: string, key: string, prices: ContractPrices): {day: ContractDay; version: string; writes: nkruntime.StorageWriteRequest[]} {
  var got = readContracts(nk, userId, [key, 'latest']);
  if (got[key]) return {day: got[key].value, version: got[key].version, writes: []};
  var pointer: ContractPointer | null = got['latest'] ? got['latest'].value : null;
  var last: string[] | null = null;
  if (pointer) {
    var before = readContracts(nk, userId, [pointer.day])[pointer.day];
    last = before ? (before.value as ContractDay).goals.map(function (g) { return g.id; }) : [];
  }
  var writes: nkruntime.StorageWriteRequest[] = [];
  // A game counted late may belong to a day before the newest one: the pointer never goes back.
  if (!pointer || pointer.day < key) {
    writes.push(contractWrite(userId, CONTRACTS, 'latest', {day: key, prev: pointer ? pointer.day : ''}, got['latest'] ? got['latest'].version : '*'));
  }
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
      commitContracts(nk, logger, userId, found.writes.concat([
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

/** The day before the player's newest one ended with its chest ready and shut: give it. Returns the chips. */
function claimDayBefore(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): number {
  var latest = readContracts(nk, userId, ['latest'])['latest'];
  var prev = latest ? String((latest.value as ContractPointer).prev || '') : '';
  var old = prev ? readContracts(nk, userId, [prev])[prev] : null;
  if (!old || !contractsDone(old.value) || old.value.chest.claimed) return 0;
  var claim = claimChest(nk, logger, userId, prev);
  return claim ? claim.coins : 0;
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
