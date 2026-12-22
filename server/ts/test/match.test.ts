// The table handler on a fake Nakama: leaving, surrendering, watching and who gets the chips.

/** Storage, wallets and messages of the fake server. */
class FakeServer {
  storage: {[key: string]: {value: any; version: string}} = {};
  chips: {[userId: string]: number} = {};
  notes: {[userId: string]: any} = {};
  views: {[userId: string]: any} = {};
  private ids: number = 0;
  nk: any;
  dispatcher: any;
  logger: any;

  constructor() {
    var self = this;
    this.nk = {
      uuidv4: function () { return ('0000000' + (++self.ids).toString(16)).slice(-8) + '-0000'; },
      binaryToString: function (data: any) { return data; },
      storageRead: function (reqs: any[]) {
        return reqs.filter(function (r) { return self.storage[r.userId + '/' + r.key]; })
          .map(function (r) { return self.storage[r.userId + '/' + r.key]; });
      },
      storageWrite: function (reqs: any[]) {
        reqs.forEach(function (r) {
          self.storage[r.userId + '/' + r.key] = {value: JSON.parse(JSON.stringify(r.value)), version: String(++self.ids)};
        });
      },
      accountGetId: function (id: string) {
        return {user: {displayName: id, username: id}, wallet: {chips: self.chips[id]}};
      },
      walletUpdate: function (id: string, change: any) {
        self.chips[id] += change.chips;
        return {updated: {chips: self.chips[id]}};
      },
      leaderboardCreate: function () { return; },
      leaderboardRecordWrite: function () { return {}; },
      notificationSend: function (id: string, subject: string, content: any) { self.notes[id] = content; },
    };
    this.dispatcher = {
      broadcastMessage: function (op: number, data: string, to: any[]) {
        if (op === OP_VIEW) to.forEach(function (p) { self.views[p.userId] = JSON.parse(data).view; });
      },
      matchLabelUpdate: function () { return; },
      matchKick: function () { return; },
    };
    var quiet = function () { return; };
    this.logger = {debug: quiet, info: quiet, warn: quiet, error: function (text: string) { expect(false, 'server error: ' + text); }};
  }
}

class FakeTable {
  server: FakeServer = new FakeServer();
  ctx: any = {matchId: 'm1', env: {}};
  state: TableState;
  tick: number = 1;

  /** A started public table: these humans first, bots on the other seats, a bot to move. */
  constructor(params: any, humans: string[]) {
    var t = this;
    humans.forEach(function (id) { t.server.chips[id] = 1000; });
    this.state = matchInit(this.ctx, this.server.logger, this.server.nk, params).state;
    humans.forEach(function (id) { t.join(id); });
    this.state.searchDeadline = this.tick;
    this.loop([]);
    (this.state.deal as Deal).actor = this.state.seats.length - 1;
  }

  presence(id: string): any {
    return {userId: id, sessionId: 's-' + id, username: id, node: 'n'};
  }

  /** Whether the table lets this user in now (matchJoinAttempt). */
  mayJoin(id: string): boolean {
    return (matchJoinAttempt(this.ctx, this.server.logger, this.server.nk, this.server.dispatcher, this.tick, this.state, this.presence(id), {}) as any).accept;
  }

  /** What «Игры» offers this user for the running game. */
  offer(id: string): string {
    return (matchSignal(this.ctx, this.server.logger, this.server.nk, this.server.dispatcher, this.tick, this.state, 'game:' + this.state.gameId + ':' + id) as any).data;
  }

  join(id: string): void {
    this.state = (matchJoin(this.ctx, this.server.logger, this.server.nk, this.server.dispatcher, this.tick, this.state, [this.presence(id)]) as any).state;
  }

  loop(messages: any[]): void {
    var next = matchLoop(this.ctx, this.server.logger, this.server.nk, this.server.dispatcher, ++this.tick, this.state, messages);
    if (next) this.state = next.state;
  }

  send(id: string, op: number, payload: any): void {
    this.loop([{sender: this.presence(id), opCode: op, data: JSON.stringify(payload)}]);
  }

