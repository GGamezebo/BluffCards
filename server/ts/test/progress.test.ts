// What a game gave to the player's level (`result.progress`): the snapshot is taken from the write that
// was kept, is the same in the live result and in «Игры», and is told to its owner only.

/** All experience of a player who stands at `inside` of `level` (prestige gates aside). */
function xpAt(level: number, inside: number): number {
  var xp = inside;
  for (var l = 1; l < level; l++) xp += xpToNext(l);
  return xp;
}

function giveProgress(server: FakeServer, id: string, xp: number, prestige: number, season?: number, seasonPrestige?: number): void {
  writeObject(server.nk, id, PROGRESS_KEY, {xp: xp, prestige: prestige, season: season || seasonAt(Date.now()).number, seasonPrestige: seasonPrestige || 0});
}

/** Ends the running game with these places, past the cards. */
function finishAs(t: FakeTable, placements: number[][]): void {
  (t.state.series as Series).placements = function () { return placements; };
  finishTable(t.state, t.server.nk, t.server.logger, t.ctx);
  delete (t.state.series as any).placements;
  sendViews(t.state, t.server.dispatcher, []);
}

function shotOf(t: FakeTable, id: string): ProgressShot {
  return t.server.views[id].result.progress;
}

function levels(s: ProgressShot): any[] {
  return [s.before.level, s.before.xp, s.before.xpNeed, s.after.level, s.after.xp, s.after.xpNeed];
}

function seatFor(id: string): {id: string; name: string; avatar: number} {
  return {id: id, name: id, avatar: 0};
}

var FINISH: XpPart[] = [{id: 'finish', xp: 30}];

test('progress: level 7 to 8 with +65, the same live, after a reconnect and in «Игры»', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  giveProgress(t.server, 'me', xpAt(7, 210), 0);
  t.state.seats[0].caught = 5; // Paid for three.
  expect(JSON.stringify(t.server.views).indexOf('"progress"') < 0, 'nothing before the end');
  finishAs(t, [[2], [0], [3], [1]]);
  var mine = shotOf(t, 'me');
  expectEq([mine.v, mine.xp, mine.prestige, mine.max], [1, 65, 0, false], 'the gain');
  expectEq(levels(mine), [7, 210, 250, 8, 25, 275], 'the bar goes over the edge');
  expectEq(mine.parts, [{id: 'finish', xp: 30}, {id: 'place', xp: 20, place: 2}, {id: 'caught', xp: 15, count: 3}], 'the reasons');
  expectEq(xpSum(mine.parts), mine.xp, 'the reasons add up');
  expectEq(readProgress(t.server.nk, 'me').xp, xpAt(8, 25), 'the profile agrees');
  sendViews(t.state, t.server.dispatcher, []);
  expectEq(shotOf(t, 'me'), mine, 'a new snapshot of the table says the same');
  expectEq(t.game('me').extra!.progress, mine, 'so does the record');
  expectEq(callRpc(t.server, 'me', rpcGames, {}).games[0].extra.progress, mine, 'and «Игры» as sent to the client');
  // A second end of the same game: a restarted handler, a repeated call.
  t.state.phase = 'playing';
  t.state.progress = {};
  finishAs(t, [[2], [0], [3], [1]]);
  expectEq([shotOf(t, 'me'), readProgress(t.server.nk, 'me').xp], [mine, xpAt(8, 25)], 'finishing again adds nothing and says the same');
  // Later numbers do not rewrite the past.
  var base = PROGRESS.levelBaseXp;
  PROGRESS.levelBaseXp = 500;
  expectEq(callRpc(t.server, 'me', rpcGames, {}).games[0].extra.progress, mine, 'the thresholds of the game are kept');
  PROGRESS.levelBaseXp = base;
});

