/* Transition diagram: a live miniature of every screen on a board, curves for the transitions.
   Cards are hand-placed on a grid (column, row); every size below is fixed, so edge geometry is
   computed from the layout instead of measured. The list view and the connection box live in map.js.
   Global shortcuts (bottom dock in the lobby, table menu and seats at the table) are left out and
   named in the legend, otherwise they would cover the board. */

// Lobby on the upper left, the game loop on the right (table → check → reveal → draw → table),
// friends below the lobby, the end of a deal below the loop, table service on the far right.
const FLOW_LAYOUT = {
  account: [1, 0], leaders: [2, 0], player: [3, 0], reactions: [4, 0], declare: [5, 0], transfer: [6, 0], offline: [7, 0],
  loading: [0, 1], welcome: [1, 1], home: [2, 1], tournaments: [3, 1], search: [4, 1], table: [5, 1], check: [6, 1], away: [7, 1],
  join: [1, 2], friends: [2, 2], final: [3, 2], round: [4, 2], draw: [5, 2], reveal: [6, 2], leave: [7, 2],
  queue: [1, 3], invite: [2, 3], room: [3, 3], eliminated: [4, 3], watch: [5, 3]
};
// Board geometry in board pixels (before zoom). A screen miniature is the 390×844 phone scaled down.
const FLOW_GEO = { col: 156, row: 400, left: 40, top: 40, bottom: 48, right: 40, thumbW: 96, thumbH: 208, pad: 7, gap: 6, title: 34, chip: 26, chipGap: 4 };
const FLOW_ZOOM = { min: .3, max: 1.5, step: 1.2, phoneMin: .5 };
let flowZoom = null;         // null until the first mount, then kept while the page lives
let flowZoomTouched = false; // the user zoomed by hand: keep the zoom on resize
let flowPinned = null;       // screen whose connections stay lit after a click
let flowThumbs = null;       // rendered miniature markup, built once

const flowCardW = () => FLOW_GEO.thumbW + 2 * FLOW_GEO.pad;
function flowDialogsOf(id) { return Object.entries(MAP_DIALOGS).filter(([, d]) => d.host === id); }
function flowCardH(id) {
  const n = flowDialogsOf(id).length, g = FLOW_GEO;
  return g.pad + g.thumbH + g.gap + g.title + (n ? g.chipGap + n * g.chip : 0) + g.pad;
}
function flowBox(id) {
  const [c, r] = FLOW_LAYOUT[id], g = FLOW_GEO;
  const x = g.left + c * g.col, y = g.top + r * g.row;
  return { id, c, r, x, y, w: flowCardW(), h: flowCardH(id), mid: y + g.pad + g.thumbH / 2 };
}
function flowSize() {
  const g = FLOW_GEO, ids = Object.keys(FLOW_LAYOUT);
  const cols = Math.max(...ids.map(id => FLOW_LAYOUT[id][0])), rows = Math.max(...ids.map(id => FLOW_LAYOUT[id][1]));
  const lastRow = Math.max(...ids.filter(id => FLOW_LAYOUT[id][1] === rows).map(flowCardH));
  return { w: g.left + cols * g.col + flowCardW() + g.right, h: g.top + rows * g.row + lastRow + g.bottom };
}

/* Edges: every link of the catalog, a pair of opposite links becomes one double-headed curve.
   A dialog adds a dashed edge only where it leads somewhere its host screen does not. */
function flowEdges() {
  const edges = new Map();
  const add = (from, to, dialog = '') => {
    if (!FLOW_LAYOUT[from] || !FLOW_LAYOUT[to] || from === to) return;
    const back = edges.get(to + '|' + from);
    if (back && !dialog && !back.dialog) { back.both = true; return; }
    if (!edges.has(from + '|' + to)) edges.set(from + '|' + to, { from, to, both: false, dialog });
  };
  for (const [id, v] of Object.entries(VIEWS)) for (const to of v.links) add(id, to);
  for (const [id, d] of Object.entries(MAP_DIALOGS))
    for (const to of d.next || []) if (VIEWS[to] && !VIEWS[d.host].links.includes(to)) add(d.host, to, id);
  // A double-headed curve is drawn in its forward direction (left to right, then top to bottom).
  for (const e of edges.values()) {
    const [ac, ar] = FLOW_LAYOUT[e.from], [bc, br] = FLOW_LAYOUT[e.to];
    if (e.both && (bc < ac || (bc === ac && br < ar))) [e.from, e.to] = [e.to, e.from];
  }
  return [...edges.values()];
}

/* Cubic curve between two cards: [x1,y1, c1x,c1y, c2x,c2y, x2,y2].
   Neighbours in a row get a straight line, longer jumps in a row arc over the gap above the row
   (forward) or below it (back), cards in one column connect top to bottom or bulge sideways. */