  /** The client's way out: the intent, then the socket leaves the match. */
  leave(id: string): void {
    this.send(id, OP_LEAVE, {});
    this.state = (matchLeave(this.ctx, this.server.logger, this.server.nk, this.server.dispatcher, this.tick, this.state, [this.presence(id)]) as any).state;
  }

  runToEnd(): void {
    for (var i = 0; i < 100000 && this.state.phase !== 'finished'; i++) this.loop([]);
    expectEq(this.state.phase, 'finished', 'the game ends');
  }

  game(id: string): GameRecord {
    return readGames(this.server.nk, id)[0];
  }
}

test('quick game: cards gone → free exit with the prize later; cards in hand → no prize', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['out', 'early']);
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[0].hand.concat(deal.deck);
  deal.players[0].hand = [];
  deal.players[0].exit = 1;
  sendViews(t.state, t.server.dispatcher, []);
  expectEq([t.server.views['out'].leave, t.server.views['early'].leave], ['free', 'forfeit'], 'the server says what leaving costs');
  expectEq(t.game('out').ended, 0, 'a running game is listed from the start');
  t.leave('out');
  t.leave('early');
  expectEq([t.offer('out'), t.offer('early')], ['watch', 'playing'], 'only who had nothing left to do may watch');
  expectEq([t.mayJoin('out'), t.mayJoin('early')], [true, false], 'who quit early never comes back to the table');
  t.runToEnd();
  var placements = (t.state.result as TableResult).placements;
  var prize = FREE_PRIZES['quick'][4][placeOf(placements, 0) - 1];
  expectEq([t.game('out').place, t.game('out').coins, t.server.chips['out']], [placeOf(placements, 0), prize, 1000 + prize], 'result and chips after leaving');
  expectEq([t.game('early').place, t.game('early').coins, t.game('early').forfeit], [placeOf(placements, 1), 0, true], 'place without a prize');
  expectEq(t.server.chips['early'], 1000, 'the prize burned');
  expectEq(t.server.notes['out'].coins, prize, 'the result finds the player in the lobby');
  t.game('out').players.forEach(function (p) {
    var paid = p.forfeit ? 0 : FREE_PRIZES['quick'][4][p.place - 1] || 0;
    expectEq(p.coins, paid, 'every row says what its place brought: ' + p.name);
  });
});

test('tournament: surrender loses the prize and the table, an eliminated player keeps both', function () {
  var t = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['first', 'third', 'second']);
  expectEq(t.server.views['first'].leave, 'surrender', 'no plain exit from a tournament');
  t.leave('first');
  var series = t.state.series as Series;
  expect(series.alive.indexOf(0) < 0, 'surrender is elimination at once');
  expectEq([t.offer('first'), t.mayJoin('first')], ['playing', false], 'who surrendered may not watch');
  t.join('first');
  expect(t.state.watchers.length === 0, 'a surrendered player is not let in as a watcher');

  // Two bots, then «third» drop out on minuses: 3rd place of six pays 15 % of the bank.
  (t.state.series as Series).eliminated.push([4], [5], [1]);
  (t.state.series as Series).alive = [2, 3];
  sendViews(t.state, t.server.dispatcher, []);
  expectEq(t.server.views['third'].leave, 'free', 'eliminated: leaving costs nothing');
  t.leave('third');
  expectEq([t.offer('third'), t.mayJoin('third')], ['watch', true], 'eliminated fairly: may watch');
  t.join('third');
  var view = t.server.views['third'];
  expectEq([view.me, view.own, view.leave, view.hand], [-1, 1, 'free', []], 'the former player watches without cards');
  var deal = t.state.deal as Deal;
  deal.actor = deal.indexOfSeat(1) >= 0 ? deal.indexOfSeat(1) : deal.actor;
  t.state.actDue = t.tick + 1000;
  var packets = deal.packets.length;
  t.send('third', OP_PLAY, {cards: [], rank: 1});
  expectEq((t.state.deal as Deal).packets.length, packets, 'a watcher cannot move');
  t.leave('second');
  expectEq(t.state.phase, 'finished', 'surrender in a duel ends the tournament');
  expectEq((t.state.result as TableResult).placements, [[3], [2], [1], [5], [4], [0]], 'places');
  expectEq([t.server.chips['third'], t.server.chips['second'], t.server.chips['first']], [990, 900, 900], 'only the eliminated player is paid');
  expectEq(t.game('second').place, 2, 'the place stays in the list');
  var earned = ['third', 'second', 'first'].map(function (id) {
    var p = readProgress(t.server.nk, id);
    return [p.xp, p.prestige];
  });
  expectEq(earned, [[40, 2], [0, 0], [0, 0]], 'experience and prestige go the way of the prize');
});

