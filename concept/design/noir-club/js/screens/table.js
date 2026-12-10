/* Game table of the noir club (sketch «Быстрая игра: загадочная пятёрка»): a pointed title plate over the
   night city, a row of portrait cards (the claimant shouts the rank in a bubble, whoever acts wears the gold
   timer ring), one petrol cloth with notched art-deco corners holding the deck, the last packet and the hand,
   and a bottom bar «chat · turn plate · own cards». The turn plate turns into the gold action button once
   cards are chosen. No rank strip and no claim text: ranks show only in the claim picker and, for a moment,
   in the burn strip when a four is collected. motion.js animates server events on top of this markup
   ([data-place], [data-hand-count], [data-minus], [data-deck-count], [data-pile-count], .backcards,
   .draw-deck, .burn-strip, .motion-status). */

// Shout of the claimant over their portrait: the rank alone, the cards on the cloth show how many.
const TABLE_SAY_WORDS=[
  ['Двойка','Двойки'],['Тройка','Тройки'],['Четвёрка','Четвёрки'],['Пятёрка','Пятёрки'],['Шестёрка','Шестёрки'],
  ['Семёрка','Семёрки'],['Восьмёрка','Восьмёрки'],['Девятка','Девятки'],['Десятка','Десятки'],
  ['Валет','Валеты'],['Дама','Дамы'],['Король','Короли'],['Туз','Тузы']];
// Quick phrases of the wide layout (concept/reactions.md).
const TABLE_QUICK_PHRASES=['Верю-верю…','Ну-ну','Проверяй, не бойся','Чистая правда!','Блефуешь!','Хорошая игра'];

function tablePlural(n,one,few,many){
  const a=n%10,b=n%100;
  return a===1&&b!==11?one:a>=2&&a<=4&&(b<12||b>14)?few:many;
}
const tableSayText=(count,rank)=>TABLE_SAY_WORDS[rank]&&count?TABLE_SAY_WORDS[rank][count===1?0:1]+'!':'';
const tableCardsWord=n=>tablePlural(n,'карта','карты','карт');

// Turn timer: shown in every open/reply phase (frozen in the static atlas, live in matches and club.html);
// core.js counts it down once a second and sets --turn-left (0..1) on every [data-turn-ring].
function tableClockShown(){
  const t=s.table;
  return s.id!=='draw'&&['open','reply'].includes(t.phase)&&!(s.format==='friends'&&s.roomTimer===0);
}
const tableTurnLimit=()=>s.format==='friends'?s.roomTimer:20;
const tableRingAttr=()=>' data-turn-ring style="--turn-left:'+Math.max(0,Math.min(1,s.time/(tableTurnLimit()||20))).toFixed(3)+'"';
// Seat portrait: an arched frame, not the round .face; the initial shows if the art is missing.
const tablePortrait=id=>'<span class="seat-portrait" data-initial="'+esc((NAMES[id]||'?')[0])+'"><img src="art/portraits/p'+id+'.webp" alt="" loading="lazy" decoding="async" onerror="this.remove()"></span>';
// Minus badge: a red disc with the count, shown only when there are minuses (motion.js toggles .has).
const tableMinusBadge=(id,n,cls)=>'<span class="'+cls+(n?' has':'')+'" aria-hidden="true"><b data-minus="'+id+'">'+n+'</b></span>';

