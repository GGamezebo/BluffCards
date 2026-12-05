/* Noir-club UI kit: small HTML helpers shared by every screen. Markup only, no game state. */
const $ = selector => document.querySelector(selector);
const esc = value => String(value).replace(/[&<>"']/g, ch => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[ch]));
const num = value => Number(value).toLocaleString('ru-RU');
// range, RANKS, SUITS, NAMES, rankOf and Table come from game.js.

// 24×24 icons. Filled shapes use currentColor; stroked ones set their own stroke.
const S = 'fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"';
const ICONS = {
  home:'<path d="M3.5 11.2 12 4l8.5 7.2-1.3 1.5-1.2-1V20h-5v-5.2h-2V20H6v-8.3l-1.2 1z"/>',
  friends:'<circle cx="12" cy="7.6" r="3.1"/><circle cx="5.6" cy="9.4" r="2.3"/><circle cx="18.4" cy="9.4" r="2.3"/><path d="M6.8 19.5c0-3.6 2.2-6 5.2-6s5.2 2.4 5.2 6zM1.6 18.6c0-2.6 1.6-4.5 3.9-4.5 1 0 1.8.3 2.4.8-1 1.1-1.6 2.3-1.8 3.7zm20.8 0c0-2.6-1.6-4.5-3.9-4.5-1 0-1.8.3-2.4.8 1 1.1 1.6 2.3 1.8 3.7z"/>',
  leaders:'<path d="M7 3.5h10v1.8h3.4v2.4c0 2.9-2 5-4.7 5.4-.7 1.5-1.9 2.6-3.2 3v2.3h3.2v2.1H8.3v-2.1h3.2v-2.3c-1.3-.4-2.5-1.5-3.2-3C5.6 12.7 3.6 10.6 3.6 7.7V5.3H7zm0 3.6H5.4v.6c0 1.6.9 2.8 2.2 3.3A13 13 0 0 1 7 7.1zm10 0c0 1.4-.2 2.7-.6 3.9 1.3-.5 2.2-1.7 2.2-3.3v-.6z"/>',
  account:`<circle cx="12" cy="12" r="9.2" ${S}/><circle cx="12" cy="9.6" r="3.2" ${S}/><path d="M6.3 18.6c1.2-2.4 3.2-3.6 5.7-3.6s4.5 1.2 5.7 3.6" ${S}/>`,
  back:`<path d="M14.8 5.2 8 12l6.8 6.8" ${S} stroke-width="2.2"/>`,
  chevron:`<path d="M9.2 5.2 16 12l-6.8 6.8" ${S} stroke-width="2.2"/>`,
  arrow:`<path d="M4.5 12h14.2M13 6.3l5.7 5.7-5.7 5.7" ${S} stroke-width="2"/>`,
  menu:'<circle cx="5.5" cy="12" r="1.9"/><circle cx="12" cy="12" r="1.9"/><circle cx="18.5" cy="12" r="1.9"/>',
  chat:'<path d="M4 5.5h16v10.2H10.4L6 19.5v-3.8H4z"/>',
  cards:'<path d="m2.6 7.8 6-2.3.7 1.9-4.3 1.6 3.6 9.7-1.9.7z" opacity=".7"/><rect x="8.6" y="3.3" width="11.4" height="16.4" rx="1.8" transform="rotate(8 14.3 11.5)"/><path d="m14.6 8.2 2.3 3.2-2.3 3.2-2.3-3.2z" fill="var(--icon-cut,#0b1a15)"/>',
  trophy:'<path d="M7 3.5h10v1.8h3.4v2.4c0 2.9-2 5-4.7 5.4-.7 1.5-1.9 2.6-3.2 3v2.3h3.2v2.1H8.3v-2.1h3.2v-2.3c-1.3-.4-2.5-1.5-3.2-3C5.6 12.7 3.6 10.6 3.6 7.7V5.3H7zm0 3.6H5.4v.6c0 1.6.9 2.8 2.2 3.3A13 13 0 0 1 7 7.1zm10 0c0 1.4-.2 2.7-.6 3.9 1.3-.5 2.2-1.7 2.2-3.3v-.6z"/>',
  crown:'<path d="m2.8 7.3 5 3.3L12 4l4.2 6.6 5-3.3-2.3 9.4H5.1zM5.4 18.4h13.2v2.2H5.4z"/>',
  spade:'<path d="M12 2.8c2.6 3.3 7.6 6.2 7.6 10.2 0 2.4-1.8 4.1-4 4.1-1.2 0-2.2-.5-2.8-1.2.3 1.9 1.1 3.3 2.4 4.4H8.8c1.3-1.1 2.1-2.5 2.4-4.4-.6.7-1.6 1.2-2.8 1.2-2.2 0-4-1.7-4-4.1 0-4 5-6.9 7.6-10.2z"/>',
  check:`<path d="m4.8 12.4 4.6 4.6 9.8-9.8" ${S} stroke-width="2.4"/>`,
  plus:`<path d="M12 5v14M5 12h14" ${S} stroke-width="2.2"/>`,
  close:`<path d="m6 6 12 12M18 6 6 18" ${S} stroke-width="2.2"/>`,
  refresh:`<path d="M19 12a7 7 0 1 1-2.1-5M19 4.5v4.6h-4.6" ${S} stroke-width="2"/>`,
  lock:'<path d="M7 10V8a5 5 0 0 1 10 0v2h1.6v10H5.4V10zm2.2 0h5.6V8a2.8 2.8 0 0 0-5.6 0z"/>',
  link:`<path d="M10 14a4 4 0 0 0 5.7 0l3-3a4 4 0 0 0-5.7-5.7l-1 1M14 10a4 4 0 0 0-5.7 0l-3 3a4 4 0 0 0 5.7 5.7l1-1" ${S} stroke-width="2"/>`,
  copy:`<rect x="8.5" y="8.5" width="11" height="11" rx="2" ${S}/><path d="M15.5 5.5V4.5h-11v11h1" ${S}/>`,
  bot:'<path d="M11 2.8h2v2.4h4.6A2.4 2.4 0 0 1 20 7.6v8.2a2.4 2.4 0 0 1-2.4 2.4H6.4A2.4 2.4 0 0 1 4 15.8V7.6a2.4 2.4 0 0 1 2.4-2.4H11zM8.7 9.4a1.6 1.6 0 1 0 0 3.2 1.6 1.6 0 0 0 0-3.2zm6.6 0a1.6 1.6 0 1 0 0 3.2 1.6 1.6 0 0 0 0-3.2zM8.4 14.6h7.2v1.6H8.4zM2 9.5h1.4v4.4H2zm18.6 0H22v4.4h-1.4zM7 19.6h10v1.6H7z"/>',
  timer:`<circle cx="12" cy="13" r="7.6" ${S}/><path d="M12 9v4.4l2.8 1.8M9.5 2.8h5" ${S}/>`,
  hourglass:`<path d="M6.4 2.8h11.2M6.4 21.2h11.2M8 3v2.8c0 2.6 4 4.1 4 6.2s-4 3.6-4 6.2V21M16 3v2.8c0 2.6-4 4.1-4 6.2s4 3.6 4 6.2V21" ${S}/><path d="M9.4 19.6c.6-1.4 1.6-2.2 2.6-2.6 1 .4 2 1.2 2.6 2.6zM10 7.2h4c-.5.9-1.2 1.5-2 2-.8-.5-1.5-1.1-2-2z"/>`,
  mask:'<path d="M2.6 8.6c3.2-1.6 6.3-1.4 9.4.4 3.1-1.8 6.2-2 9.4-.4.3 4.2-1.5 7.4-5 7.6-2 .1-3.4-1-4.4-2.6-1 1.6-2.4 2.7-4.4 2.6-3.5-.2-5.3-3.4-5-7.6zm4.8 2.5c.6 1 1.7 1.4 2.9 1.2-.4-1.3-1.6-2-2.9-1.2zm9.2 0c-1.3-.8-2.5-.1-2.9 1.2 1.2.2 2.3-.2 2.9-1.2z"/>',
  minus:`<circle cx="12" cy="12" r="8.6" ${S}/><path d="M7.8 12h8.4" ${S} stroke-width="2.2"/>`,
  eye:`<path d="M2.5 12S6 5.8 12 5.8 21.5 12 21.5 12 18 18.2 12 18.2 2.5 12 2.5 12z" ${S}/><circle cx="12" cy="12" r="2.8"/>`,
  sound:'<path d="M4 9.2h3.6L12.4 5v14l-4.8-4.2H4z"/><path d="M15.6 8.6a4.6 4.6 0 0 1 0 6.8M18.2 6a8.2 8.2 0 0 1 0 12" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round"/>',
  flag:'<path d="M5 3h1.8v18H5zm2.6 1.2h10.8l-2.2 4.2 2.2 4.2H7.6z"/>',
  ban:`<circle cx="12" cy="12" r="8.6" ${S} stroke-width="2"/><path d="m6 6 12 12" ${S} stroke-width="2"/>`,
  wifi:`<path d="M2.8 9.2a13.4 13.4 0 0 1 18.4 0M5.9 12.6a9 9 0 0 1 12.2 0M9 16a4.4 4.4 0 0 1 6 0" ${S} stroke-width="2"/><circle cx="12" cy="19.2" r="1.4"/>`,
  door:'<path d="M5 2.8h11.6v18.4H5zm8.4 8.2a1.1 1.1 0 1 0 0 2.2 1.1 1.1 0 0 0 0-2.2zM17.8 5.2H20v16h-2.2z"/>',
  history:`<path d="M4.2 12a7.8 7.8 0 1 0 2.3-5.5M4 4.2v4.2h4.2M12 8v4.6l3 1.8" ${S} stroke-width="1.9"/>`,
  smile:`<circle cx="12" cy="12" r="8.8" ${S}/><path d="M8.2 14.2c1 1.5 2.3 2.2 3.8 2.2s2.8-.7 3.8-2.2" ${S}/><circle cx="9" cy="10" r="1.2"/><circle cx="15" cy="10" r="1.2"/>`,
  google:'<path d="M21 12.2c0-.7-.1-1.3-.2-1.9H12v3.6h5.1a4.4 4.4 0 0 1-1.9 2.9v2.4h3.1c1.8-1.7 2.7-4.1 2.7-7zM12 21.4c2.6 0 4.7-.9 6.3-2.3l-3.1-2.4c-.9.6-2 .9-3.2.9-2.5 0-4.6-1.7-5.3-3.9H3.5v2.5a9.4 9.4 0 0 0 8.5 5.2zM6.7 13.7a5.6 5.6 0 0 1 0-3.6V7.6H3.5a9.4 9.4 0 0 0 0 8.5zM12 6.3c1.4 0 2.6.5 3.6 1.4l2.7-2.7A9.4 9.4 0 0 0 3.5 7.6l3.2 2.5C7.4 8 9.5 6.3 12 6.3z"/>',
  apple:'<path d="M16.4 12.6c0-2.3 1.9-3.4 2-3.5-1.1-1.6-2.8-1.8-3.4-1.8-1.4-.1-2.8.9-3.5.9s-1.8-.9-3-.8a4.5 4.5 0 0 0-3.8 2.3c-1.6 2.8-.4 7 1.2 9.3.8 1.1 1.7 2.4 2.9 2.3 1.2 0 1.6-.7 3-.7s1.8.7 3 .7c1.3 0 2.1-1.1 2.8-2.3.9-1.3 1.3-2.6 1.3-2.6s-2.5-1-2.5-3.8zM14.1 5.8c.6-.8 1.1-1.9 1-3-.9 0-2.1.6-2.7 1.4-.6.7-1.1 1.8-1 2.9 1 .1 2.1-.5 2.7-1.3z"/>',
  telegram:'<path d="m20.6 4.2-3 15.3c-.2 1-.9 1.3-1.8.8l-4.6-3.4-2.2 2.1c-.3.3-.5.5-1 .5l.3-4.7 8.6-7.8c.4-.3-.1-.5-.6-.2L5.7 13.5 1.2 12c-1-.3-1-1 .2-1.5l17.6-6.8c.8-.3 1.6.2 1.6 1.5z"/>'
};
const icon = (name, cls='') => '<svg class="ico '+cls+'" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" focusable="false">'+(ICONS[name]||'')+'</svg>';

// Gold chip with a star, the only currency mark of the club. ◈ is never used in this style.
const coin = '<i class="coin" aria-hidden="true"></i>';
const coins = (value, cls='') => '<span class="coins '+cls+'">'+coin+'<b>'+num(value)+'</b></span>';

// Buttons: gold = main action, wine = burgundy action, ghost = thin gold outline, felt = dark green.
// Extra modifiers: slim, wide, round. Keeps the old atlas signature btn(act,label,cls,disabled).
const btn = (act,label,cls='ghost',disabled=false,aria='') => '<button class="btn '+cls+'" data-act="'+act+'" '+(aria?'aria-label="'+esc(aria)+'" ':'')+(disabled?'disabled':'')+'>'+label+'</button>';
const jump = (id,label=VIEWS[id]?.title||id) => '<a class="jump" href="#'+id+'">'+label+' <span aria-hidden="true">↗</span></a>';
const tile = (act,title,sub='',iconName='chevron',selected=false) => '<button data-act="'+act+'" class="tile frame '+(selected?'selected':'')+'"><span><strong>'+title+'</strong><small>'+sub+'</small></span>'+icon(iconName)+'</button>';
const line = (a,b) => '<div class="listline"><span>'+a+'</span><b>'+b+'</b></div>';
const seg = (prefix,items,active) => '<div class="seg" role="group">'+items.map(([id,label])=>'<button data-act="'+prefix+':'+id+'" class="'+(id===active?'active':'')+'" aria-pressed="'+(id===active)+'">'+label+'</button>').join('')+'</div>';
const stack = html => '<div class="stack">'+html+'</div>';
const notice = message => '<p class="notice">'+message+'</p>';
const progress = val => '<div class="progress" role="progressbar" aria-valuemin="0" aria-valuemax="100" aria-valuenow="'+Math.round(val)+'"><i style="width:'+val+'%"></i></div>';
// Section title between thin gold rules with diamond tips: «— ОДНА ПАРТИЯ —».
const ornament = (title, extra='') => '<div class="ornament"><span class="orn-rule" aria-hidden="true"></span><h3>'+title+'</h3><span class="orn-rule" aria-hidden="true"></span>'+extra+'</div>';
// Small angled gold tag («Бесплатно», «На вылет»).
const tag = (label, cls='') => '<span class="tag '+cls+'">'+label+'</span>';
// Framed illustration from art/ with a soft vignette. Text is always HTML, never baked into art.
const art = (file, alt='', cls='') => '<span class="art '+cls+'"><img src="art/'+file+'" alt="'+esc(alt)+'" loading="lazy" decoding="async" onerror="this.remove()"></span>';

// Round portrait in a thin gold ring. Portraits exist for ids 0–9 (art/portraits/p{id}.webp).
const face = (id, cls='') => '<span class="face '+cls+'" data-initial="'+esc((NAMES[id]||'?')[0])+'"><img src="art/portraits/p'+id+'.webp" alt="" loading="lazy" decoding="async" onerror="this.remove()"></span>';

// Card face. Markup contract: .card[.red][.selected] > b(rank) + small(suit) + i.pip(suit).
const card = (c,act='',selected=false,large=false) => {
  const tag=act?'button':'span', rank=RANKS[rankOf(c)], suit=SUITS[c%4], name=rank+suit;
  return '<'+tag+' class="card '+([1,2].includes(c%4)?'red ':'')+(selected?'selected ':'')+(large?'largecard flip':'')+'" data-pip="'+suit+'" '+(act?'data-act="'+act+'" aria-pressed="'+selected+'" aria-label="'+name+'"':'')+'><b>'+rank+'</b><small>'+suit+'</small><i class="pip" aria-hidden="true">'+suit+'</i></'+tag+'>';
};
// Card back: navy with a gold lattice and a spade medallion. With a claim label it becomes a claim card:
// aged paper with the claimed rank in two corners and a big «?» (public claim, never the real rank).
const backCard = (claim='', cls='', inner='') => '<span class="back '+(claim?'claim ':'')+cls+'"'+(claim?' data-claim="'+esc(claim)+'"':'')+'>'+(claim?'<b class="claim-rank">'+claim+'</b><i class="claim-q">?</i>':'<i class="back-spade">'+icon('spade')+'</i>')+inner+'</span>';
const back = backCard();
const eyes = '';

// Big framed message block for system screens (old atlas «poster»). tone: felt | wine | gold | night.
const poster = (title,sub='',tone='felt',media='') => '<div class="poster tone-'+(tone||'felt')+'">'+(media?'<div class="poster-media">'+media+'</div>':'')+'<strong>'+title+'</strong>'+(sub?'<small>'+sub+'</small>':'')+'</div>';

// Brand logo: a fan of three cards with a spade, then the serif wordmark.
const brandLogo = '<span class="logo-fan" aria-hidden="true"><i></i><i></i><i>'+icon('spade')+'</i></span><span class="logo-word">BluffCards</span>';
