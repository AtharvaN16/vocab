/* ==== the line that changes: the motion of round 15 (now) and one value for the word and what is around it (one). Both change at the same moments ==== */
const FIRST = 'Create a collection of', IDEAS = ['wine terms', 'sailing words', 'old insults'], MINE = 'British slang', BIG = '600 28px', LS = -.5, KEYW = 187;
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);
const SWAP = [2.4, 4.8], TYPE = .11, MOVES = { one: 'New', now: 'Round 15' }, STILL = matchMedia('(prefers-reduced-motion: reduce)').matches || new URLSearchParams(location.search).has('still');
/* two runs: the tap comes while the idea stands still, or .12 s into the second change */
const TAPS = { rest: 6.8, mid: 4.92 }, RUNS = {}; let run; const during = k => run = RUNS[k] ??= make(TAPS[k]);
/* where the sentence is, how it starts, and what each idea adds to it */
const PLAIN = { x: 32, y1: 154, y2: 194, first: FIRST, ink: .88 };
/* step: from one mark to the next. len: how long a mark is, without its round ends. w: how thick. y: how far below the letters stand. c: its grey.
   dots: an empty place in Sudoku a Day is a shape made of small round dots, in the grey of the quiet text */
const WAYS = {
  pill: { name: 'Grey pill', line: 'As the “Easy” tag and the selected tab in Sudoku. The same grey as the X and the pencil above it, so it says “press me”.', pill: 1, x: 40, y1: 150, y2: 198, step: 7, w: 3, c: .56 },
  empty: { name: 'Dotted pill', line: 'As the empty days in Sudoku. The dots say “fill this”. With your first letter it becomes the grey pill.', pill: 2, x: 40, y1: 150, y2: 198, step: 7, w: 2.6, c: .56 },
  dots: { name: 'Round dots', line: 'The dots as a line. The quietest one. They go with your first letter.', step: 7, len: 0, w: 3, y: 11, c: .56 },
  dashes: { name: 'Round dashes', line: 'The dashed line with thick, round shapes. It goes with your first letter.', step: 14, len: 6, w: 3, y: 11, c: .56 },
};
/* round 15. The word fades out, then the next one fades in; the pill and the marks start .22 s later on a spring of their own */
function fading(t) { let i = 0; for (const [k, s] of SWAP.entries()) { if (t < s) break; const u = (t - s) / .7; if (u < .5) return [k, 1 - sm(u * 2)]; i = k + 1; if (u < 1) return [i, sm(u * 2 - 1)]; } return [i, 1]; }
const PILL = { x: 24, h: 46, pad: 16 }, half = w => Math.PI * PILL.h / 2 + w + 2 * PILL.pad - PILL.h, under = L => w => w - 2 - L.len - L.w, W = IDEAS.map(wide), typedWide = n => wide(MINE.slice(0, n)) + 6;
/* the number of marks and the space between them: the last one always ends under the last letter */
const fit = (id, i) => { const L = WAYS[id], w = (L.pill ? half : under(L))(W[i]), n = Math.max(1, Math.round(w / L.step)); return [n, w / n]; };
/* new. One value counts the ideas: 0, 1, 2. The word, the pill and the marks all read it, so they cannot run apart */
const TRAVEL = 18, CLEAR = 12, SOFT = 3;
function make(tap) {
  const T = o => Object.fromEntries(Object.entries(o).map(([k, x]) => [k, new Track(x)])), V = T({ fog: 0, ed: 0, kb: 0, fo: 0, press: 0, idea: 0, own: 0 }), write = tap + .75, R = { tap, write, end: tap + 3.2, V };
  V.fo.tween(tap - .14, 1, .1); V.fo.tween(tap + .05, 0, .16); V.press.tween(tap - .07, 1, .1); V.press.tween(tap, 0, .2); V.fog.tween(tap, 1, .3); V.kb.go(tap, 1, .5, .9); V.ed.tween(tap, 1, .2, LIN);
  SWAP.forEach((t, k) => { if (t < tap) V.idea.go(t, k + 1, .6); }); R.idea = Math.round(V.idea.at(tap)); V.idea.go(tap, R.idea, .3);
  V.own.set(write - .001, W[R.idea]); for (let n = 1; n <= MINE.length; n++) V.own.go(write + (n - 1) * TYPE, typedWide(n), .3);
  /* the widths of round 15 */
  R.w0 = new Track(W[0]); SWAP.forEach((t, k) => R.w0.go(t + .22, W[k + 1], .42)); R.w1 = new Track(W.at(-1)); R.w1.go(write, typedWide(4), .26); for (let n = 5; n <= MINE.length; n++) R.w1.tween(write + (n - 1) * TYPE, typedWide(n), TYPE, LIN);
  R.marks = {}; for (const id in WAYS) { const [n0, s0] = fit(id, 0), n = new Track(n0), g = new Track(s0); SWAP.forEach((t, k) => { const [a, b] = fit(id, k + 1); n.go(t + .22, a, .42); g.go(t + .22, b, .42); }); R.marks[id] = [n, g]; }
  return R;
}
const between = (L, x) => { const i = cl(Math.floor(x), 0, L.length - 1), j = Math.min(L.length - 1, i + 1), k = x - i; return mix(L[i], L[j], k); };
const widthOf = (t, mv) => mv === 'one' ? (t < run.write ? between(W, run.V.idea.at(t)) : run.V.own.at(t)) : run[t < run.write ? 'w0' : 'w1'].at(t);
const marksOf = (id, t, mv) => mv === 'one' ? [0, 1].map(k => between(IDEAS.map((_, i) => fit(id, i)[k]), run.V.idea.at(t))) : run.marks[id].map(x => x.at(t));
/* which ideas show: [idea, how far below its place, how much, how soft] */
function ideasAt(t, mv) {
  if (mv === 'now') { const [i, a] = fading(t); return [[i, 0, a, 0]]; }
  const x = run.V.idea.at(t); return IDEAS.map((_, i) => { const d = (i - x) * TRAVEL, k = Math.abs(d) / CLEAR; return STILL ? [i, 0, 1 - sm(Math.abs(i - x) * 2), 0] : [i, d, 1 - sm(k), SOFT * sm(k)]; }).filter(e => e[2] > .004);
}
/* the point p along the upper half of the pill, from its left end to its right end */
function rim(p, x, y, w, h) { const r = h / 2, q = Math.PI * r / 2, L = w - h; if (p < q) { const a = p / r; return [x + r - r * Math.cos(a), y - r * Math.sin(a)]; } if (p < q + L) return [x + r + p - q, y - r]; const a = Math.min(Math.PI / 2, (p - q - L) / r); return [x + w - r + r * Math.sin(a), y - r * Math.cos(a)]; }
const typed = t => t < run.write ? 0 : Math.min(MINE.length, 1 + Math.floor((t - run.write) / TYPE));
/* the phone's own cursor: blue, 3 points wide. It does not blink while letters come */
const blink = t => { const u = t % 1.06; return u < .53 ? 1 : u < .63 ? 1 - (u - .53) / .1 : u < .96 ? 0 : (u - .96) / .1; };
const caret = (g, x, y, a) => { if (a < .01) return; g.save(); g.globalAlpha *= a; g.fillStyle = '#0a84ff'; round(g, x, y - 25, 3, 32, 1.5); g.restore(); };
const grow = (g, x, y, k, f) => { g.save(); g.translate(x, y); g.scale(k, k); g.translate(-x, -y); f(); g.restore(); };

