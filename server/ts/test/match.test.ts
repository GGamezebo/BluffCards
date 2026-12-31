// The table handler on a fake Nakama: leaving, surrendering, watching and who gets the chips.

/** Storage, wallets and messages of the fake server. */
class FakeServer {
  storage: {[key: string]: {value: any; version: string}} = {};
  chips: {[userId: string]: number} = {};
  notes: {[userId: string]: any} = {};
  views: {[userId: string]: any} = {};
  /** Everything a user was sent, as text. */
  sent: {[userId: string]: string[]} = {};
  ledger: any[] = [];
  /** Deleted accounts: nothing can be written to them any more. */
  deleted: string[] = [];
  private ids: number = 0;
  nk: any;
  dispatcher: any;
  logger: any;

  constructor() {
    var self = this;
    // As Nakama: collection + owner + key; version '*' = only if absent, another version = only if equal;
    // a batch is written whole or not at all.
    var path = function (r: any) { return (r.collection || COLLECTION) + '/' + r.userId + '/' + r.key; };
    this.nk = {
      uuidv4: function () { return ('0000000' + (++self.ids).toString(16)).slice(-8) + '-0000'; },
      binaryToString: function (data: any) { return data; },
      storageRead: function (reqs: any[]) {
        return reqs.filter(function (r) { return self.storage[path(r)]; })
          .map(function (r) {
            var o = JSON.parse(JSON.stringify(self.storage[path(r)]));
            return {collection: r.collection, key: r.key, userId: r.userId, value: o.value, version: o.version};
          });
      },
      storageWrite: function (reqs: any[]) {
        reqs.forEach(function (r) {
          if (self.deleted.indexOf(r.userId) >= 0) throw new Error('violates foreign key constraint "storage_user_id_fkey"');
          var old = self.storage[path(r)];
          if (r.version === '*' ? old !== undefined : r.version !== undefined && (!old || old.version !== r.version)) {
            throw new Error('version check failed: ' + path(r));
          }
        });
        reqs.forEach(function (r) {
          self.storage[path(r)] = {value: JSON.parse(JSON.stringify(r.value)), version: String(++self.ids)};
        });
      },
      storageList: function (userId: string, collection: string) {
        var objects: any[] = [];
        for (var k in self.storage) {
          var parts = k.split('/');
          if (parts[0] === collection && parts[1] === userId) objects.push({collection: collection, userId: userId, key: parts.slice(2).join('/'), value: JSON.parse(JSON.stringify(self.storage[k].value)), version: self.storage[k].version});
        }
        return {objects: objects, cursor: ''};
      },
      storageDelete: function (reqs: any[]) {
        reqs.forEach(function (r) { delete self.storage[path(r)]; });
      },
      accountGetId: function (id: string) {
        return {user: {displayName: id, username: id}, wallet: {chips: self.chips[id]}};
      },
      usersGetId: function (ids: string[]) {
        return ids.filter(function (id) { return self.deleted.indexOf(id) < 0; }).map(function (id) { return {userId: id, username: id}; });
      },
      walletUpdate: function (id: string, change: any) {
        self.chips[id] += change.chips;
        return {updated: {chips: self.chips[id]}};
      },
      multiUpdate: function (_a: any, writes: any[], _d: any, wallets: any[]) {
        self.nk.storageWrite(writes); // throws first: then no wallet changes either
        wallets.forEach(function (w) { self.ledger.push(w); self.nk.walletUpdate(w.userId, w.changeset); });
      },
      leaderboardCreate: function () { return; },
      leaderboardRecordWrite: function () { return {}; },
      notificationSend: function (id: string, subject: string, content: any) { self.notes[id] = content; },
    };
    this.dispatcher = {
      broadcastMessage: function (op: number, data: string, to: any[]) {
        if (op === OP_VIEW) to.forEach(function (p) {
          self.views[p.userId] = JSON.parse(data).view;
          (self.sent[p.userId] = self.sent[p.userId] || []).push(data);
        });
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

test('personal place waits for a confirmed exit and every possible tie', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['first', 'second']);
  var deal = t.state.deal as Deal;
  var players = deal.players;
  players.forEach(function (p) { p.minus = []; });
  players[0].hand = [];
  function place(seat: number) { return viewFor(t.state, seat, seat).decided_place; }
  expectEq(place(0), undefined, 'last packet still at risk');
  players[0].exit = 1;
  expectEq(place(0), 1, 'first clean exit');
  expectEq(viewFor(t.state, -1, 0).decided_place, undefined, 'watchers hear nothing');
  players[1].exit = 2;
  expectEq(place(1), 2, 'same score, later exit');
  players[0].minus = [4];
  expectEq(place(0), undefined, 'a player with fewer penalties can still tie');
  players[2].minus = [5];
  players[3].minus = [6];
  expectEq(place(0), 2, 'place secured later');
  players[0].minus = [4, 7, 8];
  players[3].minus = [6, 10, 11];
  expectEq(place(0), undefined, 'two remaining fours can still tie');
  players[3].minus.push(12);
  expectEq(place(0), 3, 'the remaining gap cannot close');
});

test('a clean exit only wins a cup in the final', function () {
  var seats = [0, 1, 2, 3, 4, 5];
  var cup = new Series('series', seats, true);
  var deal = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['winner']).state.deal as Deal;
  deal.players[0].minus = [];
  deal.players[0].exit = 1;
  cup.dealNo = 1;
  expectEq(cup.decidedPlace(deal, 0), undefined, 'qualifying is not a win');
  cup.dealNo = 2;
  cup.alive = seats.slice(0, 4);
  expectEq(cup.decidedPlace(deal, 0), 1, 'final');
  deal.players[1].exit = 2;
  expectEq(cup.decidedPlace(deal, 1), undefined, 'the leader can still surrender');
  expectEq(new Series('series', seats).decidedPlace(deal, 0), undefined, 'ordinary knockout');
});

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
  var ref = 'game:' + t.game('out').id + ':1';
  var ask = JSON.stringify({user_id: ref});
  expectEq(friendTarget(t.server.nk, 'out', ask), 'early', 'history uses original seat');
  expectEq(friendTarget(t.server.nk, 'early', ask), '', 'no self request');
  expectEq(friendTarget(t.server.nk, 'other', ask), '', 'no other account access');
  var history = JSON.parse(rpcGames({userId: 'out'} as any, t.server.logger, t.server.nk, '{}') as string);
  expectEq(history.games[0].contacts, undefined, 'private history links stay on server');
  t.game('out').players.forEach(function (p) {
    var paid = p.forfeit ? 0 : (FREE_PRIZES['quick'][4][p.place - 1] || 0) + awardTotal(p.awards || []);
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

  // Two bots, then «third» drop out on minuses: 3rd place of six pays 20 % of the bank.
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
  expectEq([t.server.chips['third'], t.server.chips['second'], t.server.chips['first']], [1020, 900, 900], 'only the eliminated player is paid');
  expectEq(t.game('second').place, 2, 'the place stays in the list');
  var earned = ['third', 'second', 'first'].map(function (id) {
    var p = readProgress(t.server.nk, id);
    return [p.xp, p.prestige];
  });
  expectEq(earned, [[40, 3], [0, 0], [0, 0]], 'experience and prestige go the way of the prize');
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

/** Seat 0 is to check the packet seat 1 has just put: `size` cards, the first `matches` of the
 *  claimed rank, over `under` older cards. Move existing cards from stock or hands so no card doubles. */
function setUpCheck(t: FakeTable, size: number, matches: number, under: number): number {
  var deal = t.state.deal as Deal;
  var counts: number[] = [];
  for (var r = 0; r < 13; r++) counts.push(deal.deck.filter(function (x) { return rankOf(x) === r; }).length);
  var claim = counts.indexOf(Math.max.apply(null, counts));
  var take = function (match: boolean): number {
    for (var i = 0; i < deal.deck.length; i++) if ((rankOf(deal.deck[i]) === claim) === match) return deal.deck.splice(i, 1)[0];
    // A short deck has only twelve cards in stock, but an accumulated pile can be larger.
    for (var p = 0; p < deal.players.length; p++) {
      var hand = deal.players[p].hand;
      for (var j = 0; hand.length > 1 && j < hand.length; j++) {
        if ((rankOf(hand[j]) === claim) === match) return hand.splice(j, 1)[0];
      }
    }
    throw new Error('the deck has no such card');
  };
  var packet: number[] = [];
  for (var k = 0; k < size; k++) packet.push(take(k < matches));
  var older: number[] = [];
  for (var o = 0; o < under; o++) older.push(take(false));
  deal.packet = packet;
  deal.pile = older.concat(packet);
  deal.packets = under > 0 ? [under, size] : [size];
  deal.rank = claim;
  deal.phase = 'reply';
  deal.last = deal.indexOfSeat(1);
  deal.opener = deal.last;
  deal.actor = deal.indexOfSeat(0);
  t.state.actDue = 0;
  t.state.turnDeadline = 0;
  return claim;
}

test('moment: a mixed packet whose only true card is opened; the biggest pile wins, a later one a tie', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me']);
  var claim = setUpCheck(t, 3, 1, 2);
  var packet = (t.state.deal as Deal).packet.slice();
  t.send('me', OP_CHECK, {index: 0});
  expectEq(t.state.moment, {packet: packet, pick: 0, rank: claim, taken: 5, author: 1, checker: 0}, 'the moment of this check');

  var deal = t.state.deal as Deal;
  deal.phase = 'reveal';
  deal.reveal = {pick: 1, card: 0, truth: true, loser: 0, checker: 0, rank: claim, count: 5};
  deal.packet = [packet[1], packet[0]];
  deal.last = deal.indexOfSeat(2);
  noteMoment(t.state);
  expectEq([t.state.moment ? t.state.moment.author : -1, t.state.moment ? t.state.moment.pick : -1], [2, 1], 'an equal pile later replaces it');
  deal.reveal.count = 4;
  deal.last = deal.indexOfSeat(3);
  noteMoment(t.state);
  expectEq(t.state.moment ? t.state.moment.author : -1, 2, 'a smaller pile does not');
});

test('moment: no moment for a caught lie, a single card, two true cards, a tournament', function () {
  var cases: any[] = [[3, 1, 1, 'a lie opened'], [1, 1, 0, 'one card alone'], [3, 2, 0, 'two cards of the claim']];
  cases.forEach(function (k) {
    var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me']);
    setUpCheck(t, k[0], k[1], 0);
    t.send('me', OP_CHECK, {index: k[2]});
    expectEq((t.state.deal as Deal).phase, 'reveal', 'the check happened: ' + k[3]);
    expectEq(t.state.moment, null, k[3]);
  });
  var series = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['me']);
  setUpCheck(series, 3, 1, 0);
  series.send('me', OP_CHECK, {index: 0});
  expectEq(series.state.moment, null, 'tournaments keep no moment');
});

test('moment: only the final view and the finished record of a participant carry it', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  setUpCheck(t, 3, 1, 10);
  t.send('me', OP_CHECK, {index: 0});
  expect(t.state.moment !== null, 'a moment is kept');
  expect(!('moment' in (t.server.views['me'].result || {})), 'nothing while the game runs');
  expect(JSON.stringify(t.server.storage).indexOf('packet') < 0, 'nothing in storage either: the owner can read it');
  t.runToEnd();
  var kept = t.state.moment;
  expectEq(t.server.views['me'].result.moment, kept, 'the final view shows it');
  expectEq(t.server.views['pal'].result.moment, kept, 'one moment for everyone at the table');
  expectEq(viewFor(t.state, -1, -1).result.moment, undefined, 'not for someone who never played here');
  sendViews(t.state, t.server.dispatcher, []);
  expectEq(t.server.views['me'].result.moment, kept, 'a new snapshot (reconnect) gives the same moment');
  expect(JSON.stringify(t.state.history).indexOf('packet') < 0, 'history keeps no packet');
  expectEq((t.game('me').extra as ResultExtra).moment, kept, '«Игры» keeps the same moment');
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

test('personal stats: real moves, rejected command, private final snapshot, automatic play', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal', 'third']);
  var d = t.state.deal as Deal;
  d.actor = d.indexOfSeat(0);
  t.state.actDue = t.state.turnDeadline = 0;
  var a = d.players[d.actor].hand[0];
  var b = d.players[d.indexOfSeat(1)].hand[0];
  var rank = d.minRank;
  while (rank === rankOf(a) || rank === rankOf(b) || d.isDead(rank)) rank++;
  t.send('me', OP_PLAY, {cards: [a], rank: rank});
  t.send('pal', OP_PLAY, {cards: []});
  expectEq(t.state.personal.seats, {}, 'rejected transfer gives no credit');
  t.send('pal', OP_PLAY, {cards: [b]});
  t.send('third', OP_CHECK, {index: 0});
  expectEq(t.state.personal.seats[0].passedBluffs, 1, 'only the first packet passed');
  expectEq(t.state.personal.seats[2], {passedBluffs: 0, catches: 1, maxPile: 2}, 'voluntary catch of second packet');
  expect(JSON.stringify(t.server.views).indexOf('personalStats') < 0, 'no live scores');
  t.runToEnd();
  var mine = {passedBluffs: 1, catches: 0, maxPile: 0};
  expectEq(t.server.views.me.result.personalStats, mine, 'timeouts do not inflate totals');
  expectEq(t.server.views.pal.result.personalStats, undefined, 'no foreign scores');
  expectEq(viewFor(t.state, -1, -1).result.personalStats, undefined, 'no spectator scores');
  expectEq(viewFor(t.state, 0, 0).result.personalStats, mine, 'same totals after reconnect');
  expect(JSON.stringify(t.state.history).indexOf('personalStats') < 0, 'not in the move log');
  expectEq((t.game('me').extra as ResultExtra).personalStats, mine, '«Игры» keeps the own numbers');
  expectEq((t.game('pal').extra as ResultExtra).personalStats, undefined, 'and never the ones of another player');
});

test('personal stats: mandatory, bot response and largest pile', function () {
  var s = new FakeTable({kind: 'public', mode: 'quick', size: 6}, ['me', 'pal']).state;
  var d = s.deal as Deal;
  d.rank = 1;
  d.packet = [4, 8];
  notePersonalStats(s, [{t: 'play', seat: 0, open: true}], true);
  notePersonalStats(s, [{t: 'play', seat: 1, open: false}], false);
  expectEq(s.personal.seats[0].passedBluffs, 1, 'manual packet passed by bot');
  notePersonalStats(s, [{t: 'reveal', truth: true, seat: 2, loser: 2, count: 20}], true);
  expectEq(s.personal.seats[1], undefined, 'bot packet earns nothing');
  d.phase = 'reply';
  d.last = d.indexOfSeat(0);
  d.players[d.last].hand = [];
  var play: DealEvent = {t: 'play', seat: 0, open: true};
  notePersonalStats(s, [play], true);
  notePersonalStats(s, [{t: 'reveal', truth: false, seat: 1, loser: 0, count: 9}], true);
  expectEq(s.personal.seats[1], {passedBluffs: 0, catches: 0, maxPile: 9}, 'forced check only counts pile');
  [15, 4].forEach(function (count) {
    notePersonalStats(s, [play], true);
    notePersonalStats(s, [{t: 'reveal', truth: true, seat: 1, loser: 1, count: count}], false);
  });
  expectEq(s.personal.seats[0].maxPile, 15, 'largest pile even when bot checked');
  s.kind = 'friends';
  notePersonalStats(s, [play], true);
  expectEq(s.personal.pending, null, 'no friend stats');
  s.kind = 'public';
  s.mode = 'series';
  notePersonalStats(s, [play], true);
  expectEq(s.personal.pending, null, 'no series stats');
});

/** Calls an RPC of the lobby for this user on the table's fake server. */
function callRpc(server: FakeServer, id: string, rpc: any, payload: any): any {
  return JSON.parse(rpc({userId: id, env: {}}, server.logger, server.nk, JSON.stringify(payload)));
}

test('«Игры»: a finished game keeps seats, waits unseen and is marked by its id only', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 6}, ['me', 'pal']);
  expectEq([t.game('me').seen, t.game('me').extra], [undefined, undefined], 'a running game has nothing to see');
  expectEq(callRpc(t.server, 'me', rpcGameSeen, {id: t.state.gameId}).unseen, 0, 'a running game cannot be marked');
  t.leave('me');
  t.runToEnd();
  var g = t.game('me');
  expectEq(g.id, t.server.views['pal'].game, 'the view names the record');
  expectEq(g.players.map(function (p) { return p.seat as number; }).sort(), [0, 1, 2, 3, 4, 5], 'every seat once');
  g.players.forEach(function (p) {
    var seat = p.seat as number;
    expectEq([p.name, p.place, p.me], [t.state.seats[seat].name, placeOf((t.state.result as any).placements, seat), seat === 0], 'the row is about its seat');
    expectEq(p.coins, (t.state.result as any).prizes[seat], 'the same prize as on the live result');
  });
  var shown = t.server.views['pal'];
  expectEq([shown.seats[0].forfeit, shown.result.prizes[0]], [true, 0], 'who left early is marked, with no prize');
  var first = shown.result.placements[0].filter(function (s: number) { return s > 0; });
  first.forEach(function (s: number) { expect(shown.result.prizes[s] > 0, 'the winner has a prize, bot or not'); });
  expectEq([callRpc(t.server, 'me', rpcGames, {}).games[0].seen, unseenGames(readGames(t.server.nk, 'pal'))], [false, 1], 'unseen for both, sending is not seeing');
  var chips = JSON.stringify(t.server.chips);
  var profile = JSON.stringify(readProfile(t.server.nk, 'me'));
  expectEq(callRpc(t.server, 'me', rpcGameSeen, {id: 'other'}).unseen, 1, 'an unknown id changes nothing');
  expectEq(callRpc(t.server, 'me', rpcGameSeen, {id: g.id}).unseen, 0, 'opened');
  expectEq(callRpc(t.server, 'me', rpcGameSeen, {id: g.id}).unseen, 0, 'opened again');
  expectEq(unseenGames(readGames(t.server.nk, 'pal')), 1, 'only the own copy');
  expectEq([JSON.stringify(t.server.chips), JSON.stringify(readProfile(t.server.nk, 'me'))], [chips, profile], 'no chips, no statistics');
});

