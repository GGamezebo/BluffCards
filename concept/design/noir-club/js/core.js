/* Prototype state, routing and actions. Same flow as the «Яркая настолка» atlas; markup lives in
   js/screens/*.js (SCREENS registry, tableHtml, handMarkup) and the atlas chrome in atlas-shell.js. */
const clubMode=new URLSearchParams(location.search).has('club');
document.body.classList.toggle('club-mode',clubMode);

// Balance numbers of the first release (concept/economy.md); the real ones come from the server.
const PRO_FEES=[100,500,2500,10000,50000];
const PRIZES={quick:{4:[30,15,5,5],6:[40,20,10,5,5,5]},series:{4:[120,60,20,10],6:[180,90,45,15,15,15]}};
const BANK_SHARE={4:[.7,.3],6:[.55,.3,.15]};
const LEAGUE_POINTS={quick:[12,4,-4,-8,-8,-8],series:[30,15,5,-5,-10,-15]};
const namesOf = mode => mode==='quick'?'Одна партия':'На вылет';
const seatsLabel = n => n+' '+(n%10===1&&n%100!==11?'игрок':n%10>=2&&n%10<=4&&(n%100<12||n%100>14)?'игрока':'игроков');

/* Screen registry. Each js/screens/*.js file registers its screens:
   SCREENS[id] = {
     render: () => html,          // body of the screen (required)
     footer: () => html,          // optional sticky actions above the dock
     title: 'Турниры',            // optional, default VIEWS[id].title
     header: 'logo' | 'title' | 'none', // optional, default 'logo' for home/welcome/loading
     dock: true | false,          // optional, default DOCK_SCREENS
     back: 'go:home' | 'resume' | '' // optional, default from BACK_TO
   }
   Table views (TABLE_VIEWS) are drawn whole by tableHtml() from screens/table.js. */
const SCREENS={};
// Extra actions a screen file may add: ACTIONS.name = (arg, n, arg2) => true to repaint the screen.
const ACTIONS={};
const DOCK_SCREENS=['home','welcome','tournaments','friends','join','leaders','account'];
const TABLE_VIEWS=['table','declare','transfer','check','reveal','draw'];
const tableViews=TABLE_VIEWS;
const ALIASES={pro:'tournaments'};

const s={view:'screens',id:'home',wide:false,filter:'',balance:1015,mode:'quick',format:'match',fee:0,paid:false,seats:4,proSeats:6,
  roomSize:4,roomHumans:1,roomTimer:20,roomMode:'quick',invited:new Set(),company:'Пятничные',companies:['Пятничные','Работа'],roomCode:'BLF042',
  socialTab:'friends',scope:'all',
  settings:{sound:true,music:true,vibrate:true,mute:false,lang:'RU'},provider:'Гость',muted:new Set(),blocked:new Set(),
  lesson:null,series:[],party:1,table:Table.scene(),selected:new Set(),claim:null,roundResult:null,
  ledger:[],respect:new Set(),target:3,reactTab:'phrase',sent:[],reaction:null,roomBot:0,
  time:20,timed:false,skips:0,searchTime:0,txn:false,entryPaid:0};

/* Guest identity and an optional verified platform session (BluffCardsPlatform.restoreSession). */
const identityKey='bluffcards.release1.identity';
let identity;
try{identity=JSON.parse(localStorage.getItem(identityKey)||'null');}catch{}
if(!identity?.id)identity={id:crypto.randomUUID?.()||Math.random().toString(36).slice(2),provider:'Гость',visited:false};
function persistIdentity(){try{localStorage.setItem(identityKey,JSON.stringify(identity));}catch{}}
persistIdentity();
function markFirstVisit(){identity.visited=true;persistIdentity();}
function saveIdentity(){identity.provider=s.provider;persistIdentity();}
function clearIdentity(){try{localStorage.removeItem(identityKey);}catch{}}
async function restorePlatformProfile(){
  const bridge=window.BluffCardsPlatform;
  if(typeof bridge?.restoreSession!=='function')return;
  const guestId=identity.id;
  try{
    const session=await bridge.restoreSession({guestId,interactive:false});
    if(identity.id!==guestId || !session?.playerId || !session.provider)return;
    identity.id=String(session.playerId);s.provider=String(session.provider);saveIdentity();
    if(s.id==='account'&&s.view==='screens')refreshScreen();
  }catch{/* The guest can enter the lobby while the platform is unavailable. */}
}

