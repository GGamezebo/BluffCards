/* Atlas chrome (non-club mode): catalog drawer, workbench with a device frame, inspector and the
   style page. The map lives in map.js. Every top-level name here starts with «atlas». */

const ATLAS_PHONE = {w:390, h:844};
const ATLAS_DESK = {w:1280, h:800};
const ATLAS_SCENARIOS = [
  ['', 'Выбрать эпизод…'], ['reply', 'Три короля · 6 мест'], ['four', 'Стол на 4'], ['large', '39 карт в руке'], ['pack39', '39 карт в пачке'],
  ['ten', 'Компания на 10'], ['deal', 'Начало круга'], ['last', 'Обязательная проверка'], ['end', 'Последняя четвёрка'],
  ['series', 'Финал турнира'], ['miss', 'Два пропущенных хода'], ['disconnect', 'Потеря связи']
];

const ATLAS = {
  render() {
    atlasCatalog();
    for (const b of document.querySelectorAll('.mast nav button')) {
      const on = b.dataset.view === s.view;
      b.classList.toggle('active', on);
      if (on) b.setAttribute('aria-current', 'page'); else b.removeAttribute('aria-current');
    }
    if (s.view === 'map') { renderMap(); document.title = 'BluffCards · Карта переходов'; return; }
    if (s.view === 'style') { atlasRenderStyle(); document.title = 'BluffCards · Стиль клуба'; return; }
    atlasRenderWorkbench();
    refreshScreen();
  }
};

/* ── Catalog ──────────────────────────────────────────────────────────────── */
function atlasCatalog() {
  const box = $('#catalog'); if (!box) return;
  box.innerHTML =
    '<div class="atlas-cat-head"><b>Каталог экранов</b><span class="atlas-count">' + Object.keys(VIEWS).length + '</span></div>' +
    '<label class="atlas-search"><span class="sr-only">Найти экран</span><input id="searchCatalog" type="search" autocomplete="off" placeholder="Найти экран…" value="' + esc(s.filter) + '"></label>' +
    '<nav id="atlasNav" aria-label="Экраны"></nav>';
  atlasNavItems();
}
function atlasNavItems() {
  const nav = $('#atlasNav'); if (!nav) return;
  const q = s.filter.trim().toLocaleLowerCase();
  let html = '';
  for (const [group, label] of Object.entries(GROUPS)) {
    const items = Object.entries(VIEWS).filter(([id, v]) => v.group === group &&
      (!q || v.title.toLocaleLowerCase().includes(q) || id.includes(q)));
    if (!items.length) continue;
    html += '<div class="atlas-group"><h4>' + label + '<span>' + items.length + '</span></h4>' + items.map(([id, v]) => {
      const on = s.view === 'screens' && id === s.id;
      return '<a class="navlink' + (on ? ' active' : '') + '" href="#' + id + '"' + (on ? ' aria-current="page"' : '') + '>' + v.title + '</a>';
    }).join('') + '</div>';
  }
  nav.innerHTML = html || '<p class="atlas-empty">Экран не найден.</p>';
  const active = nav.querySelector('.active'), box = $('#catalog');
  if (active && box && box.scrollHeight > box.clientHeight) {
    const top = active.offsetTop, bottom = top + active.offsetHeight;
    if (top < box.scrollTop + 80 || bottom > box.scrollTop + box.clientHeight) box.scrollTop = Math.max(0, top - box.clientHeight / 2);
  }
}
document.addEventListener('input', e => {
  if (e.target.id !== 'searchCatalog') return;
  s.filter = e.target.value; atlasNavItems();
});
// Drawer mode (narrow widths): a tap outside the catalog closes it.
document.addEventListener('click', e => {
  const box = $('#catalog');
  if (!box?.classList.contains('open') || box.contains(e.target) || e.target.closest('.catalog-toggle')) return;
  box.classList.remove('open');
});
document.addEventListener('keydown', e => {
  if (e.key === 'Escape') $('#catalog')?.classList.remove('open');
});

