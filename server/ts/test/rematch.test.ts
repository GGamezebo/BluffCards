// «Реванш»: votes, the deadline, the new table and that the old one keeps its results and money.

/** The old table with its finished game and every match it creates, on one fake server. */
class RematchHall {
  old: FakeTable;
  made: {id: string; table: FakeTable; params: any}[] = [];
  /** Last OP_REMATCH_STATE and all errors by user. */
  told: {[id: string]: any} = {};
  errors: {[id: string]: string[]} = {};
  /** Matches that are alive for matchGet besides the made ones. */
  alive: string[] = [];
  createDown: boolean = false;

  constructor(humans: string[], params?: any, before?: (t: FakeTable) => void) {
    var self = this;
    this.old = new FakeTable(params || {kind: 'public', mode: 'quick', size: 4}, humans);
    var server = this.old.server;
    server.nk.matchGet = function (id: string) { return id === 'm1' || self.alive.indexOf(id) >= 0 || self.made.some(function (m) { return m.id === id; }) ? {} : null; };
    server.nk.matchSignal = function (id: string, data: string) {
      var t = self.made.filter(function (m) { return m.id === id; })[0].table;
      return (matchSignal(t.ctx, server.logger, server.nk, server.dispatcher, t.tick, t.state, data) as any).data;
    };
    server.nk.matchCreate = function (_module: string, p: any) {
      if (self.createDown) throw new Error('no room');
      var id = 'next' + (self.made.length + 1);
      var t = Object.create(FakeTable.prototype) as FakeTable;
      t.server = server;
      t.ctx = {matchId: id, env: {}};
      t.tick = 0;
      t.state = matchInit(t.ctx, server.logger, server.nk, p).state;
      self.made.push({id: id, table: t, params: p});
      return id;
    };
    var views = server.dispatcher.broadcastMessage;
    server.dispatcher.broadcastMessage = function (op: number, data: string, to: any[]) {
      views(op, data, to);
      to.forEach(function (p: any) {
        if (op === OP_REMATCH_STATE) self.told[p.userId] = JSON.parse(data);
        if (op === OP_ERROR) (self.errors[p.userId] = self.errors[p.userId] || []).push(JSON.parse(data).error);
      });
    };
    if (before) before(this.old);
    // The fake people never move by themselves: keep them off autopilot, but for «afk».
    for (var i = 0; i < 100000 && this.old.state.phase !== 'finished'; i++) {
      this.old.state.seats.forEach(function (s) { if (s.id !== 'afk') { s.away = false; s.skips = 0; } });
      this.old.loop([]);
    }
  }

  vote(id: string, on: boolean = true, more: any = {}): void {
    var data: any = {game: this.old.state.gameId, on: on};
    for (var k in more) data[k] = more[k];
    this.old.send(id, OP_REMATCH, data);
  }

  /** The socket is gone (or the client went to another table). */
  drop(id: string): void {
    var t = this.old;
    t.state = (matchLeave(t.ctx, t.server.logger, t.server.nk, t.server.dispatcher, t.tick, t.state, [t.presence(id)]) as any).state;
  }

  wait(sec: number): void {
    for (var i = 0; i < sec * CONFIG.tickRate; i++) this.old.loop([]);
  }

  /** What the result screen of this player knows from its view. */
  view(id: string): any {
    sendViews(this.old.state, this.old.server.dispatcher, []);
    return this.old.server.views[id].rematch;
  }

  /** Everything of this player that a rematch must not touch. */
  owned(id: string): string {
    var s = this.old.server;
    var kept: any = {};
    for (var k in s.storage) if (k.split('/')[0] !== METRIC_GAME && k.split('/')[1] === id && !/\/(active|games)$/.test(k)) kept[k] = s.storage[k].value;
    return JSON.stringify([s.chips[id], s.ledger.filter(function (l) { return l.userId === id; }), kept]);
  }
}

/** A game of the new table played to its end by people who are there. */
function playOn(t: FakeTable): void {
  for (var i = 0; i < 100000 && t.state.phase !== 'finished'; i++) {
    t.state.seats.forEach(function (s) { s.away = false; s.skips = 0; });
    t.loop([]);
  }
}

