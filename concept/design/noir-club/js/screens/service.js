/* Service screens of the noir club: leaders, account, reconnect, away, leave, opponent card and
   table reactions. Same content and actions as the «Яркая настолка» atlas; only the look is new.
   Dialog and toast polish (#modal, #toast) lives in css/service.css. */

// Chip leaderboard, globally or among friends (concept/economy.md). Demo values, the server owns the real ones.
function serviceBoard(scope){
  const friends=scope==='friends';
  const ids=friends?[1,2,3]:[4,3,5,1,6,7,8,9];
  const top=friends?17800:98520;
  return ids.map((id,i)=>({id,name:NAMES[id],value:top-i*1760,place:i+1}));
}
// Own place: exact among friends (the list is complete), unknown outside the global top.
function serviceOwnPlace(rows,scope){
  const above=rows.filter(r=>r.value>s.balance).length;
  return scope==='friends'||above<rows.length?above+1:null;
}
const serviceSpot = r =>
  '<li class="service-spot place-'+r.place+'">'+
    (r.place===1?'<span class="service-crown">'+icon('crown')+'</span>':'')+
    '<span class="service-spot-face">'+face(r.id)+'<i class="service-medal" aria-label="Место '+r.place+'">'+r.place+'</i></span>'+
    '<strong>'+esc(r.name)+'</strong>'+coins(r.value)+
    '<span class="service-step" data-place="'+r.place+'" aria-hidden="true"></span>'+
  '</li>';
const serviceRankRow = r =>
  '<li class="service-rank"><span class="service-place">'+r.place+'</span>'+face(r.id)+'<strong>'+esc(r.name)+'</strong>'+coins(r.value)+'</li>';

SCREENS.leaders={
  render(){
    const rows=serviceBoard(s.scope),rest=rows.slice(3);
    return seg('scope',[['all','Все'],['friends','Друзья']],s.scope)+
      '<ol class="service-podium" aria-label="Тройка лидеров">'+rows.slice(0,3).map(serviceSpot).join('')+'</ol>'+
      (rest.length
        ?'<ol class="service-ranks" start="4">'+rest.map(serviceRankRow).join('')+'</ol>'
        :'<div class="service-invite">'+notice('Позовите друзей — таблица станет длиннее')+btn('go:friends',icon('friends')+'<span>Друзья</span>','ghost slim')+'</div>');
  },
  footer(){
    const rows=serviceBoard(s.scope),place=serviceOwnPlace(rows,s.scope);
    return '<div class="service-own"><span class="service-place">'+(place??'—')+'</span>'+face(0)+'<strong>Вы</strong>'+coins(s.balance)+'</div>';
  }
};

// Short readable id of the local profile: «3F9A·21C0».
function serviceShortId(){
  const raw=String(identity.id||'').replace(/[^0-9a-z]/gi,'').toUpperCase().padEnd(8,'0');
  return raw.slice(0,4)+'·'+raw.slice(4,8);
}
SCREENS.account={
  render(){
    const guest=!s.provider||s.provider==='Гость';
    const provider=name=>{
      const on=s.provider===name;
      return '<button class="btn ghost wide service-provider'+(on?' linked':'')+'" data-act="provider:'+name+'" aria-pressed="'+on+'">'+
        '<span class="service-provider-mark">'+icon(name.toLowerCase())+'</span><span class="service-provider-name">'+name+'</span>'+
        (on?'<span class="service-linked">'+icon('check')+'Подключён</span>':icon('chevron','service-provider-go'))+'</button>';
    };
    return '<section class="service-profile frame">'+face(0,'xl')+
        '<h2>'+esc(guest?'Гость':'Профиль '+s.provider)+'</h2>'+
        '<small>'+(guest?'Профиль на этом устройстве':'Вход подтверждён')+'</small>'+
        '<span class="service-id">ID '+serviceShortId()+'</span>'+
      '</section>'+
      '<div class="service-signin">'+ornament('Вход')+
        '<div class="service-providers">'+['Google','Apple','Telegram'].map(provider).join('')+'</div>'+
        '<p class="mini service-hint">Вход сохранит фишки при смене устройства</p>'+
      '</div>'+
      '<div class="service-account-tail">'+btn('tutorial',icon('cards')+'<span>Учебная раздача</span>','ghost wide')+
        btn('delete','Удалить аккаунт','service-danger slim')+'</div>';
  }
};

// Gold-ringed emblem for system posters; «pulse» adds slow expanding rings.
const serviceSigil = (name,cls='') => '<span class="service-sigil '+cls+'" aria-hidden="true">'+icon(name)+'</span>';