/* ── Workbench: topline, stage with a device frame, inspector ─────────────── */
function atlasRenderWorkbench() {
  const v = VIEWS[s.id];
  document.title = 'BluffCards · ' + v.title;
  const device = s.wide
    ? '<div class="device-fit"><div class="device desk"><span class="device-cam" aria-hidden="true"></span><div class="screen" id="screen"></div></div></div>'
    : '<div class="device phone"><div class="screen" id="screen"></div></div>';
  $('#main').innerHTML =
    '<div class="atlas-page">' +
      '<div class="topline"><div class="topline-text">' +
        '<div class="crumb"><a href="index.html?club#home">Войти в клуб ↗</a><span class="crumb-sep" aria-hidden="true">◆</span>' + GROUPS[v.group] + '</div>' +
        '<h1>' + v.title + '</h1></div>' +
        seg('size', [['mobile', 'Телефон'], ['desktop', 'ПК / веб']], s.wide ? 'desktop' : 'mobile') +
      '</div>' +
      '<div class="workbench' + (s.wide ? ' wide' : '') + '">' +
        '<div class="stage" id="atlasStage">' + device + '</div>' +
        atlasInspector(v) +
      '</div>' +
    '</div>';
  atlasFit();
  atlasObserveStage();
}
function atlasInspector(v) {
  const sources = [v.source];
  if (['tournaments', 'final'].includes(s.id)) sources.push('economy');
  if (s.id === 'table') sources.push('reactions');
  const block = (eyebrow, body, cls = '') => '<section class="inspect-block ' + cls + '"><h2 class="eyebrow">' + eyebrow + '</h2>' + body + '</section>';
  return '<aside class="inspector" aria-label="Описание экрана">' +
    block('Описание экрана', '<h3>' + v.title + ' <code>#' + s.id + '</code></h3><p>' + v.description + '</p><p class="inspect-rule">' + v.rule + '</p>', 'about') +
    block('Сценарии стола', '<select id="scenario" class="atlas-select" aria-label="Открыть эпизод стола">' +
      ATLAS_SCENARIOS.map(([k, label]) => '<option value="' + k + '">' + label + '</option>').join('') + '</select>' +
      '<p class="inspect-note">Эпизод открывает стол с заданной раздачей. В атласе соперник ходит по кнопке, в клубе — сам.</p>') +
    block('Переходы', v.links.length ? '<div class="inspect-links">' + v.links.map(id => jump(id)).join('') + '</div>' : '<p class="inspect-note">Переходов нет.</p>') +
    block('Основание', '<div class="inspect-sources">' + sources.map(id => atlasSource(id)).join('') + '</div>') +
  '</aside>';
}
const atlasSource = (id, label = SOURCES[id] || id) => '<a class="atlas-source" href="../../' + id + '.md" target="_blank" rel="noopener">' + label + ' <span aria-hidden="true">↗</span></a>';

/* Desktop preview: the screen keeps its real 1280×800 CSS size (container queries see 1280),
   the frame is scaled down to the stage width. */
let atlasStageObserver = null, atlasStageWidth = 0;
function atlasFit() {
  const stage = $('#atlasStage'), fit = stage?.querySelector('.device-fit'), dev = fit?.querySelector('.device');
  if (!dev) return;
  const cs = getComputedStyle(stage);
  const avail = stage.clientWidth - parseFloat(cs.paddingLeft) - parseFloat(cs.paddingRight);
  atlasStageWidth = avail;
  const w = dev.offsetWidth, h = dev.offsetHeight;
  const k = Math.max(.2, Math.min(1, avail / w));
  dev.style.transform = 'scale(' + k + ')';
  fit.style.width = Math.floor(w * k) + 'px';
  fit.style.height = Math.ceil(h * k) + 'px';
  fit.dataset.scale = k.toFixed(2);
}
function atlasObserveStage() {
  atlasStageObserver?.disconnect();
  const stage = $('#atlasStage');
  if (!stage || !s.wide || typeof ResizeObserver === 'undefined') return;
  // Only width matters; refitting changes the stage height, so skip those notifications.
  atlasStageObserver ??= new ResizeObserver(entries => {
    const width = entries.at(-1).contentRect.width;
    if (Math.abs(width - atlasStageWidth) < .5) return;
    clearTimeout(atlasFit.timer); atlasFit.timer = setTimeout(atlasFit, 0);
  });
  atlasStageObserver.observe(stage);
}
// Viewport changes refit too (atlasFit is a no-op without the desktop frame).
window.addEventListener('resize', () => atlasFit());