test('rematch: two agree → one new table for both, the third keeps the result, nothing is paid again', function () {
  [4, 6].forEach(function (size) {
    var h = new RematchHall(['a', 'b', 'c', 'd'], {kind: 'public', mode: 'quick', size: size});
    h.drop('d');
    expectEq(h.view('a'), {game: h.old.state.gameId, state: 'offer'}, 'offered without a word about the others');
    var before = ['a', 'b', 'c', 'd'].map(function (id) { return h.owned(id); });
    var result = JSON.stringify(h.old.state.result);
    h.vote('a');
    expectEq([h.told['c'].state, h.told['c'].voted, h.told['c'].seats, h.told['c'].left, h.told['c'].total], ['open', false, [0], 15, 15], 'the call reaches who has not answered');
    h.wait(5);
    h.vote('b');
    expect(h.told['c'].left < 10.1 && h.told['c'].left > 9, 'a later vote does not prolong: ' + h.told['c'].left);
    h.wait(9);
    expectEq(h.made.length, 0, 'c may still answer');
    h.wait(2);
    expectEq([h.made.length, h.told['a'].state, h.told['b'].match], [1, 'started', 'next1'], 'one table at the deadline');
    expectEq([h.told['c'].state, h.told['c'].match, h.told['c'].missed], ['closed', undefined, undefined], 'c is told nothing but the end of it');
    var next = h.made[0].table;
    expectEq(JSON.parse(next.state.label), {k: 'public', m: 'quick', s: size, f: 0, o: 0, u: ['a', 'b']}, 'closed for the search');
    expectEq(['a', 'c', 'stranger'].map(function (id) { return next.mayJoin(id); }), [true, false, false], 'only who agreed');
    next.join('a');
    expectEq([next.state.phase, h.old.server.views['a'].reserved], ['waiting', true], 'waits for b');
    h.drop('a');
    next.join('b');
    h.drop('b');
    expectEq([next.state.phase, next.state.seats.length, next.state.seats.filter(function (s) { return s.human; }).length], ['playing', size, 2], 'both came: the deal, bots on the free seats');
    expect(next.state.gameId !== h.old.state.gameId, 'a game of its own');
    expectEq(['a', 'b', 'c'].map(function (id) { return readGames(h.old.server.nk, id).length; }), [2, 2, 1], 'two records for who plays again');
    expect(readGames(h.old.server.nk, 'a')[1].ended > 0, 'the old record stays finished');
    expectEq(['a', 'b', 'c', 'd'].map(function (id) { return h.owned(id); }), before, 'chips, ledger, experience, contracts and receipts are as they were');
    expectEq(JSON.stringify(h.old.state.result), result, 'the old result is untouched');
    expectEq([h.view('c').state, h.old.server.views['c'].result.final], ['closed', true], 'c still reads it');
    h.vote('c');
    expectEq([h.made.length, h.told['c'].state], [1, 'closed'], 'no second gathering');
    playOn(next);
    expectEq(['a', 'b'].map(function (id) { return readGames(h.old.server.nk, id)[0].ended > 0; }), [true, true], 'the second game is recorded too');
    expectEq(['a', 'b'].map(function (id) { return h.old.server.ledger.filter(function (l) { return l.userId === id; }).length; }), [2, 2], 'each game paid once');
  });
});

test('rematch: everybody agreed → at once; double taps, simultaneous taps and late repeats make one table', function () {
  var h = new RematchHall(['a', 'b']);
  var game = h.old.state.gameId;
  var tap = function (id: string) { return {sender: h.old.presence(id), opCode: OP_REMATCH, data: JSON.stringify({game: game, on: true})}; };
  h.old.loop([tap('a'), tap('b'), tap('a'), tap('b')]);
  expectEq([h.made.length, h.told['a'].match, h.told['b'].match], [1, 'next1', 'next1'], 'the same table');
  h.vote('a');
  h.vote('a', false);
  expectEq([h.made.length, h.told['a'].state, h.told['a'].match], [1, 'started', 'next1'], 'too late to cancel: the answer is the table');
  expectEq([activeMatchOf(h.old.server.nk, 'a'), liveActiveMatch(h.old.server.nk, 'b')], ['next1', 'next1'], 'a restarted app finds it');
  expectEq(h.errors, {}, 'no errors');
});

test('rematch: a vote alone, cancel, leaving and a lost connection', function () {
  var h = new RematchHall(['a', 'b']);
  h.vote('a');
  h.wait(16);
  expectEq([h.made.length, h.told['a'].state, h.told['a'].missed, h.told['b'].missed], [0, 'closed', true, undefined], 'silence: only who waited hears of it');
  h.vote('b');
  expectEq([h.made.length, h.told['b'].state], [0, 'closed'], 'one gathering per game');

  h = new RematchHall(['a', 'b', 'c']);
  h.vote('a');
  h.vote('b');
  h.vote('a', false, {request: 17});
  expectEq([h.told['a'].ack, h.told['b'].ack], [17, undefined], 'only the cancelling player gets the receipt');
  h.vote('a', false, {request: 18});
  expectEq(h.told['a'].ack, 18, 'a repeated withdrawal gets its own receipt');
  expectEq([h.told['a'].voted, h.told['a'].seats, h.told['a'].state], [false, [1], 'open'], 'the own vote is gone, the other stays');
  h.vote('a');
  h.vote('c', false);
  expectEq(h.told['c'].seats, [1, 0], 'voted again; nothing to take back from c');
  h.drop('c');
  h.old.loop([]);
  expectEq([h.made.length, JSON.parse(h.made[0].params.rematch)], [1, ['b', 'a']], 'the last silent one left: start without them');

  h = new RematchHall(['a', 'b']);
  h.vote('a');
  h.vote('a', false);
  expectEq([h.told['a'].state, h.told['a'].missed], ['closed', undefined], 'no votes left: over, and no regret for a cancel');

  h = new RematchHall(['a', 'b', 'c']);
  h.vote('a');
  h.vote('b');
  h.drop('a');
  h.old.join('a');
  expectEq([h.view('a').voted, h.view('a').seats], [false, [1]], 'back, but the yes is not');
  h.wait(16);
  expectEq([h.made.length, h.told['b'].missed], [0, true], 'b alone at the deadline');

  h = new RematchHall(['a', 'b']);
  h.vote('a');
  h.drop('b');
  h.old.loop([]);
  expectEq([h.made.length, h.told['a'].state, h.told['a'].missed], [0, 'closed', true], 'nobody left to wait for');
});

