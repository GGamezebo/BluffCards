// RPCs of the lobby (concept/design catalog): profile, tables, friends rooms and companies,
// friends, report / block, account (leaderboards: leaders.ts). Payloads are JSON; errors come back as {error}.

var NOTIFY_ROOM_INVITE = 100;
/** A game the player left has finished: its place and chips. */
var NOTIFY_GAME_RESULT = 101;

function ok(value: {[key: string]: any}): string {
  return JSON.stringify(value);
}

function fail(code: string): string {
  return JSON.stringify({error: code});
}

/** JSON with every non-ASCII character escaped: admin tools read it through ssh and PowerShell,
 *  whose code pages would garble Cyrillic. */
function asciiJson(value: any): string {
  return JSON.stringify(value).replace(/[\u007f-\uffff]/g, function (c) {
    return '\\u' + ('000' + c.charCodeAt(0).toString(16)).slice(-4);
  });
}

function parse(payload: string): any {
  if (!payload) return {};
  try {
    return JSON.parse(payload);
  } catch (e) {
    return {};
  }
}

function providerOf(account: nkruntime.Account): string {
  if (account.user.appleId) return 'Apple';
  if (account.user.googleId) return 'Google';
  if (account.customId && account.customId.indexOf('tg_') === 0) return 'Telegram';
  return 'guest';
}

/** Still-seated table of the player (rejoin after a restart), else ''. */
function liveActiveMatch(nk: nkruntime.Nakama, userId: string, strict = false): string {
  var matchId = activeMatchOf(nk, userId);
  if (!matchId) return '';
  try {
    if (nk.matchGet(matchId) === null) return '';
    return nk.matchSignal(matchId, 'seated:' + userId) === 'yes' ? matchId : '';
  } catch (e) {
    if (strict) throw e; // Search must not create another table when the active seat is uncertain.
    return '';
  }
}

var rpcProfile: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  settlePendingPrizes(nk, logger, userId); // A prize a table could not pay: before the balance is read.
  settlePendingContracts(nk, logger, userId, loadTuning(ctx, nk, logger).values);
  settlePendingProgress(nk, logger, userId); // Experience a table could not save: before the level is read.
  var progress = readProgress(nk, userId);
  var level = levelOf(progress.xp, progress.prestige);
  var rewards = grantRewards(nk, logger, userId, level.level);
  var grants = grantCounted(nk, logger, userId, level.level); // Before the balance is read too.
  var account = nk.accountGetId(userId);
  var profile = readProfile(nk, userId);
  var catalog = tableCatalog(CONFIG.publicSizes);
  var items = rewards && rewards.items;
  return ok({
    user_id: userId,
    name: account.user.displayName || account.user.username,
    balance: Number((account.wallet || {})[WALLET_KEY] || 0),
    avatar: profile.avatar,
    visited: profile.visited,
    lesson_done: profile.lessonDone,
    named: profile.named,
    completed_games: profile.completedGames,
    unseen_games: unseenGames(readGames(nk, userId)),
    respect: profile.respect,
    prestige: progress.prestige,
    season_prestige: progress.seasonPrestige,
    level: level.level, club_bonus: clubPercent(level.level),
    level_xp: level.xp,
    level_xp_need: level.xpNeed,
    level_prestige_need: level.prestigeNeed,
    level_rewards: LEVEL_REWARDS,
    level_items: items,
    level_grants: grants && grants.paid.length ? grants.paid : undefined, // Counted prizes, already paid.
    // Items no client has shown yet: `kind:id`, confirmed by bc_rewards_seen. No field = not known now.
    new_rewards: rewards ? rewards.unseen.concat(grants ? grants.unseen : []) : undefined,
    title: shownTitle(profile, rewards),
    title_auto: profile.title === undefined,
    provider: providerOf(account),
    active_match: liveActiveMatch(nk, userId),
    dev: devAllowed(ctx.env) || undefined, // The dev window may be offered (dev.ts).
    fees: PAID_FEES,
    free_tables: catalog.free_tables,
    paid_tables: catalog.paid_tables,
  });
};

