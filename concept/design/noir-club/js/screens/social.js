/* Friends and rooms of the noir club: friends, join, room, invite, queue.
   Markup only; state and actions (social, friend, group, createRoom, joinCode, roomMode, addBot,
   startRoom, copyInvite, inviteAll, seatReady) live in core.js. Every helper here is prefixed «social». */

// Demo people of each tab and their presence line: [state, text]. state: online | busy | away.
const socialPeople={friends:[1,2,3,4],recent:[4,5,6]};
const socialPresence={
  friends:{1:['online','В клубе'],2:['busy','За столом · 4 игрока'],3:['away','Была вчера'],4:['online','В клубе']},
  recent:{4:['online','Играли сегодня · 6 игроков'],5:['away','Играли вчера'],6:['away','Играли в среду']}
};
// Demo members of the saved companies; a new company starts with the host only.
const socialMembers={'Пятничные':[1,2,3,4],'Работа':[5,6,7]};
const socialCrew = name => socialMembers[name]||[0];
const socialFaces = (ids,cls='sm') => '<span class="social-faces" aria-hidden="true">'+ids.map(id=>face(id,cls)).join('')+'</span>';
const socialMedal = (name,cls='') => '<span class="social-medal '+cls+'" aria-hidden="true">'+icon(name)+'</span>';

/* ── Friends and companies ──────────────────────────────────────────────── */
function socialPerson(id,tab){
  const picked=s.invited.has(id),[state,text]=socialPresence[tab]?.[id]||['away',''];
  return '<button class="social-person frame" data-act="friend:'+id+'" aria-pressed="'+picked+'">'+face(id)+
    '<span class="social-who"><strong>'+esc(NAMES[id])+'</strong><small class="social-status is-'+state+'">'+text+'</small></span>'+
    '<span class="social-mark" aria-hidden="true">'+icon(picked?'check':'plus')+'</span></button>';
}
function socialGroup(name,i){
  return '<button class="tile frame social-group" data-act="group:'+i+'">'+socialFaces(socialCrew(name).slice(0,3))+
    '<span class="social-who"><strong>'+esc(name)+'</strong><small>Постоянная ссылка компании</small></span>'+icon('chevron')+'</button>';
}
SCREENS.friends={
  title:'Друзья',
  render(){
    const tab=['friends','groups','recent'].includes(s.socialTab)?s.socialTab:'friends';
    const list=tab==='groups'
      ?'<div class="social-list">'+s.companies.map(socialGroup).join('')+'</div>'+btn('newGroup',icon('plus')+'Создать компанию','ghost wide social-new')
      :'<div class="social-list">'+socialPeople[tab].map(id=>socialPerson(id,tab)).join('')+'</div>';
    return '<div class="social-column">'+seg('social',[['friends','Друзья'],['groups','Компании'],['recent','Недавние']],tab)+list+'</div>';
  },
  footer:()=>btn('createRoom',s.invited.size?'Позвать выбранных · '+s.invited.size:'Создать комнату','gold wide')+
    btn('go:join',icon('lock')+'Ввести код комнаты','ghost wide')
};

/* ── Join by code ───────────────────────────────────────────────────────── */
SCREENS.join={
  render:()=>'<div class="social-column social-join">'+socialMedal('lock','lg')+ornament('Код комнаты')+
    '<input id="roomInput" class="social-code" maxlength="6" value="'+esc(s.roomCode)+'" aria-label="Код комнаты" autocomplete="off" autocapitalize="characters" spellcheck="false" enterkeyhint="go">'+
    '<p class="notice">Введите шесть символов из приглашения.</p></div>',
  footer:()=>btn('joinCode','Занять место','gold wide')+(clubMode?'':btn('go:queue','Показать занятую комнату','ghost wide'))
};
// Enter in the code field takes the seat, like the main button.
document.addEventListener('keydown',e=>{if(e.key==='Enter'&&e.target.id==='roomInput'){e.preventDefault();act('joinCode');}});

