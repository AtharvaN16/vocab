/* ==== a pill around the idea, or a line under it. All of them run on one clock ==== */
const FIRST = 'Create a collection of', IDEAS = ['wine terms', 'sailing words', 'old insults'], MINE = 'British slang', BIG = '600 28px', LS = -.5, KEYW = 187;
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);
const SWAP = [1.7, 3.4], TAP = 5.4, WRITE = TAP + .75, END = 8.4, B = { rest: 0, tap: TAP, end: END };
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
/* what fades: which idea shows, and how much */
function fading(t) { let i = 0; for (const [k, s] of SWAP.entries()) { if (t < s) break; const u = (t - s) / .7; if (u < .5) return [k, 1 - sm(u * 2)]; i = k + 1; if (u < 1) return [i, sm(u * 2 - 1)]; } return [i, 1]; }
/* the marks stay while the ideas change. Their number follows on a spring; the space between them changes a little, so the last one always ends under the last letter */
const ROOMS = {}, fitted = (id, f) => ROOMS[id] ??= (() => { const L = WAYS[id], fit = i => { const w = f(wide(IDEAS[i])), n = Math.max(1, Math.round(w / L.step)); return [n, w / n]; }, [n0, s0] = fit(0), n = new Track(n0), s = new Track(s0); SWAP.forEach((t, k) => { const [a, b] = fit(k + 1); n.go(t + .22, a, .42); s.go(t + .22, b, .42); }); return { n, s }; })(), roomOf = id => fitted(id, w => w - 2 - WAYS[id].len - (WAYS[id].flat ? 0 : WAYS[id].w));
/* the pill: 46 high, 16 on each side of the word. It follows the ideas on the same spring, and then your letters */
const PILL = { x: 24, h: 46, pad: 16 }, half = w => Math.PI * PILL.h / 2 + w + 2 * PILL.pad - PILL.h; let WIDTH; const widthOf = t => { if (!WIDTH) { WIDTH = [new Track(wide(IDEAS[0])), new Track(wide(IDEAS.at(-1)))]; SWAP.forEach((s, k) => WIDTH[0].go(s + .22, wide(IDEAS[k + 1]), .42)); const w = n => wide(MINE.slice(0, n)) + 6; WIDTH[1].go(WRITE, w(4), .26); for (let n = 5; n <= MINE.length; n++) WIDTH[1].tween(WRITE + (n - 1) * .075, w(n), .075, LIN); } return WIDTH[t < WRITE ? 0 : 1].at(t); };
/* the point p along the upper half of the pill, from its left end to its right end */
function rim(p, x, y, w, h) { const r = h / 2, q = Math.PI * r / 2, L = w - h; if (p < q) { const a = p / r; return [x + r - r * Math.cos(a), y - r * Math.sin(a)]; } if (p < q + L) return [x + r + p - q, y - r]; const a = Math.min(Math.PI / 2, (p - q - L) / r); return [x + w - r + r * Math.sin(a), y - r * Math.cos(a)]; }
const V = Object.fromEntries(Object.entries({ fog: 0, ed: 0, kb: 0, fo: 0, press: 0, turn: 0, line: 0 }).map(([k, x]) => [k, new Track(x)]));
V.fo.tween(TAP - .14, 1, .1); V.fo.tween(TAP + .05, 0, .16); V.press.tween(TAP - .07, 1, .1); V.press.tween(TAP, 0, .2); V.fog.tween(TAP, 1, .3); V.kb.go(TAP, 1, .5, .9); V.ed.tween(TAP, 1, .2, LIN); V.turn.go(TAP, 1, .36, .8); V.line.tween(TAP, 1, .36, LIN);
const typed = t => Math.max(0, Math.min(MINE.length, Math.floor((t - WRITE) / .075)));
/* the phone's own cursor: blue, 3 points wide. It does not blink while letters come */
const blink = t => { const u = t % 1.06; return u < .53 ? 1 : u < .63 ? 1 - (u - .53) / .1 : u < .96 ? 0 : (u - .96) / .1; };
const caret = (g, x, y, a) => { if (a < .01) return; g.save(); g.globalAlpha *= a; g.fillStyle = '#0a84ff'; round(g, x, y - 25, 3, 32, 1.5); g.restore(); };
const grow = (g, x, y, k, f) => { g.save(); g.translate(x, y); g.scale(k, k); g.translate(-x, -y); f(); g.restore(); };