function toast(message){$('#toast').textContent=message;$('#toast').classList.add('show');clearTimeout(toast.timer);toast.timer=setTimeout(()=>{$('#toast').textContent='';$('#toast').classList.remove('show');},2700);}
function modal(title,content){$('#modalContent').innerHTML='<h2>'+title+'</h2>'+content;if(!$('#modal').open)$('#modal').showModal();}
function closeModal(){if($('#modal').open)$('#modal').close();}
function money(delta,why){s.balance+=delta;s.ledger.unshift([why,delta]);}

/* Application frame shared by every non-table screen: appbar, scrolling body, sticky actions, dock. */
const BACK_TO={tournaments:'home',friends:'home',leaders:'home',account:'home',join:'friends',room:'friends',invite:'room',queue:'friends'};
function backAction(id){
  if(['player','reactions','away','offline','leave'].includes(id))return 'resume';
  if(id==='search')return s.paid||s.mode==='series'?'go:tournaments':'go:home';
  return BACK_TO[id]?'go:'+BACK_TO[id]:'';
}
function appShell(id){
  const view=VIEWS[id],sc=SCREENS[id]||{};
  const header=sc.header||(['home','welcome','loading'].includes(id)?'logo':'title');
  const dock=sc.dock??DOCK_SCREENS.includes(id);
  const back=sc.back??backAction(id);
  const title=sc.title||view.title;
  const current=id==='welcome'||id==='tournaments'?'home':id==='join'?'friends':id;
  const lobby=['home','welcome'].includes(id);
  const lead=header==='logo'
    ?'<button class="app-logo" data-act="go:home" aria-label="BluffCards, главная">'+brandLogo+'</button>'
    :(back?'<button class="app-back" data-act="'+back+'" aria-label="Назад">'+icon('back')+'</button>':'<span class="app-back-gap"></span>')+'<h1 class="app-title">'+title+'</h1>';
  const tools='<div class="app-tools">'+(id!=='loading'?coins(s.balance,'pill'):'')+
    (lobby?'<button class="app-help" data-act="tutorial" aria-label="Как играть" title="Как играть">?</button>':'')+
    (dock?'<button class="app-account" data-act="go:account" aria-label="Аккаунт" title="Аккаунт" '+(id==='account'?'aria-current="page"':'')+'>'+icon('account')+'</button>':'')+'</div>';
  const nav=dock?'<nav class="dock" aria-label="Основная навигация">'+[['home','Главная'],['friends','Друзья'],['leaders','Лидеры']].map(([dest,label])=>'<button data-act="go:'+dest+'" '+(current===dest?'aria-current="page"':'')+'>'+icon(dest)+'<span>'+label+'</span></button>').join('')+'</nav>':'';
  const body=sc.render?sc.render():'<p class="notice">Экран «'+esc(title)+'» ещё не нарисован.</p>';
  const footer=sc.footer?'<footer class="app-actions">'+sc.footer()+'</footer>':'';
  const bar=header==='none'?'':'<header class="appbar">'+lead+tools+'</header>';
  return '<article class="application screen-'+id+' header-'+header+'" data-room="'+view.group+'">'+bar+'<div class="appbody">'+body+'</div>'+footer+nav+'</article>';
}