test('progress: each of two clients gets only their own, nobody else anything', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  giveProgress(t.server, 'me', xpAt(7, 211), 0);
  giveProgress(t.server, 'pal', xpAt(20, 17), 0);
  var closed: any[] = [];
  var write = t.server.nk.storageWrite;
  t.server.nk.storageWrite = function (reqs: any[]) {
    reqs.forEach(function (r) { if (r.collection === PROGRESS_RECEIPTS) closed.push([r.permissionRead, r.permissionWrite, r.version]); });
    write(reqs);
  };
  t.server.sent = {};
  t.state.seats[1].presence = null; // pal hears of the result by a notification.
  finishAs(t, [[0], [1], [2], [3]]);
  t.state.seats[1].presence = t.presence('pal');
  sendViews(t.state, t.server.dispatcher, []);
  expectEq([shotOf(t, 'me').before.xp, shotOf(t, 'pal').before.xp], [211, 17], 'own numbers');
  expectEq([t.game('me').extra!.progress, t.game('pal').extra!.progress], [shotOf(t, 'me'), shotOf(t, 'pal')], 'own records');
  expect(t.server.sent['pal'].join('').indexOf('"xp":211') < 0 && t.server.sent['me'].join('').indexOf('"xp":17') < 0, 'never sent to the other one');
  expect(JSON.stringify(t.game('pal')).indexOf('"xp":211') < 0, 'nor kept in their record');
  expect(viewFor(t.state, -1, -1).result.progress === undefined, 'a friend who only looks gets none');
  expect(!/"(xp|level_xp|level_items|prestige|chips|balance)"/.test(JSON.stringify(viewFor(t.state, 0, 0).seats)), 'seats tell the level and nothing behind it');
  expect(JSON.stringify(t.state.history).indexOf('xp') < 0, 'not in the move log');
  expect(t.server.notes['pal'] !== undefined && JSON.stringify(t.server.notes).indexOf('progress') < 0, 'not in the notification');
  expectEq(closed, [[0, 0, '*'], [0, 0, '*']], 'receipts are server-only and create-only');
});

test('progress: a shared win, a tournament and a friends room', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['a', 'b']);
  finishAs(t, [[0, 1], [2], [3]]);
  expectEq([shotOf(t, 'a').parts, shotOf(t, 'b').parts], [[{id: 'finish', xp: 30}, {id: 'place', xp: 40, place: 1}], [{id: 'finish', xp: 30}, {id: 'place', xp: 40, place: 1}]], 'both are first');

  var cup = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['a', 'b']);
  finishAs(cup, [[0], [2], [1], [3], [4], [5]]);
  var won = prestigeFor([[0], [2], [1], [3], [4], [5]], 'public', 100, 6);
  expect(won[0] > 0 && won[1] > 0, 'prize places give prestige');
  expectEq([shotOf(cup, 'a').prestige, shotOf(cup, 'a').after.prestige, shotOf(cup, 'b').prestige], [won[0], won[0], won[1]], 'prestige in the snapshot');
  expectEq(cup.game('b').extra, {progress: shotOf(cup, 'b')}, 'a tournament record keeps it, and nothing of a quick game');

  // The table helper knows public tables only: open one, then give it a room's state.
  var room = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['a', 'b']);
  room.state = matchInit(room.ctx, room.server.logger, room.server.nk, {kind: 'friends', mode: 'quick', size: 4, host: 'a'}).state;
  room.join('a');
  room.join('b');
  room.send('a', OP_START, {});
  finishAs(room, [[1], [0], [2], [3]]);
  expect(!readObject(room.server.nk, 'a', 'form_s' + seasonAt(room.state.endedAt).number), 'friends do not count');
  var first = shotOf(room, 'a');
  expectEq([first.xp, first.prestige, room.game('a').extra!.progress], [50, 0, first], 'a friends room gives experience, no prestige');
  room.join('third');
  room.send('a', OP_AGAIN, {});
  expectEq(humansSeated(room.state).map(function (s) {return s.id;}), ['a','b','third'], 'friends stay together and a watcher takes a bot seat');
  expectEq(JSON.parse(room.state.label).p, 'waiting', 'company visible again');
  room.send('a', OP_START, {});
  expect(JSON.stringify(room.server.views).indexOf('"progress"') < 0, 'the next game of the room starts clean');
  finishAs(room, [[0], [1], [2], [3]]);
  expectEq([shotOf(room, 'a').before, shotOf(room, 'a').xp], [first.after, 70], 'and counts on its own');
});