test('rematch: the tick of the deadline and a table about to close', function () {
  var h = new RematchHall(['a', 'b', 'c']);
  h.vote('a');
  h.old.tick = (h.old.state.rematch as Rematch).due - 1;
  h.vote('b');
  expectEq([h.made.length, h.told['b'].state], [0, 'closed'], 'a tap that comes at the deadline is no vote');
  h = new RematchHall(['a', 'b', 'c']);
  h.vote('a');
  h.old.tick = (h.old.state.rematch as Rematch).due - 2;
  h.vote('b');
  h.old.loop([]);
  expectEq(h.made.length, 1, 'one tick earlier it is');

  h = new RematchHall(['a', 'b']);
  h.old.tick = h.old.state.phaseDue - secTicks(8);
  h.vote('a');
  expect(h.told['b'].left <= 8 && h.told['b'].left > 7, 'only what the table has left');
  h.wait(9);
  expectEq(h.told['a'].missed, true, 'it ends before the table does');
  h = new RematchHall(['a', 'b']);
  h.old.tick = h.old.state.phaseDue - secTicks(4);
  h.old.loop([]);
  expectEq([h.told['a'].state, h.view('a').state], ['closed', 'closed'], 'the offer is withdrawn in time');
  h.vote('a');
  expectEq(h.told['a'].state, 'closed', 'and cannot be opened');
});

test('rematch: who and where may not', function () {
  var h = new RematchHall(['a', 'b', 'afk', 'quit'], undefined, function (t) {
    t.leave('quit');
    t.state.seats[2].away = true;
  });
  h.vote('a', true, {game: 'older'});
  h.vote('a', 'yes' as any);
  h.vote('afk');
  h.old.send('stranger', OP_REMATCH, {game: h.old.state.gameId, on: true});
  h.old.loop([{sender: {userId: 'b', sessionId: 'old-phone', username: 'b', node: 'n'}, opCode: OP_REMATCH, data: JSON.stringify({game: h.old.state.gameId, on: true})}]);
  expectEq(h.errors, {a: ['rematch_closed', 'rematch_closed'], afk: ['rematch_closed'], stranger: ['rematch_closed'], b: ['rematch_closed']}, 'an older game, no answer, autopilot, a stranger, an older device');
  expectEq([(h.old.state.rematch as Rematch).phase, h.view('afk').state], ['idle', 'none'], 'nothing began, nothing offered to autopilot');
  h.old.send('afk', OP_BACK, {});
  h.vote('afk');
  expectEq((h.old.state.rematch as Rematch).votes, [], 'waking up after the end gives no vote');
  h.vote('a', true, {seat: 1, user: 'b'});
  expectEq(h.told['b'].seats, [0], 'a vote is always the own one');
  h.alive.push('other');
  setActiveMatch(h.old.server.nk, 'b', 'other');
  h.vote('b');
  expectEq([h.made.length, h.errors['b'].length], [0, 2], 'an account that plays elsewhere is not carried to a third table');

  h = new RematchHall(['a']);
  h.vote('a');
  expectEq([h.view('a').state, h.errors['a']], ['none', undefined], 'one person and bots: no offer');
  expectEq(h.made.length, 0, 'and no table');
  [{kind: 'public', mode: 'series', size: 6}, {kind: 'public', mode: 'series', size: 6, fee: 100}].forEach(function (params) {
    h = new RematchHall(['a', 'b'], params);
    h.vote('a');
    expectEq([h.old.state.rematch, h.errors['a']], [null, ['rematch_closed']], 'not in ' + JSON.stringify(params));
  });
  var saved = TUNING.rematchSec;
  TUNING.rematchSec = 0;
  h = new RematchHall(['a', 'b']);
  TUNING.rematchSec = saved;
  expectEq(h.old.state.rematch, null, 'switched off');
});