test('«Игры»: two games end at once, a version conflict loses neither the record nor the mark', function () {
  var server = new FakeServer();
  var record = function (id: string, started: number): GameRecord {
    return {id: id, match: 'm', kind: 'public', mode: 'quick', size: 4, fee: 0, started: started, ended: started + 1, place: 1, coins: 0, forfeit: false, players: [], seen: false};
  };
  var write = server.nk.storageWrite;
  var fails = 2;
  server.nk.storageWrite = function (reqs: any[]) {
    if (fails-- > 0) throw new Error('version');
    write(reqs);
  };
  saveGame(server.nk, server.logger, 'me', record('a', 1));
  saveGame(server.nk, server.logger, 'me', record('b', 2));
  expectEq(unseenGames(readGames(server.nk, 'me')), 2, 'both wait');
  fails = 2;
  expectEq(markGameSeen(server.nk, 'me', 'a'), 1, 'one opened, one waits');
  fails = 99;
  expectEq(markGameSeen(server.nk, 'me', 'b'), -1, 'a failed write says so');
  fails = 0;
  var old = record('old', 3);
  delete old.seen;
  saveGame(server.nk, server.logger, 'me', old);
  expectEq(unseenGames(readGames(server.nk, 'me')), 1, 'a record from before this feature counts as seen');
});

