// npm run balance:tournaments -- [games per format] [seed]. Local compiled server rules only.
'use strict';
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const source = fs.readFileSync(path.join(__dirname, '../build/tournament_module.js'), 'utf8');
const {Series, makeRng, randInt, botAct, BOT_STYLES, prizesFor, prestigeFor, CONFIG, PAID_FEES} =
  new Function(source + '\nreturn {Series,makeRng,randInt,botAct,BOT_STYLES,prizesFor,prestigeFor,CONFIG,PAID_FEES}')();
const count = Number(process.argv[2] || 10000), seed = Number(process.argv[3] || 4451);
assert(Number.isSafeInteger(count) && count > 0 && Number.isSafeInteger(seed));
const round = n => Math.round(n * 1000) / 1000;
// Base payouts only. One step is a table move, not an estimate of wall time.
for (const size of [4,6]) {
  let moves = 0, paid = 0;
  const seats = Array.from({length:size}, (_,i)=>i);
  for (let run=0;run<count;run++) {
    const rng = makeRng(seed+run);
    const styles = seats.map(()=>BOT_STYLES[randInt(rng,BOT_STYLES.length)]);
    const quick = new Series('quick',seats,true);
    const d = quick.nextDeal(makeRng(Math.floor(rng.next()*4294967296)>>>0));
    while(d.phase !== 'done'){
      if(d.phase === 'reveal') d.settle();
      else { moves++; botAct(d,styles[d.players[d.actor].seat],rng); }
    }
    quick.finishDeal(d);
    const chips = prizesFor(quick.placements(),'public','quick',0,size);
    paid += seats.reduce((sum,id)=>sum+chips[id],0);
  }
  console.log('quick',size,'moves',round(moves/count),'chips/100 table moves',round(paid*100/size/moves));
}
for (const size of [6]) {
  const seats = Array.from({length:size}, (_, i) => i);
  const fees = PAID_FEES.map(fee => ({fee, wins:0, partial:0, even:0, empty:0, prestige:0, points:0, squared:0}));
  const moves = [];
  const early = [0,0], saved = [0,0];
  let deals = 0, tied = 0, checks = 0, seated = 0, active = 0;
  for (let run = 0; run < count; run++) {
    const rng = makeRng(seed + run);
    const styles = seats.map(() => BOT_STYLES[randInt(rng, BOT_STYLES.length)]);
    const series = new Series('series',seats,true);
    let turns = 0;
    while (!series.isOver()) {
      const d = series.nextDeal(makeRng(Math.floor(rng.next() * 4294967296) >>> 0));
      assert(series.dealNo <= 2);
      assert.equal(d.players.length,series.dealNo === 1 ? 6 : 4);
      assert.equal(d.minRank,series.dealNo === 1 ? 0 : 4);
      while (d.phase !== 'done') {
        assert(d.rounds <= CONFIG.maxDealRounds && turns < 100000);
        if (d.phase === 'reveal') {
          checks++;
          d.settle();
          if (series.stopIfDecided(d)) {
            const stage = series.dealNo - 1;
            early[stage]++;
            // Continue a copy to verify every locked place, including fifth vs sixth.
            const full = Object.assign(Object.create(Object.getPrototypeOf(d)), JSON.parse(JSON.stringify(d)));
            full.phase = 'open';
            const verify = makeRng(seed + run + 100000);
            while (full.phase !== 'done') {
              if (full.phase === 'reveal') full.settle();
              else {
                saved[stage]++;
                botAct(full,styles[full.players[full.actor].seat],verify);
              }
            }
            const locked = deal => deal.standings().slice(stage ? 0 : 4).map(s=>s.seat);
            assert.deepEqual(locked(d),locked(full));
          }
        }
        else {
          turns++;
          seated += series.alive.length;
          active += d.players.filter(p => !p.exit).length;
          botAct(d,styles[d.players[d.actor].seat],rng);
        }
      }
      series.finishDeal(d);
      deals++;
    }
    moves.push(turns);
    const places = series.placements();
    assert.equal(places.length,6);
    if (places.some(g=>g.length>1)) tied++;
    for (const stat of fees) {
      const chips = prizesFor(places,'public','series',stat.fee,size);
      const points = prestigeFor(places,'public',stat.fee,size);
      assert.equal(seats.reduce((s,id)=>s+chips[id],0),stat.fee*size);
      for (const id of seats) {
        const net = chips[id]-stat.fee;
        stat[net>0?'wins':net===0?'even':chips[id]?'partial':'empty']++;
        stat.squared += (net/stat.fee)**2;
        stat.prestige += points[id];
        if(points[id]) stat.points++;
      }
    }
  }
  moves.sort((a,b)=>a-b);
  const total = moves.reduce((a,b)=>a+b,0), n=count*size;
  console.log({size,count,seed,avgMoves:round(total/count),median:moves[Math.ceil(count/2)-1],
    p90:moves[Math.ceil(count*.9)-1],checks:round(checks/count),deals:round(deals/count),
    seatedMoves:round(seated/n),activeMoves:round(active/n),tiesPct:round(tied*100/count),early,saved});
  const free = prizesFor(seats.map(id=>[id]),'public','series',0,size);
  const pool = seats.reduce((sum,id)=>sum+free[id],0);
  console.log('free cup chips/100 table moves',round(pool*100*count/size/total));
  console.log('free cups to afford each entry from zero at mean payout',PAID_FEES.map(f=>Math.ceil(f*size/pool)));
  console.table(fees.map(s=>({fee:s.fee,positivePct:round(s.wins*100/n),evenPct:round(s.even*100/n),
    partialLossPct:round(s.partial*100/n),zeroPayoutPct:round(s.empty*100/n),netStdInFees:round(Math.sqrt(s.squared/n)),
    prestige:round(s.prestige/n),prestigePer100TableMoves:round(100*s.prestige/size/total),
    prestigePer100SeatedMoves:round(100*s.prestige/seated),prestigePer100ActiveMoves:round(100*s.prestige/active),scoredPct:round(100*s.points/n)})));
}
