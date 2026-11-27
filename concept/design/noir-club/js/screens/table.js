/* Game table of the noir club: game bar, rank strip, opponents over the lounge, emerald felt with the
   last packet, own player panel and the hand (handMarkup from hand.js). Same states, texts and data-act
   hooks as the «Яркая настолка» atlas; motion.js animates server events on top of this markup. */

// Russian wording of a claim: «Три короля», «Одна дама», «12 тузов».
const TABLE_RANK_WORDS=[
  ['двойка','двойки','двоек',1],['тройка','тройки','троек',1],['четвёрка','четвёрки','четвёрок',1],
  ['пятёрка','пятёрки','пятёрок',1],['шестёрка','шестёрки','шестёрок',1],['семёрка','семёрки','семёрок',1],
  ['восьмёрка','восьмёрки','восьмёрок',1],['девятка','девятки','девяток',1],['десятка','десятки','десяток',1],
  ['валет','валета','валетов',0],['дама','дамы','дам',1],['король','короля','королей',0],['туз','туза','тузов',0]];
const TABLE_COUNT_WORDS=['','один','два','три','четыре','пять','шесть','семь','восемь','девять','десять','одиннадцать','двенадцать'];
// Quick phrases of the wide layout (concept/reactions.md).
const TABLE_QUICK_PHRASES=['Верю-верю…','Ну-ну','Проверяй, не бойся','Чистая правда!','Блефуешь!','Хорошая игра'];

function tablePlural(n,one,few,many){
  const a=n%10,b=n%100;
  return a===1&&b!==11?one:a>=2&&a<=4&&(b<12||b>14)?few:many;
}
function tableClaimText(count,rank){
  const w=TABLE_RANK_WORDS[rank];
  if(!w||!count)return '';
  let word=count<=12?TABLE_COUNT_WORDS[count]:String(count);
  if(w[3]&&count===1)word='одна';
  if(w[3]&&count===2)word='две';
  const text=word+' '+tablePlural(count,w[0],w[1],w[2]);
  return text[0].toUpperCase()+text.slice(1);
}
const tableCardsWord=n=>tablePlural(n,'карта','карты','карт');

// Seat anchors for 1–9 opponents: [x %, y 0..1 (0 = highest), back row]. One shallow arc up to five
// opponents (middle higher); from six on two staggered arcs, the back one in the gaps of the front one.
function tableSeatXY(n){
  if(n<=5){
    const xs={1:[50],2:[30,70],3:[17,50,83],4:[12,37.5,62.5,88],5:[11,30.5,50,69.5,89]}[n]||[50];
    const depth=n<=2?.3:n===3?.8:1;
    return xs.map((x,i)=>[x,n===1?0:Math.pow(Math.abs(2*i/(n-1)-1),1.6)*depth,false]);
  }
  // Six: two side pairs in front, the middle pair raised behind them.
  if(n===6)return [[9,1,false],[26,.7,false],[39.5,.02,true],[60.5,.02,true],[74,.7,false],[91,1,false]];
  // Eight: the centre slot stays free so the middle pair never collides.
  const slots=n%2?n:n+1,edge=7,step=(100-2*edge)/(slots-1);
  const xs=range(slots).map(k=>edge+k*step).filter((x,k)=>n%2||k!==(slots-1)/2);
  return xs.map((x,i)=>{
    const back=Math.min(i,n-1-i)%2===1,arc=Math.pow(Math.abs((x-edge)/(100-2*edge)*2-1),1.5);
    return [x,(back?0:.6)+arc*.4,back];
  });
}
// Live timer ring belongs to whoever acts while the clock runs (core.js updates the first [data-turn-ring]).
function tableClockRunning(){
  const t=s.table;
  return s.timed&&s.id!=='draw'&&['open','reply'].includes(t.phase)&&!(s.format==='friends'&&s.roomTimer===0);
}
const tableRingAttr=()=>' data-turn-ring style="--turn-left:'+Math.max(0,Math.min(1,s.time/20)).toFixed(3)+'"';