test('«Игры»: surrender, series and friends carry no moment or numbers and still wait to be seen', function () {
  var series = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['me', 'pal']);
  series.leave('me');
  series.runToEnd();
  var g = series.game('me');
  expectEq([g.forfeit, g.coins, g.seen, JSON.stringify(g.extra)], [true, 0, false, '{}'], 'the surrendered tournament');
  expectEq(series.server.chips['me'], 900, 'the fee is taken once');
  callRpc(series.server, 'me', rpcGameSeen, {id: g.id});
  expectEq(series.server.chips['me'], 900, 'and opening the result pays nothing');
});

/** A finished game's record for the payment tests. */
function prizeRecord(id: string, started: number, coins: number, mode: string): GameRecord {
  return {id: id, match: 'm', kind: 'public', mode: mode, size: 4, fee: mode === 'series' ? 100 : 0, started: started, ended: started + 1, place: 1, coins: coins, forfeit: false, players: [], seen: false};
}

/** Run one loop tick far after the last one; null = the table closed. */
function loopLater(t: FakeTable, ticks: number): boolean {
  t.tick += ticks;
  var next = matchLoop(t.ctx, t.server.logger, t.server.nk, t.server.dispatcher, ++t.tick, t.state, []);
  if (next) t.state = next.state;
  return next !== null;
}

