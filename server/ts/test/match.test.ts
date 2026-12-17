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
  t.runToEnd();
  var placements = (t.state.result as TableResult).placements;
  var prize = FREE_PRIZES['quick'][4][placeOf(placements, 0) - 1];
  expectEq([t.game('out').place, t.game('out').coins, t.server.chips['out']], [placeOf(placements, 0), prize, 1000 + prize], 'result and chips after leaving');
  expectEq([t.game('early').place, t.game('early').coins, t.game('early').forfeit], [placeOf(placements, 1), 0, true], 'place without a prize');
  expectEq(t.server.chips['early'], 1000, 'the prize burned');
  expectEq(t.server.notes['out'].coins, prize, 'the result finds the player in the lobby');
});

test('tournament: surrender loses the prize, an eliminated player keeps it, a former player only watches', function () {
  var t = new FakeTable({kind: 'public', mode: 'series', size: 6, fee: 100}, ['first', 'third', 'second']);
  expectEq(t.server.views['first'].leave, 'surrender', 'no plain exit from a tournament');
  t.leave('first');
  var series = t.state.series as Series;
  expect(series.alive.indexOf(0) < 0, 'surrender is elimination at once');

  t.join('first');
  var view = t.server.views['first'];
  expectEq([view.me, view.own, view.leave, view.hand], [-1, 0, 'free', []], 'the former player watches without cards');
  (t.state.deal as Deal).actor = 0;
  var cards = (t.state.deal as Deal).players[0].hand.slice(0, 1);
  t.state.actDue = t.tick + 1000;
  t.send('first', OP_PLAY, {cards: cards, rank: 1});
  expectEq((t.state.deal as Deal).packets.length, 0, 'a watcher cannot move for the bot');

  // Two bots, then «third» drop out on minuses: 3rd place of six pays 15 % of the bank.
  (t.state.series as Series).eliminated.push([4], [5], [1]);
  (t.state.series as Series).alive = [2, 3];
  t.leave('third');
  t.leave('second');
  expectEq(t.state.phase, 'finished', 'surrender in a duel ends the tournament');
  expectEq((t.state.result as TableResult).placements, [[3], [2], [1], [5], [4], [0]], 'places');
  expectEq([t.server.chips['third'], t.server.chips['second'], t.server.chips['first']], [990, 900, 900], 'only the eliminated player is paid');
  expectEq(t.game('second').place, 2, 'the place stays in the list');
});