function seatsAroundTable(players,actor,last){
  const pos=tableSeatXY(players.length),clock=tableClockRunning();
  return players.map((p,i)=>{
    const [x,y,backRow]=pos[i]||[50,0,false],out=p.exit!==Infinity,minus=p.minus.length;
    const cls='seat'+(p===actor?' actor':'')+(p===last?' target':'')+(out?' out':'')+(backRow?' back-row':' front-row');
    const cards=out?'<span class="seat-out">вышел</span>':'<span class="seat-cards"><i class="tbl-mini-back" aria-hidden="true"></i><span data-hand-count="'+p.id+'">'+p.hand.length+'</span></span>';
    const label=p.name+': '+(out?'вышел из раздачи':p.hand.length+' '+tableCardsWord(p.hand.length))+', минусы '+minus+(p===actor?', ходит':'')+(p===last?', последняя пачка':'');
    return '<button class="'+cls+'" style="--x:'+x.toFixed(2)+';--y:'+y.toFixed(3)+'" data-place="'+p.id+'" data-act="person:'+p.id+'" aria-label="'+esc(label)+'">'+
      '<span class="seat-ring"'+(p===actor&&clock?tableRingAttr():'')+'>'+face(p.id)+'</span>'+
      '<b class="seat-name">'+esc(p.name)+'</b>'+
      '<span class="seat-stats">'+cards+'<i class="seat-sep" aria-hidden="true"></i><span class="seat-minus'+(minus?' has':'')+'">'+icon('minus')+'<span data-minus="'+p.id+'">'+minus+'</span></span></span></button>';
  }).join('');
}

function controls(){
  const t=s.table,actor=t.players[t.actor],me=actor?.id===0,n=s.selected.size;
  if(s.id==='draw')return btn('afterDraw',t.phase==='done'?'Итог раздачи':'Продолжить','gold tbl-act');
  if(t.phase==='done')return btn('openRound','Итог раздачи','gold tbl-act');
  if(t.phase==='reveal')return btn('collect','Забрать стопку и добрать','gold tbl-act long');
  if(!me)return clubMode?'':btn('bot','Ход соперника →','ghost slim tbl-act tbl-bot');
  if(t.mandatory&&t.phase==='reply')return '<span class="tbl-only-check">Только проверка</span>';
  const label=t.phase==='open'?'Объявить':'Перевести';
  const off=!n||(t.phase==='open'&&s.claim===null);
  return '<button class="btn gold tbl-act transfer-pill" data-act="submit" aria-label="'+label+(n?' · '+n+' '+tableCardsWord(n):'')+'" '+(off?'disabled':'')+'><span>'+label+'</span>'+(n?'<b class="transfer-count" aria-hidden="true">'+n+'</b>':'')+'</button>';
}
// Instruction line above the claim; motion.js writes event labels into the same element.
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
// Re-sync the action button and the instruction after a hand selection change (hand.js may call it).
function tableSyncControls(){
  const foot=document.querySelector('.club-table .gamefoot');if(foot)foot.innerHTML=controls();
  const status=document.querySelector('.club-table .motion-status');
  if(status&&(typeof motionRun==='undefined'||!motionRun))status.textContent=tableStatusText();
}

// A back of the last packet as a button: tapping it checks that card.
function tablePickBack(i,claim,many){
  return backCard(claim,'pick',many?'<i class="pick-no" aria-hidden="true">'+(i+1)+'</i>':'')
    .replace('<span class="back','<button data-act="pick:'+i+'" aria-label="Проверить карту '+(i+1)+'" class="back')
    .replace(/<\/span>$/,'</button>');
}
function tablePacket(t,canCheck){
  const n=t.packet.length,claim=RANKS[t.rank]||'',many=n>7;
  const rows=n<=9?1:n<=20?2:3,cols=Math.ceil(n/rows);
  const revealed=t.phase==='reveal'?t.packet.indexOf(t.reveal.card):-1;
  const items=range(n).map(i=>{
    if(i===revealed)return '<span class="tbl-face">'+card(t.reveal.card,'',false,true)+'</span>';
    if(canCheck)return tablePickBack(i,claim,many);
    return backCard(claim,revealed>=0?'dim':'',many?'<i class="pick-no" aria-hidden="true">'+(i+1)+'</i>':'');
  }).join('');
  return '<div class="backcards packet rows-'+rows+(cols===1?' single':'')+(canCheck?' checking':'')+'" style="--n:'+n+';--cols:'+cols+';--cols1:'+Math.max(1,cols-1)+'">'+items+'</div>';
}