test('deleted account: its prize, contracts and experience are given up, the table closes, the others get theirs', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['gone', 'pal']);
  t.server.logger.error = function () { return; };
  t.server.deleted.push('gone');
  finishAs(t, [[0], [1], [2], [3]]);
  var held = function () { return [t.state.payouts, t.state.contracts, t.state.progressPending].map(function (list: any[]) { return list.map(function (p) { return p.user; }); }); };
  expectEq(held(), [['gone'], ['gone'], ['gone']], 'all three wait for the first retry');
  expectEq(t.server.chips['pal'], 1000 + (t.state.result as TableResult).prizes[1], 'the other player is paid');

  var users = t.server.nk.usersGetId;
  t.server.nk.usersGetId = function () { throw new Error('db down'); };
  expect(loopLater(t, secTicks(CONFIG.prizeRetrySec) + 1), 'no answer about the account: the table stays');
  expectEq(held(), [['gone'], ['gone'], ['gone']], 'and nothing is given up');
  t.server.nk.usersGetId = users;
  t.state.phaseDue = t.tick + secTicks(1000);
  expect(loopLater(t, secTicks(60) + 1), 'the result is still on screen');
  expectEq(held(), [[], [], []], 'the account is gone: nothing is tried again');
  expect(!loopLater(t, secTicks(1000)), 'and the table closes');
  expectEq(t.server.chips['gone'], 1000, 'and nothing was paid');
});