function completedOf(t: FakeTable, id: string): number {
  return readProfile(t.server.nk, id).completedGames;
}

test('completed_games: counts finished public quick games, capped, frozen in the view while playing', function () {
  var cap = CONFIG.completedGamesCap;
  var seen: number[] = [];
  var stored: number[] = [];
  var server: FakeServer | null = null;
  for (var g = 0; g < cap + 1; g++) {
    var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['pro']);
    if (server) {
      // Same account: its storage carries over to the next table.
      t.server.storage = server.storage;
      t.state = matchInit(t.ctx, t.server.logger, t.server.nk, {kind: 'public', mode: 'quick', size: 4}).state;
      t.join('pro');
      t.state.searchDeadline = t.tick;
      t.loop([]);
    }
    seen.push(t.server.views['pro'].completed_games);
    t.runToEnd();
    expectEq(t.server.views['pro'].completed_games, seen[g], 'the view stays frozen after the game is counted');
    stored.push(completedOf(t, 'pro'));
    server = t.server;
  }
  expectEq(seen, [0, 1, 2], 'a game sees the count from before it');
  expectEq(stored, [1, 2, 2], 'each finished game counts, the cap holds');
});

test('completed_games: early quit, free leave, series and friends do not count; a reconnect before the end does', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['early', 'free', 'drop', 'stay']);
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[1].hand.concat(deal.deck);
  deal.players[1].hand = [];
  deal.players[1].exit = 1;
  t.leave('early');
  t.leave('free');
  expectEq(t.state.seats[1].forfeit, false, 'the free leaver has no forfeit, and still does not count');
  // A lost connection: no OP_LEAVE, the seat stays; the player comes back before the end.
  t.state = (matchLeave(t.ctx, t.server.logger, t.server.nk, t.server.dispatcher, t.tick, t.state, [t.presence('drop')]) as any).state;
  t.join('drop');
  expectEq(t.server.views['drop'].completed_games, 0, 'rejoin keeps the frozen value');
  t.runToEnd();
  expectEq(['early', 'free', 'drop', 'stay'].map(function (id) { return completedOf(t, id); }), [0, 0, 1, 1], 'only who played to the end');

  var offline = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['gone', 'here']);
  offline.state = (matchLeave(offline.ctx, offline.server.logger, offline.server.nk, offline.server.dispatcher, offline.tick, offline.state, [offline.presence('gone')]) as any).state;
  offline.runToEnd();
  expectEq(completedOf(offline, 'gone'), 0, 'closing the game and never returning does not count');

  var series = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['a']);
  expectEq(series.server.views['a'].completed_games, CONFIG.completedGamesCap, 'series: no newcomer treatment');
  expectEq(completedGamesFor(series.state, 0), CONFIG.completedGamesCap, 'series: the helper agrees');
  var room = matchInit({matchId: 'r', env: {}} as any, series.server.logger, series.server.nk, {kind: 'friends', host: 'a', size: 4}).state;
  expectEq(completedGamesFor(room, 0), CONFIG.completedGamesCap, 'friends: no newcomer treatment');
});

test('completed_games: a watcher of a quick table sees the count of their former seat', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['out']);
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[0].hand.concat(deal.deck);
  deal.players[0].hand = [];
  deal.players[0].exit = 1;
  t.leave('out');
  t.join('out');
  expectEq([t.server.views['out'].me, t.server.views['out'].completed_games], [-1, 0], 'watching keeps the frozen count');
});