test('progress: a free exit keeps it, quitting, surrender and absence give nothing', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['out', 'early', 'gone']);
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[0].hand.concat(deal.deck);
  deal.players[0].hand = [];
  deal.players[0].exit = 1;
  t.leave('out');
  t.leave('early');
  t.state.seats[2].away = true;
  t.runToEnd();
  var kept = t.game('out').extra!.progress as ProgressShot;
  expectEq([kept.xp, readProgress(t.server.nk, 'out').xp], [xpForGame((t.state.result as TableResult).placements, 0, 0), kept.xp], 'left with empty hands');
  expectEq(viewFor(t.state, -1, 0).result.progress, kept, 'who came back to watch sees their own');
  expectEq([t.game('early').extra!.progress, readProgress(t.server.nk, 'early').xp], [undefined, 0], 'quit with cards');
  expectEq([t.game('gone').extra!.progress, readProgress(t.server.nk, 'gone').xp], [undefined, 0], 'the server played for them');

  var cup = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['s', 'away']);
  cup.leave('s');
  cup.state.seats[1].away = true;
  finishAs(cup, [[1], [2], [3], [0]]);
  expectEq([cup.game('s').extra, readProgress(cup.server.nk, 's').xp], [{}, 0], 'surrender');
  ['s','away'].forEach(function (id) {
    var form = readObject(cup.server.nk, id, 'form_s' + seasonAt(cup.state.endedAt).number);
    expect(!!form && form.value.games[cup.state.gameId] < 0, 'surrender and automated win break streak');
  });
  var shot = shotOf(cup, 'away');
  expect(shot.prestige > 0, 'an absent player keeps the prestige of the seat');
  expectEq([shot.xp, shot.parts, shot.before.xp], [0, [], shot.after.xp], 'without experience');
});

test('progress: a check made by the timer is not a reason', function () {
  [true, false].forEach(function (byHand) {
    var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me']);
    setUpCheck(t, 1, 0, 16); // One card that does not match: whoever checks catches a liar.
    if (byHand) {
      t.send('me', OP_CHECK, {index: 0});
    } else {
      var decide = botDecide;
      (botDecide as any) = function () { return {kind: 'check', pick: 0, cards: [], rank: 0}; };
      t.state.actDue = 0;
      t.state.turnDeadline = t.tick;
      t.loop([]);
      (botDecide as any) = decide;
    }
    var revealed = (t.state.deal as Deal).reveal;
    expect(!!revealed && !revealed.truth, 'a liar is caught either way');
    finishAs(t, [[1], [2], [3], [0]]);
    expectEq(shotOf(t, 'me').parts.map(function (p) { return p.id; }), byHand ? ['finish', 'caught'] : ['finish'], byHand ? 'by hand' : 'by the timer');
  });
});