test('deleted account: an existing player with failing storage is never given up', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'gone']);
  t.server.logger.error = function () { return; };
  var write = t.server.nk.storageWrite;
  t.server.nk.storageWrite = function (reqs: any[]) { if (reqs.length) throw new Error('db down'); };
  t.server.deleted.push('gone');
  finishAs(t, [[0], [1], [2], [3]]);
  expect(loopLater(t, secTicks(t.state.cfg.finishedSec + CONFIG.prizeRetrySec) + 10), 'the table stays');
  expectEq([t.state.payouts.map(function (p) { return p.user; }), t.state.progressPending.map(function (p) { return p.user; })], [['me'], ['me']], 'only for who still exists');
  t.server.nk.storageWrite = write;
  loopLater(t, secTicks(60) + 1);
  expectEq(t.server.chips['me'], 1000 + (t.state.result as TableResult).prizes[0], 'paid once storage is back');
});

test('prizes: a payment that keeps failing is not told as paid, the table waits and pays it once', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['out', 'early']);
  var deal = t.state.deal as Deal;
  deal.deck = deal.players[0].hand.concat(deal.deck);
  deal.players[0].hand = [];
  deal.players[0].exit = 1;
  t.leave('out');
  t.leave('early');
  var down = true;
  var multi = t.server.nk.multiUpdate;
  var write = t.server.nk.storageWrite;
  t.server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
    if (down && wallets[0].userId === 'out') throw new Error('db down');
    multi(a, w, d, wallets);
  };
  t.server.nk.storageWrite = function (reqs: any[]) {
    if (down && reqs.some(function (r) { return r.collection === PRIZE_PENDING; })) throw new Error('db down');
    write(reqs);
  };
  var errors: string[] = [];
  t.server.logger.error = function (text: string) { errors.push(text); };
  t.runToEnd();
  var prize = (t.state.result as TableResult).prizes[0];
  expect(prize > 0, 'the first place has a prize');
  expectEq([t.server.chips['out'], t.server.notes['out'], t.game('out').ended], [1000, undefined, 0], 'no chips, no message, the game still open');
  expect(t.server.notes['early'] !== undefined, 'the other player still gets the result');
  var mine = viewFor(t.state, -1, 0).result;
  expectEq([mine.coins, mine.prizes[0], mine.prize_pending], [0, 0, true], 'the own result shows no payment');
  expectEq(viewFor(t.state, -1, 1).result.prizes[0], prize, 'others see the prize of the place');
  expect(loopLater(t, secTicks(t.state.cfg.finishedSec) + 10), 'the table stays open for an unstored prize');
  expectEq([t.server.chips['out'], t.state.payouts.length], [1000, 1], 'still failing, still held');
  expect(errors.some(function (e) { return e.indexOf('prize_failed') >= 0; }), 'the log says the payment failed');

  expect(loopLater(t, secTicks(CONFIG.prizeRetrySlowAfterSec + 1)), 'long outage keeps the unpaid table alive');
  expectEq(t.state.payouts.length, 1, 'unpersisted debt survives a long outage');
  down = false;
  // An empty match closes on the very tick that clears the last debt. Inspect
  // the retry before matchLoop discards its final state.
  t.state.tick = t.state.payouts[0].due;
  t.tick = t.state.tick;
  retryPrizes(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expectEq([t.server.chips['out'], t.server.notes['out'].coins, t.game('out').coins, t.state.payouts.length], [1000 + prize, prize, prize, 0], 'paid and told once paid');
  var paid = viewFor(t.state, -1, 0).result;
  expectEq([paid.coins, paid.prize_pending], [prize, undefined], 'the result now shows the chips');
  expect(!loopLater(t, 1), 'empty table can close after payment');
  expect(payAndSaveGame(t.server.nk, t.server.logger, 'out', t.game('out'), {}), 'a repeat is fine');
  expectEq(t.server.chips['out'], 1000 + prize, 'and pays nothing');
  expect(!loopLater(t, secTicks(t.state.cfg.finishedSec) + 10), 'then the table closes');
});