/* ── Style page ───────────────────────────────────────────────────────────── */
const ATLAS_PALETTE = [
  ['Ночь', 'Фон зала и панелей', ['--night-0', '--night-1', '--night-2', '--night-3']],
  ['Сукно', 'Бирюзовый стол, карточка «4 игрока»', ['--felt-hi', '--felt', '--felt-mid', '--felt-edge']],
  ['Ночная синь', 'Рубашки, карточка «6 игроков»', ['--navy-hi', '--navy', '--navy-mid', '--navy-lo']],
  ['Красный', 'Минусы, блеф, вторые кнопки', ['--wine-hi', '--wine', '--wine-mid', '--wine-lo']],
  ['Золото', 'Рамки, главное действие', ['--gold-hi', '--gold', '--gold-mid', '--gold-lo']],
  ['Старая бумага', 'Лицо карты, карта заявки, текст', ['--cream-hi', '--cream', '--cream-mid', '--sepia']],
  ['Правда / блеф', 'Итог проверки', ['--truth', '--truth-deep', '--bluff', '--bluff-deep']]
];
const ATLAS_PRINCIPLES = [
  ['Мало подписей', 'Крупные основные действия: одна золотая кнопка на экран, остальное — тонкая рамка.'],
  ['Карта заявки', 'Закрытые карты последней пачки — старая бумага с заявленным номиналом и большим «?», а не настоящая карта. Над тем, кто заявил, — реплика «Пятёрки!»: только номинал, количество видно на столе.'],
  ['Рамки ар-деко', 'Карточки, табличка стола и панели — двойная золотая линия со срезанными углами; сукно — с орнаментом в углах.'],
  ['Без кнопки «Не верю»', 'Проверка начинается вытягиванием одной карты из последней пачки на столе.'],
  ['Ход — в панели игрока', 'Плашка «Ваш ход» становится золотой кнопкой «Перевести» или «Объявить», когда выбраны карты, и не прыгает между фазами.'],
  ['Пачка веером', 'До 13 карт — один веер, больше — два на одном центре: у каждой из 39 карт виден и нажимается угол с номиналом.'],
  ['Номиналы — по делу', 'Постоянной полосы номиналов нет: номиналы видны при открытии круга, а собранная четвёрка на миг выезжает полосой и улетает в свою клетку.'],
  ['Стол не растёт', 'Размеры стола и карт не меняются при увеличении руки — до 39 карт.'],
  ['Ранги стопками', 'Карты одного ранга лежат друг над другом со смещением вниз; соседние стопки перекрываются по горизонтали.']
];
function atlasRenderStyle() {
  const swatches = ATLAS_PALETTE.map(([name, role, tokens]) =>
    '<article class="swatch-card"><div class="swatch-strip">' + tokens.map(t => '<i style="background:var(' + t + ')"></i>').join('') + '</div>' +
    '<div class="swatch-meta"><b>' + name + '</b><small>' + role + '</small><ul>' +
    tokens.map(t => '<li><code>' + t + '</code><span data-token="' + t + '"></span></li>').join('') + '</ul></div></article>').join('');
  const specimen = (title, body, cls = '') => '<section class="specimen"><h3 class="eyebrow">' + title + '</h3><div class="screen specimen-body ' + cls + '">' + body + '</div></section>';
  $('#main').innerHTML =
    '<div class="atlas-page atlas-style">' +
      '<div class="topline"><div class="topline-text"><div class="crumb">Атлас игры<span class="crumb-sep" aria-hidden="true">◆</span>Визуальная система</div><h1>Закрытый клуб</h1></div>' +
        '<a class="atlas-enter" href="index.html?club#home">Войти в клуб <span aria-hidden="true">↗</span></a></div>' +
      '<section class="style-hero">' + art('hero.webp', 'Игроки клуба в полутени') +
        '<div class="style-hero-text"><p class="style-claim">У каждого свои правила.</p><p>Нуарный комикс в закрытом клубе: ночной город, бирюзовое сукно, тёмно-синие рубашки с золотой решёткой, старая бумага карт и тонкие золотые рамки ар-деко. Подписей мало, главное действие видно сразу.</p></div></section>' +

      '<h2 class="style-h2">Палитра</h2><div class="swatch-grid">' + swatches + '</div>' +

      '<h2 class="style-h2">Шрифты</h2><div class="type-grid">' +
        '<article class="type-card"><span class="eyebrow">Playfair Display · заголовки</span><p class="type-display">BluffCards</p><p class="type-sub">Турниры · На вылет</p></article>' +
        '<article class="type-card"><span class="eyebrow">Playfair Display · реплика заявки</span><p class="type-claim">Короли!</p><p class="type-sub">Маша, над портретом</p></article>' +
        '<article class="type-card"><span class="eyebrow">Орнамент · капитель</span><div class="screen specimen-inline">' + ornament('Одна партия') + '</div><p class="type-sub">Разделы экрана, золото между линиями</p></article>' +
        '<article class="type-card"><span class="eyebrow">Manrope · интерфейс</span><p class="type-ui"><b>Перевести</b> · Победителю 120</p><p class="type-body">Подписи, счёт и кнопки. Цифры моноширинные, чтобы фишки и таймер не прыгали.</p></article>' +
      '</div>' +

      '<h2 class="style-h2">Компоненты</h2><div class="specimen-grid">' +
        specimen('Кнопки', '<div class="specimen-col">' + btn('noop', 'Играть', 'gold') + btn('noop', 'Перевести', 'wine') + btn('noop', 'Все турниры', 'ghost') + '</div>') +
        specimen('Фишки, ярлык, орнамент', '<div class="specimen-col">' + '<div class="row wrap">' + coins(1015, 'pill') + tag('Бесплатно') + tag('На вылет', 'wine') + '</div>' + ornament('Одна партия') + '</div>') +
        specimen('Панель', '<div class="frame specimen-frame"><strong>4 игрока</strong><small>Победителю ' + coins(120) + '</small>' + btn('noop', 'Играть', 'gold slim') + '</div>') +
        specimen('Портреты', '<div class="row wrap specimen-faces">' + [1, 2, 3, 4, 5].map(id => face(id)).join('') + '</div><div class="row wrap specimen-faces">' + face(0, 'lg') + '</div>') +
        specimen('Карты', '<div class="specimen-cards">' + card(44) + card(21) + card(8) + '</div>', 'specimen-wide') +
        specimen('Карты заявки и рубашка', '<div class="specimen-cards">' + backCard('К') + backCard('К') + backCard() + '</div>', 'specimen-wide') +
      '</div>' +

      '<h2 class="style-h2">Принципы</h2><ol class="principles">' + ATLAS_PRINCIPLES.map(([t, d]) => '<li><b>' + t + '</b><span>' + d + '</span></li>').join('') + '</ol>' +

      '<h2 class="style-h2">Эскизы и источники</h2><div class="style-refs">' +
        '<a class="ref-shot" href="../../style-studies/noir-club/menu-and-tournaments.png" target="_blank" rel="noopener"><img src="../../style-studies/noir-club/menu-and-tournaments.png" alt="Эскиз: главная и турниры" loading="lazy"><span>Главная и турниры ↗</span></a>' +
        '<a class="ref-shot" href="../../style-studies/noir-club/gameplay-39-cards.png" target="_blank" rel="noopener"><img src="../../style-studies/noir-club/gameplay-39-cards.png" alt="Эскиз: стол на 6 мест, 39 карт в руке" loading="lazy"><span>Стол · 39 карт ↗</span></a>' +
        '<div class="ref-list">' +
          '<a class="atlas-source" href="../../style-studies/noir-club/README.md" target="_blank" rel="noopener">Описание стиля «Закрытый клуб» <span aria-hidden="true">↗</span></a>' +
          '<a class="atlas-source" href="../bright-tabletop/index.html">Прежний атлас «Яркая настолка» <span aria-hidden="true">↗</span></a>' +
          Object.keys(SOURCES).map(k => atlasSource(k)).join('') +
        '</div></div>' +
    '</div>';
  const root = getComputedStyle(document.documentElement);
  for (const el of document.querySelectorAll('#main [data-token]')) el.textContent = root.getPropertyValue(el.dataset.token).trim();
}
