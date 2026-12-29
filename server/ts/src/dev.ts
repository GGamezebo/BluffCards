// Dev tools of a test server: chips, level, experience, prestige, contracts and rewards on demand, for the
// caller's own account only. They work only when the server runs with BC_DEV=1 (server/.env): without it
// bc_dev answers `forbidden` and bc_profile says nothing about it. The client's build decides nothing.

/** Largest amount of one press. */
var DEV_MAX = 10000000;

function devAllowed(env: {[name: string]: string} | undefined): boolean {
  return String((env || {})['BC_DEV'] || '') === '1';
}

/** Experience at which this level begins. */
function xpAtLevel(level: number): number {
  var xp = 0;
  for (var l = 1; l < level; l++) xp += xpToNext(l);
  return xp;
}

/** Changes the caller's totals and the prestige boards. False = not saved. */
function devProgress(nk: nkruntime.Nakama, userId: string, change: (p: Progress) => void): boolean {
  for (var attempt = 0; attempt < PROGRESS.writeAttempts; attempt++) {
    var obj = readObject(nk, userId, PROGRESS_KEY);
    var season = seasonAt(Date.now()).number;
    var p = progressFrom(obj ? obj.value : null, season);
    var before = p.prestige;
    change(p);
    try {
      writeObject(nk, userId, PROGRESS_KEY, p, obj ? obj.version : '*');
    } catch (e) {
      continue; // A game ended meanwhile: take its totals and try again.
    }
    if (p.prestige !== before) {
      // The boards keep the best score: a lower one needs the old record gone.
      if (p.prestige < before) {
        nk.leaderboardRecordDelete(LEADERBOARD_PRESTIGE, userId);
        createBoard(nk, seasonBoardId(season));
        nk.leaderboardRecordDelete(seasonBoardId(season), userId);
      }
      if (p.prestige > 0) writePrestigeRecords(nk, {id: userId, name: displayNameOf(nk, userId), avatar: readProfile(nk, userId).avatar}, p, season);
    }
    return true;
  }
  return false;
}

/** The start of a level; the last ones also get the prestige they ask for. */
function toLevel(p: Progress, level: number): void {
  var to = Math.max(1, Math.min(PROGRESS.maxLevel, level));
  p.xp = xpAtLevel(to);
  p.prestige = Math.max(p.prestige, prestigeForLevel(to));
}

/** `contracts_done` = every goal reached (paid as in a game, the chest is ready), `contracts_reset` = the same goals from
 *  zero and the chest closed, `contracts_new` = other goals from zero. */
function devContracts(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string, cfg: Tuning, op: string): boolean {
  if (!cfg.contracts) return false;
  var prices = contractPrices(cfg);
  for (var attempt = 0; attempt < 5; attempt++) {
    var opened = openContracts(nk, logger, userId, Date.now(), prices);
    if (!opened) return false;
    var key = opened.today.day;
    var got = readContracts(nk, userId, [key])[key];
    if (!got) continue;
    var day = got.value as ContractDay;
    var rev = day.rev;
    var coins = 0;
    if (op === 'contracts_done') {
      day.goals.forEach(function (g) {
        if (!goalDone(g)) coins += g.coins;
        g.have = g.need;
      });
    } else if (op === 'contracts_reset') {
      day.goals.forEach(function (g) { g.have = 0; });
      day.chest.claimed = false;
    } else {
      var last = day.goals.map(function (g) { return g.id; });
      day = newContractDay(key, pickContracts(CONFIG.contracts, CONFIG.contractsFirstDay, userId, key + '/' + rev, last), contractPrices(cfg, playerClubPercent(nk, userId)));
    }
    day.rev = rev + 1;
    try {
      commitContracts(nk, logger, userId, [contractWrite(userId, CONTRACTS, key, day, got.version)], coins, {reason: 'dev'});
      return true;
    } catch (e) {
      // Changed meanwhile: read again.
    }
  }
  return false;
}