test('prizes: a prize kept in storage is paid by a later call, in any mode, once', function () {
  var server = new FakeServer();
  server.chips['me'] = 900;
  var record = prizeRecord('cup', 5, 300, 'series');
  parkPrize(server.nk, 'me', record, {match: 'm'});
  expectEq(settlePendingPrizes(server.nk, server.logger, 'me'), 1, 'settled');
  expectEq([server.chips['me'], readGames(server.nk, 'me')[0].coins], [1200, 300], 'chips and the finished record');
  expectEq(settlePendingPrizes(server.nk, server.logger, 'me'), 0, 'nothing waits any more');
  parkPrize(server.nk, 'me', record, {match: 'm'}); // Kept again by a table that did not see the payment.
  expectEq([settlePendingPrizes(server.nk, server.logger, 'me'), server.chips['me']], [1, 1200], 'a second copy pays nothing');
  var read = server.nk.storageRead;
  server.nk.storageRead = function () { throw new Error('db down'); };
  var errors = 0;
  server.logger.error = function () { errors++; };
  server.nk.storageList = function () { throw new Error('db down'); };
  expectEq(settlePendingPrizes(server.nk, server.logger, 'me'), 0, 'a storage failure throws nothing');
  server.nk.storageRead = read;
  expectEq(errors, 1, 'and is logged');
});

test('prizes: the receipt holds past ten newer games and a lost answer of a commit', function () {
  var server = new FakeServer();
  server.chips['me'] = 0;
  var old = prizeRecord('old', 1, 40, 'quick');
  expect(payAndSaveGame(server.nk, server.logger, 'me', old, {}), 'paid');
  for (var i = 0; i < CONFIG.gamesKept; i++) saveGame(server.nk, server.logger, 'me', prizeRecord('g' + i, 10 + i, 0, 'quick'));
  expect(readGames(server.nk, 'me').every(function (g) { return g.id !== 'old'; }), 'the old game left «Игры»');
  expect(payAndSaveGame(server.nk, server.logger, 'me', old, {}), 'a late repeat is fine');
  expectEq(server.chips['me'], 40, 'and pays nothing');

  var late = prizeRecord('late', 2, 25, 'quick'); // Older than every kept game, finished last.
  expect(payAndSaveGame(server.nk, server.logger, 'me', late, {}), 'a late first payment');
  expect(payAndSaveGame(server.nk, server.logger, 'me', late, {}), 'its repeat');
  expectEq(server.chips['me'], 65, 'paid once although «Игры» does not keep it');

  var multi = server.nk.multiUpdate;
  server.nk.multiUpdate = function (a: any, w: any[], d: any, wallets: any[]) {
    multi(a, w, d, wallets);
    throw new Error('connection lost'); // Committed, but the answer never came.
  };
  expect(payAndSaveGame(server.nk, server.logger, 'me', prizeRecord('lost', 30, 7, 'quick'), {}), 'the retry finds the receipt');
  expectEq(server.chips['me'], 72, 'paid once');
});