SCREENS.offline={
  render:()=>'<div class="service-center">'+
    '<div class="poster tone-night"><div class="poster-media">'+serviceSigil('wifi','pulse')+'</div>'+
      '<strong>Связь потеряна</strong><small>Возвращаемся к столу</small>'+
      '<span class="service-dots" aria-hidden="true"><i></i><i></i><i></i></span></div>'+
    '<p class="mini service-note">Место за столом сохранено</p></div>',
  footer:()=>btn('resume','Связь восстановлена','gold')+(clubMode?'':btn('go:away','Пропущено два хода','ghost'))
};

SCREENS.away={
  render:()=>'<div class="service-center">'+
    poster('Вы отошли','За вас играет бот','wine','<span class="service-away">'+face(0,'xl')+serviceSigil('bot','badge')+'</span>')+
    notice('Два хода подряд пропущены. Управление вернётся после подтверждения.')+'</div>',
  footer:()=>btn('return','Я тут','gold')
};

SCREENS.leave={
  render:()=>'<div class="service-center">'+
    poster('Покинуть стол?',namesOf(s.mode),'wine',serviceSigil('door'))+
    (s.entryPaid?'<div class="service-forfeit">'+line('Взнос',coins(s.entryPaid))+'</div>':'')+
    notice(s.entryPaid?'Взнос сгорает. Бот доиграет без выплаты выигрыша.':'Бот займёт ваше место до конца партии.')+'</div>',
  footer:()=>btn('resume','Остаться','gold')+btn('exitTable','Покинуть стол','wine')
};

SCREENS.player={
  render(){
    const t=s.table,p=t.players.find(x=>x.id===s.target)||t.players.find(x=>x.id!==0);
    const muted=s.muted.has(p.id),blocked=s.blocked.has(p.id);
    const minus=p.minus.length
      ?'<span class="service-chips">'+p.minus.map(r=>'<i class="service-chip">'+RANKS[r]+'</i>').join('')+'</span>'
      :'0';
    return '<section class="service-dossier">'+
        '<span class="service-dossier-face">'+face(p.id,'xl')+(muted?'<i class="service-muted" title="Реакции заглушены">'+icon('sound')+'</i>':'')+'</span>'+
        '<h2>'+esc(p.name)+'</h2><small>За столом</small>'+
      '</section>'+
      '<div class="service-facts frame">'+line('Карты в руке','<span class="service-count">'+icon('cards')+p.hand.length+'</span>')+line('Открытые минусы',minus)+'</div>'+
      '<div class="service-controls">'+
        btn('muteOne',icon('sound')+'<span>'+(muted?'Включить реакции':'Заглушить реакции')+'</span>','ghost wide'+(muted?' service-is-muted':''))+
        (s.format==='match'?'<div class="service-pair">'+btn('report',icon('flag')+'<span>Пожаловаться</span>','ghost')+
          btn('block',icon('ban')+'<span>'+(blocked?'Заблокирован':'Заблокировать')+'</span>','ghost',blocked)+'</div>':'')+
      '</div>';
  },
  footer:()=>btn('resume','К столу','gold')
};

// Free reaction sets of the first release (concept/reactions.md).
const serviceReactions={
  phrase:['Верю-верю…','Ну-ну','Проверяй, не бойся','Чистая правда!','Блефуешь!','Ой, зря','Быстрее!','Хорошая игра'],
  emoji:['😂','😏','😱','🤔','😎','😤','👏','🙈'],
  throw:['🍅','🌹','🥚','🍺','💋']
};
const serviceThrowNames={'🍅':'Помидор','🌹':'Роза','🥚':'Яйцо','🍺':'Пиво','💋':'Поцелуй'};
SCREENS.reactions={
  render(){
    const tab=Object.hasOwn(serviceReactions,s.reactTab)?s.reactTab:'phrase';
    const opp=s.table.players.filter(p=>p.id!==0),target=opp.find(p=>p.id===s.target)||opp[0];
    const picker=tab==='throw'&&target
      ?'<label class="service-target">'+face(target.id,'sm')+'<span class="service-target-label">Кому</span><span class="service-select"><select id="target">'+
        opp.map(p=>'<option value="'+p.id+'"'+(p.id===target.id?' selected':'')+'>'+esc(p.name)+'</option>').join('')+'</select>'+icon('chevron')+'</span></label>'
      :'';
    const item=v=>'<button class="service-react '+tab+'" data-act="say:'+esc(v)+'"'+(tab==='throw'?' aria-label="'+serviceThrowNames[v]+'" title="'+serviceThrowNames[v]+'"':'')+'>'+esc(v)+'</button>';
    return seg('reactTab',[['phrase','Фразы'],['emoji','Эмоции'],['throw','Броски']],tab)+picker+
      '<div class="service-react-grid '+tab+'">'+serviceReactions[tab].map(item).join('')+'</div>'+
      '<p class="mini service-limits">'+icon('timer')+'Пауза 3 с · не больше трёх за 10 с</p>';
  },
  footer:()=>btn('resume','Вернуться к столу','gold')
};