test('completed_games migration: old profile takes finished free quick games from «Игры» (capped), a new one starts at 0', function () {
  var server = new FakeServer();
  var rec = function (id: string, over: any): GameRecord {
    var base: any = {id: id, match: 'm', kind: 'public', mode: 'quick', size: 4, fee: 0, started: 1, ended: 5, place: 1, coins: 0, forfeit: false, players: []};
    for (var k in over) base[k] = over[k];
    return base;
  };
  server.nk.storageWrite([
    {userId: 'old', key: 'profile', value: {visited: true, lessonDone: true, respect: 3}},
    {userId: 'old', key: 'games', value: {games: [rec('a', {}), rec('b', {forfeit: true}), rec('c', {mode: 'series', fee: 100}), rec('d', {ended: 0}), rec('e', {})]}},
    {userId: 'one', key: 'profile', value: {visited: true}},
    {userId: 'one', key: 'games', value: {games: [rec('a', {}), rec('b', {kind: 'friends'})]}},
    {userId: 'fresh', key: 'games', value: {games: [rec('a', {})]}},
    {userId: 'saved', key: 'profile', value: {completedGames: 1}},
    {userId: 'saved', key: 'games', value: {games: [rec('a', {}), rec('b', {})]}},
    {userId: 'wild', key: 'profile', value: {completedGames: 99}},
  ]);
  var read = function (id: string): number { return readProfile(server.nk, id).completedGames; };
  expectEq([read('old'), read('one'), read('fresh'), read('saved'), read('wild'), read('nobody')], [2, 1, 0, 1, CONFIG.completedGamesCap, 0],
    'evidence counts only finished, unforfeited free quick games; a stored value wins; no profile = 0');
  updateProfile(server.nk, 'one', function (p) { p.visited = true; });
  server.nk.storageWrite([{userId: 'one', key: 'games', value: {games: []}}]);
  expectEq(read('one'), 1, 'once saved, the migrated value no longer depends on the games list');
});

test('lesson done: the client reports its finished mission, the profile remembers it and nothing else changes', function () {
  var server = new FakeServer();
  var ctx: any = {userId: 'me', env: {}};
  var before = readProfile(server.nk, 'me');
  expectEq([before.lessonDone, before.visited], [false, false], 'a new player');
  rpcLessonDone(ctx, server.logger, server.nk, '{"chips": 5000}');
  var after = readProfile(server.nk, 'me');
  expectEq([after.lessonDone, after.visited, after.completedGames], [true, true, 0], 'done, and never a counted game');
  expectEq(server.chips['me'] || 0, 0, 'no chips, whatever the payload says');
});

test('friends room: only 4 or 6 seats, bots take the empty ones at the start', function () {
  var server = new FakeServer();
  var ctx: any = {matchId: 'r1', env: {}};
  var tick = 1;
  var p = function (id: string): any { return {userId: id, sessionId: 's-' + id, username: id, node: 'n'}; };
  var state = matchInit(ctx, server.logger, server.nk, {kind: 'friends', host: 'host', size: 7}).state;
  expectEq(state.size, 4, 'a size the club has no table for falls back to 4');
  ['host', 'pal'].forEach(function (id) {
    server.chips[id] = 1000;
    state = (matchJoin(ctx, server.logger, server.nk, server.dispatcher, tick, state, [p(id)]) as any).state;
  });
  var send = function (op: number, payload: any): void {
    var next = matchLoop(ctx, server.logger, server.nk, server.dispatcher, ++tick, state, [{sender: p('host'), opCode: op, data: JSON.stringify(payload)} as any]);
    if (next) state = next.state;
  };
  send(OP_CONFIG, {size: 5});
  expectEq(state.size, 4, 'five seats are refused');
  send(OP_CONFIG, {size: 6});
  expectEq(state.size, 6, 'six seats are taken');
  send(OP_START, {});
  expectEq([state.phase, state.seats.length, state.seats.filter(function (s) { return s.human; }).length], ['playing', 6, 2], 'bots fill the room');
});
