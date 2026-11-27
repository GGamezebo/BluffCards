/* Lobby screens of the noir club: loading splash, first visit, home, tournaments, opponent search.
   Markup only; routing, queueing and the search clock live in core.js. Every top-level name is lobby*. */

// Decorative round arrow at the end of a lobby door (the whole door is the button).
const lobbyArrow = '<span class="lobby-go" aria-hidden="true">'+icon('arrow')+'</span>';
// «4 игрока» → the numeral is drawn larger than the word.
const lobbySeatsTitle = seats => '<b>'+seats+'</b> '+seatsLabel(seats).split(' ')[1];

function lobbyHero(){
  return '<section class="lobby-hero">'+art('hero.webp','Игроки клуба в полутени прячут карты','lobby-hero-art')+
    '<p class="lobby-tagline"><span class="lobby-tip" aria-hidden="true"></span><em>У каждого своя правда.</em><span class="lobby-tip end" aria-hidden="true"></span></p></section>';
}

// First visit only: a slim strip above the tables that leads into the training check.
function lobbyInvite(){
  return '<div class="lobby-invite"><span class="lobby-invite-mark" aria-hidden="true">?</span><strong>Впервые в клубе?</strong>'+
    btn('tutorial','Учебная проверка','gold slim')+'</div>';
}

// «Одна партия» door: framed portrait card, group art, prize for the first place.
function lobbyQuickTable(seats,tone){
  const prize=PRIZES.quick[seats][0];
  return '<button class="lobby-table tone-'+tone+'" data-act="queue:quick:'+seats+'" aria-label="Одна партия, '+seatsLabel(seats)+', приз до '+prize+' фишек">'+
    '<span class="lobby-table-title">'+lobbySeatsTitle(seats)+'</span>'+art('quick-'+seats+'.webp','','lobby-table-art')+
    '<span class="lobby-table-foot"><span class="lobby-prize"><small>Приз до</small>'+coins(prize)+'</span>'+lobbyArrow+'</span></button>';
}

function lobbyTournamentsDoor(){
  return '<button class="lobby-door" data-act="go:tournaments" aria-label="Турниры на вылет">'+art('tournaments-door.webp','','lobby-door-art')+
    '<span class="lobby-door-trophy" aria-hidden="true"><img src="art/trophy.webp" alt="" decoding="async" onerror="this.remove()"></span>'+
    '<span class="lobby-door-text"><strong>Турниры</strong><span class="lobby-door-sub"><i aria-hidden="true"></i>На вылет<i aria-hidden="true"></i>'+lobbyArrow+'</span></span></button>';
}

function lobbyHome(firstVisit){
  return '<div class="lobby-home">'+lobbyHero()+(firstVisit?lobbyInvite():'')+
    '<section class="lobby-quick" aria-label="Одна партия">'+ornament('Одна партия',tag('Бесплатно'))+
    '<div class="lobby-tables">'+lobbyQuickTable(4,'felt')+lobbyQuickTable(6,'wine')+'</div></section>'+
    lobbyTournamentsDoor()+'</div>';
}

SCREENS.home={render:()=>lobbyHome(false)};
SCREENS.welcome={render:()=>lobbyHome(true)};

/* ── Tournaments: free knockout tables first, then «Клуб профи» with an entry fee ── */
// Burgundy ribbon with folded swallowtail ends; the words stay HTML.
const lobbyRibbon = label => '<span class="lobby-ribbon"><svg viewBox="0 0 220 52" aria-hidden="true" focusable="false">'+
  '<defs><linearGradient id="lobbyRibbonBand" x1="0" y1="0" x2="0" y2="1"><stop offset="0" class="rb-hi"/><stop offset=".55" class="rb-mid"/><stop offset="1" class="rb-lo"/></linearGradient></defs>'+
  '<path class="rb-tail" d="M2 15h36v34H2l11-17z"/><path class="rb-tail" d="M218 15h-36v34h36l-11-17z"/>'+
  '<path class="rb-fold" d="M26 42h12v7z"/><path class="rb-fold" d="M194 42h-12v7z"/>'+
  '<rect class="rb-band" x="26" y="4" width="168" height="38" rx="2"/><rect class="rb-inner" x="30" y="8" width="160" height="30" rx="1"/></svg><em>'+label+'</em></span>';

