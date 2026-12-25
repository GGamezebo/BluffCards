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

test('completed_games: early quit, free leave, series, friends and lessons do not count; a reconnect before the end does', function () {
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
  var lesson = lessonTable('');
  expectEq(lesson.server.views['me'].completed_games, CONFIG.completedGamesCap, 'lesson view');
  lesson.play(OP_CHECK, {index: 0});
  lesson.run();
  expectEq(readProfile(lesson.server.nk, 'me').completedGames, 0, 'a lesson never counts');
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

/** A started lesson of this variant for the user «me»; `play` sends an intent, `run` ticks the loop. */
function lessonTable(variant: string) {
  var server = new FakeServer();
  var ctx: any = {matchId: 'l1', env: {}};
  var tick = 1;
  var presence: any = {userId: 'me', sessionId: 's-me', username: 'me', node: 'n'};
  server.chips['me'] = 0;
  var state = matchInit(ctx, server.logger, server.nk, {kind: 'lesson', owner: 'me', variant: variant}).state;
  var events: any[] = [];
  var send = server.dispatcher.broadcastMessage;
  server.dispatcher.broadcastMessage = function (op: number, data: string, to: any[]) {
    if (op === OP_VIEW) JSON.parse(data).events.forEach(function (e: any) { events.push(e); });
    send(op, data, to);
  };
  state = (matchJoin(ctx, server.logger, server.nk, server.dispatcher, tick, state, [presence]) as any).state;
  return {
    server: server,
    events: events,
    get tick(): number { return tick; },
    get state(): TableState { return state; },
    /** Tick the loop until `done` (at most 2000 ticks). */
    until: function (done: () => boolean): void {
      for (var i = 0; i < 2000 && !done(); i++) {
        var next = matchLoop(ctx, server.logger, server.nk, server.dispatcher, ++tick, state, []);
        if (next) state = next.state;
      }
      expect(done(), 'the condition was reached');
    },
    play: function (op: number, payload: any): void {
      var next = matchLoop(ctx, server.logger, server.nk, server.dispatcher, ++tick, state, [{sender: presence, opCode: op, data: JSON.stringify(payload)} as any]);
      if (next) state = next.state;
    },
    run: function (): void {
      for (var i = 0; i < 2000 && state.phase !== 'finished'; i++) {
        var next = matchLoop(ctx, server.logger, server.nk, server.dispatcher, ++tick, state, []);
        if (next) state = next.state;
      }
    },
  };
}

test('lesson «Мой ход»: you open and declare, the next bot checks one card at once, then the lesson ends', function () {
  var plain = lessonTable('');
  expectEq(plain.server.views['me'].variant, '', 'the first lesson has no variant');
  var before = (plain.state.deal as Deal).packets.length;
  plain.play(OP_PLAY, {cards: [8], rank: 1});
  expectEq((plain.state.deal as Deal).packets.length, before, 'the first lesson still only checks');

  [false, true].forEach(function (honest) {
    var t = lessonTable('own');
    var view = t.server.views['me'];
    expectEq([view.kind, view.variant, view.phase, view.deal.phase, view.deal.actor, view.timer], ['lesson', 'own', 'playing', 'open', 0, 0], 'the player opens, no timer');
    expectEq(view.leave, 'free', 'leaving costs nothing');
    var card = view.hand[0];
    var rank = rankOf(card);
    if (!honest) {
      var deal = t.state.deal as Deal;
      do { rank = (rank + 1) % RANK_COUNT; } while (deal.isDead(rank));
    }
    t.play(OP_PLAY, {cards: [card], rank: rank});
    expectEq(t.state.phase, 'playing', 'the bot has not checked in the same tick');
    t.run();
    var reveal = t.state.history.filter(function (h: any) { return h.t === 'reveal'; })[0];
    expectEq([reveal.seat, reveal.truth, reveal.loser], [1, honest, honest ? 1 : 0], 'the next bot checks the only card; a lie costs the pile');
    expectEq([t.state.phase, (t.state.result as TableResult).final, t.server.chips['me']], ['finished', true, 0], 'ends as a lesson, no chips');
    expectEq(t.server.views['me'].result.coins, 0, 'no economy');
  });

  var two = lessonTable('own');
  var free = 0;
  while ((two.state.deal as Deal).isDead(free)) free++;
  two.play(OP_PLAY, {cards: two.server.views['me'].hand.slice(0, 2), rank: free});
  expectEq((two.state.history.filter(function (h: any) { return h.t === 'play'; })[0] || {}).count, 2, 'two cards of any live rank may be declared');
  two.run();
  expectEq(two.state.phase, 'finished', 'one check ends it');
});

test('lesson «Перевод»: only the one ace may be transferred, Ира checks at once, takes the pile and burns four aces', function () {
  var t = lessonTable('transfer');
  var view = t.server.views['me'];
  expectEq([view.kind, view.variant, view.phase, view.deal.phase, view.deal.actor, view.timer], ['lesson', 'transfer', 'playing', 'reply', 0, 0], 'the player replies, no timer');
  expectEq(view.hand, [48], 'the player holds exactly one ace');
  var deal = function (): Deal { return t.state.deal as Deal; };
  expectEq([deal().rank, deal().packet.length, deal().last, deal().pile.length], [12, 1, 3, 3], 'Маша claimed aces with one card');
  expect(rankOf(deal().packet[0]) !== 12, 'her claim is a bluff');

  t.play(OP_CHECK, {index: 0});
  expectEq([deal().phase, deal().packets.length, t.state.phase], ['reply', 2, 'playing'], 'a check is rejected');
  [[17], [17, 48], [], [49]].forEach(function (cards) {
    t.play(OP_PLAY, {cards: cards, rank: 12});
    expectEq([deal().phase, deal().packets.length, deal().players[0].hand.length], ['reply', 2, 1], 'only the ace may be played: ' + JSON.stringify(cards));
  });

  t.play(OP_PLAY, {cards: [48], rank: 12});
  expectEq([deal().phase, deal().actor, deal().packet, deal().packets.length, deal().pile.length], ['reply', 1, [48], 3, 4], 'the ace is transferred to Ира');
  expectEq(t.state.phase, 'playing', 'Ира has not checked in the same tick');
  t.run();

  var reveal = t.state.history.filter(function (h: any) { return h.t === 'reveal'; })[0];
  expectEq([reveal.seat, reveal.card, reveal.truth, reveal.loser, reveal.count], [1, 48, true, 1, 4], 'Ира checks the ace and loses');
  expectEq(t.state.history.filter(function (h: any) { return h.t === 'reveal'; }).length, 1, 'one check only');
  var d = deal();
  var sorted = function (hand: number[]): number[] { return hand.slice().sort(function (a, b) { return a - b; }); };
  expectEq(d.players.map(function (p) { return sorted(p.hand); }), [
    [17, 21, 25, 29, 33, 37, 44],
    [16, 20, 24, 28, 32, 36, 40],
    [18, 22, 26, 30, 34, 46, 47],
    [19, 23, 27, 31, 35, 38, 45],
  ], 'Ира burned the aces, nobody else formed a four, hands refilled');
  expectEq(d.players.map(function (p) { return p.minus; }), [[0], [1, 12], [2], [3]], 'one new minus: aces');
  expectEq([d.pile.length, d.packets.length, d.deck, d.phase], [0, 0, [41, 42, 43, 39], 'done'], 'pile gone, deck as scripted');
  expectEq([t.state.phase, (t.state.result as TableResult).final, t.server.chips['me']], ['finished', true, 0], 'ends as a lesson, no chips');
});

test('story lesson: Маша opens with three kings late in the deal, the player can only check; both first outcomes go on', function () {
  [0, 1].forEach(function (pick) {
    var t = lessonTable('story');
    var view = t.server.views['me'];
    var deal = function (): Deal { return t.state.deal as Deal; };
    expectEq([view.kind, view.variant, view.story, view.timer, view.leave], ['lesson', '', true, 0, 'free'], 'story view, no timer');
    expectEq(lessonTable('').server.views['me'].story, false, 'old lessons are no story');
    expectEq([deal().phase, deal().actor, deal().players.map(function (p) { return p.hand.length; })], ['open', 3, [8, 5, 2, 9]], 'late hands');
    expectEq([view.hand.length, view.hand.filter(function (c: number) { return rankOf(c) === 12; })], [8, [48]], 'the player holds one ace');
    expectEq(t.events.filter(function (e: any) { return e.t === 'draw'; }).length, 0, 'no initial draw');
    expectEq(t.state.actDue - t.tick, secTicks(CONFIG.storyFirstWaitSec), 'Маша waits');

    t.until(function () { return deal().phase === 'reply'; });
    expectEq([t.tick, deal().packet, deal().rank, deal().actor], [1 + secTicks(CONFIG.storyFirstWaitSec), [44, 21, 46], 11, 0], 'three declared kings after the wait');
    t.play(OP_PLAY, {cards: [8], rank: 1});
    expectEq(deal().packets.length, 1, 'the player cannot play, only check');

    t.play(OP_CHECK, {index: pick});
    var truth = pick === 0;
    t.until(function () { return t.state.variant === 'transfer'; });
    expectEq([deal().phase, deal().actor, deal().rank, t.state.phase], ['open', 1, -1, 'playing'], 'Ира opens next, no reset');
    var turns = t.events.filter(function (e: any) { return e.t === 'turn'; });
    expectEq(turns[turns.length - 1].to, 1, 'the last turn event names Ира');
    expectEq(t.events.filter(function (e: any) { return e.t === 'reveal'; })[0].truth, truth, 'the first outcome');
    expectEq(deal().players[0].hand.length, truth ? 11 : 8, 'the loser took the three cards');
    expectEq(deal().players.map(function (p) { return p.minus; }), [[3], [4, 6], [7, 8], [9, 10]], 'previous penalties');
  });
});

test('story lesson: transfer the only ace, Ира burns four aces, then a heads-up bluff and an honest finish', function () {
  [0, 1].forEach(function (pick) {
    var t = lessonTable('story');
    var deal = function (): Deal { return t.state.deal as Deal; };
    var stamps: number[] = [];
    var seen = 0;
    t.until(function () { return deal().phase === 'reply'; });
    t.play(OP_CHECK, {index: pick});
    t.until(function () {
      if (deal().packets.length !== seen) { seen = deal().packets.length; stamps.push(t.tick); }
      return deal().phase === 'reply' && deal().actor === 0 && t.state.variant === 'transfer' && deal().packets.length === 3;
    });
    expectEq([deal().rank, deal().packets, deal().pile.length], [12, [1, 1, 1], 3], 'Ира, Макс, Маша claim aces with one card each');
    expectEq(stamps[stamps.length - 1] - stamps[stamps.length - 2], secTicks(CONFIG.storyStepSec), 'a fast bot step');
    var plays = t.events.filter(function (e: any) { return e.t === 'play'; });
    expectEq(plays.map(function (e: any) { return [e.seat, e.count, e.rank]; }), [[3, 3, 11], [1, 1, 12], [2, 1, 12], [3, 1, 12]], 'scripted plays in turn');
    var hand = t.server.views['me'].hand;
    expect(hand.length >= 7, 'a 7+ card hand');
    expectEq(hand.filter(function (c: number) { return rankOf(c) === 12; }), [48], 'one ace');

    t.play(OP_CHECK, {index: 0});
    t.play(OP_PLAY, {cards: [hand[0] === 48 ? hand[1] : hand[0]], rank: 12});
    expectEq(deal().packets.length, 3, 'only the ace may be transferred');
    t.play(OP_PLAY, {cards: [48], rank: 12});
    expectEq([deal().actor, deal().packet], [1, [48]], 'the ace goes to Ира');
    t.until(function () { return t.state.variant === 'small' && deal().actor === 0; });
    expectEq(deal().deck.length, 0, 'no deck');
    expectEq(deal().players.map(function (p) { return p.exit; }), [0, 1, 2, 0], 'heads up');
    expect(deal().players[1].minus.indexOf(12) >= 0, 'aces burned');
    t.play(OP_PLAY, {cards: [4], rank: 5});
    t.until(function () { return t.state.variant === 'bluff' && deal().actor === 0; });
    var packet: number[] = t.server.views['me'].storyCards.slice().reverse();
    expect(packet.length >= 4 && packet.indexOf(20) >= 0, 'a real seven in the bluff');
    t.play(OP_PLAY, {cards: [0], rank: 5});
    expectEq(deal().actor, 0, 'save the pair');
    t.play(OP_PLAY, {cards: packet, rank: 5});
    t.until(function () { return t.state.variant === 'final'; });
    expectEq(t.events.filter(function (e: any) { return e.t === 'reveal'; }).pop().card, 20, 'Masha found the seven');
    expectEq(deal().players[0].hand, [0, 1], 'honest pair');
    t.play(OP_PLAY, {cards: [1, 0], rank: 0});
    t.run();
    expectEq([t.state.phase, deal().standings()[0].seat, deal().players[0].hand.length], ['finished', 0, 0], 'won with no cards');
    expectEq(readProfile(t.server.nk, 'me').lessonDone, true, 'the lesson is done');
  });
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
