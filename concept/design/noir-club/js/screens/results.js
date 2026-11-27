/* Result screens: deal standings (round), table final, watching after leaving the deal, knock-out.
   Same buttons and conditions as resultHtml / winnersBanner / appBody(watch|eliminated) in the
   «Яркая настолка» atlas; only the look is new. */

// Thumbs-up for «Уважение» (not in the shared ICONS set).
const resultsThumb='<svg class="ico" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true" focusable="false"><path d="M2.6 10.2h3.2v10H2.6zM7.4 10.2l4.3-6.4c.4-.6 1.2-.8 1.8-.4.8.5 1.1 1.4.9 2.3L13.7 9h5.2c1.2 0 2.1 1.1 1.9 2.3l-1.3 7.2c-.2 1-1 1.7-2 1.7H7.4z"/></svg>';

// Direct links and in-game buttons both land here; without a finished deal show the demo one.
function resultsData(){if(!s.roundResult)demoResult();return s.roundResult;}
const resultsJoin=names=>names.length<2?names.join(''):names.slice(0,-1).join(', ')+' и '+names.at(-1);
const resultsSigned=n=>n>0?'+'+n:n<0?'−'+Math.abs(n):'0';
const resultsMinusWord=n=>n%10===1&&n%100!==11?'минус':n%10>=2&&n%10<=4&&(n%100<12||n%100>14)?'минуса':'минусов';
const resultsMinus=(n,cls='')=>'<span class="results-minus '+cls+'" aria-label="'+n+' '+resultsMinusWord(n)+'">'+icon('minus')+'<b>'+(n?'−'+n:'0')+'</b></span>';
const resultsHead=title=>'<div class="results-head"><span aria-hidden="true"></span><h3>'+title+'</h3><span aria-hidden="true"></span></div>';
// Shared .poster frame with room for a decoration layer and extra rows under the subtitle.
const resultsPoster=(tone,media,title,sub,extra='',deco='')=>'<div class="poster tone-'+tone+' results-poster">'+deco+'<div class="poster-media">'+media+'</div><strong>'+title+'</strong><small>'+sub+'</small>'+extra+'</div>';

/* ── Итог раздачи ─────────────────────────────────────────────────────────── */
function resultsRound(){
  const r=resultsData(),series=s.mode==='series';
  const rows=r.sorted.map((p,i)=>{
    const out=series&&r.out.includes(p.id);
    return '<li class="frame results-row'+(p.id===0?' is-me':'')+(out?' is-out':'')+'" style="--i:'+i+'">'+
      '<span class="results-place">'+(i+1)+'</span>'+face(p.id)+'<span class="results-name">'+esc(p.name)+'</span>'+
      '<span class="results-score">'+(out?tag('выбыл','wine'):'')+resultsMinus(p.minus.length)+'</span></li>';
  }).join('');
  return '<div class="results-col">'+
    '<section class="frame results-deal">'+tag(namesOf(s.mode))+'<h2>Раздача '+s.party+'</h2><p>Все 13 номиналов собраны</p>'+
      '<div class="results-ranks" aria-hidden="true">'+RANKS.map(rank=>'<i>'+rank+'</i>').join('')+'</div></section>'+
    (series?'<p class="results-rule">'+icon('mask')+'<span>На вылет: выбывают игроки с максимумом минусов</span></p>':'')+
    '<ol class="results-standings" aria-label="Места в раздаче">'+rows+'</ol></div>';
}
function resultsRoundFooter(){
  const r=resultsData(),canContinue=s.mode==='series'&&r.alive.length>1,lost=canContinue&&r.out.includes(0);
  if(lost)return btn('go:eliminated','Ваш результат · вылет','gold wide');
  return canContinue?btn('nextDeal','Следующая раздача'+icon('arrow'),'gold wide'):btn('endTable',icon('trophy')+'Итог стола','gold wide');
}