/** What a game without a result offers now: "seated" (go back and play), "watch", "playing" (left
 *  early: still running, nothing to open) or "aborted" (its table is gone: the server restarted). */
function runningState(nk: nkruntime.Nakama, game: GameRecord, userId: string): string {
  try {
    if (nk.matchGet(game.match) === null) return 'aborted';
    var answer = nk.matchSignal(game.match, 'game:' + game.id + ':' + userId);
    return answer === 'seated' || answer === 'watch' || answer === 'playing' ? answer : 'aborted';
  } catch (e) {
    return 'aborted';
  }
}

/** «Игры»: the player's last games with their results; `state` = done | watch | seated | playing | aborted. */
var rpcGames: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  settlePendingPrizes(nk, logger, userId);
  settlePendingContracts(nk, logger, userId, loadTuning(ctx, nk, logger).values);
  settlePendingProgress(nk, logger, userId);
  var games = withProgress(nk, logger, userId, withContracts(nk, logger, userId, readGames(nk, userId))).map(function (g) {
    var row: any = {};
    for (var key in g) if (key !== 'contacts') row[key] = (g as any)[key];
    row.state = g.ended > 0 ? 'done' : runningState(nk, g, userId);
    return row;
  });
  return ok({games: games});
};

/** The result screen of a finished game opened (`id` of its record). Payload {id} → {unseen}. */
var rpcGameSeen: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var id = String(parse(payload).id || '');
  var unseen = markGameSeen(nk, userId, id);
  if (unseen < 0) {
    logger.warn('rpc game_seen_failed user=%s game=%s', userId, id);
    return fail('busy');
  }
  return ok({unseen: unseen});
};

/** «Контракты дня» of today as the client shows them. `now` and `ends` are server time, unix ms. */
function contractsAnswer(nk: nkruntime.Nakama, userId: string, today: ContractDay, now: number, more: {[k: string]: any}): string {
  var answer: {[k: string]: any} = {
    day: today.day, rev: today.rev, now: now, ends: contractDayStart(today.day) + DAY_MS, goals: today.goals,
    chest: {coins: today.chest.coins, state: today.chest.claimed ? 'claimed' : contractsDone(today) ? 'ready' : 'closed'},
    balance: chipsOf(nk, userId),
  };
  for (var k in more) answer[k] = more[k];
  return ok(answer);
}

/** Today's goals of the caller. The first call of a day makes them and pays a chest left ready the day before
 *  (`late` = its chips). {error: 'off' | 'busy'}. */
var rpcContracts: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  var cfg = loadTuning(ctx, nk, logger).values;
  if (!cfg.contracts) return fail('off');
  settlePendingContracts(nk, logger, userId, cfg);
  var now = Date.now();
  var opened = openContracts(nk, logger, userId, now, contractPrices(cfg));
  if (!opened) return fail('busy');
  return contractsAnswer(nk, userId, opened.today, now, {late: opened.late});
};

/** The chest. Payload {day}: only the day the player saw, so a late press never opens another one's.
 *  {coins} = given now, 0 when it was open already. {error: 'off' | 'busy' | 'old_day' | 'not_ready'}. */
var rpcContractsClaim: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var cfg = loadTuning(ctx, nk, logger).values;
  if (!cfg.contracts) return fail('off');
  var now = Date.now();
  var opened = openContracts(nk, logger, userId, now, contractPrices(cfg));
  if (!opened) return fail('busy');
  if (String(parse(payload).day || '') !== opened.today.day) return fail('old_day');
  if (!contractsDone(opened.today)) return fail('not_ready');
  var claim = claimChest(nk, logger, userId, opened.today.day);
  if (!claim) return fail('busy');
  return contractsAnswer(nk, userId, claim.day, now, {coins: claim.coins});
};

function clubGiftAnswer(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, view: ClubGiftView, more: {[k: string]: any}): string {
  var answer: {[k: string]: any} = {};
  for (var k in view) answer[k] = (view as any)[k];
  for (var m in more) answer[m] = more[m];
  try {
    answer.balance = chipsOf(nk, userId);
  } catch (e) {
    answer.balance = null; // Unknown, not zero: the client reads the profile.
    logger.warn('club_gift balance_failed user=%s error=%s', userId, String(e));
  }
  return ok(answer);
}

