/* ==== a chevron says that the idea can be tapped. The word, the chevron and the pill read one value ==== */
const FIRST = 'Create a collection of', IDEAS = ['wine terms', 'sailing words', 'old insults'], MINE = 'British slang', BIG = '600 28px', LS = -.5, KEYW = 187;
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);
const SWAP = [2.4, 4.8], TYPE = .11, STILL = matchMedia('(prefers-reduced-motion: reduce)').matches || new URLSearchParams(location.search).has('still');
/* x: where the letters start. gap: from the last letter to the chevron. All that can be tapped has the bright ink */
const PLAIN = { x: 32, y1: 154, y2: 194, gap: 11 };
const WAYS = {
  after: { name: 'After the word', line: 'The chevron stands next to the word and moves with it. Nothing else is added.' },
  edge: { name: 'At the edge', line: 'The chevron stands still at the right side, as in the rows of your Menu and of Sudoku’s settings.', edge: 1 },
  pill: { name: 'In a pill', line: 'The grey pill holds the word and the chevron. The clearest one, and the heaviest.', pill: 1, x: 40, y1: 150, y2: 198, gap: 10 },
  key: { name: 'On a round key', line: 'A small round key next to the word, in the grey of the X and the pencil.', key: 1, gap: 10 },
};
const TAPS = { rest: 6.8, mid: 4.92 }, RUNS = {}; let run; const during = k => run = RUNS[k] ??= make(TAPS[k]);
/* One value counts the ideas: 0, 1, 2 */
const PILL = { x: 24, h: 46, pad: 16 }, ARROW = 9, W = IDEAS.map(wide), typedWide = n => wide(MINE.slice(0, n)) + 6, TRAVEL = 18, CLEAR = 12, SOFT = 3;
function make(tap) {
  const V = Object.fromEntries(Object.entries({ fog: 0, ed: 0, kb: 0, fo: 0, press: 0, idea: 0, own: 0, arrow: 1, room: 1 }).map(([k, x]) => [k, new Track(x)])), write = tap + .75, R = { tap, write, end: tap + 3.2, V };
  V.fo.tween(tap - .14, 1, .1); V.fo.tween(tap + .05, 0, .16); V.press.tween(tap - .07, 1, .1); V.press.tween(tap, 0, .2); V.fog.tween(tap, 1, .3); V.kb.go(tap, 1, .5, .9); V.ed.tween(tap, 1, .2, LIN);
  SWAP.forEach((t, k) => { if (t < tap) V.idea.go(t, k + 1, .6); }); R.idea = Math.round(V.idea.at(tap)); V.idea.go(tap, R.idea, .3);
  V.own.set(write - .001, W[R.idea]); for (let n = 1; n <= MINE.length; n++) V.own.go(write + (n - 1) * TYPE, typedWide(n), .3);
  /* you write now: the chevron has done its work. It goes, and the pill closes the room it had */
  V.arrow.tween(tap, 0, .15); V.room.go(tap, 0, .3);
  return R;
}
/* the same value, bent: a longer idea finds its room ready, and a shorter one leaves before the room closes. So no word touches the chevron */
const between = (L, x) => { const i = cl(Math.floor(x), 0, L.length - 1), j = Math.min(L.length - 1, i + 1), p = x - i; return mix(L[i], L[j], L[j] > L[i] ? 1 - (1 - p) ** 3 : p ** 3); };
const widthOf = t => t < run.write ? between(W, run.V.idea.at(t)) : run.V.own.at(t);
/* which ideas show: [idea, how far below its place, how much, how soft] */
const ideasAt = t => { const x = run.V.idea.at(t); return IDEAS.map((_, i) => { const d = (i - x) * TRAVEL, k = Math.abs(d) / CLEAR; return STILL ? [i, 0, 1 - sm(Math.abs(i - x) * 2), 0] : [i, d, 1 - sm(k), SOFT * sm(k)]; }).filter(e => e[2] > .004); };
const typed = t => t < run.write ? 0 : Math.min(MINE.length, 1 + Math.floor((t - run.write) / TYPE));
/* the phone's own cursor: blue, 3 points wide. It does not blink while letters come */
const blink = t => { const u = t % 1.06; return u < .53 ? 1 : u < .63 ? 1 - (u - .53) / .1 : u < .96 ? 0 : (u - .96) / .1; };
const caret = (g, x, y, a) => { if (a < .01) return; g.save(); g.globalAlpha *= a; g.fillStyle = '#0a84ff'; round(g, x, y - 25, 3, 32, 1.5); g.restore(); };
function arrow(g, x, y, k, c) { g.save(); g.translate(x, y); g.scale(k, k); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = g.lineJoin = 'round'; g.beginPath(); g.moveTo(-2.7, -6.6); g.lineTo(3.9, 0); g.lineTo(-2.7, 6.6); g.stroke(); g.restore(); }

