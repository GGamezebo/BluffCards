/* Player hand: rank stacks, selection chip and swipe selection.
   All present ranks lie in one row (higher ranks overlap lower ones from the right), equal ranks
   stack downward so every card keeps its corner index visible. A press selects at once; dragging
   applies the same choice to every crossed card. Sizes live in css/hand.css. */

const handCardsWord = n => n%10===1&&n%100!==11?'карта':n%10>=2&&n%10<=4&&(n%100<12||n%100>14)?'карты':'карт';

function handMarkup(hand,selecting){
  const stacks=RANKS.map((_,rank)=>hand.filter(c=>rankOf(c)===rank)).filter(cards=>cards.length);
  const groups=stacks.map((cards,si)=>'<div class="rank-stack" role="group" aria-label="'+RANKS[rankOf(cards[0])]+' · '+cards.length+' '+handCardsWord(cards.length)+'" style="--stack-count:'+cards.length+';--stack-i:'+si+'">'+
    cards.map((c,i)=>'<div class="stack-card" style="--stack-index:'+i+'">'+card(c,selecting?'select:'+c:'',s.selected.has(c))+'</div>').join('')+'</div>').join('');
  const n=s.selected.size;
  const tools='<div class="hand-tools'+(selecting?'':' idle')+'">'+
    '<span class="hand-count" '+(n?'':'hidden')+'>'+icon('cards')+'<span class="hand-sr">Выбрано </span><b>'+n+'</b></span>'+
    '<button class="clear-hand" data-act="clearHand" aria-label="Снять выбор со всех карт" title="Снять выбор" '+(selecting&&n?'':'disabled')+'>'+icon('refresh')+'</button></div>';
  const maxStack=Math.max(1,...stacks.map(cards=>cards.length));
  return tools+'<div id="player-hand" class="hand-spread rank-stacks" style="--rank-count:'+Math.max(1,stacks.length)+';--count:'+hand.length+';--max-stack:'+maxStack+'">'+groups+'</div>';
}

function updateHandSelection(){
  const n=s.selected.size;
  for(const button of document.querySelectorAll('#player-hand button[data-act^="select:"]')){
    const on=s.selected.has(Number(button.dataset.act.split(':')[1]));
    button.classList.toggle('selected',on);
    button.setAttribute('aria-pressed',String(on));
  }
  const tools=$('.hand-tools');
  if(tools){
    const chip=tools.querySelector('.hand-count');
    if(chip){chip.hidden=!n;chip.querySelector('b').textContent=n;}
    const clear=tools.querySelector('[data-act="clearHand"]');
    if(clear)clear.disabled=!n||tools.classList.contains('idle');
  }
  // The table owns its action button and instruction text; fall back to the old atlas wording.
  if(typeof tableSyncControls==='function'){tableSyncControls();return;}
  const foot=$('.gamefoot');
  if(foot&&typeof controls==='function')foot.innerHTML=controls();
  const t=s.table,status=$('.motion-status');
  if(!status||(typeof motionRun!=='undefined'&&motionRun)||t.players[t.actor]?.id!==0||!['open','reply'].includes(t.phase))return;
  status.textContent=t.phase==='open'
    ?(!n?'Выберите карты в руке':s.claim===null?'Выберите номинал':'Готово — объявите свой ход')
    :(n&&!t.mandatory?'Переведите выбранные карты':'Откройте одну карту');
}

/* Swipe selection. Listeners sit on the document because the hand is re-rendered often.
   handGesture = {pointer, mode:'select'|'deselect', x, y, seen:Set of card ids crossed so far}. */
let handGesture=null;
let handGestureMute=0; // pointer clicks inside the hand before this time belong to a gesture
function handGestureCard(node){
  const el=node?.closest?.('#player-hand button[data-act^="select:"]');
  return el&&!el.disabled&&!el.closest('[inert]')?el:null;
}
function handGestureCross(el){
  const g=handGesture;
  if(!g||!el)return false;
  const id=Number(el.dataset.act.split(':')[1]);
  if(g.seen.has(id))return false;
  g.seen.add(id);
  if(g.mode==='select')s.selected.add(id);else s.selected.delete(id);
  return true;
}
function handGestureEnd(){
  if(!handGesture)return;
  handGesture=null;
  handGestureMute=performance.now()+600;
}
document.addEventListener('pointerdown',e=>{
  handGestureEnd();
  if(e.button!==0||!e.isPrimary)return;
  const el=handGestureCard(e.target);
  if(!el)return;
  if(e.pointerType==='mouse')e.preventDefault(); // no text selection or focus jump while dragging
  handGesture={pointer:e.pointerId,mode:el.classList.contains('selected')?'deselect':'select',x:e.clientX,y:e.clientY,seen:new Set()};
  handGestureMute=Infinity;
  if(handGestureCross(el))updateHandSelection();
});
document.addEventListener('pointermove',e=>{
  const g=handGesture;
  if(!g||e.pointerId!==g.pointer)return;
  // Sample the path between two events so a fast swipe does not skip narrow card strips.
  const dx=e.clientX-g.x,dy=e.clientY-g.y,steps=Math.max(1,Math.ceil(Math.hypot(dx,dy)/6));
  let changed=false;
  for(let i=1;i<=steps;i++)changed=handGestureCross(handGestureCard(document.elementFromPoint(g.x+dx*i/steps,g.y+dy*i/steps)))||changed;
  g.x=e.clientX;g.y=e.clientY;
  if(changed)updateHandSelection();
});
document.addEventListener('pointerup',e=>{if(handGesture&&e.pointerId===handGesture.pointer)handGestureEnd();});
document.addEventListener('pointercancel',handGestureEnd);
window.addEventListener('blur',handGestureEnd);
document.addEventListener('touchmove',e=>{if(handGesture)e.preventDefault();},{passive:false});
document.addEventListener('contextmenu',e=>{if(e.target.closest?.('#player-hand'))e.preventDefault();});
// The press already toggled the card: swallow the pointer click so act('select:…') does not undo it.
// Keyboard activation (detail 0) still goes through act().
window.addEventListener('click',e=>{
  if(!e.detail||performance.now()>=handGestureMute||!e.target.closest?.('#player-hand'))return;
  handGestureMute=0;
  e.preventDefault();e.stopImmediatePropagation();
},true);