test('rematch: the new table cannot be made, one or nobody comes, a seat waits for its player', function () {
  var h = new RematchHall(['a', 'b']);
  h.createDown = true;
  h.vote('a');
  h.vote('b');
  expectEq([h.told['a'].state, h.told['a'].missed, activeMatchOf(h.old.server.nk, 'a')], ['closed', true, ''], 'told, not stuck');

  h = new RematchHall(['a', 'b']);
  h.vote('a');
  h.vote('b');
  var next = h.made[0].table;
  next.join('a');
  var found = JSON.parse(rpcFindTable({userId: 'a'} as any, h.old.server.logger, h.old.server.nk, '{}') as string);
  expectEq(found.match_id, 'next1', 'search returns the reserved table');
  expect(loopLater(next, secTicks(10) - next.tick - 2), 'waiting for b');
  expectEq(next.state.phase, 'waiting', 'not dealt alone');
  var held = h.owned('a');
  expect(!loopLater(next, 0), 'closed at ten seconds');
  expectEq(h.errors['a'], ['rematch_empty'], 'remaining client told to go home');
  expectEq(h.owned('a'), held, 'no payout or progress for a cancelled table');
  expectEq([readGames(h.old.server.nk, 'a').length, activeMatchOf(h.old.server.nk, 'a'), activeMatchOf(h.old.server.nk, 'b')], [1, '', ''], 'both released');

  h = new RematchHall(['a', 'b', 'c']);
  ['a', 'b', 'c'].forEach(function (id) { h.vote(id); });
  next = h.made[0].table;
  next.join('a');
  next.join('c');
  for (var i = 0; i < secTicks(CONFIG.rematchJoinSec) + 1; i++) next.loop([]);
  expectEq([next.state.phase, next.state.seats[1].presence, liveActiveMatch(h.old.server.nk, 'b')], ['playing', null, 'next1'], 'dealt without b, the seat is still theirs');
  expect(next.mayJoin('b'), 'and they may come back');
  next.join('b');
  expect(next.state.seats[1].presence !== null, 'back at the table');

  h = new RematchHall(['a', 'b']);
  h.vote('a');
  h.vote('b');
  next = h.made[0].table;
  next.join('a');
  next.state = (matchLeave(next.ctx, next.server.logger, next.server.nk, next.server.dispatcher, next.tick, next.state, [next.presence('a')]) as any).state;
  expectEq(next.state.seats.length, 2, 'a connection lost before the deal keeps the seat');
  next.state.cfg = JSON.parse(JSON.stringify(next.state.cfg));
  next.state.cfg.emptyRoomSec = 5;
  var closed = false;
  for (var k = 0; k < secTicks(CONFIG.rematchJoinSec) + 1 && !closed; k++) closed = !loopLater(next, 1);
  expectEq([closed, readGames(h.old.server.nk, 'a').length, activeMatchOf(h.old.server.nk, 'a')], [true, 1, ''], 'nobody came: no game, no record');

  h = new RematchHall(['a', 'b', 'c']);
  ['a', 'b', 'c'].forEach(function (id) { h.vote(id); });
  next = h.made[0].table;
  next.join('a');
  next.join('b');
  next.leave('b');
  next.join('c');
  expectEq([next.state.phase, next.state.seats.filter(function (s) { return s.human; }).map(function (s) { return s.id; }), activeMatchOf(h.old.server.nk, 'b')], ['playing', ['a', 'c'], ''], 'who leaves before the deal is out of it');
});

test('rematch: a prize still waiting for its payment stays with the old table', function () {
  var h: RematchHall;
  var multi: any;
  h = new RematchHall(['a', 'b'], undefined, function (t) {
    multi = t.server.nk.multiUpdate;
    t.server.nk.multiUpdate = function () { throw new Error('storage down'); };
    t.server.logger.error = function () { return; };
  });
  var held = h.old.state.payouts.length;
  expect(held > 0, 'the prizes wait');
  h.vote('a');
  h.vote('b');
  expectEq(h.made.length, 1, 'the rematch does not');
  var next = h.made[0].table;
  next.join('a');
  next.join('b');
  h.drop('a');
  h.drop('b');
  h.old.server.nk.multiUpdate = multi;
  var chips = h.old.server.chips['a'];
  var open = true;
  for (var i = 0; i < secTicks(12) && open; i++) open = loopLater(h.old, 0);
  expectEq(open, false, 'the old table pays by itself, then closes');
  expect(h.old.server.chips['a'] > chips, 'the chips of the first game came');
  expectEq(h.old.server.ledger.filter(function (l) { return l.userId === 'a' && l.changeset.chips > 0; }).length > 0, true, 'through the ledger');
});
