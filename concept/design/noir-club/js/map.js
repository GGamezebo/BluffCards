// Dialog deep links reuse the same actions as the buttons in the prototype.
const MAP_DIALOGS={
  'table-menu':{title:'Меню стола',host:'table',action:'menu',next:['history','reactions','offline','away','round','leave']},
  history:{title:'История ходов',host:'table',action:'history'},
  'rank-info':{title:'Состояние номинала',host:'table',action:'rankinfo:0'},
  report:{title:'Жалоба на игрока',host:'player',action:'report'},
  block:{title:'Блокировка игрока',host:'player',action:'block'},
  'lesson-done':{title:'Миссия пройдена',host:'draw',next:['home'],open(){showLessonResult();}},
  'pro-entry':{title:'Подтверждение взноса',host:'tournaments',action:'paidSeat:100',next:['search']},
  'new-group':{title:'Новая компания',host:'friends',action:'newGroup',next:['room']},
  'invite-link':{title:'Ссылка комнаты',host:'invite',open(){showInviteLink();}},
  'link-account':{title:'Привязка аккаунта',host:'account',action:'provider:Google'},
  'delete-account':{title:'Удаление аккаунта',host:'account',action:'delete',next:['welcome']}
};
const mapNodes=Object.fromEntries(Object.entries(VIEWS).map(([id,v])=>[id,{...v,links:new Set(v.links)}]));
for(const [id,dialog] of Object.entries(MAP_DIALOGS)){
  mapNodes[id]={title:dialog.title,group:VIEWS[dialog.host].group,links:new Set([dialog.host,...(dialog.next||[])]),dialog:true};
  mapNodes[dialog.host].links.add(id);
}
// Shared actions on the board and in the application header/footer.
const boardScreens=['table','declare','transfer','check','reveal','draw'];
const commonNav=['home'];
const dockScreens=['home','welcome','tournaments','friends','join','leaders','account'];
for(const id of dockScreens){
  for(const dest of ['home','friends','leaders','account'])if(dest!==id)mapNodes[id].links.add(dest);
}
for(const id of boardScreens){
  for(const dest of ['table-menu','rank-info','player','reactions'])mapNodes[id].links.add(dest);
}
const mapGroups={...GROUPS};
let mapFocus='table';
let mapGroup='all';
let mapMode='flow'; // 'flow' — diagram (map-flow.js), 'list' — cards with their destinations
function mapAnchor(id){
  const n=mapNodes[id];
  return '<a class="map-link'+(n.dialog?' is-dialog':'')+'" data-group="'+n.group+'" href="#'+id+'">'+n.title+'</a>';
}
function mapConnections(id){
  const links=new Set(mapNodes[id].links);
  if(VIEWS[id] && !boardScreens.includes(id))for(const dest of commonNav)if(dest!==id)links.add(dest);
  return links;
}
function drawConnections(){
  const node=mapNodes[mapFocus];
  const incoming=Object.keys(mapNodes).filter(id=>mapConnections(id).has(mapFocus));
  const outgoing=[...mapConnections(mapFocus)];
  const side=(title,ids,cls)=>'<section class="map-side '+cls+'"><h3><span>'+title+'</span><b>'+ids.length+'</b></h3><div class="map-chips">'+(ids.length?ids.map(mapAnchor).join(''):'<span class="map-none">Первый экран</span>')+'</div></section>';
  $('#connections').innerHTML=side('Откуда можно попасть',incoming,'from')+
    '<div class="map-center" data-group="'+node.group+'"><span class="map-center-kind">'+(node.dialog?'Окно поверх экрана':'Выбранный экран')+'</span><a href="#'+mapFocus+'">'+node.title+' <span aria-hidden="true">↗</span></a><small>'+mapGroups[node.group]+'</small></div>'+
    side('Куда можно перейти',outgoing,'to');
  $('#focus-map-node').value=mapFocus;
  for(const c of document.querySelectorAll('.map-card'))c.classList.toggle('focused',c.querySelector('[data-map-focus]')?.dataset.mapFocus===mapFocus);
}
function renderMap(){
  const options=Object.entries(mapGroups).map(([group,title])=>'<optgroup label="'+title+'">'+Object.entries(mapNodes).filter(([,n])=>n.group===group).map(([id,n])=>'<option value="'+id+'">'+n.title+(n.dialog?' · окно':'')+'</option>').join('')+'</optgroup>').join('');
  const screens=Object.values(mapNodes).filter(n=>!n.dialog).length,dialogs=Object.values(mapNodes).length-screens;
  const sections=Object.entries(mapGroups).filter(([g])=>mapGroup==='all'||g===mapGroup).map(([g,title])=>{
    const nodes=Object.entries(mapNodes).filter(([,n])=>n.group===g);
    return '<section class="map-section" data-group="'+g+'"><header class="map-section-head"><h2>'+title+'</h2><span>'+nodes.length+'</span></header><div class="map-deck">'+nodes.map(([id,n])=>{
      const links=[...n.links];
      return '<article class="map-card'+(n.dialog?' dialog-card':'')+(id===mapFocus?' focused':'')+'" data-group="'+g+'"><div class="map-card-head"><a href="#'+id+'"><span class="map-card-kind">'+(n.dialog?'Окно':'Экран')+'</span><span class="map-card-title">'+n.title+'</span></a><button data-map-focus="'+id+'" aria-label="Показать все связи: '+n.title+'" title="Все связи">'+icon('link')+'</button></div><div class="map-destinations"><span class="map-arrow" aria-label="Переходы">→</span><div class="map-chips">'+links.map(mapAnchor).join('')+'</div></div></article>';
    }).join('')+'</div></section>';
  }).join('');
  const flow=mapMode==='flow';
  const modes='<div class="map-filter map-mode" role="group" aria-label="Вид карты">'+[['flow','Схема'],['list','Список']].map(([m,label])=>'<button aria-pressed="'+(mapMode===m)+'" data-map-mode="'+m+'">'+label+'</button>').join('')+'</div>';
  const intro=flow
    ?'Все экраны первого релиза живыми миниатюрами. Наведите на экран — подсветятся его переходы, нажмите — связи закрепятся и появятся списком под схемой. Название открывает экран, строки с ромбом — окна поверх него. Полотно тянется мышью, Ctrl + колесо меняет масштаб.'
    :'Название открывает экран или окно. Кнопка со звеньями показывает все его входящие и исходящие переходы.';
  const connection='<section class="connection-box"><div class="connection-head"><label for="focus-map-node">Связи окна</label><select id="focus-map-node" class="atlas-select">'+options+'</select></div><div id="connections" class="connections"></div></section>';
  const list='<div class="map-toolbar"><h2 class="style-h2">Все окна</h2><div class="map-filter" role="group" aria-label="Раздел">'+[['all','Все разделы'],...Object.entries(mapGroups)].map(([g,label])=>'<button aria-pressed="'+(mapGroup===g)+'" data-map-group="'+g+'">'+label+'</button>').join('')+'</div></div>'+
    sections+
    '<section class="map-section map-common"><header class="map-section-head"><h2>Общая навигация</h2></header><p class="map-note">Логотип и значок аккаунта доступны в шапке вне игрового стола.</p><div class="map-chips">'+commonNav.map(mapAnchor).join('')+'</div></section>';
  $('#main').innerHTML='<div class="atlas-page atlas-map"><div class="topline"><div class="topline-text"><div class="crumb">Атлас игры<span class="crumb-sep" aria-hidden="true">◆</span>Навигация</div><h1>Карта переходов</h1></div><p class="map-totals"><b>'+screens+'</b> экранов <span aria-hidden="true">·</span> <b>'+dialogs+'</b> окон</p></div>'+
    '<div class="map-intro-row"><p class="map-intro">'+intro+'</p>'+modes+'</div>'+
    (flow?flowMarkup()+connection:connection+list)+'</div>';
  if(flow)flowMount();
  drawConnections();
}
document.addEventListener('click',e=>{
  const b=e.target.closest('[data-map-focus],[data-map-group],[data-map-mode]');
  if(!b)return;
  if(b.dataset.mapMode){
    mapMode=b.dataset.mapMode;renderMap();
    document.querySelector('[data-map-mode="'+mapMode+'"]').focus({preventScroll:true});
  }else if(b.dataset.mapFocus){
    mapFocus=b.dataset.mapFocus;drawConnections();$('#focus-map-node').focus();
  }else{
    mapGroup=b.dataset.mapGroup;renderMap();
    document.querySelector('[data-map-group="'+mapGroup+'"]').focus({preventScroll:true});
  }
});
document.addEventListener('change',e=>{
  if(e.target.id!=='focus-map-node')return;
  mapFocus=e.target.value;drawConnections();
  // On the diagram the chosen window also stays lit; a dialog lights its host screen.
  if(mapMode==='flow'&&$('.flow-board')){flowPinned=FLOW_LAYOUT[mapFocus]?mapFocus:MAP_DIALOGS[mapFocus]?.host||null;flowTrace(flowPinned);}
});