function playerGiftSchedule(nk: nkruntime.Nakama, userId: string): ClubGiftSchedule | null {
  try {
    var bonus = playerClubPercent(nk, userId);
    if (!bonus) return CLUB_GIFT_SCHEDULE;
    var values = clubPrices(CLUB_GIFT_SCHEDULE.rewards.map(function (r) { return r.amount; }), bonus);
    return {id: CLUB_GIFT_SCHEDULE.id + '-club' + bonus, bonus: bonus,
      rewards: values.map(function (amount) { return {kind: 'chips', amount: amount}; })};
  } catch (e) {
    return null; // A failed progress read must never sell the player a lower tier.
  }
}

/** Today's «Подарок клуба» of the caller; gives nothing. {error: 'off' | 'busy'}. */
var rpcClubGift: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  if (!loadTuning(ctx, nk, logger).values.clubGift) return fail('off');
  var got = readGift(nk, logger, userId);
  if (!got) return fail('busy');
  var schedule = playerGiftSchedule(nk, userId);
  if (!schedule) return fail('busy');
  var view = giftView(got.state, Date.now(), schedule);
  if (!view) {
    logger.error('club_gift future_day user=%s stored=%s', userId, got.state.lastDay);
    return fail('busy');
  }
  return clubGiftAnswer(nk, logger, userId, view, {});
};

/** Today's envelope. Payload {day, scheduleId, expectedTotal} as shown by bc_club_gift; amount and slot come
 *  from the server only. {credited} = chips added by this call (0 on a repeat). {error: 'off' | 'bad_request' |
 *  'busy' | 'old_day' | 'stale'}. */
var rpcClubGiftClaim: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  if (!loadTuning(ctx, nk, logger).values.clubGift) return fail('off');
  var claim = giftClaimOf(parse(payload));
  if (!claim) return fail('bad_request');
  var schedule = playerGiftSchedule(nk, userId);
  if (!schedule) return fail('busy');
  var result = claimGift(nk, logger, userId, claim, schedule);
  if (result.error || !result.view) return fail(result.error || 'busy');
  return clubGiftAnswer(nk, logger, userId, result.view, {credited: result.credited});
};

var rpcMarkVisited: nkruntime.RpcFunction = function (ctx, logger, nk) {
  updateProfile(nk, ctx.userId as string, function (p) { p.visited = true; });
  return ok({ok: true});
};

/** The player's own name: shown at tables, in friends lists and on the leaderboard. */
var rpcSetName: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var check = checkName(parse(payload).name, CONFIG.nameMinLen, CONFIG.nameMaxLen);
  if (check.error) {
    logger.info('rpc set_name refused user=%s error=%s', userId, check.error);
    return fail(check.error);
  }
  nk.accountUpdateId(userId, null, check.name, null, null, null, null, null);
  writeChipsRecord(nk, userId, chipsOf(nk, userId));
  updateProfile(nk, userId, function (p) { p.named = true; });
  // Free user text stays out of the logs (logging rule): only its length.
  logger.info('rpc set_name user=%s length=%d', userId, check.name.length);
  return ok({name: check.name});
};

/** The picture of the player's character. Payload {id}: a number of the portrait atlas. {error: 'bad_avatar' | 'busy'}.
 *  A table keeps the picture its player sat down with. */
var rpcSetAvatar: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var id = parse(payload).id;
  if (typeof id !== 'number' || Math.floor(id) !== id || id < 0 || id >= AVATAR_CHOICE) return fail('bad_avatar');
  if (!updateProfile(nk, userId, function (p) { p.avatar = id; })) {
    logger.warn('rpc set_avatar_failed user=%s', userId);
    return fail('busy');
  }
  logger.info('rpc set_avatar user=%s avatar=%d', userId, id);
  return ok({avatar: id});
};

