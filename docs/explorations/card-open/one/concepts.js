const lead = o => 1 - Math.pow(Math.max(0, 1 - o), 1.29);
const CONCEPTS = {};
const LINE = 110, SLACK = 15, FLICK = 700;
/* the app's own resistance: 1:1 for 160 pt, then softer */
const follow = y => y <= 0 ? 0 : y <= 160 ? y : 160 + (1 - 1 / ((y - 160) / 180 + 1)) * 180;

/* ---- Today: ADR 0038 with its real pull (PageOpening.swift) ---- */
CONCEPTS.today = {
  name: 'Today',
  start(v) { v.o = new Val(0); v.pull = new Val(0); v.grip = new Val(0); },
  open(v) { v.o.go(1, .3, 0, 0, 12); v.grip.go(0, .3); v.pull.go(0, .3); }, close(v) { v.o.go(0, .28, 0, 0, 12); v.grip.go(0, .28); v.pull.go(0, .28); },
  hold(p) { p.v.grip.x = p.v.grip.to = 1; p.v.grip.v = 0; },
  drag(p, y, over, crossed) { const v = p.v; v.pull.go(follow(y), .1); v.o.go(over ? 0 : 1 - .15 * clamp(y / LINE), crossed ? .3 : .1); },
  free(p, goes, vy) { const v = p.v, d = goes ? .3 : .25; v.o.go(goes ? 0 : 1, d); v.grip.go(0, d); v.pull.go(0, d); v.pull.v = clamp(vy, -2000, 2000); },
  draw(p) {
    const o = p.v.o.x, away = p.v.pull.x + RISE * p.v.grip.x * (1 - o); show(p.tint, clamp(o)); p.chrome(o); p.pile((1 - ramp(o, .7, .85)) * (1 - ramp(away, 20, 90)), RISE * o); p.card(o, RISE * o + away);
    p.meaningAt(o, 6.5 * (mix(1, 28 / 30, o) - 1) + away); p.bodyAt(o, -RISE * (1 - o) + away); p.keysAt(o); p.footAt(o); put(p.dots, 0, away); p.wordAt(lead(o), 0, away);
  },
};

/* cuts a picture of text into its words, line by line, from the gaps between the letters */
function wordsOf(im, gap) {
  const W = im.naturalWidth, H = im.naturalHeight, g = document.createElement('canvas').getContext('2d', { willReadFrequently: true }); g.canvas.width = W; g.canvas.height = H; g.drawImage(im, 0, 0);
  const d = g.getImageData(0, 0, W, H).data, ink = (x, y) => d[(y * W + x) * 4 + 3] > 12, runs = (n, hit) => { const r = []; for (let i = 0, on = false; i <= n; i++) { const h = i < n && hit(i); if (h && !on) r.push([i, i]); if (on && !h) r[r.length - 1][1] = i; on = h; } return r; };
  return runs(H, y => { for (let x = 0; x < W; x++) if (ink(x, y)) return true; return false; }).map(([a, b]) => runs(W, x => { for (let y = a; y < b; y++) if (ink(x, y)) return true; return false; }).reduce((w, r) => { const last = w[w.length - 1]; if (last && r[0] - last.x1 < gap * 3) last.x1 = r[1]; else w.push({ x0: r[0], x1: r[1], y0: a, y1: b }); return w; }, []));
}
/* one word as its own element, cut out of the picture it belongs to */
function piece(im, w) {
  const e = make('div', im.parentNode, 'line'), x = Math.max(0, w.x0 / 3 - 1), y = Math.max(0, w.y0 / 3 - 1); Object.assign(e.style, { left: '0', top: '0', width: (w.x1 - w.x0) / 3 + 2 + 'px', height: (w.y1 - w.y0) / 3 + 2 + 'px', transformOrigin: '0 0' });
  const i = make('img', e); i.src = im.src; i.alt = ''; Object.assign(i.style, { left: -x + 'px', top: -y + 'px', width: im.naturalWidth / 3 + 'px', height: im.naturalHeight / 3 + 'px' }); e.dx = x; e.dy = y; return e;
}

