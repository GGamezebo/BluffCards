test('skill: Glicko-2 example, ties and strength', function () {
  var result = nextSkill({rating:1500, rd:200, sigma:0.06}, [
    {rating:1400,rd:30,score:1}, {rating:1550,rd:100,score:0}, {rating:1700,rd:300,score:0}
  ]);
  expect(Math.abs(result.rating - 1464.06) < 0.02 && Math.abs(result.rd - 151.52) < 0.02, 'rating and uncertainty');
  expect(Math.abs(result.sigma - 0.059996) < 0.000001, 'volatility');
  expectEq(nextSkill(initialSkill(), [{rating:1500,rd:350,score:0.5}]).rating, 1500, 'equal draw');
  expect(nextSkill(initialSkill(), [{rating:1800,rd:100,score:1}]).rating >
    nextSkill(initialSkill(), [{rating:1200,rd:100,score:1}]).rating, 'stronger opponent');
});

test('skill: public humans only, private, no duplicate updates', function () {
  var t = new FakeTable({kind:'public',mode:'quick',size:4}, ['a','b']);
  finishAs(t, [[2],[0],[1],[3]]);
  var nk = t.server.nk;
  var first = readObject(nk,'a',SKILL_KEY)!;
  expect(first.value.rating > 1500 && readObject(nk,'b',SKILL_KEY)!.value.rating < 1500, 'human order only');
  expectEq(t.state.seats[0].comparisons!.length, 1, 'exclude both bots');
  expect(!/comparisons|sigma|rating/.test(JSON.stringify(t.server.views)), 'private scores');
  publishForm(nk,t.state.seats[0],t.state.gameId,t.state.endedAt,false);
  expectEq(readObject(nk,'a',SKILL_KEY)!.version, first.version, 'same game only once');
  var solo = new FakeTable({kind:'public',mode:'quick',size:4}, ['solo']);
  finishAs(solo, [[0],[1],[2],[3]]);
  expect(!readObject(solo.server.nk,'solo',SKILL_KEY), 'no farming bots');
  var cup = new FakeTable({kind:'public',mode:'series',size:6}, ['x','y']);
  cup.state.seats[0].forfeit = true;
  finishAs(cup, [[0],[1],[2],[3],[4],[5]]);
  expect(readObject(cup.server.nk,'x',SKILL_KEY)!.value.rating < 1500, 'forfeit loses');
});

test('skill: actual search deadline and widening depend on configured duration', function () {
  [15,20,30].forEach(function (seconds) {
    var t = new FakeTable({kind:'public',mode:'quick',size:4}, ['old']);
    t.ctx.matchId = 'fresh';
    t.state = matchInit(t.ctx,t.server.logger,t.server.nk,{kind:'public',mode:'quick',size:4}).state;
    t.state.cfg.searchSec = seconds;
    t.join('first');
    var start = t.tick;
    var duration = secTicks(seconds);
    expectEq(t.state.searchDeadline, start + duration, 'configured timer');
    for (var tick = 1; tick < duration; tick++) {
      t.loop([]);
      var fraction = tick / duration;
      expectEq(JSON.parse(t.state.label).band, fraction < 0.4 ? 0 : fraction < 0.7 ? 1 : fraction < 0.9 ? 2 : 3, 'band ' + tick);
      expect(t.state.phase === 'waiting' && t.state.seats.length === 1, 'zero bots until timeout');
    }
    t.join('late');
    expectEq(t.state.seats.length, 2, 'late human accepted');
    t.loop([]);
    expect(t.state.phase === 'playing' && t.state.seats.length === 4 && t.state.seats[1].human, 'fill remaining places at deadline');
  });
});

test('skill: human first, widening, block in both directions', function () {
  var server = new FakeServer();
  var nk = server.nk;
  writeObject(nk,'far',SKILL_KEY,{rating:2400,rd:100,sigma:0.06});
  var band = 0;
  nk.matchList = function () { return [
    {matchId:'empty',label:'{"u":[]}'},
    {matchId:'old',label:JSON.stringify({u:['far'],band:band})},
    {matchId:'near',label:'{"u":["peer"]}'}
  ] as any; };
  function find(): string { return callRpc(server,'me',rpcFindTable,{mode:'quick',size:4,rating:2400}).match_id; }
  expectEq(find(),'near','prefers close skill, ignores spoofed rating');
  band = 3;
  expectEq(find(),'old','old table in final 10% first');
  band = 0;
  writeObject(nk,'peer','blocked',{ids:['me']});
  expectEq(find(),'old','far human over empty table');
  writeObject(nk,'me','blocked',{ids:['far']});
  expectEq(find(),'empty','never bypass blocks');
});
test('bots: private table strength, increasing with rating and cup fee', function () {
  expectEq(botLevelFor([1200,1800],0),2,'average humans');
  expectEq(botLevelFor([1200],0),0,'beginner');
  expectEq(botLevelFor([1800],0),4,'expert');
  PAID_FEES.forEach(function (fee, i) {
    expectEq(botLevelFor([1500],fee),3+i,'cup step');
  });
  expectEq(botLevelFor([1900],50000),BOT_TACTICAL_CHANCE.length-1,'top tier');
  for (var i = 1; i < BOT_TACTICAL_CHANCE.length; i++)
    expect(BOT_TACTICAL_CHANCE[i] > BOT_TACTICAL_CHANCE[i-1], 'strict progression');
  var t = new FakeTable({kind:'public',mode:'series',size:4,fee:500}, ['solo']);
  expectEq(t.state.botLevel,4,'solo cup uses default rating and fee');
  expect(!/botLevel|playedBy/.test(JSON.stringify(t.server.views)), 'private strategy');
});

test('bots: expert counts own plays and avoids a forced losing bluff', function () {
  var rng = makeRng(42);
  var d = new Deal([0,1],0,rng);
  d.players[0].hand = [0,1,2,3,5];
  d.players[1].hand = [8,9];
  d.play(0,[0,1],0);
  expectEq(botViewOf(d,1).heldInPile.length,0,'other packet hidden');
  d.play(1,[8],0);
  var v = botViewOf(d,0);
  expectEq(v.heldInPile.length,2,'own packet remembered');
  expectEq(botDecide(v,BOT_STYLES[0],rng,9).kind,'check','all copies accounted for');
  v.hand = [5];
  expectEq(botDecide(v,BOT_STYLES[0],rng,9).kind,'check','last card would be caught');
  d.check(0,0);
  d.settle();
  expectEq(botViewOf(d,0).heldInPile.length,0,'new pile');
});