/** The title shown to the others. Payload {id}: an owned title, '' = none. {error: 'bad_title' | 'locked' | 'busy'}. */
var rpcSetTitle: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var id = parse(payload).id;
  if (typeof id !== 'string') return fail('bad_title');
  if (id !== '') {
    var progress = readProgress(nk, userId);
    var items = levelRewards(nk, logger, userId, levelOf(progress.xp, progress.prestige).level);
    if (!items) return fail('busy');
    if (!items.some(function (item) { return item.kind === 'title' && item.id === id; })) {
      logger.info('rpc set_title refused user=%s', userId);
      return fail('locked');
    }
  }
  if (!updateProfile(nk, userId, function (p) { p.title = id; })) {
    logger.warn('rpc set_title_failed user=%s', userId);
    return fail('busy');
  }
  logger.info('rpc set_title user=%s title=%s', userId, id);
  return ok({title: id});
};

/** Rewards that were on the player's screen. Payload {keys: ['kind:id']} → {unseen}: what still waits. {error: 'bad_keys' | 'busy'}. */
var rpcRewardsSeen: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var keys = parse(payload).keys;
  if (!Array.isArray(keys) || keys.length === 0 || keys.length > REWARD_KEYS_MAX || !keys.every(function (k: any) { return typeof k === 'string'; })) return fail('bad_keys');
  var items = markRewardsSeen(nk, logger, userId, keys);
  var grants = markGrantsSeen(nk, logger, userId, keys);
  if (!items || !grants) return fail('busy');
  var left = items.concat(grants);
  logger.info('rpc rewards_seen user=%s keys=%d unseen=%d', userId, keys.length, left.length);
  return ok({unseen: left});
};

var rpcSuggestName: nkruntime.RpcFunction = function () {
  return ok({name: randomName(Math.random)});
};

/** Matchmaking: an open table of this kind without blocked players, else a new one. */
var rpcFindTable: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  try {
    var active = liveActiveMatch(nk, ctx.userId as string, true);
    if (active) return ok({match_id: active, active: true});
  } catch (e) {
    logger.warn('find_table active check failed: %s', e);
    return fail('already_playing');
  }
  var req = parse(payload);
  var userId = ctx.userId as string;
  var mode = req.mode === 'series' ? 'series' : 'quick';
  var fee = Number(req.fee || 0);
  if (fee > 0) {
    if (PAID_FEES.indexOf(fee) < 0) return fail('bad_fee');
    mode = 'series';
    if (chipsOf(nk, userId) < fee) return fail('not_enough_chips');
  }
  var size = publicSizeFor(mode, req.size);
  if (size <= 0) return fail('bad_size');
  var blocked = readBlocked(nk, userId);
  var query = '+label.k:public +label.m:' + mode + ' +label.s:' + size + ' +label.f:' + fee + ' +label.o:1';
  var matches = nk.matchList(20, true, null, 0, size, query) || [];
  for (var i = 0; i < matches.length; i++) {
    var label: any = {};
    try {
      label = JSON.parse(matches[i].label);
    } catch (e) {
      continue;
    }
    var users: string[] = label.u || [];
    if (users.indexOf(userId) >= 0) return ok({match_id: matches[i].matchId});
    var clash = users.some(function (u) { return blocked.indexOf(u) >= 0 || readBlocked(nk, u).indexOf(userId) >= 0; });
    if (!clash) return ok({match_id: matches[i].matchId});
  }
  var matchId = nk.matchCreate(MATCH_MODULE, {kind: 'public', mode: mode, size: size, fee: fee});
  logger.info('rpc find_table created match=%s mode=%s size=%d fee=%d user=%s', matchId, mode, size, fee, userId);
  return ok({match_id: matchId});
};

function createRoomMatch(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, code: string, company: string): string {
  var matchId = nk.matchCreate(MATCH_MODULE, {kind: 'friends', host: userId, code: code, company: company});
  setRoomMatch(nk, code, matchId);
  logger.info('rpc room_created match=%s code=%s user=%s', matchId, code, userId);
  return matchId;
}

function freeRoomCode(nk: nkruntime.Nakama): string {
  for (var i = 0; i < 10; i++) {
    var code = newRoomCode();
    var taken = nk.storageRead([{collection: ROOM_CODES, key: code, userId: SYSTEM_USER}]);
    if (!taken || taken.length === 0) return code;
  }
  return newRoomCode();
}