/* the app's continuous corner, kept exact while the shape grows */
const CORNER = PATHS.card.match(/[MCLZ][^MCLZ]*/g).map(s => ({ k: s[0], n: (s.slice(1).match(/-?[\d.]+/g) || []).map(Number) }));
const plateAt = (x, y, w, h, k) => CORNER.map(s => s.k + s.n.map((v, i) => { const [side, full, at] = i % 2 ? [h, CARD.h, y] : [w, CARD.w, x]; return (at + (v > full / 2 ? side - (full - v) * k : v * k)).toFixed(2); }).join(' ')).join('');

/* ---- New: the card is the page ----
   p = how far the card's edge has run out to the screen, c = how far the things on it have gone to their places.
   A tap moves both with one spring. Only a pulling finger holds them apart. */
const EDGE = { x: 24, y: 174, w: 327, h: 457.8 }, INNER = { x: 32, y: 262, w: 311, h: 361.8 };
CONCEPTS.one = {
  name: 'New',
  start(v) { v.p = new Val(0); v.c = new Val(0); v.old = Array.from({ length: 5 }, () => new Val(1)); v.now = Array.from({ length: 5 }, () => new Val(0)); v.ink = new Val(0); },
  open(v) { v.p.go(1, .2); v.c.go(1, .2); }, close(v) { v.p.go(0, .22); v.c.go(0, .22); },
  hold(p) { p.v.p.go(1, .2); p.from = p.v.c.x; },
  drag(p, y) { const q = y <= 70 ? y / 90 : 1 - (20 / 90) * Math.exp(-(y - 70) / 20) * .8 - .044; p.v.c.go(clamp(1 - Math.max(0, q), 0, 1), .1); },
  free(p, goes) { const v = p.v; if (goes) { v.p.go(0, .26); v.c.go(0, .26); } else { v.p.go(1, .2); v.c.go(1, .24); } },
  /* past the middle the words that change their line clear at once and fill in at the new place, left to right */
  step(p) {
    const v = p.v, now = p.page ? v.c.x > .5 : v.c.x > .3; if (now === !!p.page) return; p.page = now;
    const [out, come] = now ? [v.old, v.now] : [v.now, v.old]; v.ink.go(now ? 1 : 0, .14); out.forEach(w => w.go(0, .07)); come.forEach((w, i) => w.go(1, .2, 0, .04 + i * .022));
  },
  build(p) {
    const reset = p.reset; p.reset = function () { this.page = false; reset.call(this); };
    ready.push(() => { const cut = (im, gap) => { const w = wordsOf(im, gap).flat(); im.style.display = 'none'; return w.map(q => piece(im, q)); }; p.oldWords = cut(p.meaning, 4.5); p.newWords = cut(p.def, 4.2); });
    p.room = make('div', p.under, 'lay'); p.fill = box(p.room, { x: 0, y: 0, w: 375, h: 812 }, grey(G.card));
    p.skin = make('div', p.room, 'lay'); p.skin.append(p.grain, p.light); for (const e of [p.grain, p.light]) Object.assign(e.style, { left: CARD.x + 'px', top: CARD.y + 'px' }); p.skin.style.transformOrigin = '0 0';
    p.under.insertBefore(p.cast, p.room); p.cast.style.transformOrigin = '0 0'; p.plate.style.transformOrigin = '0 0';
    for (const e of [p.plate, p.tile, ...p.tabs, p.dots, ...Object.values(p.keys), p.meaning, p.def, ...p.lines, p.word, p.speaker]) p.room.append(e);
    p.meaning.style.transformOrigin = p.def.style.transformOrigin = '0 0'; p.surface.style.display = 'none'; show(p.tint, 0); show(p.discs.x, 0); show(p.discs.edit, 0);
  },
  draw(p) {
    const e = p.v.p.x, c = p.v.c.x, q = clamp(e), k = clamp(c), at = (a, b, t) => ({ x: mix(a.x, b.x, t), y: mix(a.y, b.y, t), w: mix(a.w, b.w, t), h: mix(a.h, b.h, t) });
    const s = at(EDGE, { x: 0, y: 0, w: 375, h: 812 }, e), plate = at(INNER, PAGE, c), top = s.y - EDGE.y, foot = s.y + s.h - EDGE.y - EDGE.h, hang = plate.y + plate.h - PAGE.y - PAGE.h;
    /* the surface */
    p.room.style.clipPath = q > .999 ? 'none' : `path("${plateAt(s.x, s.y, s.w, s.h, mix(1, 1.5, q))}")`; p.fill.style.background = grey(mix(G.card, G.page, q));
    const sx = s.w / CARD.w, sy = s.h / CARD.h; p.skin.style.transform = `translate(${(s.x - CARD.x * sx).toFixed(3)}px,${(s.y - CARD.y * sy).toFixed(3)}px) scale(${sx.toFixed(5)},${sy.toFixed(5)})`; show(p.skin, 1 - ramp(q, 0, .8));
    p.cast.style.transform = `translate(${(s.x - 24 * sx).toFixed(3)}px,${(s.y - 24 * sy - 150).toFixed(3)}px) scale(${sx.toFixed(5)},${sy.toFixed(5)})`; show(p.cast, 1 - ramp(q, .5, 1));
    const press = p.press.x; for (const g of [p.room, p.cast]) if (press !== 1 && g === p.room) { g.style.transformOrigin = `${EDGE.x + EDGE.w / 2}px ${EDGE.y + EDGE.h / 2}px`; g.style.transform = `scale(${press.toFixed(5)})`; } else if (g === p.room) g.style.transform = 'none';
    /* the edge pushes the deck's keys out */
    for (const n of ['lead', 'title', 'plus']) { put(p.deck[n], 0, top * .5); show(p.deck[n], 1 - ramp(q, .05, .42)); }
    for (const n of ['cards', 'shuffle', 'study']) { put(p.deck[n], 0, foot); show(p.deck[n], 1 - ramp(q, .2, .8)); }
    p.pile(1 - ramp(q, .2, .5));
    /* the word and its meaning stay on the surface all the way */
    this.wordOn(p, c); const size = mix(30, 28, c), X = mix(57.667, 49.667, c), Y = mix(307, 275, c);
    const lay = (words, on, ox, oy, z, stay) => words?.forEach((w, i) => { const n = i < 2 ? stay : clamp(on[i - 2].x), late = i < 2 ? 0 : 1 - n; put(w, X + (w.dx - ox) * z, Y + (w.dy - oy) * z + 5 * late * (n > 0 && on[i - 2]?.to ? 1 : 0), z); show(w, n); soft(w, i < 2 ? 0 : 5 * late); });
    lay(p.oldWords, p.v.old, 1.667, 22, size / 30, 1 - clamp(p.v.ink.x)); lay(p.newWords, p.v.now, 1, 20.667, size / 28, clamp(p.v.ink.x));
    /* the page's own parts */
    p.plate.style.transform = `translate(${(plate.x - 24 * plate.w / PAGE.w).toFixed(3)}px,${(plate.y - (PAGE.y - 185) * plate.h / PAGE.h - 185).toFixed(3)}px) scale(${(plate.w / PAGE.w).toFixed(5)},${(plate.h / PAGE.h).toFixed(5)})`; show(p.plate, ramp(k, .05, .7));
    p.lines.forEach(l => { put(l, 0, hang); show(l, ramp(k, .4, 1)); });
    for (const b of [p.tile, ...p.tabs]) { put(b, 0, hang); show(b, ramp(k, .1, .7)); }
    put(p.dots, s.x + s.w - 375, hang / 2); show(p.dots, ramp(k, .5, 1));
    const held = Math.max(0, e - c); for (const n of ['x', 'ask', 'save', 'edit']) { const b = p.keys[n]; b.style.transformOrigin = n === 'x' ? '0 0' : `${375 - b.at[0]}px 0`; put(b, n === 'x' ? s.x : s.x + s.w - 375, s.y - 20 * (1 - e) + 34 * held, mix(.82, 1, c)); show(b, ramp(k, .42, .96)); }
  },
  wordOn(p, c) {
    const z = mix(44, 40, c), x = mix(WORD0.x, WORD1.x, c), y = mix(WORD0.y, WORD1.y, c);
    p.setWord(i => ({ x: x + mix(PATHS.w44[i].x, PATHS.w40[i].x, c), y, s: z, ink: mix(1, .88, clamp(c)) }));
    const r = RECTS['p-speaker'], k = z / 40; put(p.speaker, x + (r[0] - WORD1.x) * k - r[0], y + (r[1] - WORD1.y) * k - r[1]); show(p.speaker, ramp(c, .5, 1));
  },
};
const ORDER = ['today', 'one'];