test('progress: levels 90 and 100', function () {
  var server = new FakeServer();
  var need = prestigeForLevel(91);
  giveProgress(server, 'wait', xpAt(90, 1050), need - 1);
  var wait = awardProgress(server.nk, server.logger, seatFor('wait'), FINISH, 0, 'g1', Date.now()) as ProgressShot;
  expectEq(levels(wait), [90, 1050, 1075, 90, 1075, 1075], 'the bar fills and stays');
  expectEq([wait.after.prestigeNeed, wait.after.prestige, wait.max], [need, need - 1, false], 'the snapshot says what is missing');
  var open = awardProgress(server.nk, server.logger, seatFor('wait'), [], 1, 'g2', Date.now()) as ProgressShot;
  expectEq([levels(open), open.xp], [[90, 1075, 1075, 91, 5, 1075], 0], 'prestige alone opens the level, saved experience goes on');

  giveProgress(server, 'last', xpAt(99, 1060), prestigeForLevel(100));
  var last = awardProgress(server.nk, server.logger, seatFor('last'), FINISH, 0, 'g1', Date.now()) as ProgressShot;
  expectEq([levels(last), last.max, last.after.prestigeNeed], [[99, 1060, 1075, 100, 0, 0], true, 0], 'the last level has no next one');
  var beyond = awardProgress(server.nk, server.logger, seatFor('last'), FINISH, 0, 'g2', Date.now()) as ProgressShot;
  expectEq([levels(beyond), beyond.xp, beyond.max], [[100, 0, 0, 100, 0, 0], 30, true], 'experience still counts there');

  giveProgress(server, 'many', xpAt(94, 0), 0);
  var many = awardProgress(server.nk, server.logger, seatFor('many'), FINISH, prestigeForLevel(93), 'g1', Date.now()) as ProgressShot;
  expectEq([many.before.level, many.after.level], [90, 93], 'several levels at once are one snapshot');
});

test('progress: the season is the one the game ended in', function () {
  var server = new FakeServer();
  var boards: any[] = [];
  server.nk.leaderboardRecordWrite = function (id: string, _o: string, _n: string, score: number) { boards.push([id, score]); };
  var end = seasonAt(PROGRESS.firstSeasonMs).endsAt;
  giveProgress(server, 'me', 0, 10, 1, 10);
  atTime(end + 5000, function () {
    awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 5, 'old', end - 1);
    expectEq([server.storage[COLLECTION + '/me/progress'].value.season, server.storage[COLLECTION + '/me/progress'].value.seasonPrestige], [1, 15], 'counted after the bell, still the old season');
    awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 7, 'new', end);
    var p = readProgress(server.nk, 'me');
    expectEq([p.season, p.seasonPrestige, p.prestige], [2, 7, 22], 'the next one starts a season');
    boards = [];
    var late = awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 3, 'late', end - 1) as ProgressShot;
    p = readProgress(server.nk, 'me');
    expectEq([p.season, p.seasonPrestige, p.prestige, late.after.prestige], [2, 7, 25, 25], 'an older game resets nothing');
    expectEq(boards, [[LEADERBOARD_PRESTIGE, 25]], 'and never enters the new season');
    boards = [];
    expectEq(awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 3, 'late', end - 1), late, 'a repeat of the late game says the same');
    expectEq([boards, readProgress(server.nk, 'me').prestige], [[[LEADERBOARD_PRESTIGE, 25]], 25], 'and keeps out of the new season too');
  });
});

test('progress: two tables ending together make a chain, not two views of one start', function () {
  var server = new FakeServer();
  giveProgress(server, 'me', xpAt(7, 210), 0);
  var write = server.nk.storageWrite;
  var second: ProgressShot | null = null;
  server.nk.storageWrite = function (reqs: any[]) {
    server.nk.storageWrite = write; // The other table writes between this one's read and write.
    second = awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 0, 'other', Date.now());
    write(reqs);
  };
  var first = awardProgress(server.nk, server.logger, seatFor('me'), [{id: 'finish', xp: 30}, {id: 'place', xp: 40, place: 1}], 0, 'mine', Date.now()) as ProgressShot;
  expectEq(levels(second as any), [7, 210, 250, 7, 240, 250], 'the one that came first');
  expectEq(levels(first), [7, 240, 250, 8, 60, 275], 'the other goes on from there');
  expectEq(readProgress(server.nk, 'me').xp, xpAt(7, 210) + 100, 'nothing is lost');
});

test('progress: a lost answer, on any attempt, counts once and still tells the truth', function () {
  [1, PROGRESS.writeAttempts].forEach(function (kept) {
    var server = new FakeServer();
    giveProgress(server, 'me', xpAt(7, 210), 0);
    var write = server.nk.storageWrite;
    var calls = 0;
    server.nk.storageWrite = function (reqs: any[]) {
      if (++calls === kept) write(reqs);
      throw new Error('connection lost');
    };
    var shot = awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 0, 'g', Date.now()) as ProgressShot;
    server.nk.storageWrite = write;
    expectEq([levels(shot), calls], [[7, 210, 250, 7, 240, 250], kept], 'kept by attempt ' + kept);
    expectEq(awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 0, 'g', Date.now()), shot, 'a repeat says the same');
    expectEq(readProgress(server.nk, 'me').xp, xpAt(7, 240), 'and adds nothing');
  });
});