var rpcCreateRoom: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  var code = freeRoomCode(nk);
  var name = displayNameOf(nk, userId);
  return ok({match_id: createRoomMatch(nk, logger, userId, code, 'Стол · ' + name), code: code});
};

/** A code from an invite: the room alive now, or a fresh room for a company's permanent code. */
var rpcJoinRoom: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var code = String(parse(payload).code || '').toUpperCase();
  if (!/^[A-Z0-9]{6}$/.test(code)) return fail('bad_code');
  var objects = nk.storageRead([{collection: ROOM_CODES, key: code, userId: SYSTEM_USER}]);
  if (!objects || objects.length === 0) return fail('room_not_found');
  var value = objects[0].value;
  var matchId = String(value.matchId || '');
  if (matchId && nk.matchGet(matchId) !== null) return ok({match_id: matchId, code: code});
  if (!value.company) return fail('room_not_found');
  return ok({match_id: createRoomMatch(nk, logger, ctx.userId as string, code, String(value.company)), code: code});
};

/** The first mission is played on the client; the server only remembers that it was played. */
var rpcLessonDone: nkruntime.RpcFunction = function (ctx, logger, nk) {
  updateProfile(nk, ctx.userId as string, function (p) { p.lessonDone = true; p.visited = true; });
  logger.info('lesson done user=%s', ctx.userId);
  return ok({});
};

var rpcSocial: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  var friends = (nk.friendsList(userId, 100).friends || []).filter(function (f) { return f.user && f.state !== 3; })
    .map(function (f) {
      var u = f.user as nkruntime.User;
      return {id: u.userId, name: u.displayName || u.username, online: u.online, state: f.state,
        avatar: readProfile(nk, u.userId).avatar};
    });
  return ok({friends: friends, recent: readRecent(nk, userId), companies: readCompanies(nk, userId)});
};

/** Requests to players who have no account (a public table's bot, a deleted one): kept for the sender only
 *  in server-only storage, so such a player answers like any other who has not accepted yet. */
var UNANSWERED = 'unanswered';
var UNANSWERED_KEPT = 200;

function readUnanswered(nk: nkruntime.Nakama, userId: string): {ids: string[]; version: string} {
  var obj = readObject(nk, userId, UNANSWERED);
  return obj ? {ids: obj.value.ids || [], version: obj.version} : {ids: [], version: '*'};
}

/** What `target` is to the player: none | sent (my request waits) | incoming (theirs waits) | friend. */
function relationOf(nk: nkruntime.Nakama, userId: string, target: string): string {
  var cursor = '';
  do {
    var page: any = nk.friendsList(userId, 1000, undefined, cursor || undefined);
    var found = (page.friends || []).filter(function (f: any) { return f.user && f.user.userId === target; })[0];
    if (found) return ['friend', 'sent', 'incoming'][Number(found.state || 0)] || 'none';
    cursor = page.cursor || '';
  } while (cursor);
  return readUnanswered(nk, userId).ids.indexOf(target) >= 0 ? 'sent' : 'none';
}

/** A history reference only resolves inside the caller's own finished games. */
function friendTarget(nk: nkruntime.Nakama, owner: string, payload: string): string {
  var ref = String(parse(payload).user_id || '');
  if (ref.length > 64) return '';
  if (ref.indexOf('game:') !== 0) return ref;
  var parts = ref.split(':');
  if (parts.length !== 3 || !parts[1] || !/^[0-9]$/.test(parts[2])) return '';
  var games = readGames(nk, owner);
  for (var i = 0; i < games.length; i++) {
    var g = games[i];
    if (g.id === parts[1] && g.ended > 0 && g.contacts) return g.contacts[Number(parts[2])] || '';
  }
  return '';
}

/** Payload {user_id} → {state}, see relationOf. */
var rpcRelation: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  try {
    var target = friendTarget(nk, ctx.userId as string, payload);
    if (!target || target === ctx.userId) return fail('bad_user');
    return ok({state: relationOf(nk, ctx.userId as string, target)});
  } catch (e) {
    logger.warn('rpc relation_failed user=%s error=%s', ctx.userId, String(e));
    return fail('busy');
  }
};