// Opponents as portrait cards on an arc around the far side of the table: the middle seats sit higher,
// the end seats lower (--arc 0..1). One row up to six, two rows from seven on (cols come from tableHtml).
function seatsAroundTable(players,actor,last,say='',cols=players.length){
  const clock=tableClockShown();
  return players.map((p,i)=>{
    const row=Math.floor(i/cols),inRow=Math.min(cols,players.length-row*cols),c=(inRow-1)/2,arc=c?((i%cols-c)/c)**2:0;
    const out=p.exit!==Infinity,minus=p.minus.length,acting=p===actor;
    const cls='seat'+(acting?' actor':'')+(p===last?' target':'')+(out?' out':'');
    const cards=out?'<span class="seat-out">вышел</span>':'<span class="seat-cards">'+icon('cards')+'<span data-hand-count="'+p.id+'">'+p.hand.length+'</span></span>';
    const label=p.name+': '+(out?'вышел из раздачи':p.hand.length+' '+tableCardsWord(p.hand.length))+', минусы '+minus+(acting?', ходит':'')+(p===last?', последняя пачка':'');
    return '<button class="'+cls+'" style="--arc:'+arc.toFixed(3)+'" data-place="'+p.id+'" data-act="person:'+p.id+'" aria-label="'+esc(label)+'">'+
      (say&&p===last?'<span class="seat-say" aria-hidden="true">'+esc(say)+'</span>':'')+
      '<span class="seat-head">'+tablePortrait(p.id)+(acting?'<span class="turn-glow" aria-hidden="true"'+(clock?tableRingAttr():'')+'></span>':'')+tableMinusBadge(p.id,minus,'seat-minus')+'</span>'+
      '<span class="seat-plate"><b class="seat-name">'+esc(p.name)+'</b>'+cards+'</span></button>';
  }).join('');
}

// Centre of the bottom bar: whose turn with the timer, or the gold action button of this phase.
function tableTurnPlate(){
  const t=s.table,actor=t.players[t.actor],mine=actor?.id===0,n=s.selected.size;
  const clock=tableClockShown();
  const time=clock?' · <span id="clock">'+s.time+' с</span>':'';
  // Plate or gold button: the turn time is a glowing outline melting clockwise from the top middle.
  const glow='<span class="turn-glow" aria-hidden="true"'+(clock?tableRingAttr():' style="--turn-left:1"')+'></span>';
  const go=(act,label,extra='',off=false,aria='')=>'<button class="tbl-turn go'+(label.length>16?' long':'')+'" data-act="'+act+'"'+(aria?' aria-label="'+esc(aria)+'"':'')+(off?' disabled':'')+'>'+glow+'<span class="tbl-turn-text"><span>'+label+'</span>'+extra+'</span></button>';
  const plate=(text,tone,extra='')=>'<div class="tbl-turn '+tone+(text.replace(/<[^>]+>/g,'').length>18?' long':'')+'" role="status">'+glow+'<span class="tbl-turn-text">'+icon('hourglass')+'<span>'+text+'</span>'+extra+'</span></div>';
  if(s.id==='draw')return go('afterDraw',t.phase==='done'?'Итог раздачи':'Продолжить');
  if(t.phase==='done')return go('openRound','Итог раздачи');
  if(t.phase==='reveal')return go('collect','Забрать стопку и добрать');
  if(!mine){
    const step=clubMode?'':'<button class="tbl-step" data-act="bot" aria-label="Ход соперника" title="Ход соперника">'+icon('arrow')+'</button>';
    return plate('Ходит '+esc(actor.name)+time,'wait',step);
  }
  if(t.mandatory&&t.phase==='reply')return plate('Только проверка'+time,'mine');
  if(!n)return plate('Ваш ход'+time,'mine');
  const label=t.phase==='open'?'Объявить':'Перевести';
  return go('submit',label,'<b class="tbl-turn-count" aria-hidden="true">'+n+'</b>',t.phase==='open'&&s.claim===null,label+' · '+n+' '+tableCardsWord(n));
}
// Event line over the cloth: visible only while motion.js plays events (it writes the labels there).
function tableStatusText(){
  const t=s.table,actor=t.players[t.actor],mine=actor?.id===0,last=t.players[t.last];
  if(s.id==='draw')return 'Карты возвращаются игрокам';
  if(t.phase==='done')return 'Все четвёрки собраны';
  if(t.phase==='reveal'){const who=t.players[t.reveal.checker];return who?.id===0?'Вы открыли одну карту':'Открыта одна карта · '+who.name;}
  if(!mine)return t.phase==='open'?actor.name+' открывает новый круг':actor.name+' решает: проверить или перевести';
  if(t.phase==='open')return !s.selected.size?'Выберите карты в руке':s.claim===null?'Выберите номинал':'Готово — объявите ход';
  if(t.mandatory)return 'У '+last.name+' нет карт — только проверка';
  return s.selected.size?'Переведите выбранные карты':'Вытяните карту или переведите';
}
// Re-sync the turn plate and the event line after a hand selection change (hand.js calls it).
function tableSyncControls(){
  const plate=document.querySelector('.club-table .tbl-turn');if(plate)plate.outerHTML=tableTurnPlate();
  const status=document.querySelector('.club-table .motion-status');
  if(status&&(typeof motionRun==='undefined'||!motionRun))status.textContent=tableStatusText();
}