test('progress: an old receipt is counted already and makes nothing up', function () {
  var server = new FakeServer();
  giveProgress(server, 'me', 500, 9);
  server.nk.storageWrite([{collection: PROGRESS_RECEIPTS, key: 'g', userId: 'me', value: {xp: 500, prestige: 9, season: 1, seasonPrestige: 9}}]);
  expectEq(awardProgress(server.nk, server.logger, seatFor('me'), FINISH, 2, 'g', Date.now()), null, 'no snapshot');
  expectEq([readProgress(server.nk, 'me').xp, readProgress(server.nk, 'me').prestige], [500, 9], 'no second award');
  saveGame(server.nk, server.logger, 'me', prizeRecord('g', 1, 0, 'quick'));
  expect(!(callRpc(server, 'me', rpcGames, {}).games[0].extra || {}).progress, '«Игры» makes nothing up from it either');
});

test('progress: storage that fails stops neither the prize nor the result and promises nothing', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  var write = t.server.nk.storageWrite;
  t.server.nk.storageWrite = function (reqs: any[]) {
    if (reqs.some(function (r) { return r.collection === PROGRESS_RECEIPTS && r.userId === 'me'; })) throw new Error('db down');
    write(reqs);
  };
  var errors: string[] = [];
  t.server.logger.error = function (text: string) { errors.push(text); };
  finishAs(t, [[0], [1], [2], [3]]);
  var res = t.server.views['me'].result;
  expect(res.coins > 0 && t.server.chips['me'] >= 1000 + res.coins, 'the prize is paid');
  expectEq([res.progress, t.game('me').extra!.progress, readProgress(t.server.nk, 'me').xp], [undefined, undefined, 0], 'no experience is told of');
  expect(!!shotOf(t, 'pal'), 'the other player gets theirs');
  expectEq(errors.filter(function (e) { return e.indexOf('award_failed') >= 0; }).length, 1, 'the log says so');

  // The totals are committed, only the club board fails.
  var cup = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['me']);
  cup.server.nk.leaderboardRecordWrite = function (id: string) { if (id !== LEADERBOARD_CHIPS) throw new Error('board down'); };
  cup.server.logger.error = function (text: string) { errors.push(text); };
  finishAs(cup, [[0], [1], [2], [3]]);
  expect(shotOf(cup, 'me').prestige > 0, 'what is saved is told');
  expect(errors.some(function (e) { return e.indexOf('board_failed') >= 0; }), 'and the board error logged');
});