function flowCurve(a, b) {
  const dc = b.c - a.c, dr = b.r - a.r, g = FLOW_GEO, last = Math.max(...Object.values(FLOW_LAYOUT).map(p => p[0]));
  if (dr === 0 && Math.abs(dc) === 1) {
    const x1 = dc > 0 ? a.x + a.w : a.x, x2 = dc > 0 ? b.x : b.x + b.w, k = (x2 - x1) / 3;
    return [x1, a.mid, x1 + k, a.mid, x2 - k, b.mid, x2, b.mid];
  }
  if (dr === 0) {
    const h = Math.min(100, 34 + 12 * Math.abs(dc));
    if (dc > 0) {
      const x1 = a.x + a.w * .64, x2 = b.x + b.w * .36;
      return [x1, a.y, x1, a.y - h, x2, b.y - h, x2, b.y];
    }
    const x1 = a.x + a.w * .36, x2 = b.x + b.w * .64, y1 = a.y + a.h, y2 = b.y + b.h;
    return [x1, y1, x1, y1 + h, x2, y2 + h, x2, y2];
  }
  if (dc === 0 && Math.abs(dr) === 1) {
    const x = a.x + a.w / 2, y1 = dr > 0 ? a.y + a.h : a.y, y2 = dr > 0 ? b.y : b.y + b.h, k = (y2 - y1) / 3;
    return [x, y1, x, y1 + k, x, y2 - k, x, y2];
  }
  if (dc === 0) {
    const right = a.c < last, x = right ? a.x + a.w : a.x, k = (right ? 1 : -1) * (g.col - a.w);
    return [x, a.mid, x + k, a.mid, x + k, b.mid, x, b.mid];
  }
  const x1 = dc > 0 ? a.x + a.w : a.x, x2 = dc > 0 ? b.x : b.x + b.w, k = (x2 - x1) / 2;
  return [x1, a.mid, x1 + k, a.mid, x2 - k, b.mid, x2, b.mid];
}
// Arrowhead at (x,y) pointing away from (px,py).
function flowHead(x, y, px, py) {
  const len = Math.hypot(x - px, y - py) || 1, ux = (x - px) / len, uy = (y - py) / len, L = 8, W = 4.4;
  const bx = x - ux * L, by = y - uy * L;
  return 'M' + x.toFixed(1) + ' ' + y.toFixed(1) + 'L' + (bx - uy * W).toFixed(1) + ' ' + (by + ux * W).toFixed(1) +
    'L' + (bx + uy * W).toFixed(1) + ' ' + (by - ux * W).toFixed(1) + 'Z';
}
function flowEdgeSvg(e) {
  const p = flowCurve(flowBox(e.from), flowBox(e.to)), f = n => n.toFixed(1);
  const d = 'M' + f(p[0]) + ' ' + f(p[1]) + 'C' + p.slice(2).map(f).join(' ');
  let heads = flowHead(p[6], p[7], p[4], p[5]);
  if (e.both) heads += flowHead(p[0], p[1], p[2], p[3]);
  const group = mapNodes[e.dialog || e.from].group;
  return '<g class="flow-edge' + (e.dialog ? ' from-dialog' : '') + '" data-group="' + group + '" data-from="' + e.from + '" data-to="' + e.to + '"' +
    (e.both ? ' data-both="1"' : '') + (e.dialog ? ' data-dialog="' + e.dialog + '"' : '') + '><path class="flow-line" d="' + d + '"/><path class="flow-head" d="' + heads + '"/></g>';
}

/* Miniatures: every screen rendered once with its own demo state, as a direct link would open it.
   The atlas state is restored afterwards so the map does not change the prototype. */
function flowRenderThumbs() {
  const saved = { ...s }, sets = Object.fromEntries(Object.entries(s).filter(([, v]) => v instanceof Set).map(([k, v]) => [k, new Set(v)]));
  const out = {};
  for (const id of Object.keys(FLOW_LAYOUT)) {
    try {
      s.id = id; prep(id);
      out[id] = TABLE_VIEWS.includes(id) ? tableHtml() : appShell(id);
    } catch (err) {
      console.warn('map miniature failed', id, err);
      out[id] = '';
    }
  }
  Object.assign(s, saved, sets);
  return out;
}