/** Everything the level gave is granted anew and announced as new; the choice of a title is forgotten. */
function devRewards(nk: nkruntime.Nakama, logger: nkruntime.Logger, userId: string): boolean {
  if (!updateProfile(nk, userId, function (p) { delete p.title; })) return false;
  writeObject(nk, userId, LEVEL_ITEMS_KEY, {items: [], unseen: []});
  var p = readProgress(nk, userId);
  return grantRewards(nk, logger, userId, levelOf(p.xp, p.prestige).level) !== null;
}

/** One command of the dev window. Payload {op, value} → {ok} | {error: 'forbidden' | 'bad_op' | 'bad_value' | 'busy'}. */
var rpcDev: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var userId = ctx.userId as string;
  if (!userId || !devAllowed(ctx.env)) return fail('forbidden');
  var req = parse(payload);
  var op = String(req.op || '');
  var value = req.value === undefined ? 0 : req.value;
  if (typeof value !== 'number' || value % 1 !== 0 || Math.abs(value) > DEV_MAX) return fail('bad_value');
  var done = false;
  if (op === 'season_test') {
    var key = 'dev_season_test_v1';
    if (readObject(nk, userId, key)) return fail('already_paid');
    var tier = PROGRESS.prizeTiers[PROGRESS.prizeTiers.length - 1];
    try {
      commitSeason(nk, logger, userId, key, {season: 0, chips: tier.chips, top: tier.top}, true);
      done = true;
    } catch (e) {
      if (readObject(nk, userId, key)) return fail('already_paid');
      return fail('busy');
    }
  } else if (op === 'chips') {
    try {
      changeChips(nk, logger, userId, Math.max(value, -chipsOf(nk, userId)), 'dev', {});
      done = true;
    } catch (e) {
      logger.warn('dev chips_failed user=%s error=%s', userId, String(e));
    }
  } else if (op === 'xp') {
    done = devProgress(nk, userId, function (p) { p.xp = Math.max(0, p.xp + value); });
  } else if (op === 'level') {
    done = devProgress(nk, userId, function (p) { toLevel(p, value); });
  } else if (op === 'level_add') {
    done = devProgress(nk, userId, function (p) { toLevel(p, levelOf(p.xp, p.prestige).level + value); });
  } else if (op === 'level_edge') {
    // One point short of the next level: any finished game raises it.
    done = devProgress(nk, userId, function (p) {
      var level = levelOf(p.xp, p.prestige).level;
      if (level >= PROGRESS.maxLevel) return;
      toLevel(p, level + 1);
      p.xp -= 1;
    });
  } else if (op === 'prestige') {
    done = devProgress(nk, userId, function (p) {
      p.prestige = Math.max(0, p.prestige + value);
      p.seasonPrestige = Math.max(0, p.seasonPrestige + value);
    });
  } else if (op === 'contracts_done' || op === 'contracts_reset' || op === 'contracts_new') {
    done = devContracts(nk, logger, userId, loadTuning(ctx, nk, logger).values, op);
  } else if (op === 'rewards') {
    done = devRewards(nk, logger, userId);
  } else if (op === 'games_add') {
    // The first games with hints (completedGames): counted as if they were played. The last one ends
    // the whole onboarding: without the lesson the menu shows no «Контракты дня».
    done = updateProfile(nk, userId, function (p) {
      p.completedGames = Math.max(0, Math.min(CONFIG.completedGamesCap, p.completedGames + value));
      if (p.completedGames >= CONFIG.completedGamesCap) p.lessonDone = p.visited = true;
    });
  } else if (op === 'newcomer') {
    done = updateProfile(nk, userId, function (p) {
      p.visited = false;
      p.lessonDone = false;
      p.named = false;
      p.completedGames = 0;
    });
  } else {
    return fail('bad_op');
  }
  logger.info('dev command user=%s op=%s value=%d done=%s', userId, op, value, String(done));
  return done ? ok({ok: true}) : fail('busy');
};