// A back of the last packet as a button: tapping it checks that card.
function tablePickBack(i,claim){
  return backCard(claim,'pick')
    .replace('<span class="back','<button data-act="pick:'+i+'" aria-label="Проверить карту '+(i+1)+'" class="back')
    .replace(/<\/span>$/,'</button>');
}
/* The last packet as a fan of claim cards around a pivot under it. Up to 13 cards make one fan (3 lie
   almost in a row); from 14 on the packet opens into two fans on the same pivot, the back one wider, so
   every rank corner stays visible and tappable even with 39 cards. Numbers are in card heights:
   rf = pivot to the card top (per row), mid = fan box centre over the pivot, tall / wide = fan box size.
   The slot turns them into pixels (--fh) to fit the free space. */
function tableFan(n){
  const rows=n>13?2:1,m=Math.ceil(n/rows),w=.71;
  const spread=m<=1?0:Math.min(140,rows>1?10+6.8*(m-1):7+5.3*(m-1));
  const rf=m<=5?3.4-(m-3)*.1:Math.max(1.75,3.2-(m-5)*.15);
  const rfs=rows>1?[rf+.58,rf]:[rf]; // the back row first
  const half=spread*Math.PI/360;
  const low=Math.min(...rfs.map(r=>Math.min(r-1,(r-1)*Math.cos(half)-w/2*Math.sin(half))));
  return {rows:rfs.map((r,i)=>({rf:r,count:i?n-m:m})),spread,mid:(rfs[0]+low)/2,tall:rfs[0]-low,wide:2*rfs[0]*Math.sin(half)+w*Math.cos(half)};
}
const tableFanVars=f=>'--mid:'+f.mid.toFixed(3)+';--tall:'+f.tall.toFixed(3)+';--wide:'+f.wide.toFixed(3);
const tableFanSlot=(a,rf,i,html,cls='')=>'<span class="fan-slot'+cls+'" style="--a:'+a.toFixed(2)+'deg;--rf:'+rf.toFixed(3)+';--i:'+i+'">'+html+'</span>';
function tablePacket(t,canCheck,f){
  const n=t.packet.length,claim=RANKS[t.rank]||'';
  const revealed=t.phase==='reveal'?t.packet.indexOf(t.reveal.card):-1;
  let html='',i=0;
  for(const row of f.rows)for(let j=0;j<row.count;j++,i++){
    const a=row.count<=1?0:-f.spread/2+j*f.spread/(row.count-1);
    if(i===revealed)html+=tableFanSlot(a,row.rf,i,'<span class="tbl-face">'+card(t.reveal.card,'',false,true)+'</span>',' revealed');
    else html+=tableFanSlot(a,row.rf,i,canCheck?tablePickBack(i,claim):backCard(claim,revealed>=0?'dim':''));
  }
  return '<div class="backcards packet fan'+(f.rows.length>1?' double':'')+(canCheck?' checking':'')+'" style="--n:'+n+'">'+html+'</div>';
}