/* Match simulation glue (unchanged rules from the old atlas). */
function newState(t){
  s.table=t;s.selected.clear();s.claim=null;s.time=s.format==='friends'?s.roomTimer:20;s.skips=0;s.reaction=null;s.settleNotes=[];s.roundResult=null;
}
function resetRun(){
  s.party=1;s.series=[];s.respect.clear();s.txn=false;s.earned=0;s.entryPaid=0;s.lesson=null;s.timed=false;
}
function sample(kind='reply',count=4){
  resetRun();s.mode='quick';s.format=count===4||count===6?'match':'friends';s.paid=false;s.fee=0;if([4,6].includes(count))s.seats=count;
  newState(Table.scene(kind,count));
}
function finishDeal(){
  const t=s.table;
  let n=0;
  while(t.phase!=='done' && n++<20000){if(t.phase==='reveal')t.settle();else t.botTurn();}
  if(t.phase!=='done')throw Error('Раздача не завершилась');
  recordRound();
}
function recordRound(){
  if(s.roundResult)return;
  const t=s.table,sorted=t.standings(),worst=sorted.at(-1).minus.length;
  const out=sorted.filter(p=>p.minus.length===worst).map(p=>p.id);
  s.roundResult={sorted,out,alive:sorted.filter(p=>!out.includes(p.id)).map(p=>p.id)};
  if(s.mode==='series')s.series.unshift(out);
}
function placements(){
  const r=s.roundResult;
  if(!r)return [];
  return s.mode==='quick'?r.sorted.map(p=>[p.id]):[r.alive,...s.series].filter(a=>a.length);
}
function resultReward(){
  let start=0;
  for(const ids of placements()){
    if(ids.includes(0)){
      if(s.format!=='match')return {coins:0,pts:0,place:start+1};
      const seats=s.seats===6?6:4;
      const free=PRIZES[s.mode]?.[seats]||[],share=BANK_SHARE[seats],pts=LEAGUE_POINTS[s.mode]||[];
      const positions=range(ids.length).map(i=>start+i);
      const pool=positions.reduce((sum,i)=>sum+(s.entryPaid?Math.round(s.entryPaid*seats*(share[i]||0)):free[i]||0),0);
      const coinsWon=Math.floor(pool/ids.length)+(ids.indexOf(0)<pool%ids.length?1:0);
      return {coins:coinsWon,pts:Math.round(positions.reduce((sum,i)=>sum+(pts[i]||0),0)/ids.length),place:start+1};
    }
    start+=ids.length;
  }
  return {coins:0,pts:0,place:0};
}
function payResult(){
  if(s.txn || !s.roundResult)return;
  s.txn=true;const reward=resultReward();s.earned=reward.coins;
  if(s.earned)money(s.earned,'Награда за стол');
}
function nextDeal(){
  const ids=s.table.players.map(p=>p.id).filter(id=>s.roundResult.alive.includes(id));
  const ordered=s.table.players.map(p=>p.id);
  let n=s.table.first;do{n=(n+1)%ordered.length;}while(!ids.includes(ordered[n]));
  s.party++;newState(new Table(ids,ids.indexOf(ordered[n])));go('table');
}
function demoResult(){
  sample('end');s.table.check(0);s.table.settle();recordRound();
}
function prep(id){
  // Direct links open a reproducer; in-game buttons preserve the current match.
  if(TABLE_VIEWS.includes(id)){
    sample(id==='declare'?'deal':'reply',6);
    if(id==='reveal'||id==='draw'){s.table.check(1);if(id==='draw')settle();}
  }
  if(id==='round'||id==='final')demoResult();
  if(id==='search'){resetRun();s.format='match';s.searchTime=0;s.searchStarted=Date.now();}
  if(id==='room')s.format='friends';
  if(id==='watch'){
    sample('end',4);const players=s.table.players;
    [players[0].id,players[1].id]=[players[1].id,players[0].id];
    players.forEach(p=>p.name=NAMES[p.id]);
  }
  if(id==='eliminated'){
    sample('end',4);s.mode='series';s.format='friends';
    const players=s.table.players;
    players[0].minus.push(players[1].minus.pop(),players[2].minus.pop());
    s.table.check(0);s.table.settle();recordRound();
  }
}
function go(id,preview=false,write=true){
  if(typeof cancelTableMotion==='function')cancelTableMotion();
  id=ALIASES[id]||id;
  if(id==='large'){
    sample('large',6);
    const previewRanks=Number(new URLSearchParams(location.search).get('handRanks'));
    if(previewRanks>=1&&previewRanks<=13){
      const me=s.table.players.find(p=>p.id===0);
      me.hand=me.hand.filter(c=>rankOf(c)<previewRanks);
    }
    id='table';preview=false;
  }
  if(typeof MAP_DIALOGS!=='undefined'&&Object.hasOwn(MAP_DIALOGS,id)){
    const dialog=MAP_DIALOGS[id];
    go(dialog.host,true,false);
    if(write && location.hash!=='#'+id)history.pushState(null,'','#'+id);
    if(dialog.action)act(dialog.action);else dialog.open();
    return;
  }
  if(!Object.hasOwn(VIEWS,id) && !['map','style'].includes(id))id='home';
  closeModal();$('#catalog')?.classList.remove('open');
  if(preview)prep(id);
  if(id==='map'||id==='style'){s.view=id;}else{s.view='screens';s.id=id;}
  if(write && location.hash!=='#'+id)history.pushState(null,'','#'+id);
  render();
  if(s.view==='screens')$('#screen')?.classList.add('enter-room');
  window.scrollTo(0,0);
}
function render(){
  if(clubMode && s.view==='screens'){
    $('#main').innerHTML='<div class="club-stage"><div class="screen" id="screen"></div></div>';
    refreshScreen();return;
  }
  ATLAS.render();
}
function settle(){
  const n=s.table.log.length;
  s.table.settle();s.settleNotes=s.table.log.slice(n);s.selected.clear();s.claim=null;
  if(s.table.phase==='done')recordRound();
}
function refreshScreen(){
  const el=$('#screen');if(!el)return;
  cancelTableMotion();
  el.dataset.screen=s.id;
  el.innerHTML=TABLE_VIEWS.includes(s.id)?tableHtml():appShell(s.id);
  if(!startTableMotion())scheduleClubOpponent();
}
let opponentTimer;
function scheduleClubOpponent(){
  clearTimeout(opponentTimer);
  const t=s.table;
  if(!clubMode || s.view!=='screens'||!TABLE_VIEWS.includes(s.id)||s.id==='draw'||
     !['open','reply'].includes(t.phase)||t.players[t.actor].id===0)return;
  opponentTimer=setTimeout(()=>{
    if(t!==s.table || s.view!=='screens'||!TABLE_VIEWS.includes(s.id)||s.id==='draw')return;
    if(document.hidden||$('#modal').open){scheduleClubOpponent();return;}
    bot();
  },1200);
}
function resume(){const p=s.table.phase;go(p==='done'?'round':p==='reveal'?'reveal':'table');}
function resetClock(){s.time=s.format==='friends'?s.roomTimer:20;}
function startTutorial(){
  resetRun();s.format='training';s.mode='quick';s.lesson=0;newState(Table.scene('reply',4));go('check');
}
function completeLesson(){s.lesson=null;showLessonResult();}
function showLessonResult(){
  modal('Миссия пройдена','<p>Вы открыли одну карту из пачки и узнали, кто заберёт стопку. Так проходит каждая проверка.</p>'+btn('go:home','В клуб','gold wide'));
}
function scenario(k){
  if(!k)return;
  if(k==='series'){sample('end',2);s.mode='series';s.format='match';s.party=5;s.series=[[2],[3],[4],[5]];s.table.check(0);s.table.settle();recordRound();go('round');return;}
  sample(['six','ten','miss','disconnect','four'].includes(k)?'reply':k,k==='six'?6:k==='ten'?10:k==='four'?4:k==='large'?6:6);
  if(k==='six'){s.format='match';s.mode='series';}
  go(k==='miss'?'away':k==='disconnect'?'offline':k==='deal'?'declare':k==='large'?'large':'table');
}
function enterQueue(mode,fee=0,seats=s.seats){
  if(![4,6].includes(seats))return;
  if(fee && (!PRO_FEES.includes(fee)||s.balance<fee||mode!=='series'))return;
  markFirstVisit();s.mode=mode;s.fee=fee;s.paid=fee>0;s.seats=seats;s.searchStarted=Date.now();s.searchTime=0;
  go('search');
}
function startMatch(){
  if(s.id!=='search')return;
  const fee=s.paid?s.fee:0;
  if(fee && (s.balance<fee||s.mode!=='series')){go('tournaments');return;}
  resetRun();s.format='match';s.timed=true;s.entryPaid=fee;
  if(fee)money(-fee,'Взнос за турнир');
  const n=s.seats;newState(new Table(range(n),Math.floor(Math.random()*n)));go('table');
}
function bot(auto=false){
  const t=s.table;
  if(!['open','reply'].includes(t.phase)||(!auto&&t.players[t.actor].id===0))return;
  const wasLessonCheck=s.lesson===0 && t.phase==='reply';
  if(wasLessonCheck)t.check(0);else t.botTurn();
  resetClock();s.selected.clear();s.claim=null;resume();
}
function sendReaction(msg){
  if(s.settings.mute){toast('Реакции заглушены в настройках');return;}
  const now=Date.now();s.sent=s.sent.filter(n=>now-n<10000);
  if(now-(s.sent.at(-1)||0)<3000||s.sent.length>=3){toast('Небольшая пауза между реакциями');return;}
  s.sent.push(now);
  s.reaction=s.id==='reactions'&&s.reactTab==='throw'?msg+' → '+NAMES[s.target]:msg;
  resume();clearTimeout(sendReaction.timer);sendReaction.timer=setTimeout(()=>{s.reaction=null;$('.reaction-bubble')?.remove();},2000);
}
function tableMenu(){
  const item=(act,ico,label)=>'<button class="menu-item" data-act="'+act+'">'+icon(ico)+'<span>'+label+'</span></button>';
  if(clubMode){modal('Стол','<div class="menu-list">'+item('history','history','История ходов')+item('go:reactions','smile','Реакции')+item('go:leave','door','Покинуть стол')+'</div>');return;}
  modal('Меню стола','<div class="menu-list">'+item('go:reactions','smile','Реакции')+item('history','history','История ходов')+item('timeout','timer','Показать пропуск хода')+item('go:offline','wifi','Показать потерю связи')+item('fastEnd','bot','Доиграть раздачу ботами')+item('go:leave','door','Покинуть стол')+'</div>');
}
function timeout(){
  const t=s.table;
  if(!['open','reply'].includes(t.phase)){toast('Проверка уже завершена');return;}
  const mine=t.players[t.actor].id===0;if(mine)s.skips++;
  bot(true);
  if(mine&&s.skips>=2)go('away');else if(mine)toast('Пропуск хода · за вас сыграл бот');
}
function showInviteLink(){
  modal('Ссылка комнаты','<input class="input" readonly value="'+esc(location.href.split('#')[0]+'#join')+'">');
}
function act(raw){
  const [key,arg,arg2]=raw.split(':'),n=Number(arg),t=s.table;
  if(Object.hasOwn(ACTIONS,key)){if(ACTIONS[key](arg,n,arg2))refreshScreen();return;}
  switch(key){
    case 'queue':enterQueue(arg,0,Number(arg2)||s.seats);return;
    case 'queueFree':enterQueue(arg,0,Number(arg2)||s.seats);return;
    case 'proSeats':s.proSeats=n===4?4:6;break;
    case 'paidSeat':if(PRO_FEES.includes(n)&&s.balance>=n)modal('Клуб профи',line('Стол',seatsLabel(s.proSeats)+' · на вылет')+line('Взнос',coins(n))+line('Банк стола',coins(n*s.proSeats))+'<p class="mini">Взнос списывается при посадке. При отмене поиска фишки остаются у вас.</p>'+btn('confirmSeat:'+n,'Войти за '+coins(n),'gold wide'));return;
    case 'confirmSeat':enterQueue('series',n,s.proSeats);return;
    case 'tutorial':markFirstVisit();startTutorial();return;
    case 'catalog':$('#catalog')?.classList.toggle('open');return;
    case 'go':if(s.id==='welcome'&&arg==='home')markFirstVisit();if(arg==='check')s.selected.clear();go(arg);return;
    case 'size':s.wide=arg==='desktop';render();return;
    case 'select':if(s.selected.has(n))s.selected.delete(n);else s.selected.add(n);updateHandSelection();return;
    case 'clearHand':s.selected.clear();updateHandSelection();return;
    case 'claim':s.claim=n;break;
    case 'submit':
      if(t.play([...s.selected],s.claim)){s.selected.clear();s.claim=null;s.skips=0;resetClock();go('table');}return;
    case 'pick':if(t.players[t.actor].id!==0||t.phase!=='reply')return;t.check(n);if(t.phase==='reveal'){s.selected.clear();s.skips=0;if(!t.reveal.truth)s.catches=Math.min(3,(s.catches||0)+1);go('reveal');}return;
    case 'collect':settle();go('draw');return;
    case 'afterDraw':if(s.lesson!==null){completeLesson();return;}if(t.phase!=='done'&&t.players.find(p=>p.id===0)?.exit<Infinity){go('watch');return;}resume();return;
    case 'bot':bot();return;
    case 'resume':resume();return;
    case 'return':s.skips=0;resetClock();resume();return;
    case 'menu':tableMenu();return;
    case 'history':modal('История ходов','<ol class="history-list">'+t.log.map(x=>'<li>'+esc(x)+'</li>').join('')+'</ol>');return;
    case 'timeout':closeModal();timeout();return;
    case 'rankinfo':{const owner=t.players.find(p=>p.minus.includes(n));modal('Номинал '+RANKS[n],'<p>'+(owner?'Четвёрка собрана · '+esc(owner.name)+' · −1. Заявка недоступна.':'В игре. Доступен для заявки в новом круге.')+'</p>');return;}
    case 'person':s.target=n;go('player');return;
    case 'say':sendReaction(arg);return;
    case 'reactTab':s.reactTab=arg;if(!t.players.some(p=>p.id===s.target&&p.id!==0))s.target=t.players.find(p=>p.id!==0).id;break;
    case 'muteOne':{const id=t.players.find(x=>x.id===s.target)?.id??t.players.find(p=>p.id!==0).id;if(s.muted.has(id))s.muted.delete(id);else s.muted.add(id);break;}
    case 'report':modal('Пожаловаться',stack(['Оскорбительный ник','Спам реакциями','Другое'].map(v=>btn('reported',v)).join('')));return;
    case 'reported':closeModal();toast('Жалоба отмечена в прототипе');return;
    case 'block':modal('Заблокировать игрока?','<p>В случайных играх вы больше не встретитесь за одним столом.</p>'+btn('blocked','Заблокировать','wine wide'));return;
    case 'blocked':s.blocked.add(s.target);closeModal();toast('Игрок добавлен в демо-список блокировки');return;
    case 'fastEnd':finishDeal();go('round');return;
    case 'openRound':recordRound();go('round');return;
    case 'nextDeal':nextDeal();return;
    case 'endTable':payResult();go('final');if(s.lesson!==null)completeLesson();return;
    case 'respect':s.respect.add(n);break;
    case 'again':if(s.format==='friends')go('room');else if(s.format==='match'&&s.entryPaid)go('tournaments');else if(s.format==='match')enterQueue(s.mode,0,s.seats);else go('home');return;
    case 'exitTable':go(s.format==='friends'?'room':'home');return;
    case 'social':s.socialTab=arg;break;
    case 'friend':if(s.invited.has(n))s.invited.delete(n);else s.invited.add(n);break;
    case 'group':s.company=s.companies[n];s.format='friends';go('room');return;
    case 'newGroup':modal('Новая компания','<label class="field">Название <input class="input" maxlength="24" id="groupName"></label>'+btn('saveGroup','Создать комнату','gold wide'));return;
    case 'saveGroup':{const val=$('#groupName').value.trim();if(!val){toast('Введите название');return;}s.company=val;if(!s.companies.includes(val))s.companies.push(val);s.format='friends';go('room');return;}
    case 'createRoom':s.roomHumans=1;s.format='friends';s.roomBot=0;s.roomSize=Math.max(4,1+s.invited.size);go('room');if(s.invited.size)toast('Приглашения подготовлены · '+s.invited.size);return;
    case 'joinCode':{const val=$('#roomInput').value.trim().toUpperCase();if(!/^[A-ZА-Я0-9]{6}$/.test(val)){toast('Нужно шесть букв или цифр');return;}if(val!==s.roomCode){toast('Комната не найдена. Код примера '+s.roomCode);return;}s.roomHumans=2;s.roomBot=0;s.format='friends';go('room');return;}
    case 'roomMode':s.roomMode=arg;break;
    case 'addBot':s.roomBot=Math.min(s.roomSize-s.roomHumans,s.roomBot+1);break;
    case 'startRoom':if(s.roomHumans+s.roomBot<2)return;resetRun();s.mode=s.roomMode;s.format='friends';s.timed=true;newState(new Table(range(s.roomHumans+s.roomBot)));go('table');return;
    case 'copyInvite':{const url=location.href.split('#')[0]+'#join';if(navigator.clipboard)navigator.clipboard.writeText(url).then(()=>toast('Ссылка скопирована')).catch(showInviteLink);else showInviteLink();return;}
    case 'inviteAll':go('room');toast('Компания приглашена · демо');return;
    case 'seatReady':s.roomHumans=2;s.roomBot=0;s.format='friends';go('room');return;
    case 'scope':s.scope=arg;break;
    case 'provider':modal('Вход через '+arg,'<p>Демонстрация входа. Текущий игровой профиль сохраняется.</p>'+btn('linked:'+arg,'Подтвердить в демо','gold wide'));return;
    case 'linked':s.provider=arg;saveIdentity();closeModal();break;
    case 'delete':modal('Удалить демонстрационный профиль?','<p>Локальный просмотр начнётся заново. Гостевой профиль будет сброшен.</p>'+btn('deleteConfirm','Сбросить демо-профиль','wine wide'));return;
    case 'deleteConfirm':clearIdentity();location.href=location.pathname+location.search+'#welcome';location.reload();return;
    default:return;
  }
  refreshScreen();
}