/* ── Friends room: oval table with seats around the rim ─────────────────── */
function socialSeat(i,n){
  const a=Math.PI/2+i*2*Math.PI/n; // seat 0 (the host) sits at the bottom, the rest go clockwise
  const pos=' style="--cx:'+Math.cos(a).toFixed(3)+';--cy:'+Math.sin(a).toFixed(3)+'"';
  if(i<s.roomHumans)return '<span class="social-seat is-human"'+pos+'>'+face(i)+(i===0?'<i class="social-host" title="Хост">'+icon('crown')+'</i>':'')+'<b>'+esc(NAMES[i])+'</b></span>';
  if(i<s.roomHumans+s.roomBot)return '<span class="social-seat is-bot"'+pos+'><span class="social-bot">'+icon('bot')+'</span><b>Бот</b></span>';
  return '<button class="social-seat is-empty"'+pos+' data-act="go:invite" aria-label="Пригласить на свободное место">'+icon('plus')+'</button>';
}
function socialTable(){
  const n=s.roomSize,seated=s.roomHumans+s.roomBot;
  return '<div class="social-stage'+(n>6?' is-crowded':'')+'"><div class="social-felt"><div class="social-felt-center">'+
    '<span class="social-spade" aria-hidden="true">'+icon('spade')+'</span><strong>'+esc(s.company)+'</strong>'+
    '<small>'+seated+' / '+n+' мест · код '+esc(s.roomCode)+'</small></div></div>'+range(n).map(i=>socialSeat(i,n)).join('')+'</div>';
}
function socialSelect(id,label,iconName,options,value){
  return '<label class="social-select frame"><span class="social-select-label">'+icon(iconName)+label+'</span><span class="social-select-box"><select id="'+id+'">'+
    options.map(([v,text])=>'<option value="'+v+'" '+(v===value?'selected':'')+'>'+text+'</option>').join('')+'</select>'+icon('chevron','social-chevron')+'</span></label>';
}
SCREENS.room={
  render:()=>'<div class="social-room">'+socialTable()+'<div class="social-settings">'+ornament('Правила стола')+
    seg('roomMode',[['quick','Одна партия'],['series','На вылет']],s.roomMode)+
    '<div class="social-selects">'+
      socialSelect('roomSize','Места','friends',range(9).map(i=>[i+2,seatsLabel(i+2)]),s.roomSize)+
      socialSelect('roomTimer','Таймер','timer',[[20,'20 с'],[60,'60 с'],[0,'Выкл.']],s.roomTimer)+
    '</div></div></div>',
  footer:()=>'<div class="social-pair">'+btn('go:invite','Пригласить','ghost')+btn('addBot',icon('bot')+'Добавить бота','ghost',s.roomHumans+s.roomBot>=s.roomSize)+'</div>'+
    btn('startRoom','Начать','gold wide',s.roomHumans+s.roomBot<2)
};

/* ── Invitation ticket ──────────────────────────────────────────────────── */
SCREENS.invite={
  render:()=>'<div class="social-column social-invite"><div class="social-ticket">'+socialMedal('spade')+
    '<span class="social-kicker">Приглашение за стол</span><strong class="social-ticket-code">'+esc(s.roomCode)+'</strong>'+
    '<span class="social-perforation" aria-hidden="true"></span><span class="social-ticket-room">Комната · '+esc(s.company)+'</span>'+
    socialFaces(socialCrew(s.company).slice(0,4))+'</div>'+
    '<p class="mini social-note">Локальная ссылка откроет этот пример в браузере с доступом к файлу.</p>'+
    '<div class="social-pair">'+btn('inviteAll',icon('friends')+'Позвать всех в компании','ghost')+btn('go:friends',icon('plus')+'Выбрать друзей','ghost')+'</div></div>',
  footer:()=>btn('copyInvite',icon('link')+'Скопировать ссылку','gold wide')+btn('go:room','В комнату','ghost wide')
};

/* ── Spectators and queue ───────────────────────────────────────────────── */
SCREENS.queue={
  render:()=>'<div class="social-column social-queue">'+
    poster('Партия идёт','Зритель · первый в очереди','felt','<span class="social-watch">'+socialFaces(socialCrew(s.company).slice(0,4),'')+socialMedal('eye')+'</span>')+
    '<div class="frame social-lines">'+line('Компания',esc(s.company))+line('Следующая посадка','Между партиями')+'</div></div>',
  footer:()=>btn('seatReady','Показать освободившееся место','gold wide')+btn('go:friends','Выйти из очереди','ghost wide')
};