function sentence(g, id, t, mv, S) { const z = 1 - .03 * run.V.press.at(t), x = PILL.x + (widthOf(t, mv) + 32) / 2, y = 188; g.save(); lines(g, id, t, mv, S, () => { if (!WAYS[id].pill) return; g.translate(x, y); g.scale(z, z); g.translate(-x, -y); }); g.restore(); }
function lines(g, id, t, mv, S, press) {
  const C = { ...PLAIN, ...WAYS[id] }, L = WAYS[id], ed = run.V.ed.at(t), n = typed(t), own = MINE.slice(0, n), left = 1 - sm((t - run.write) / .2), w = widthOf(t, mv) + 2 * PILL.pad; if (!L.pill) C.y2 = PLAIN.y2; say(g, FIRST, C.x, C.y1, INK4); press();
  if (L.pill) {
    const y = 188, full = L.pill === 1 ? 1 : 1 - left; if (full > .004) { g.save(); g.globalAlpha = full; g.fillStyle = grey(.18); round(g, PILL.x, y - PILL.h / 2, w, PILL.h, PILL.h / 2); g.restore(); }
    if (L.pill === 2 && left > .004) { const [N, step] = marksOf(id, t, mv), e = L.w / 2, ww = (mv === 'one' ? between(W, run.V.idea.at(t)) : widthOf(Math.min(t, run.write - .001), mv)) + 2 * PILL.pad; g.save(); g.globalAlpha = left; g.fillStyle = grey(L.c); for (let j = 0; j < N + 1; j++) { const k = cl(N - j + 1), [px, py] = rim(j * step, PILL.x + e, 0, ww - L.w, PILL.h - L.w); for (const m of j ? [1, -1] : [1]) if (k > .02) { g.beginPath(); g.arc(px, y + py * m, e * k, 0, 7); g.fill(); } } g.restore(); }
  }
  if (own) say(g, own, C.x, C.y2, INK); else {
    const c = grey(mix(C.ink, L.pill ? .4 : .3, ed)), L2 = ideasAt(t, mv); g.save();
    /* nothing goes past the pill, also with a much longer idea */
    if (L.pill && L2.length > 1) { g.beginPath(); g.roundRect(PILL.x, 188 - PILL.h / 2, w, PILL.h, PILL.h / 2); g.clip(); }
    for (const [i, d, a, b] of L2) { if (b > .05) g.filter = `blur(${b * S}px)`; say(g, IDEAS[i], C.x, C.y2 + d, c, a); g.filter = 'none'; } g.restore();
  }
  /* the place is empty until you write: the marks go with your first letter */
  if (!L.pill && left > .004) { const e = L.w / 2, [N, step] = marksOf(id, t, mv), y = C.y2 + L.y; g.save(); g.globalAlpha = left; g.fillStyle = grey(L.c); for (let i = 0; i < N + 1; i++) { const k = cl(N - i + 1), x = C.x + 1 + i * step, w = (L.len + 2 * e) * k, H = L.w * k; if (k > .02) { g.beginPath(); g.roundRect(x + (L.len ? 0 : e - w / 2), y - H / 2, w, H, H / 2); g.fill(); } } g.restore(); }
  if (t >= run.tap) caret(g, C.x + (n ? wide(own) + 2 : -3), C.y2, n && n < MINE.length ? 1 : ed * blink(t - run.tap));
}