/** Friend request, or the consent to theirs. Payload {user_id} → {ok, state}: the relation read after it,
 *  never a guess. Nothing is sent again to a friend or while a request waits. {error: 'bad_user' | 'busy'}. */
var rpcAddFriend: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  try {
    var target = friendTarget(nk, userId, payload);
    if (!target || target === userId) return fail('bad_user');
    var state = relationOf(nk, userId, target);
    if (state === 'friend' || state === 'sent') return ok({ok: true, state: state});
    if (nk.usersGetId([target]).length > 0) {
      try {
        nk.friendsAdd(userId, ctx.username as string, [target], [], {});
      } catch (e) {
        logger.warn('rpc add_friend_failed user=%s error=%s', userId, String(e)); // The relation below tells.
      }
    } else {
      var kept = readUnanswered(nk, userId);
      nk.storageWrite([{collection: COLLECTION, key: UNANSWERED, userId: userId, version: kept.version,
        value: {ids: kept.ids.concat([target]).slice(-UNANSWERED_KEPT)}, permissionRead: 0, permissionWrite: 0}]);
    }
    state = relationOf(nk, userId, target);
    logger.info('rpc add_friend user=%s state=%s', userId, state);
    return state === 'friend' || state === 'sent' ? ok({ok: true, state: state}) : fail('busy');
  } catch (e) {
    logger.warn('rpc add_friend_failed user=%s error=%s', userId, String(e));
    return fail('busy');
  }
};

var rpcCreateCompany: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var req = parse(payload);
  var userId = ctx.userId as string;
  var name = String(req.name || '').trim().slice(0, 24);
  if (!name) return fail('bad_name');
  var members: string[] = Array.isArray(req.members) ? req.members.map(String).slice(0, 9) : [];
  var list = readCompanies(nk, userId);
  var code = freeRoomCode(nk);
  var company: Company = {id: nk.uuidv4(), name: name, code: code, members: members};
  list.push(company);
  writeCompanies(nk, userId, list);
  nk.storageWrite([{
    collection: ROOM_CODES, key: code, userId: SYSTEM_USER,
    value: {matchId: '', company: name, owner: userId}, permissionRead: 0, permissionWrite: 0,
  }]);
  logger.info('rpc company_created user=%s code=%s members=%d', userId, code, members.length);
  return ok({company: company});
};

/** Company room by its permanent code: join the live one or open it. */
var rpcOpenCompany: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var id = String(parse(payload).company_id || '');
  var company = readCompanies(nk, userId).filter(function (c) { return c.id === id; })[0];
  if (!company) return fail('company_not_found');
  var live = roomMatchOf(nk, company.code);
  if (live) return ok({match_id: live, code: company.code});
  var matchId = nk.matchCreate(MATCH_MODULE, {kind: 'friends', host: userId, code: company.code, company: company.name});
  nk.storageWrite([{
    collection: ROOM_CODES, key: company.code, userId: SYSTEM_USER,
    value: {matchId: matchId, company: company.name, owner: userId}, permissionRead: 0, permissionWrite: 0,
  }]);
  return ok({match_id: matchId, code: company.code});
};

/** In-app invites (socket notifications); push services come with the platform builds. */
var rpcInvite: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var req = parse(payload);
  var userId = ctx.userId as string;
  var code = String(req.code || '').toUpperCase();
  if (!roomMatchOf(nk, code)) return fail('room_not_found');
  var ids: string[] = Array.isArray(req.user_ids) ? req.user_ids.map(String) : [];
  if (req.company_id) {
    var company = readCompanies(nk, userId).filter(function (c) { return c.id === String(req.company_id); })[0];
    if (company) ids = ids.concat(company.members);
  }
  var name = displayNameOf(nk, userId);
  var sent = 0;
  for (var i = 0; i < ids.length && i < 20; i++) {
    if (ids[i] === userId) continue;
    try {
      nk.notificationSend(ids[i], name + ' зовёт за стол', {code: code, from: name}, NOTIFY_ROOM_INVITE, userId, true);
      sent++;
    } catch (e) {
      logger.debug('rpc invite skipped target=%s', ids[i]);
    }
  }
  logger.info('rpc invite user=%s code=%s sent=%d', userId, code, sent);
  return ok({sent: sent});
};

