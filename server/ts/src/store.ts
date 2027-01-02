// Server-side data: wallet + chips leaderboard, player profile, recent opponents, companies,
// room codes, block list, active table. Only server code writes these (clients read via RPC).

interface Profile {
  visited: boolean;
  lessonDone: boolean;
  respect: number;
  avatar: number;
  /** The player chose a name (else the client asks for one; the guest name is random). */
  named: boolean;
  /** Fully finished ordinary public quick games, 0..CONFIG.completedGamesCap. Server-only writes. */
  completedGames: number;
  /** Title the player chose ('' = none on purpose). Missing = never chosen: the eldest owned one shows. */
  title?: string;
}

/** Whether this game record is a finished, not forfeited, free public quick game. */
function countsAsCompleted(g: GameRecord): boolean {
  return g.kind === 'public' && g.mode === 'quick' && !(g.fee > 0) && g.ended > 0 && !g.forfeit;
}

/** Migration for a profile saved before `completedGames` existed: the evidence is the kept
 *  «Игры» records (last CONFIG.gamesKept games), so no more than that many can be proven. A profile
 *  that was never saved starts at 0. Once saved by updateProfile the number is stored and final. */
function completedFromEvidence(nk: nkruntime.Nakama, userId: string): number {
  return Math.min(CONFIG.completedGamesCap, readGames(nk, userId).filter(countsAsCompleted).length);
}

function readObject(nk: nkruntime.Nakama, userId: string, key: string): {value: any; version: string} | null {
  var objects = nk.storageRead([{collection: COLLECTION, key: key, userId: userId}]);
  if (!objects || objects.length === 0) return null;
  return {value: objects[0].value, version: objects[0].version};
}

function writeObject(nk: nkruntime.Nakama, userId: string, key: string, value: any, version?: string): void {
  var req: nkruntime.StorageWriteRequest = {
    collection: COLLECTION, key: key, userId: userId, value: value, permissionRead: key === 'games' ? 0 : 1, permissionWrite: 0,
  };
  if (version !== undefined) req.version = version;
  nk.storageWrite([req]);
}