/* the page, sharp and under the fog. It stands still, so it is drawn once for each size */
const PAGES = {}; function pages(S) { return PAGES[S] ??= (() => { const [a, p] = leaf(375 * S, 812 * S), [b, q] = leaf(375 * S, 812 * S), [m, s] = leaf(125, 271); p.scale(S, S); collections(p); s.filter = 'blur(2.6px)'; s.drawImage(a, 0, 0, 125, 271); q.scale(S, S); q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); return [a, b]; })(); }
/* one picture of the screen, or a part of it: from line y, h high */
class View {
  constructor(host, y = 0, h = 812) { this.y = y; this.h = h; this.cv = document.createElement('canvas'); host.append(this.cv); }
  size(k, dpr) { const S = this.S = Math.round(k * dpr * 100) / 100; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(this.h * S); this.cv.style.width = 375 * k + 'px'; this.cv.style.height = this.h * k + 'px'; this.g = this.cv.getContext('2d', { alpha: false }); this.g.imageSmoothingQuality = 'high'; }
  draw(id, t, mv) {
    const { g, S, y, h } = this, f = run.V.fog.at(t), [a, b] = pages(S), put = p => g.drawImage(p, 0, -Math.round(y * S)); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; if (f < .996) put(a); g.globalAlpha = f; if (f > .004) put(b); g.globalAlpha = 1; g.setTransform(S, 0, 0, S, 0, -Math.round(y * S));
    sentence(g, id, t, mv, S); const d = 420 * (1 - run.V.kb.at(t)); if (h === 812 && d < 400) { pic(g, 'keyboard', 0, 477 + d, 375, 335); capsule(g, 187.5, 433 + d, KEYW, 'Find words', 1, 1); }
    const fo = cl(run.V.fo.at(t)); if (fo > .004) { const x = 100, q = WAYS[id].pill ? 188 : 184; g.fillStyle = `rgba(255,255,255,${.3 * fo})`; g.beginPath(); g.arc(x, q, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