test('prizes: one player\'s storage failure stops neither the others\' payment nor their result', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['a', 'b']);
  var read = t.server.nk.storageRead;
  t.server.nk.storageRead = function (reqs: any[]) {
    if (reqs.some(function (r) { return r.userId === 'a'; })) throw new Error('db down');
    return read(reqs);
  };
  var account = t.server.nk.accountGetId;
  t.server.nk.accountGetId = function (id: string) {
    if (id === 'b') throw new Error('db down'); // After b's commit: the balance cannot be read.
    return account(id);
  };
  var errors: string[] = [];
  t.server.logger.error = function (text: string) { errors.push(text); };
  reportResults(t.state, (t.state.series as Series).placements(), {0: 10, 1: 10}, {}, t.server.nk, t.server.logger, t.ctx);
  expectEq([t.server.chips['a'], t.server.chips['b']], [1000, 1010], 'b is paid, a is not');
  expectEq([t.state.payouts.length, t.state.payouts[0].user], [1, 'a'], 'a waits for a retry');
  t.server.nk.storageRead = read;
  expectEq(readGames(t.server.nk, 'b')[0].coins, 10, 'b has the finished record');
  expect(errors.some(function (e) { return e.indexOf('leaderboard_failed') >= 0; }), 'the failure after the commit is only logged');
  t.server.nk.accountGetId = account;
  t.state.payouts[0].due = t.tick;
  retryPrizes(t.state, t.server.nk, t.server.logger, t.server.dispatcher, t.ctx);
  expectEq([t.server.chips['a'], t.state.payouts.length], [1010, 0], 'a is paid on the retry');
});

test('club card: seats tell a level and the shown title, a new choice from the next game or reconnect', function () {
  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  var look = function (seat: number) { var s = viewFor(t.state, 0, 0).seats[seat]; return [s.level, s.title]; };
  expectEq(look(1), [1, ''], 'a newcomer has no title');
  var xp = 0;
  for (var l = 1; l < 6; l++) xp += xpToNext(l);
  writeObject(t.server.nk, 'pal', PROGRESS_KEY, {xp: xp, prestige: 0});
  expectEq(look(1), [1, ''], 'nothing moves in the middle of a game');
  t.join('pal');
  expectEq(look(1), [6, ''], 'new titles wait for a choice after reconnect');
  callRpc(t.server, 'pal', rpcSetTitle, {id: 'guest'});
  t.join('pal');
  expectEq(look(1), [6, 'guest'], 'the choice');
  callRpc(t.server, 'pal', rpcSetTitle, {id: ''});
  t.join('pal');
  expectEq(look(1), [6, ''], 'and none on purpose');
  for (var i = 2; i < 4; i++) {
    var s = viewFor(t.state, 0, 0).seats[i];
    expect(s.level >= 1 && s.level <= BOT_LEVELS && typeof s.title === 'string' && s.bot === false, 'a public bot looks like a player');
    expectEq(Object.keys(s).sort(), Object.keys(viewFor(t.state, 0, 0).seats[1]).sort(), 'with the same fields');
  }
  var read = t.server.nk.storageRead;
  t.server.nk.storageRead = function (reqs: any[]) { if (reqs[0].key === PROGRESS_KEY) throw new Error('down'); return read(reqs); };
  t.join('pal');
  t.server.nk.storageRead = read;
  expectEq(look(1), [6, ''], 'a storage failure keeps what was known and lets the player in');
  var room = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me']);
  room.state.kind = 'friends';
  var bot = JSON.parse(JSON.stringify(viewFor(room.state, 0, 0).seats[1]));
  expect(bot.bot === true && bot.level === undefined && bot.title === undefined, 'a named bot has neither');
});