function hashString(text: string): number {
  var h = 2166136261;
  for (var i = 0; i < text.length; i++) {
    h ^= text.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

function defaultAvatar(userId: string): number {
  return hashString(userId) % AVATAR_COUNT;
}

function readProfile(nk: nkruntime.Nakama, userId: string): Profile {
  var obj = readObject(nk, userId, 'profile');
  var v = obj ? obj.value : {};
  var p: Profile = {
    visited: !!v.visited,
    lessonDone: !!v.lessonDone,
    respect: Number(v.respect || 0),
    avatar: v.avatar === undefined ? defaultAvatar(userId) : Number(v.avatar),
    named: !!v.named,
    completedGames: v.completedGames !== undefined
      ? Math.max(0, Math.min(CONFIG.completedGamesCap, Math.floor(Number(v.completedGames) || 0)))
      : obj ? completedFromEvidence(nk, userId) : 0,
  };
  if (typeof v.title === 'string') p.title = v.title;
  return p;
}

/** A game of this player ended in full: counts toward `completedGames` (capped). */
function addCompletedGame(nk: nkruntime.Nakama, userId: string): void {
  updateProfile(nk, userId, function (p) { p.completedGames = Math.min(CONFIG.completedGamesCap, p.completedGames + 1); });
}

/** Read-modify-write with optimistic locking (respect may arrive from several matches). False = not saved. */
function updateProfile(nk: nkruntime.Nakama, userId: string, change: (p: Profile) => void): boolean {
  for (var attempt = 0; attempt < 3; attempt++) {
    var obj = readObject(nk, userId, 'profile');
    var p = readProfile(nk, userId);
    change(p);
    try {
      writeObject(nk, userId, 'profile', p, obj ? obj.version : '*');
      return true;
    } catch (e) {
      // Version conflict: retry with the fresh object.
    }
  }
  return false;
}

function chipsOf(nk: nkruntime.Nakama, userId: string): number {
  var account = nk.accountGetId(userId);
  return Number((account.wallet || {})[WALLET_KEY] || 0);
}

function displayNameOf(nk: nkruntime.Nakama, userId: string): string {
  var account = nk.accountGetId(userId);
  return account.user.displayName || account.user.username;
}

/** Change chips and refresh the leaderboard. Throws when the wallet would go negative. */
function changeChips(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, delta: number, reason: string, meta: {[k: string]: any}): number {
  var changeset: {[key: string]: number} = {};
  changeset[WALLET_KEY] = delta;
  var metadata: {[k: string]: any} = {reason: reason};
  for (var k in meta) metadata[k] = meta[k];
  var result = nk.walletUpdate(userId, changeset, metadata, true);
  var balance = Number(result.updated[WALLET_KEY] || 0);
  writeChipsRecord(nk, userId, balance);
  logger.info('wallet change user=%s delta=%d balance=%d reason=%s', userId, delta, balance, reason);
  return balance;
}

function writeChipsRecord(nk: nkruntime.Nakama, userId: string, balance: number): void {
  var account = nk.accountGetId(userId);
  var name = account.user.displayName || account.user.username;
  nk.leaderboardRecordWrite(LEADERBOARD_CHIPS, userId, name, balance, 0,
    {avatar: readProfile(nk, userId).avatar}, nkruntime.OverrideOperator.SET);
}

function setActiveMatch(nk: nkruntime.Nakama, userId: string, matchId: string): void {
  writeObject(nk, userId, 'active', {matchId: matchId});
}

function clearActiveMatch(nk: nkruntime.Nakama, userId: string, matchId: string): void {
  var obj = readObject(nk, userId, 'active');
  if (obj && obj.value.matchId === matchId) writeObject(nk, userId, 'active', {matchId: ''});
}

function activeMatchOf(nk: nkruntime.Nakama, userId: string): string {
  var obj = readObject(nk, userId, 'active');
  return obj ? String(obj.value.matchId || '') : '';
}

interface RecentPlayer {
  id: string;
  name: string;
  avatar: number;
  time: number;
}

function addRecent(nk: nkruntime.Nakama, userId: string, others: RecentPlayer[]): void {
  var obj = readObject(nk, userId, 'recent');
  var list: RecentPlayer[] = obj ? obj.value.players || [] : [];
  var ids = others.map(function (o) { return o.id; });
  list = others.concat(list.filter(function (r) { return ids.indexOf(r.id) < 0; })).slice(0, CONFIG.recentSize);
  writeObject(nk, userId, 'recent', {players: list});
}

function readRecent(nk: nkruntime.Nakama, userId: string): RecentPlayer[] {
  var obj = readObject(nk, userId, 'recent');
  return obj ? obj.value.players || [] : [];
}

function readGames(nk: nkruntime.Nakama, userId: string): GameRecord[] {
  var obj = readObject(nk, userId, 'games');
  return obj ? obj.value.games || [] : [];
}

/** Read-modify-write of the player's last games with optimistic locking: a player who left one table
 *  and sits at another gets writes from both. `change` returns null when there is nothing to write.
 *  Returns the list as stored, or null when every attempt met a newer version. */
function updateGames(nk: nkruntime.Nakama, userId: string, change: (list: GameRecord[]) => GameRecord[] | null): GameRecord[] | null {
  for (var attempt = 0; attempt < 5; attempt++) {
    var obj = readObject(nk, userId, 'games');
    var list: GameRecord[] = obj ? obj.value.games || [] : [];
    var next = change(list);
    if (next === null) return list;
    try {
      writeObject(nk, userId, 'games', {games: next}, obj ? obj.version : '*');
      return next;
    } catch (e) {
      // Version conflict: retry with the fresh object.
    }
  }
  return null;
}

/** Add or update a game in the player's last games. */
function saveGame(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, record: GameRecord): void {
  var saved = updateGames(nk, userId, function (list) { return putGame(list, record, CONFIG.gamesKept); });
  if (saved && !record.ended && record.kind === 'public' && record.mode === 'series') {
    var previous = saved.filter(function (g) { return g.id !== record.id && g.kind === 'public' && g.mode === 'series' && g.ended > 0; })[0];
    var gap = previous ? record.started - previous.ended : -1;
    logger.info('cup entry fee=%d previousGapMs=%d again10m=%d',record.fee,gap,gap >= 0 && gap <= 600000 ? 1 : 0);
  }
  if (saved === null) logger.error('games save_failed user=%s game=%s', userId, record.id);
}

/** Whether the prize of this game was already given to this user: the receipt object, kept apart from
 *  «Игры» (only the last CONFIG.gamesKept games), so an old game finished late still finds it. */
function prizeReceipted(nk: nkruntime.Nakama, userId: string, gameId: string): boolean {
  var objects = nk.storageRead([{collection: PRIZE_RECEIPTS, key: gameId, userId: userId}]);
  return !!objects && objects.length > 0;
}

/** The prize, the finished record and the receipt in one transaction, so none exists without the others.
 *  The receipt is created only if absent (version '*'): two payments of one game can never both commit,
 *  however many games came since. True = paid now or before; false = nothing was written, try again later. */
function payAndSaveGame(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, record: GameRecord, meta: {[k: string]: any}): boolean {
  var problem = '';
  for (var attempt = 0; attempt < 5; attempt++) {
    var obj: {value: any; version: string} | null;
    try {
      if (prizeReceipted(nk, userId, record.id)) {
        logger.warn('wallet repeat_skipped user=%s game=%s', userId, record.id);
        return true;
      }
      obj = readObject(nk, userId, 'games');
    } catch (e) {
      problem = String(e); // Storage did not answer: nothing was written, read again.
      continue;
    }
    var list: GameRecord[] = obj ? obj.value.games || [] : [];
    // A finished record without a receipt: paid before receipts existed.
    if (list.some(function (g) { return g.id === record.id && g.ended > 0; })) {
      logger.warn('wallet repeat_skipped user=%s game=%s', userId, record.id);
      return true;
    }
    var changeset: {[key: string]: number} = {};
    changeset[WALLET_KEY] = record.coins;
    var metadata: {[k: string]: any} = {reason: 'table_prize', game: record.id};
    for (var k in meta) metadata[k] = meta[k];
    try {
      nk.multiUpdate([], [{
        collection: COLLECTION, key: 'games', userId: userId, value: {games: putGame(list, record, CONFIG.gamesKept)},
        permissionRead: 0, permissionWrite: 0, version: obj ? obj.version : '*',
      }, {
        collection: PRIZE_RECEIPTS, key: record.id, userId: userId, value: {coins: record.coins, match: record.match},
        permissionRead: 0, permissionWrite: 0, version: '*',
      }], [], [{userId: userId, changeset: changeset, metadata: metadata}], true);
    } catch (e) {
      // A newer list, an existing receipt, or a lost answer of a commit: the next read tells which.
      problem = String(e);
      continue;
    }
    // Committed: what follows only reports it, and its failure must neither pay again nor stop the caller.
    try {
      var balance = chipsOf(nk, userId);
      logger.info('wallet change user=%s delta=%d balance=%d reason=table_prize', userId, record.coins, balance);
      writeChipsRecord(nk, userId, balance);
    } catch (e) {
      logger.error('wallet leaderboard_failed user=%s error=%s', userId, String(e));
    }
    return true;
  }
  logger.error('wallet prize_failed user=%s game=%s coins=%d error=%s', userId, record.id, record.coins, problem);
  return false;
}

/** Keep a prize the table could not pay, for settlePendingPrizes. Throws when storage refuses it. */
function parkPrize(nk: nkruntime.Nakama, userId: string, record: GameRecord, meta: {[k: string]: any}): void {
  nk.storageWrite([{
    collection: PRIZE_PENDING, key: record.id, userId: userId, value: {record: record, meta: meta},
    permissionRead: 0, permissionWrite: 0,
  }]);
}

/** Pay the prizes kept by parkPrize (any table, any mode); a repeat pays nothing (receipt). Never throws.
 *  Returns how many were settled now. */
function settlePendingPrizes(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): number {
  var objects: nkruntime.StorageObject[];
  try {
    objects = nk.storageList(userId, PRIZE_PENDING, 100, '').objects || [];
  } catch (e) {
    logger.error('wallet pending_read_failed user=%s error=%s', userId, String(e));
    return 0;
  }
  var settled = 0;
  for (var i = 0; i < objects.length; i++) {
    var value = objects[i].value || {};
    var record = value.record as GameRecord;
    if (!record || !record.id) continue;
    if (!payAndSaveGame(nk, logger, userId, record, value.meta || {})) continue;
    settled++;
    logger.info('wallet pending_paid user=%s game=%s coins=%d', userId, record.id, record.coins);
    try {
      nk.storageDelete([{collection: PRIZE_PENDING, key: objects[i].key, userId: userId}]);
    } catch (e) {
      logger.warn('wallet pending_delete_failed user=%s game=%s error=%s', userId, record.id, String(e));
    }
  }
  return settled;
}

/** The player opened the result of this game. Changes that one flag; an unknown id or a repeat writes
 *  nothing. Returns the results still waiting, -1 when the write failed. */
function markGameSeen(nk: nkruntime.Nakama, userId: string, id: string): number {
  var list = updateGames(nk, userId, function (games) {
    var found = games.filter(function (g) { return g.id === id && g.ended > 0 && g.seen === false; })[0];
    if (!found) return null;
    found.seen = true;
    return games;
  });
  return list === null ? -1 : unseenGames(list);
}

interface Company {
  id: string;
  name: string;
  code: string;
  members: string[];
  owner?: string;
  revision?: number;
}

function readBlocked(nk: nkruntime.Nakama, userId: string): string[] {
  var obj = readObject(nk, userId, 'blocked');
  return obj ? obj.value.ids || [] : [];
}

/** What the player saw of somebody when blocking or reporting. Only for an id without an account: the live
 *  name and picture win, and the list must not tell a hidden bot from a person. */
interface SeenPlayer { name: string; avatar: number; }

function seenPlayer(req: any): SeenPlayer {
  return {name: String(req.name || '').slice(0, 40), avatar: Math.floor(Number(req.avatar)) || 0};
}

/** Puts a player on the caller's block list or takes them off. Versioned: two quick taps both count. */
function changeBlocked(nk: nkruntime.Nakama, userId: string, target: string, seen: SeenPlayer | null): void {
  for (var attempt = 0; ; attempt++) {
    var obj = readObject(nk, userId, 'blocked');
    var old: string[] = obj ? obj.value.ids || [] : [];
    var known: {[id: string]: SeenPlayer} = obj ? obj.value.seen || {} : {};
    var ids = old.filter(function (id) { return id !== target; });
    if (seen) ids.push(target);
    ids = ids.slice(-200);
    var kept: {[id: string]: SeenPlayer} = {};
    ids.forEach(function (id) {
      var row = id === target ? seen : known[id];
      if (row) kept[id] = row;
    });
    try {
      writeObject(nk, userId, 'blocked', {ids: ids, seen: kept}, obj ? obj.version : '*');
      return;
    } catch (e) {
      if (attempt >= 2) throw e;
    }
  }
}

/** The caller's block list, the latest first. A player without an account is shown as they were seen. */
function blockedPlayers(nk: nkruntime.Nakama, userId: string): {id: string; name: string; avatar: number}[] {
  var obj = readObject(nk, userId, 'blocked');
  var ids: string[] = obj ? (obj.value.ids || []).slice().reverse() : [];
  var seen: {[id: string]: SeenPlayer} = obj ? obj.value.seen || {} : {};
  var names: {[id: string]: string} = {};
  var avatars: {[id: string]: number} = {};
  for (var i = 0; i < ids.length; i += 100) {
    var part = ids.slice(i, i + 100);
    nk.usersGetId(part).forEach(function (u) { names[u.userId] = u.displayName || u.username; });
    nk.storageRead(part.map(function (id) { return {collection: COLLECTION, key: 'profile', userId: id}; }))
      .forEach(function (row) { if (typeof row.value.avatar === 'number') avatars[row.userId] = row.value.avatar; });
  }
  return ids.map(function (id) {
    var was = seen[id] || {name: '', avatar: 0};
    return {id: id, name: names[id] || was.name || 'Игрок', avatar: id in avatars ? avatars[id] : was.avatar};
  });
}

function newRoomCode(): string {
  var code = '';
  for (var i = 0; i < ROOM_CODE_LENGTH; i++) {
    code += ROOM_CODE_ALPHABET.charAt(Math.floor(Math.random() * ROOM_CODE_ALPHABET.length));
  }
  return code;
}

/** Room code → match id (system-owned, so codes are global). */
function roomMatchOf(nk: nkruntime.Nakama, code: string): string {
  var objects = nk.storageRead([{collection: ROOM_CODES, key: code, userId: SYSTEM_USER}]);
  if (!objects || objects.length === 0) return '';
  var matchId = String(objects[0].value.matchId || '');
  if (matchId && nk.matchGet(matchId) === null) return '';
  return matchId;
}

function setRoomMatch(nk: nkruntime.Nakama, code: string, matchId: string): void {
  nk.storageWrite([{
    collection: ROOM_CODES, key: code, userId: SYSTEM_USER,
    value: {matchId: matchId}, permissionRead: 0, permissionWrite: 0,
  }]);
}

function clearRoomMatch(nk: nkruntime.Nakama, code: string, matchId: string): void {
  var row = nk.storageRead([{collection: ROOM_CODES, key: code, userId: SYSTEM_USER}])[0];
  if (!row || row.value.matchId !== matchId || row.value.company) return;
  nk.storageDelete([{collection: ROOM_CODES, key: code, userId: SYSTEM_USER, version: row.version}]);
}

/** Seed from a crypto source (uuid v4 uses the OS CSPRNG); logged per deal for disputes. */
function cryptoSeed(nk: nkruntime.Nakama): number {
  return parseInt(nk.uuidv4().replace(/-/g, '').slice(0, 8), 16) >>> 0;
}

// ---------------------------------------------------------------- live settings

/** Stored overrides of the live settings ({} when none or unreadable). */
function readTuningStored(nk: nkruntime.Nakama): any {
  var objects = nk.storageRead([{collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER}]);
  return objects && objects.length > 0 ? objects[0].value : {};
}

/** Only server code reads and writes it (permissions 0): clients never see it. */
function writeTuningStored(nk: nkruntime.Nakama, overrides: TuningValues): void {
  nk.storageWrite([{
    collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER, value: overrides,
    permissionRead: 0, permissionWrite: 0,
  }]);
}

/** Puts an empty settings object in storage on the first start, so the Nakama console lists it for editing. */
function ensureTuningStored(nk: nkruntime.Nakama, logger: nkruntime.Logger): void {
  try {
    var objects = nk.storageRead([{collection: TUNING_COLLECTION, key: TUNING_KEY, userId: SYSTEM_USER}]);
    if (!objects || objects.length === 0) writeTuningStored(nk, {});
  } catch (e) {
    logger.error('tuning ensure_failed error=%s', String(e));
  }
}

/** Live settings for a new table or an RPC: defaults, local.yml env, stored overrides. A value
 *  that does not fit is skipped and logged; a storage failure falls back to the defaults. */
function loadTuning(ctx: nkruntime.Context, nk: nkruntime.Nakama, logger: nkruntime.Logger): {values: Tuning; overrides: TuningValues} {
  var problems: string[] = [];
  var base = tuningBase(ctx.env, problems);
  var stored: any = {};
  try {
    stored = readTuningStored(nk);
  } catch (e) {
    logger.error('tuning read_failed error=%s', String(e));
  }
  var clean = cleanTuning(base, stored);
  problems = problems.concat(clean.dropped);
  if (problems.length > 0) logger.warn('tuning ignored keys=%s', problems.join(','));
  return {values: mergeTuning(base, clean.overrides), overrides: clean.overrides};
}