/* ── Итог стола ───────────────────────────────────────────────────────────── */
function resultsFinal(){
  resultsData();
  const groups=placements(),reward=resultReward(),top=groups[0]||[],match=s.format==='match';
  const placeOf=i=>1+groups.slice(0,i).flat().length;
  const banner='<section class="results-banner"><span class="results-medal" aria-hidden="true">'+icon('crown')+'</span>'+
    '<div class="results-trophy">'+art('trophy.webp','Кубок победителя')+'</div>'+
    '<div class="results-winners">'+top.map(id=>face(id,top.length>2?'lg':'xl')).join('')+'</div>'+
    '<strong'+(top.length>2?' class="many"':'')+'>'+esc(resultsJoin(top.map(id=>NAMES[id])))+'</strong>'+
    '<small>Первое место · <b>ваше место '+reward.place+'</b></small></section>';
  const places='<ol class="frame results-places" aria-label="Места за столом">'+groups.map((ids,i)=>
    '<li class="'+(ids.includes(0)?'is-me':'')+'" style="--i:'+i+'"><span class="results-place">'+placeOf(i)+'</span>'+
    '<span class="results-faces">'+ids.map(id=>face(id,'sm')).join('')+'</span>'+
    '<span class="results-name">'+esc(resultsJoin(ids.map(id=>NAMES[id])))+'</span>'+(i===0?icon('crown','results-crown'):'<i></i>')+'</li>').join('')+'</ol>';
  const prize='<section class="frame results-prize'+(match?'':' solo')+'">'+
    '<div><small>Ваш выигрыш</small>'+coins(reward.coins,'big')+'</div>'+
    (match?'<div><small>Очки лиги</small><b class="results-pts'+(reward.pts<0?' neg':'')+'">'+resultsSigned(reward.pts)+'</b></div>':'')+'</section>';
  const others=groups.flat().filter(id=>id!==0);
  const respect=others.length?'<section class="results-respect">'+resultsHead('Уважение соперникам')+'<div class="results-chips">'+others.map(id=>{
    const on=s.respect.has(id);
    return '<button class="btn ghost slim results-chip'+(on?' on':'')+'" data-act="respect:'+id+'" aria-pressed="'+on+'" '+(on?'disabled ':'')+
      'aria-label="Уважение: '+esc(NAMES[id])+'">'+face(id,'sm')+'<span>'+esc(NAMES[id])+'</span>'+(on?icon('check'):resultsThumb)+'</button>';
  }).join('')+'</div><p class="mini">Одно уважение каждому сопернику за партию</p></section>':'';
  return '<div class="results-final">'+banner+places+prize+respect+'</div>';
}
const resultsFinalFooter=()=>btn('again',icon('refresh')+'Ещё раз','gold wide')+btn('go:home',icon('home')+'На главную','ghost wide');

/* ── Наблюдение: своя рука и колода пусты, раздача идёт дальше ────────────── */
function resultsWatch(){
  const minus=s.table.players.find(p=>p.id===0)?.minus.length||0;
  const empty='<div class="results-empty" aria-hidden="true"><span><i>0</i>Колода</span><span><i>0</i>Рука</span></div>';
  return '<div class="results-col results-solo results-watch">'+
    resultsPoster('night','<span class="results-portrait">'+face(0,'xl')+'<i class="results-eye">'+icon('eye')+'</i></span>','Вы вышли из раздачи','Колода и рука пусты',empty)+
    '<div class="frame results-stat"><span>Ваши минусы</span>'+resultsMinus(minus,'lg')+'</div></div>';
}
const resultsWatchFooter=()=>btn('resume',icon('eye')+'Наблюдать за столом','gold wide')+(clubMode?'':btn('fastEnd','Показать итог раздачи','ghost wide'));

/* ── Вылет из турнира ─────────────────────────────────────────────────────── */
function resultsEliminated(){
  const r=resultsData(),minus=r.sorted.find(p=>p.id===0)?.minus.length||0;
  const alive='<div class="frame results-alive">'+resultsHead('Продолжают')+'<div><span class="results-faces">'+r.alive.map(id=>face(id,'sm')).join('')+'</span>'+
    '<b>'+esc(r.alive.map(id=>NAMES[id]).join(', '))+'</b></div></div>';
  return '<div class="results-col results-solo results-out">'+
    resultsPoster('wine','<span class="results-portrait is-out">'+face(0,'xl')+'<i class="results-seal" aria-label="'+minus+' '+resultsMinusWord(minus)+'">−'+minus+'</i></span>',
      'Вы выбыли','Раздача '+s.party,tag('На вылет','wine'),'<span class="results-medal" aria-hidden="true">'+icon('mask')+'</span>')+alive+'</div>';
}
function resultsEliminatedFooter(){
  const more=resultsData().alive.length>1;
  return btn(more?'nextDeal':'endTable',more?icon('eye')+'Наблюдать за следующей раздачей':icon('trophy')+'Итог турнира','gold wide')+
    btn('go:home',icon('home')+'На главную','ghost wide');
}

SCREENS.round={render:resultsRound,footer:resultsRoundFooter,header:'title',dock:false,back:''};
SCREENS.final={render:resultsFinal,footer:resultsFinalFooter,header:'title',dock:false,back:''};
SCREENS.watch={render:resultsWatch,footer:resultsWatchFooter,header:'title',dock:false,back:''};
SCREENS.eliminated={render:resultsEliminated,footer:resultsEliminatedFooter,header:'title',dock:false,back:''};