test('reactions: the free set for everybody, a prize only for its owner', function () {
  expectEq([reactionReward('emoji', 0), reactionReward('emoji', 7), reactionReward('emoji', 8), reactionReward('phrase', 8), reactionReward('throw', 5)],
    ['', '', 'emoji:wink', 'phrase:your_move', 'throw:cake'], 'numbers of the protocol');
  expectEq([reactionReward('emoji', 99), reactionReward('throw', 99), reactionReward('emoji', -1), reactionReward('emoji', 1.5), reactionReward('emoji', NaN), reactionReward('constructor', 0), reactionReward('frame', 0)],
    [null, null, null, null, null, null, null], 'nothing else exists');
  for (var key in REWARD_REACTIONS) expect(PASS_STEPS.some(function (r) { return r.key === REWARD_REACTIONS[key]; }) || LEVEL_REWARDS.some(function (r) { return rewardKey(r) === REWARD_REACTIONS[key]; }), key + ' is in the catalogue');

  var t = new FakeTable({kind: 'public', mode: 'quick', size: 4}, ['me', 'pal']);
  t.state.cfg.botReactChance = 0; // Count only the reactions sent by the test.
  var sent: any[] = [];
  var errors: string[] = [];
  var cast = t.server.dispatcher.broadcastMessage;
  t.server.dispatcher.broadcastMessage = function (op: number, data: string, to: any[]) {
    if (op === OP_REACTION) sent.push([JSON.parse(data), to.map(function (p) { return p.userId; })]);
    if (op === OP_ERROR) errors.push(JSON.parse(data).code || JSON.parse(data).error);
    return cast.apply(null, arguments as any);
  };
  var rest = function () { for (var i = 0; i < secTicks(t.state.cfg.reactWindowSec) + 1; i++) t.state.tick = ++t.tick; t.state.seats.forEach(function (s) { s.reacts = []; }); };
  var react = function (id: string, payload: any) {
    sent = [];
    errors = [];
    t.send(id, OP_REACT, payload);
    var got = [sent.length, errors[0] || ''];
    rest();
    return got;
  };
  var prizes = [{kind: 'phrase', id: 8}, {kind: 'emoji', id: 8}, {kind: 'throw', id: 5, target: 1}];
  prizes.forEach(function (p) { expectEq(react('me', p), [0, 'reaction_locked'], 'sent past the client before the level: ' + p.kind); });
  for (var kind in FREE_REACTIONS) {
    for (var n = 0; n < FREE_REACTIONS[kind]; n++) expectEq(react('me', {kind: kind, id: n, target: 1}), [1, ''], 'free ' + kind + n);
  }
  expectEq([react('me', {kind: 'emoji', id: 99}), react('me', {kind: 'constructor', id: 0})], [[0, 'bad_reaction'], [0, 'bad_reaction']], 'made-up ones');

  // The level comes in the middle of the game (another device): the next try finds the prize.
  var xp = 0;
  for (var l = 1; l < 10; l++) xp += xpToNext(l);
  writeObject(t.server.nk, 'me', PROGRESS_KEY, {xp: xp, prestige: 0});
  expectEq(react('me', prizes[1]), [0, 'reaction_locked'], 'a level alone opens nothing before the server grants');
  t.join('me');
  prizes.forEach(function (p) { expectEq(react('me', p), [1, ''], 'after the grant and a reconnect: ' + p.kind); });
  sent = [];
  t.send('me', OP_REACT, prizes[2]);
  expectEq(sent[0], [{seat: 0, kind: 'throw', id: 5, target: 1}, ['me', 'pal']], 'who does not own it sees it too');
  t.send('me', OP_REACT, prizes[1]);
  expectEq([sent.length, errors[errors.length - 1]], [1, 'reaction_rate'], 'the pause holds for prizes');
  rest();
  expectEq(react('me', {kind: 'throw', id: 5, target: 0}), [0, 'bad_target'], 'never at oneself');
  expectEq(react('pal', prizes[1]), [0, 'reaction_locked'], 'the owner opens it for nobody else');
  expect(JSON.stringify(viewFor(t.state, 1, 0)).indexOf('emoji:wink') < 0 && !('reactions' in viewFor(t.state, 1, 0).seats[0]), 'nobody sees what the others own');

  var read = t.server.nk.storageRead;
  t.server.nk.storageRead = function () { throw new Error('down'); };
  expectEq([react('me', prizes[0]), react('pal', prizes[0]), react('pal', {kind: 'emoji', id: 1})], [[1, ''], [0, 'reaction_locked'], [1, '']], 'storage down: known prizes and the free set work');
  t.server.nk.storageRead = read;
});

test('company rename refreshes only the matching live room', function () {
  var server = new FakeServer();
  var ctx: any = {matchId: 'room', env: {}};
  var room = matchInit(ctx, server.logger, server.nk, {kind: 'friends', host: 'a', company: 'Before', code: 'ABC123'}).state;
  ['other', 'room'].forEach(function (id) {
    server.nk.storageWrite([{collection: ROOM_CODES, key: 'ABC123', userId: SYSTEM_USER, value: {company: 'After', matchId: id, size: 6}}]);
    var res = matchSignal(ctx, server.logger, server.nk, server.dispatcher, 1, room, 'refresh_company') as any;
    expectEq(res.state.size, id === 'room' ? 6 : 4, 'expand only matching waiting room');
    expectEq(res.state.company, id === 'room' ? 'After' : 'Before', 'only the assigned room changes name');
  });
});