test('progress: storage down at the end waits at the table, then in storage, and comes once as the game gave it', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  giveProgress(t.server, 'me', xpAt(7, 210), 0);
  giveProgress(t.server, 'pal', xpAt(20, 17), 0);
  var write = t.server.nk.storageWrite;
  var down = {receipts: true, pending: true};
  t.server.nk.storageWrite = function (reqs: any[]) {
    if (down.receipts && reqs.some(function (r) { return r.collection === PROGRESS_RECEIPTS && r.userId === 'me'; })) throw new Error('db down');
    if (down.pending && reqs.some(function (r) { return r.collection === PROGRESS_PENDING; })) throw new Error('db down');
    write(reqs);
  };
  t.server.logger.error = function () { return; };
  finishAs(t, [[2], [0], [3], [1]]);
  var game = t.state.gameId;
  expectEq([t.server.views['me'].result.progress, readProgress(t.server.nk, 'me').xp], [undefined, xpAt(7, 210)], 'nothing told or counted yet');
  expect(!!shotOf(t, 'pal'), 'the other player has theirs');
  var held = t.state.progressPending;
  expectEq([held.length, held[0].user, held[0].parts, held[0].prestige, held[0].ended],
    [1, 'me', [{id: 'finish', xp: 30}, {id: 'place', xp: 20, place: 2}], 0, t.state.endedAt], 'kept with what the game gave and when it ended');
  expect(holdsPrizes(t.state), 'the table stays for it');
  held[0].due = t.tick;
  retryProgress(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expect(holdsPrizes(t.state) && !t.state.progressPending[0].parked, 'storage refuses the copy too: the table still stays');
  down.pending = false;
  t.state.progressPending[0].due = t.tick;
  retryProgress(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expect(t.state.progressPending[0].parked && !holdsPrizes(t.state), 'kept in storage: the table may close');
  expect(!t.game('me').extra!.progress, 'the record has none yet');

  down.receipts = false;
  var finish = PROGRESS.xpFinish;
  PROGRESS.xpFinish = 999; // Numbers changed meanwhile: the game is never recounted.
  var late = callRpc(t.server, 'me', rpcGames, {}).games[0].extra.progress as ProgressShot;
  PROGRESS.xpFinish = finish;
  expectEq([late.xp, late.parts, levels(late)], [50, held[0].parts, [7, 210, 250, 8, 10, 275]], '«Игры» counts it and shows it from the receipt');
  expectEq(readProgress(t.server.nk, 'me').xp, xpAt(8, 10), 'the profile agrees');
  expect(!t.server.storage[PROGRESS_PENDING + '/me/' + game], 'nothing waits in storage');
  expectEq([callRpc(t.server, 'me', rpcGames, {}).games[0].extra.progress, readProgress(t.server.nk, 'me').xp], [late, xpAt(8, 10)], 'a second look counts nothing');
  settlePendingProgress(t.server.nk, t.server.logger, 'me');
  t.state.progressPending[0].due = t.tick;
  retryProgress(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expectEq([t.state.progressPending.length, shotOf(t, 'me'), readProgress(t.server.nk, 'me').xp], [0, late, xpAt(8, 10)], 'the table finds it done and shows it, once');
  var theirs = callRpc(t.server, 'pal', rpcGames, {});
  expect(theirs.games[0].extra.progress.before.xp === 17 && JSON.stringify(theirs).indexOf('"xp":210') < 0, 'the other player sees only their own');
  expect(t.server.sent['pal'].join('').indexOf('"xp":210') < 0, 'and is never sent it');
});

test('progress: a board that failed heals without a new win, once, on the boards of the game\'s season', function () {
  var cup = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['me']);
  var boards: {[id: string]: number} = {};
  var boardsDown = true;
  cup.server.nk.leaderboardRecordWrite = function (id: string, owner: string, _n: string, score: number) {
    if (id === LEADERBOARD_CHIPS) return;
    if (boardsDown) throw new Error('board down');
    boards[id + '/' + owner] = Math.max(boards[id + '/' + owner] || 0, score); // BEST
  };
  cup.server.logger.error = function () { return; };
  finishAs(cup, [[0], [1], [2], [3]]);
  var shot = shotOf(cup, 'me');
  var season = seasonAt(cup.state.endedAt);
  expect(shot.prestige > 0 && Object.keys(boards).length === 0, 'the totals are saved and told, the boards are not');
  expectEq(cup.state.progressPending.length, 1, 'the table keeps the boards to do');
  expect(!!cup.server.storage[PROGRESS_PENDING + '/me/' + cup.state.gameId], 'board recovery survives restart before the first retry');
  cup.state.progressPending[0].due = cup.tick;
  retryProgress(cup.state, cup.server.nk, cup.server.logger, cup.server.dispatcher, cup.ctx);
  expect(cup.state.progressPending[0].parked && !holdsPrizes(cup.state), 'still down: kept in storage');
  boardsDown = false;
  var expected: {[id: string]: number} = {};
  expected[seasonBoardId(season.number) + '/me'] = shot.prestige;
  expected[LEADERBOARD_PRESTIGE + '/me'] = shot.prestige;
  expected['streak_s' + season.number + '/me'] = 1;
  atTime(season.endsAt + 5000, function () { // The next season began meanwhile.
    settlePendingProgress(cup.server.nk, cup.server.logger, 'me');
    expectEq(boards, expected, 'both boards take the totals, the seasonal one of the game');
    settlePendingProgress(cup.server.nk, cup.server.logger, 'me');
    cup.state.progressPending[0].due = cup.tick;
    retryProgress(cup.state, cup.server.nk, cup.server.logger, cup.server.dispatcher, cup.ctx);
    expectEq([boards, readProgress(cup.server.nk, 'me').prestige, cup.state.progressPending.length], [expected, shot.prestige, 0], 'repeats add nothing');
  });
  expect(!cup.server.storage[PROGRESS_PENDING + '/me/' + cup.state.gameId], 'nothing waits any more');
});

test('cup victories belong to a hall and survive a retry and a new month', function () {
  var t = new FakeTable({kind:'public',mode:'series',size:6}, ['cupOwner']);
  var seat = t.state.seats[0];
  var parts = [{kind:'place', xp:70}] as any;
  for (var n = 0; n < 2; n++) applyProgress(t.server.nk,t.server.logger,seat,parts,0,'sameCup',Date.now(),true,false,0);
  applyProgress(t.server.nk,t.server.logger,seat,parts,0,'lostCup',Date.now(),false,false,100);
  expectEq(progressFrom(readProgress(t.server.nk,seat.id),999).cups, {'0':1}, 'one trophy only');
});

test('monthly pass: unique game, durable prizes and checked loadout', function () {
  var t = new FakeTable({kind:'public',mode:'quick',size:4}, ['passOwner']);
  var seat = t.state.seats[0], nk = t.server.nk, log = t.server.logger, now = Date.now();
  var ctx = {userId:seat.id} as nkruntime.Context;
  function equip(slot:string, key:string) {
    return JSON.parse(rpcEquip(ctx,log,nk,JSON.stringify({slot:slot,key:key})) as string);
  }
  expectEq(equip('back','back:deco').error,'locked','no unearned item');
  for (var i = 0; i < 2; i++) applyProgress(nk,log,seat,[{id:'finish',xp:30}],0,'pass-game',now,false);
  expectEq(passView(passFor(nk,seat.id),now).score,1,'retry gives no points');
  nk.storageWrite(passWrites(nk,seat.id,now,59));
  var medal = 'badge:' + seasonAt(now).number;
  expectEq(equip('showcase',medal).pass.equipped.showcase,medal,'saved medal');
  expectEq(equip('showcase',medal+','+medal).error,'locked','no duplicates');
  expectEq(equip('showcase','cup:50000').error,'locked','no unearned cups');
  expectEq(equip('showcase','back:deco').error,'locked','only trophies');
  [0,100,500].forEach(function (fee) {
    applyProgress(nk,log,seat,[{id:'finish',xp:30}],0,'win-'+fee,now,true,false,fee);
  });
  var shelf = 'cup:100,' + medal + ',cup:0';
  expectEq(equip('showcase',shelf).pass.equipped.showcase,shelf,'mix cups and medals in chosen order');
  expectEq(equip('showcase',shelf+',cup:500').error,'locked','only three slots');
  expect(mayReact(seat, 'throw:star', nk, log), 'pass throw on refresh');
  expect(mayReact(seat, 'phrase:bravo', nk, log), 'pass phrase');
  expectEq(equip('cloth','back:deco').error,'locked','wrong slot');
  expectEq(equip('back','back:deco').pass.equipped.back,'back:deco','owned and equipped');
  var after = passView(passFor(nk,seat.id),seasonAt(now).endsAt + 1000);
  expectEq(after.equipped.showcase,shelf,'new season keeps the shelf');
  expectEq([after.score,after.owned.length,after.equipped.back],[0,9,'back:deco'],'new season keeps inventory');
});