var rpcReport: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var req = parse(payload);
  if (!req.user_id || req.user_id === ctx.userId) return fail('bad_user');
  nk.storageWrite([{
    collection: 'reports', key: nk.uuidv4(), userId: SYSTEM_USER,
    value: {from: ctx.userId, target: String(req.user_id || ''), reason: String(req.reason || '').slice(0, 40), time: Date.now()},
    permissionRead: 0, permissionWrite: 0,
  }]);
  logger.info('rpc report from=%s target=%s', ctx.userId, String(req.user_id || ''));
  return ok({ok: true});
};

var rpcBlock: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  var target = String(parse(payload).user_id || '');
  if (!target || target === userId) return fail('bad_user');
  var ids = readBlocked(nk, userId);
  if (ids.indexOf(target) < 0) ids.push(target);
  writeObject(nk, userId, 'blocked', {ids: ids.slice(-200)});
  return ok({ok: true});
};

/** Store requirement: delete the account from inside the app. */
var rpcDeleteAccount: nkruntime.RpcFunction = function (ctx, logger, nk) {
  var userId = ctx.userId as string;
  logger.info('rpc delete_account user=%s', userId);
  deleteLeaderRecords(nk, logger, userId);
  nk.accountDeleteId(userId, false);
  return ok({ok: true});
};

/** Platform sign-in (Google / Apple / Telegram) needs the platform SDKs of the store builds. */
var rpcLink: nkruntime.RpcFunction = function () {
  return fail('provider_unavailable');
};

/** New player: random «Хитрый Лис» name (the client asks to confirm or change it), starting chips, leaderboard row. */
var afterAuthenticateDevice: nkruntime.AfterHookFunction<nkruntime.Session, nkruntime.AuthenticateDeviceRequest> = function (ctx, logger, nk, session) {
  if (!session || !session.created) return;
  var userId = ctx.userId as string;
  var name = randomName(Math.random);
  nk.accountUpdateId(userId, null, name, null, null, null, null, null);
  changeChips(nk, logger, userId, loadTuning(ctx, nk, logger).values.startingChips, 'starting_chips', {});
  logger.info('account created user=%s name=%s', userId, name);
};

/** Live settings (tuning.ts), for admin tools only: server to server with the http_key, no user
 *  (a player's session gets `forbidden`). Payload {} → report; {set: {key: number | null}} →
 *  change (null = back to the default); {reset: true} → every setting back to its default.
 *  New tables get the new values; running tables keep theirs. */
var rpcAdminTuning: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  if (ctx.userId) {
    logger.warn('rpc admin_tuning refused user=%s', ctx.userId);
    return asciiJson({error: 'forbidden'});
  }
  var req = parse(payload);
  var problems: string[] = [];
  var base = tuningBase(ctx.env, problems);
  var clean = cleanTuning(base, readTuningStored(nk));
  var next = clean.overrides;
  if (req.reset === true) {
    next = {};
  } else if (req.set !== undefined) {
    var patched = patchTuning(base, clean.overrides, req.set);
    if (patched.error) {
      logger.warn('rpc admin_tuning rejected key=%s error=%s', patched.key, patched.error);
      return asciiJson({error: patched.error, key: patched.key});
    }
    next = patched.overrides;
  }
  if (req.reset === true || req.set !== undefined) {
    writeTuningStored(nk, next);
    var changes = tuningChanges(base, clean.overrides, next);
    for (var i = 0; i < changes.length; i++) logger.info('tuning set key=%s from=%s to=%s', changes[i][0], String(changes[i][1]), String(changes[i][2]));
    logger.info('rpc admin_tuning saved changes=%d overrides=%s', changes.length, JSON.stringify(next));
  }
  return asciiJson({settings: tuningReport(base, next), ignored: problems.concat(clean.dropped)});
};