function lobbyKoCard(seats,tone){
  const prize=PRIZES.series[seats][0];
  return '<article class="lobby-ko tone-'+tone+'">'+art('ko-'+seats+'.webp','','lobby-ko-art')+
    '<div class="lobby-ko-info"><h4>'+lobbySeatsTitle(seats)+'</h4><p class="lobby-ko-prize"><small>Победителю</small>'+coins(prize)+'</p>'+
    btn('queue:series:'+seats,'Играть','gold',false,'Играть: на вылет, '+seatsLabel(seats))+'</div></article>';
}

function lobbyProRow(fee){
  const short=s.balance<fee,bank=fee*s.proSeats;
  return '<button class="lobby-pro" data-act="paidSeat:'+fee+'" '+(short?'disabled ':'')+'aria-label="Вход '+num(fee)+', банк '+num(bank)+(short?', мало фишек':'')+'">'+
    '<span class="lobby-fan" aria-hidden="true"><i></i><i>'+icon('spade')+'</i></span>'+
    '<span class="lobby-pro-cell"><small>Вход</small>'+coins(fee)+'</span><span class="lobby-pro-rule" aria-hidden="true"></span>'+
    '<span class="lobby-pro-cell"><small>Банк</small>'+coins(bank)+'</span>'+
    (short?'<span class="lobby-pro-short">Мало фишек</span>'+icon('lock','lobby-pro-end'):icon('chevron','lobby-pro-end'))+'</button>';
}

SCREENS.tournaments={
  title:'Турниры',
  render:()=>{
    const shares=BANK_SHARE[s.proSeats].map(x=>Math.round(x*100)).join(' / ');
    return '<div class="lobby-tour">'+
      '<section class="lobby-tour-hero">'+art('tournaments-hero.webp','Кубок клуба между игроками в полутени','lobby-tour-art')+lobbyRibbon('На вылет')+'</section>'+
      '<section class="lobby-free" aria-label="Бесплатный вход">'+ornament('Бесплатный вход')+
      '<div class="lobby-ko-list">'+lobbyKoCard(4,'felt')+lobbyKoCard(6,'wine')+'</div></section>'+
      '<section class="lobby-pro-club" aria-label="Клуб профи"><div class="lobby-pro-head">'+ornament('Клуб профи')+
      '<p class="lobby-pro-sub">Банк — все взносы стола · '+shares+' %</p>'+
      seg('proSeats',[['4','4 места'],['6','6 мест']],String(s.proSeats))+'</div>'+
      '<div class="lobby-pro-list">'+PRO_FEES.map(lobbyProRow).join('')+'</div></section></div>';
  }
};

/* ── Opponent search: shuffling burgundy backs; never says how many real players were found ── */
SCREENS.search={
  header:'logo',
  dock:false,
  render:()=>{
    const fee=s.paid?'<p class="lobby-search-fee"><span>Клуб профи · взнос</span>'+coins(s.fee)+'</p>':'';
    return '<div class="lobby-search">'+
      '<div class="lobby-shuffle" aria-hidden="true">'+range(6).map(i=>'<span class="lobby-shuffle-card" style="--i:'+i+'">'+backCard()+'</span>').join('')+'</div>'+
      '<h2 class="lobby-search-title">Подбираем соперников…</h2>'+
      '<p class="lobby-search-table">'+namesOf(s.mode)+' · '+seatsLabel(s.seats)+'</p>'+fee+
      '<div class="lobby-search-wait">'+progress(s.searchTime*5)+'<p>Ожидание · <b><span data-search-time>'+s.searchTime+'</span> с</b></p></div>'+
      '<p class="lobby-search-tip">'+icon('spade')+'<span>Коснись рубашки в последней пачке, чтобы проверить. Выбери свои карты, чтобы перевести.</span></p></div>';
  },
  footer:()=>btn(backAction('search'),'Отмена','ghost wide')
};

/* ── Loading splash: platform session or local guest is being restored ── */
SCREENS.loading={
  header:'none',
  dock:false,
  render:()=>'<div class="lobby-splash">'+art('lounge.webp','','lobby-splash-bg')+
    '<div class="lobby-splash-logo"><span class="lobby-splash-fan" aria-hidden="true"><i></i><i></i><i>'+icon('spade')+'</i></span>'+
    '<h2 class="lobby-splash-word">BluffCards</h2><p class="lobby-splash-sub"><i aria-hidden="true"></i>Закрытый клуб<i aria-hidden="true"></i></p>'+
    '<p class="lobby-splash-tag">У каждого своя правда.</p></div>'+
    '<div class="lobby-splash-load">'+progress(65)+'<p role="status">Подключение…</p>'+btn('go:home','В клуб','gold wide')+'</div></div>'
};