function sentence(g, id, t) { if (WAYS[id].pill) { const z = 1 - .03 * V.press.at(t), x = PILL.x + (widthOf(t) + 32) / 2, y = 188; g.save(); lines(g, id, t, () => { g.translate(x, y); g.scale(z, z); g.translate(-x, -y); }); g.restore(); } else lines(g, id, t, () => 0); }
function lines(g, id, t, press) {
  const C = { ...PLAIN, ...WAYS[id] }, L = WAYS[id], ed = V.ed.at(t), n = typed(t), own = MINE.slice(0, n), [i, a] = fading(t), left = 1 - sm((t - WRITE) / .2); if (!L.pill) C.y2 = PLAIN.y2; say(g, FIRST, C.x, C.y1, INK4); press();
  if (L.pill) {
    const w = widthOf(t) + 2 * PILL.pad, y = 188, full = L.pill === 1 ? 1 : 1 - left; if (full > .004) { g.save(); g.globalAlpha = full; g.fillStyle = grey(.18); round(g, PILL.x, y - PILL.h / 2, w, PILL.h, PILL.h / 2); g.restore(); }
    if (L.pill === 2 && left > .004) { const R = fitted(id, half), N = R.n.at(t), step = R.s.at(t), e = L.w / 2; g.save(); g.globalAlpha = left; g.fillStyle = grey(L.c); for (let j = 0; j < N + 1; j++) { const k = cl(N - j + 1), [px, py] = rim(j * step, PILL.x + e, 0, w - L.w, PILL.h - L.w); for (const m of j ? [1, -1] : [1]) if (k > .02) { g.beginPath(); g.arc(px, y + py * m, e * k, 0, 7); g.fill(); } } g.restore(); }
  }
  if (own) say(g, own, C.x, C.y2, INK); else say(g, IDEAS[i], C.x, C.y2, grey(mix(C.ink, L.pill ? .4 : .3, ed)), a);
  /* the place is empty until you write: the marks go with your first letter */
  if (!L.pill && left > .004) { const e = L.flat ? 0 : L.w / 2, R = roomOf(id), N = R.n.at(t), step = R.s.at(t), y = C.y2 + L.y; g.save(); g.globalAlpha = left; g.fillStyle = grey(L.c); for (let i = 0; i < N + 1; i++) { const k = cl(N - i + 1), x = C.x + 1 + i * step, W = (L.len + 2 * e) * k, H = L.w * (L.flat ? 1 : k); if (k > .02) { g.beginPath(); g.roundRect(x + (L.len ? 0 : e - W / 2), y - H / 2, W, H, L.flat ? 0 : H / 2); g.fill(); } } g.restore(); }
  if (t >= TAP) caret(g, C.x + (n ? wide(own) + 2 : -3), C.y2, n && n < MINE.length ? 1 : ed * blink(t - TAP));
}

/* the page, sharp and under the fog. It stands still, so it is drawn once for each size */
const PAGES = {}; function pages(S) { return PAGES[S] ??= (() => { const [a, p] = leaf(375 * S, 812 * S), [b, q] = leaf(375 * S, 812 * S), [m, s] = leaf(125, 271); p.scale(S, S); collections(p); s.filter = 'blur(2.6px)'; s.drawImage(a, 0, 0, 125, 271); q.scale(S, S); q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); return [a, b]; })(); }
/* one picture of the screen, or a part of it: from line y, h high */
class View {
  constructor(host, y = 0, h = 812) { this.y = y; this.h = h; this.cv = document.createElement('canvas'); host.append(this.cv); }
  size(k, dpr) { const S = this.S = Math.round(k * dpr * 100) / 100; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(this.h * S); this.cv.style.width = 375 * k + 'px'; this.cv.style.height = this.h * k + 'px'; this.g = this.cv.getContext('2d', { alpha: false }); this.g.imageSmoothingQuality = 'high'; }
  draw(id, t) {
    const { g, S, y, h } = this, f = V.fog.at(t), [a, b] = pages(S), put = p => g.drawImage(p, 0, -Math.round(y * S)); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; if (f < .996) put(a); g.globalAlpha = f; if (f > .004) put(b); g.globalAlpha = 1; g.setTransform(S, 0, 0, S, 0, -Math.round(y * S));
    sentence(g, id, t); const d = 420 * (1 - V.kb.at(t)); if (h === 812 && d < 400) { pic(g, 'keyboard', 0, 477 + d, 375, 335); capsule(g, 187.5, 433 + d, KEYW, 'Find words', 1, 1); }
    const fo = cl(V.fo.at(t)); if (fo > .004) { const x = 100, q = WAYS[id].pill ? 188 : 184; g.fillStyle = `rgba(255,255,255,${.3 * fo})`; g.beginPath(); g.arc(x, q, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