function tableHtml(){
  const t=s.table,me=t.players.find(p=>p.id===0),actor=t.players[t.actor],last=t.players[t.last];
  const mine=actor?.id===0,drawing=s.id==='draw',revealed=t.phase==='reveal'&&!drawing,r=t.reveal;
  const open=t.phase==='open'&&!drawing,done=t.phase==='done';
  const selecting=mine&&!drawing&&(t.phase==='open'||(t.phase==='reply'&&!t.mandatory));
  const canCheck=mine&&t.phase==='reply'&&!drawing;
  const opp=t.players.filter(p=>p.id!==0),rows=opp.length>5?2:1;
  const clock=tableClockRunning();
  const timer=clock?' · <span id="clock">'+s.time+' с</span>':'';

  // Turn ribbon and the claim lines.
  const checker=revealed?t.players[r.checker]:null;
  const ribbon=drawing?'Добор карт':done?'Раздача окончена':revealed?(checker.id===0?'Ваша проверка':'Проверяет '+esc(checker.name)):mine?'Ваш ход'+timer:'Ходит '+esc(actor.name)+timer;
  const ribbonTone=drawing||done?'calm':revealed?'calm':mine?'mine':'wait';
  const claimant=revealed?(last?.id===0?'Ваша заявка':esc(last.name)):open?(mine?'Вы':esc(actor.name)):t.phase==='reply'&&!drawing&&last?(last.id===0?'Ваша заявка':esc(last.name)):'&nbsp;';
  const statement=drawing?'Добор завершён':done?'Раздача окончена':open?'Новый круг':tableClaimText(t.packet.length,revealed?r.rank:t.rank);

  // Packet slot: claim picker, packet backs, revealed card or settle notes.
  let slot;
  if(drawing)slot='<div class="backcards tbl-notes-slot"><div class="tbl-notes">'+(s.settleNotes?.length?s.settleNotes.map(x=>'<p>'+esc(x)+'</p>').join(''):'<p>Новых четвёрок в руках нет</p>')+'</div></div>';
  else if(selecting&&t.phase==='open')slot='<div class="backcards opening-slot"><div class="ranksel" role="group" aria-label="Номинал заявки">'+RANKS.map((v,i)=>'<button data-act="claim:'+i+'" '+(t.dead.includes(i)?'disabled aria-label="'+v+' · выбыл"':'')+' class="'+(s.claim===i?'active':'')+'" aria-pressed="'+(s.claim===i)+'">'+v+'</button>').join('')+'</div></div>';
  else if(t.packet.length)slot=tablePacket(t,canCheck);
  else slot='<div class="backcards empty-slot"><span class="tbl-empty-spot" aria-hidden="true"></span><span class="tbl-empty-spot" aria-hidden="true"></span></div>';
  const prev=Math.max(0,t.pile.length-t.packet.length);
  const pile=!drawing&&prev?'<span class="tbl-pile" aria-hidden="true" style="--layers:'+Math.min(14,Math.ceil(prev/2))+'"></span>':'';
  const stamp=revealed?'<div class="tbl-stamp '+(r.truth?'truth':'bluff')+'" role="status"><b>'+(r.truth?'Правда!':'Блеф!')+'</b><small>'+(last?.id===0?(r.truth?'Ваша заявка — правда':'Ваш блеф раскрыт'):esc(last?.name||'')+(r.truth?' · чистая правда':' · блеф раскрыт'))+'</small></div>':'';
  const lastCards=canCheck&&t.mandatory?'<span class="tbl-last-cards">Последние карты!</span>':'';
  const pileline=revealed?(t.players[r.loser].id===0?'Стопку забираете <b>вы</b>':'Стопку забирает <b>'+esc(t.players[r.loser].name)+'</b>')+' · '+r.count+' '+tableCardsWord(r.count):'В стопке <b data-pile-count>'+t.pile.length+'</b>';

  // Deck at the left of the felt: thicker with more cards.
  const deckLayers=Math.min(6,Math.ceil(t.deck.length/8));
  const deck='<div class="draw-deck'+(t.deck.length?'':' empty')+'" role="img" aria-label="Колода: '+t.deck.length+' '+tableCardsWord(t.deck.length)+'"><span class="tbl-deck-stack" style="--layers:'+deckLayers+'">'+(t.deck.length?back:'')+'</span><span class="tbl-deck-label">Колода <b data-deck-count>'+t.deck.length+'</b></span></div>';

  const ranks=RANKS.map((v,i)=>{
    const dead=t.dead.includes(i),claimed=!dead&&t.rank===i&&!drawing;
    return '<button data-act="rankinfo:'+i+'" class="'+(dead?'retired':claimed?'claim':'')+'" aria-label="'+v+(dead?' · четвёрка собрана':claimed?' · заявлен':'')+'">'+v+'</button>';
  }).join('');

  // Own player panel above the hand.
  const hand=me?[...me.hand].sort((a,b)=>a-b):[];
  const myTurn=mine&&!revealed&&!drawing&&!done;
  const meBlock=me
    ?'<div class="tbl-me'+(myTurn?' my-turn':'')+'" data-place="0"><span class="tbl-me-ring"'+(myTurn&&clock?tableRingAttr():'')+'>'+face(0)+'</span>'+
      '<span class="tbl-me-text"><strong class="tbl-me-name">Вы · <b data-hand-count="0">'+hand.length+'</b> '+tableCardsWord(hand.length)+'</strong>'+
      '<span class="tbl-me-minus'+(me.minus.length?' has':'')+'">Минусы <b data-minus="0">'+me.minus.length+'</b></span></span></div>'
    :'<div class="tbl-me watching" data-place="0"><span class="tbl-me-ring">'+face(0)+'</span><span class="tbl-me-text"><strong class="tbl-me-name">Вы наблюдаете</strong></span></div>';
  const bubble=s.reaction?'<div class="reaction-bubble" role="status">'+esc(s.reaction)+'</div>':'';

  const title=s.lesson!==null&&s.lesson!==undefined?'Учебная раздача':namesOf(s.mode)+(s.mode==='series'&&s.party>1?' · раздача '+s.party:'');
  const history=t.log.slice(-12).map((x,i,a)=>'<li'+(i===a.length-1?' class="latest"':'')+'>'+esc(x)+'</li>').join('');
  const quick=TABLE_QUICK_PHRASES.map(v=>'<button class="tbl-say" data-act="say:'+esc(v)+'">'+esc(v)+'</button>').join('');
  const feltCls=['felt',canCheck?'checking':'',open?'opening':'',revealed?'revealing':'',drawing?'drawing':'',t.mandatory&&t.phase==='reply'?'mandatory':''].filter(Boolean).join(' ');

  return `<section class="game club-table" data-opp="${opp.length}" data-opp-rows="${rows}" aria-label="Игровой стол">
    <header class="gamebar"><span class="logo-fan tbl-bar-icon" aria-hidden="true"><i></i><i></i><i>${icon('spade')}</i></span>
      <h1 class="tbl-bar-title">${title} <span>· ${seatsLabel(t.players.length)}</span></h1>
      <button class="tbl-menu" data-act="menu" aria-label="Меню стола" title="Меню стола">${icon('menu')}</button></header>
    <div class="gamegrid">
      <aside class="sidegame tbl-side tbl-history" aria-label="История ходов"><h2 class="tbl-side-title">История ходов</h2><ol>${history||'<li>Раздача началась</li>'}</ol>${btn('history','Вся история','ghost slim')}</aside>
      <div class="playing-area">
        <div class="rankstrip" role="group" aria-label="Номиналы">${ranks}</div>
        <div class="tbl-opponents"><div class="seats">${seatsAroundTable(opp,actor,last)}</div></div>
        <div class="${feltCls}">
          <div class="motion-status" role="status">${esc(tableStatusText())}</div>
          <div class="tbl-ribbon ${ribbonTone}"><span class="tbl-ribbon-band">${ribbon}</span></div>
          <div class="tbl-claimant${claimant==='&nbsp;'?' empty':''}">${claimant}</div>
          <div class="claimtext">${statement}</div>
          <div class="tbl-slot">${lastCards}${slot}${pile}${stamp}</div>
          <div class="pileline"><span>${pileline}</span></div>
          <div class="gamefoot table-action">${controls()}</div>
          ${deck}
        </div>
        <div class="handzone"><div class="handhead">${meBlock}<i class="tbl-me-sep" aria-hidden="true"></i><button class="tbl-chat" data-act="go:reactions" aria-label="Реакции" title="Реакции">${icon('chat')}</button>${bubble}</div>
          ${handMarkup(hand,selecting)}</div>
      </div>
      <aside class="sidegame tbl-side tbl-quick" aria-label="Быстрые реакции"><h2 class="tbl-side-title">Реакции</h2><div class="tbl-quick-list">${quick}</div>${btn('go:reactions','Все реакции','ghost slim')}</aside>
    </div></section>`;
}