function tableHtml(){
  const t=s.table,me=t.players.find(p=>p.id===0),actor=t.players[t.actor],last=t.players[t.last];
  const mine=actor?.id===0,drawing=s.id==='draw',revealed=t.phase==='reveal'&&!drawing,r=t.reveal;
  const open=t.phase==='open'&&!drawing;
  const selecting=mine&&!drawing&&(t.phase==='open'||(t.phase==='reply'&&!t.mandatory));
  const canCheck=mine&&t.phase==='reply'&&!drawing;
  const opp=t.players.filter(p=>p.id!==0),rows=opp.length>6?2:1,cols=rows===1?opp.length:Math.ceil(opp.length/2);
  // The opponent who made the last packet shouts its rank over their portrait.
  const say=t.phase==='reply'&&!drawing&&last&&last.id!==0&&t.packet.length?tableSayText(t.packet.length,t.rank):'';

  // Packet slot: claim picker, the fan of claim cards (with the revealed card), or settle notes.
  const prev=Math.max(0,t.pile.length-t.packet.length);
  const fan=tableFan(t.packet.length||1);
  // Earlier packets of the round lie crosswise under the fan, face down, thicker with more cards.
  const layers=prev?Math.min(8,1+Math.floor(Math.sqrt(prev-1)*1.4)):0;
  const piled=!drawing&&!revealed&&layers>0&&t.packet.length>0;
  const pile=piled?'<span class="tbl-pile" aria-hidden="true" style="--layers:'+layers+'">'+
    range(layers-1).map(l=>'<i style="--l:'+l+';--x:'+(l%2?1:-1)*.7+'px"></i>').join('')+back+'</span>':'';
  let slot;
  if(drawing)slot='<div class="backcards tbl-notes-slot"><div class="tbl-notes">'+(s.settleNotes?.length?s.settleNotes.map(x=>'<p>'+esc(x)+'</p>').join(''):'<p>Новых четвёрок в руках нет</p>')+'</div></div>';
  else if(selecting&&t.phase==='open')slot='<div class="backcards opening-slot"><div class="ranksel" role="group" aria-label="Номинал заявки">'+RANKS.map((v,i)=>'<button data-act="claim:'+i+'" '+(t.dead.includes(i)?'disabled aria-label="'+v+' · четвёрка собрана"':'')+' class="'+(s.claim===i?'active':'')+'" aria-pressed="'+(s.claim===i)+'">'+v+'</button>').join('')+'</div></div>';
  else if(t.packet.length)slot=tablePacket(t,canCheck,fan);
  else slot='<div class="backcards empty-slot"><span class="tbl-empty-spot" aria-hidden="true"></span><span class="tbl-empty-spot" aria-hidden="true"></span></div>';
  const stamp=revealed?'<div class="tbl-stamp '+(r.truth?'truth':'bluff')+'" role="status"><b>'+(r.truth?'Правда!':'Блеф!')+'</b><small>'+(last?.id===0?(r.truth?'Ваша заявка — правда':'Ваш блеф раскрыт'):esc(last?.name||'')+(r.truth?' · чистая правда':' · блеф раскрыт'))+'</small></div>':'';
  const lastCards=canCheck&&t.mandatory?'<span class="tbl-last-cards">Последние карты!</span>':'';
  const pileLabel=revealed
    ?'<span class="tbl-pile-label taker">'+(t.players[r.loser].id===0?'Стопку забираете <b>вы</b>':'Стопку забирает <b>'+esc(t.players[r.loser].name)+'</b>')+' · '+r.count+' '+tableCardsWord(r.count)+'</span>'
    :'<span class="tbl-pile-label"'+(t.pile.length?'':' hidden')+'>Стопка <b data-pile-count>'+t.pile.length+'</b></span>';
  const sparked=t.packet.length&&t.packet.length<=9&&!drawing&&!open&&!revealed;
  const sparks=sparked?'<i class="tbl-spark top" aria-hidden="true"></i><i class="tbl-spark bottom" aria-hidden="true"></i>':'';

  // Deck low at the left of the cloth: a tilted stack whose edges thicken with the cards left.
  const deckLayers=t.deck.length?Math.min(9,3+Math.ceil(t.deck.length/5)):0;
  const deck='<div class="draw-deck'+(t.deck.length?'':' empty')+'" role="img" aria-label="Колода: '+t.deck.length+' '+tableCardsWord(t.deck.length)+'"><span class="tbl-deck-stack" style="--layers:'+deckLayers+'">'+
    range(deckLayers).map(l=>'<i style="--l:'+(deckLayers-l)+'"></i>').join('')+(t.deck.length?back:'')+'</span><span class="tbl-deck-label">Колода <b data-deck-count>'+t.deck.length+'</b></span></div>';

  // Burn strip: hidden; motion.js shows it while a collected four flies into its rank.
  const burn=RANKS.map((v,i)=>'<i data-rank="'+i+'"'+(t.dead.includes(i)?' class="dead"':'')+'>'+v+'</i>').join('');

  // Bottom bar: chat · turn plate · own cards and minuses.
  const hand=me?[...me.hand].sort((a,b)=>a-b):[];
  const myTurn=mine&&!revealed&&!drawing&&t.phase!=='done';
  const meBlock=me
    ?'<div class="tbl-me'+(myTurn?' my-turn':'')+'" data-place="0" role="group" aria-label="Вы: '+hand.length+' '+tableCardsWord(hand.length)+', минусы '+me.minus.length+'">'+
      icon('cards')+'<b data-hand-count="0">'+hand.length+'</b>'+tableMinusBadge(0,me.minus.length,'tbl-me-minus')+'</div>'
    :'<div class="tbl-me watching" data-place="0" role="group" aria-label="Вы наблюдаете">'+icon('eye')+'<small>смотрю</small></div>';
  const bubble=s.reaction?'<div class="reaction-bubble" role="status">'+esc(s.reaction)+'</div>':'';

  const title=s.lesson!==null&&s.lesson!==undefined?'Учебная раздача':namesOf(s.mode)+(s.mode==='series'&&s.party>1?' · раздача '+s.party:'');
  const history=t.log.slice(-12).map((x,i,a)=>'<li'+(i===a.length-1?' class="latest"':'')+'>'+esc(x)+'</li>').join('');
  const quick=TABLE_QUICK_PHRASES.map(v=>'<button class="tbl-say" data-act="say:'+esc(v)+'">'+esc(v)+'</button>').join('');
  const clothCls=['tbl-cloth',canCheck?'checking':'',open?'opening':'',revealed?'revealing':'',drawing?'drawing':'',t.mandatory&&t.phase==='reply'?'mandatory':''].filter(Boolean).join(' ');

  const board=`<div class="motion-status" role="status">${esc(tableStatusText())}</div>
          <div class="tbl-board">
            ${deck}
            <div class="tbl-slot${sparked?' sparked':''}${piled?' piled':''}" style="${tableFanVars(fan)}">${pile}${sparks}${lastCards}${slot}${stamp}${pileLabel}</div>
          </div>`;
  const handzone=`<div class="handzone">${handMarkup(hand,selecting)}</div>`;
  const panel=`<footer class="tbl-bottom"><div class="tbl-chat-wrap"><button class="tbl-chat" data-act="go:reactions" aria-label="Реакции" title="Реакции">${icon('chat')}</button>${bubble}</div>${tableTurnPlate()}${meBlock}</footer>`;

  return `<section class="game club-table" data-opp="${opp.length}" data-opp-rows="${rows}" aria-label="Игровой стол">
    <header class="gamebar"><div class="tbl-bar-plate"><span class="tbl-bar-mark" aria-hidden="true">${icon('spade')}</span>
      <h1 class="tbl-bar-title">${title} <span>· ${seatsLabel(t.players.length)}</span></h1></div>
      <button class="tbl-menu" data-act="menu" aria-label="Меню стола" title="Меню стола">${icon('menu')}</button>
      <div class="burn-strip" aria-hidden="true">${burn}</div></header>
    <div class="gamegrid">
      <aside class="sidegame tbl-side tbl-history" aria-label="История ходов"><h2 class="tbl-side-title">История ходов</h2><ol>${history||'<li>Раздача началась</li>'}</ol>${btn('history','Вся история','ghost slim')}</aside>
      <div class="playing-area">
        <div class="tbl-opponents"><div class="seats" style="--cols:${cols}">${seatsAroundTable(opp,actor,last,say,cols)}</div></div>
        <div class="${clothCls}">
          ${board}
          ${handzone}
        </div>
        ${panel}
      </div>
      <aside class="sidegame tbl-side tbl-quick" aria-label="Быстрые реакции"><h2 class="tbl-side-title">Реакции</h2><div class="tbl-quick-list">${quick}</div>${btn('go:reactions','Все реакции','ghost slim')}</aside>
    </div></section>`;
}