// Soft hyphens for long Russian words in narrow titles («Переподклю-чение»): a break may fall
// between a vowel and a consonant that is followed by a vowel, three letters from either end.
function flowHyphens(text) {
  const V = 'аеёиоуыэюяАЕЁИОУЫЭЮЯ';
  return text.replace(/[А-Яа-яЁё]{12,}/g, w => [...w].map((ch, i) =>
    (i >= 3 && w.length - i >= 3 && V.includes(w[i - 1]) && !V.includes(ch) && V.includes(w[i + 1]) ? '&shy;' : '') + ch).join(''));
}
function flowCard(id) {
  const n = mapNodes[id], b = flowBox(id), dialogs = flowDialogsOf(id);
  return '<article class="flow-card" data-flow="' + id + '" data-group="' + n.group + '" style="left:' + b.x + 'px;top:' + b.y + 'px">' +
    '<div class="flow-thumb" role="button" tabindex="0" data-flow-pick="' + id + '" aria-pressed="false" aria-label="Связи экрана «' + n.title + '»">' +
      '<div class="screen flow-screen" data-screen="' + id + '" inert aria-hidden="true">' + (flowThumbs[id] || '') + '</div></div>' +
    '<a class="flow-title" href="#' + id + '" title="Открыть экран">' + flowHyphens(n.title) + '</a>' +
    (dialogs.length ? '<div class="flow-chips">' + dialogs.map(([did, d]) => '<a class="flow-chip" href="#' + did + '" data-flow-dialog="' + did + '" title="Окно поверх экрана"><span>' + d.title + '</span></a>').join('') + '</div>' : '') +
  '</article>';
}

function flowMarkup() {
  flowThumbs ??= flowRenderThumbs();
  const size = flowSize(), edges = flowEdges();
  const legend = Object.entries(mapGroups).map(([g, title]) => '<li data-group="' + g + '"><i class="flow-key-dot"></i>' + title + '</li>').join('') +
    '<li><i class="flow-key-line"></i>переход</li><li><i class="flow-key-line both"></i>туда и обратно</li>' +
    '<li><i class="flow-key-chip"></i>окно поверх экрана</li><li><i class="flow-key-line dashed"></i>переход из окна</li>';
  return '<div class="flow-bar"><ul class="flow-legend">' + legend + '</ul>' +
      '<div class="flow-zoom" role="group" aria-label="Масштаб схемы"><button data-flow-zoom="out" aria-label="Уменьшить">−</button>' +
      '<output data-flow-zoom-value>100%</output><button data-flow-zoom="in" aria-label="Увеличить">+</button><button data-flow-zoom="fit">Вписать</button></div></div>' +
    '<div class="flow-viewport" tabindex="-1"><div class="flow-sizer"><div class="flow-board" style="width:' + size.w + 'px;height:' + size.h + 'px">' +
      '<svg class="flow-edges" width="' + size.w + '" height="' + size.h + '" viewBox="0 0 ' + size.w + ' ' + size.h + '" aria-hidden="true">' + edges.map(flowEdgeSvg).join('') + '</svg>' +
      Object.keys(FLOW_LAYOUT).map(flowCard).join('') +
    '</div></div></div>' +
    '<p class="flow-note">Не показаны, чтобы не закрывать схему: нижняя панель лобби (Главная, Друзья, Лидеры, Аккаунт) и общие кнопки стола на всех экранах партии (меню стола, номинал, карточка соперника, реакции).</p>';
}

/* ── Zoom and pan ─────────────────────────────────────────────────────────── */
function flowFitZoom() {
  const vp = $('.flow-viewport'); if (!vp) return 1;
  const fit = (vp.clientWidth - 2) / flowSize().w;
  return Math.min(1, Math.max(fit, innerWidth < 700 ? FLOW_ZOOM.phoneMin : FLOW_ZOOM.min));
}
// The viewport scrolls sideways, the page scrolls down: (ax, ay) is the point that stays in place,
// relative to the viewport's top left corner.
function flowSetZoom(z, ax, ay = 0) {
  const vp = $('.flow-viewport'), sizer = vp?.querySelector('.flow-sizer'), board = vp?.querySelector('.flow-board');
  if (!board) return;
  const old = flowZoom || z, size = flowSize();
  z = Math.min(FLOW_ZOOM.max, Math.max(FLOW_ZOOM.min, z));
  ax ??= vp.clientWidth / 2;
  const bx = (vp.scrollLeft + ax) / old;
  flowZoom = z;
  sizer.style.width = Math.ceil(size.w * z) + 'px';
  sizer.style.height = Math.ceil(size.h * z) + 'px';
  board.style.transform = 'scale(' + z + ')';
  vp.scrollLeft = bx * z - ax;
  if (ay) scrollBy(0, ay * (z / old - 1));
  const out = $('[data-flow-zoom-value]'); if (out) out.textContent = Math.round(z * 100) + '%';
}
function flowMount() {
  if (!$('.flow-board')) return;
  flowSetZoom(flowZoomTouched && flowZoom ? flowZoom : flowFitZoom());
  flowTrace(flowPinned);
}