document.addEventListener('click',e=>{
  const a=e.target.closest('a[href^="#"]');
  if(a && !e.ctrlKey && !e.metaKey){e.preventDefault();go(a.hash.slice(1),true);return;}
  const b=e.target.closest('button');if(!b||b.disabled)return;
  if(b.dataset.view){go(b.dataset.view==='screens'?s.id:b.dataset.view);return;}
  if(b.dataset.act)act(b.dataset.act);
});
document.addEventListener('change',e=>{
  const id=e.target.id,val=e.target.value;
  if(id==='scenario'){scenario(val);return;}
  if(id==='fee')s.fee=Number(val);
  else if(id==='roomSize'){s.roomSize=Number(val);s.roomBot=Math.min(s.roomBot,s.roomSize-s.roomHumans);}
  else if(id==='roomTimer')s.roomTimer=Number(val);
  else if(id==='target')s.target=Number(val);else return;
  refreshScreen();
});
window.addEventListener('popstate',()=>go(location.hash.slice(1)||'home',true,false));
$('#modal').addEventListener('close',()=>{
  const id=location.hash.slice(1);
  if(!$('#modal').open && typeof MAP_DIALOGS!=='undefined' && Object.hasOwn(MAP_DIALOGS,id))history.replaceState(null,'','#'+s.id);
});
setInterval(()=>{
  if(document.hidden||motionRun||s.view!=='screens'||$('#modal').open)return;
  if(s.id==='search'){s.searchTime=Math.floor((Date.now()-s.searchStarted)/1000);if(s.searchTime>=20){startMatch();return;}
    const time=$('[data-search-time]');if(time)time.textContent=s.searchTime;
    const bar=$('#screen .progress i');if(bar)bar.style.width=(s.searchTime*5)+'%';
    const left=$('[data-search-left]');if(left)left.textContent=Math.max(0,20-s.searchTime);return;}
  if(!s.timed||!TABLE_VIEWS.includes(s.id)||s.id==='draw'||!['open','reply'].includes(s.table.phase)||(s.format==='friends'&&s.roomTimer===0))return;
  if(--s.time<=0){timeout();return;}const clock=$('#clock');if(clock)clock.textContent=s.time+' с';
  const limit=s.format==='friends'?s.roomTimer:20;
  if(limit)for(const ring of document.querySelectorAll('[data-turn-ring]'))ring.style.setProperty('--turn-left',String(Math.max(0,Math.min(1,s.time/limit))));
},1000);