function sentence(g, id, t, S) {
  const C = { ...PLAIN, ...WAYS[id] }, V = run.V, ed = V.ed.at(t), n = typed(t), own = MINE.slice(0, n), w = widthOf(t), a = V.arrow.at(t), mid = C.y2 - 10, reach = (C.key ? 34 : ARROW) + C.gap;
  say(g, FIRST, C.x, C.y1, INK4); g.save();
  const z = 1 - .03 * V.press.at(t), x = C.edge ? 187.5 : C.x + (w + reach) / 2; g.translate(x, mid); g.scale(z, z); g.translate(-x, -mid);
  const pw = w + 2 * PILL.pad + reach * V.room.at(t); if (C.pill) { g.fillStyle = grey(.18); round(g, PILL.x, 188 - PILL.h / 2, pw, PILL.h, PILL.h / 2); }
  if (own) say(g, own, C.x, C.y2, INK); else {
    const L = ideasAt(t), c = grey(mix(.88, C.pill ? .4 : .3, ed)); g.save();
    /* nothing goes past the pill, also with a much longer idea */
    if (C.pill && L.length > 1) { g.beginPath(); g.roundRect(PILL.x, 188 - PILL.h / 2, pw, PILL.h, PILL.h / 2); g.clip(); }
    for (const [i, d, k, b] of L) { if (b > .05) g.filter = `blur(${b * S}px)`; say(g, IDEAS[i], C.x, C.y2 + d, c, k); g.filter = 'none'; } g.restore();
  }
  if (a > .004) { g.save(); g.globalAlpha = a; const ax = C.x + w + C.gap; if (C.key) { disc(g, ax + 17, mid + .5, 17, grey(.18)); arrow(g, ax + 17, mid + .5, .86, INK); } else arrow(g, C.edge ? 338 : ax + ARROW / 2, mid + .5, 1, INK); g.restore(); }
  if (t >= run.tap) caret(g, C.x + (n ? wide(own) + 2 : -3), C.y2, n && n < MINE.length ? 1 : ed * blink(t - run.tap));
  g.restore();
}

/* the page, sharp and under the fog. It stands still, so it is drawn once for each size */
const PAGES = {}; function pages(S) { return PAGES[S] ??= (() => { const [a, p] = leaf(375 * S, 812 * S), [b, q] = leaf(375 * S, 812 * S), [m, s] = leaf(125, 271); p.scale(S, S); collections(p); s.filter = 'blur(2.6px)'; s.drawImage(a, 0, 0, 125, 271); q.scale(S, S); q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); return [a, b]; })(); }
/* one picture of the screen, or a part of it: from line y, h high */
class View {
  constructor(host, y = 0, h = 812) { this.y = y; this.h = h; this.cv = document.createElement('canvas'); host.append(this.cv); }
  size(k, dpr) { const S = this.S = Math.round(k * dpr * 100) / 100; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(this.h * S); this.cv.style.width = 375 * k + 'px'; this.cv.style.height = this.h * k + 'px'; this.g = this.cv.getContext('2d', { alpha: false }); this.g.imageSmoothingQuality = 'high'; }
  draw(id, t) {
    const { g, S, y, h } = this, f = run.V.fog.at(t), [a, b] = pages(S), put = p => g.drawImage(p, 0, -Math.round(y * S)); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; if (f < .996) put(a); g.globalAlpha = f; if (f > .004) put(b); g.globalAlpha = 1; g.setTransform(S, 0, 0, S, 0, -Math.round(y * S));
    sentence(g, id, t, S); const d = 420 * (1 - run.V.kb.at(t)); if (h === 812 && d < 400) { pic(g, 'keyboard', 0, 477 + d, 375, 335); capsule(g, 187.5, 433 + d, KEYW, 'Find words', 1, 1); }
    const fo = cl(run.V.fo.at(t)); if (fo > .004) { const x = 100, q = WAYS[id].pill ? 188 : 184; g.fillStyle = `rgba(255,255,255,${.3 * fo})`; g.beginPath(); g.arc(x, q, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