/* ── Highlight ────────────────────────────────────────────────────────────── */
function flowTrace(id) {
  const board = $('.flow-board'); if (!board) return;
  const near = new Set();
  for (const e of board.querySelectorAll('.flow-edge')) {
    const on = !!id && (e.dataset.from === id || e.dataset.to === id || e.dataset.dialog === id);
    e.classList.toggle('lit', on);
    if (on) { near.add(e.dataset.from); near.add(e.dataset.to); }
  }
  board.classList.toggle('tracing', !!id);
  for (const c of board.querySelectorAll('.flow-card')) {
    c.classList.toggle('near', near.has(c.dataset.flow));
    c.classList.toggle('hot', c.dataset.flow === id);
    const pick = c.querySelector('[data-flow-pick]');
    pick.setAttribute('aria-pressed', String(c.dataset.flow === flowPinned));
  }
  // Lit curves are drawn last so they cross over the dimmed ones.
  const svg = board.querySelector('.flow-edges');
  for (const e of svg.querySelectorAll('.flow-edge.lit')) svg.appendChild(e);
}
function flowPin(id) {
  flowPinned = id && id !== flowPinned ? id : null;
  if (flowPinned) { mapFocus = flowPinned; drawConnections(); }
  flowTrace(flowPinned);
}

let flowDrag = null;          // {id, x, y, left, top, moved, vp} while the board is dragged
let flowDragged = false;      // the last press panned the board: its click must not unpin
document.addEventListener('pointerover', e => {
  const card = e.target.closest?.('.flow-card');
  if (card && !flowDrag) flowTrace(card.dataset.flow);
});
document.addEventListener('pointerout', e => {
  const card = e.target.closest?.('.flow-card');
  if (card && !card.contains(e.relatedTarget) && !flowDrag) flowTrace(flowPinned);
});
document.addEventListener('focusin', e => {
  const pick = e.target.closest?.('[data-flow-pick]');
  if (pick) flowTrace(pick.dataset.flowPick);
});
document.addEventListener('click', e => {
  const zoom = e.target.closest('[data-flow-zoom]');
  if (zoom) {
    const k = zoom.dataset.flowZoom;
    flowZoomTouched = k !== 'fit';
    flowSetZoom(k === 'fit' ? flowFitZoom() : flowZoom * (k === 'in' ? FLOW_ZOOM.step : 1 / FLOW_ZOOM.step));
    return;
  }
  const pick = e.target.closest('[data-flow-pick]');
  if (pick) { flowPin(pick.dataset.flowPick); return; }
  if (e.target.closest('.flow-viewport') && !e.target.closest('.flow-card') && !flowDragged) flowPin(null);
});
document.addEventListener('keydown', e => {
  const pick = e.target.closest?.('[data-flow-pick]');
  if (pick && (e.key === 'Enter' || e.key === ' ')) { e.preventDefault(); flowPin(pick.dataset.flowPick); }
  if (e.key === 'Escape' && flowPinned && $('.flow-board')) flowPin(null);
});
// Drag the empty board with a mouse to pan; touch screens scroll natively.
document.addEventListener('pointerdown', e => {
  flowDragged = false;
  const vp = e.target.closest?.('.flow-viewport');
  if (!vp || e.pointerType !== 'mouse' || e.button !== 0 || e.target.closest('.flow-card')) return;
  flowDrag = { id: e.pointerId, x: e.clientX, y: e.clientY, left: vp.scrollLeft, top: scrollY, moved: false, vp };
  vp.classList.add('panning');
  e.preventDefault();
});
document.addEventListener('pointermove', e => {
  const d = flowDrag; if (!d || e.pointerId !== d.id) return;
  const dx = e.clientX - d.x, dy = e.clientY - d.y;
  if (Math.hypot(dx, dy) > 4) d.moved = true;
  d.vp.scrollLeft = d.left - dx;
  scrollTo(scrollX, d.top - dy);
});
const flowDragEnd = e => {
  if (!flowDrag || e.pointerId !== flowDrag.id) return;
  flowDrag.vp.classList.remove('panning');
  flowDragged = flowDrag.moved;
  flowDrag = null;
};
document.addEventListener('pointerup', flowDragEnd);
document.addEventListener('pointercancel', flowDragEnd);
// Ctrl + wheel (and trackpad pinch) zooms around the pointer.
document.addEventListener('wheel', e => {
  const vp = e.target.closest?.('.flow-viewport');
  if (!vp || !e.ctrlKey) return;
  e.preventDefault();
  const r = vp.getBoundingClientRect();
  flowZoomTouched = true;
  flowSetZoom(flowZoom * Math.exp(-e.deltaY * .0025), e.clientX - r.left, e.clientY - r.top);
}, { passive: false });
addEventListener('resize', () => { if (!flowZoomTouched && $('.flow-board')) flowSetZoom(flowFitZoom()); });
