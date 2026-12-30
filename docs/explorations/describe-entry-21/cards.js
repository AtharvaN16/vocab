/* ==== the 20 cards. A card goes and its column moves up. One value drives each card, so a new touch always starts from where the card is ==== */
const HOW = { rest(p, t, ids, w) { ids.forEach(i => { const P = p.p[i], G = p.place(i, w); for (const [k, x] of Object.entries({ x: G.x, y: G.y, k: G.k, l: 0, a: 1, nt: 1, tx: 1 })) { P[k].x0 = x; P[k].ev = []; } }); } };
const HINT = 'Swipe to remove from collection', UP = .36, WAVE = [0, .03, .05, .06], FACES = {};
class Cards {
  constructor(host) { this.e = new Easel(host); this.fresh(); }
  fresh() { const p = this.p = new Pile(20, STILL, 'less', { grid: true, how: 'rest', say: 0, gap: 'col' }); p.bar = { ...BAR, end: 668, solid: 676, clear: 590 }; for (const [k, x] of [['ch', 1], ['tt', 1], ['find', 0], ['pg', 1]]) { p[k].ev = []; p[k].x0 = x; } }
  /* the card that goes leads. The nearest card below starts with it, then 30, 50 and 60 ms, so the group moves as one wave */
  drop(t, i, dir, v = 0) {
    const p = this.p, w = p.was(t); if (w.out.includes(i)) return; const cols = p.close_(w, i), order = j => { const c = cols.findIndex(c => c.includes(j)); if (c < 0) return 0; const r = cols[c].indexOf(j), n = cols[c].slice(0, r).filter(q => w.cols[c].indexOf(q) !== cols[c].indexOf(q)).length; return WAVE[Math.min(3, n)]; };
    p.set(t, { out: [...w.out, i], dir: { ...w.dir, [i]: dir }, cols }, { r: UP, wait: order, v: { [i]: { x: v } } });
  }
  tapX(t, i) { this.p.p[i].xp.tween(t - .001, 1, .06); this.p.p[i].xp.tween(t + .12, 0, .1); this.drop(t, i, 0); }
  size(k, dpr) { const S = Math.round(k * dpr * 100) / 100; this.k = k; this.e.size(k, FACES[S] ??= new Faces(S)); }
  draw(t) { this.e.pile(this.p, t, ''); const g = this.e.g; g.globalAlpha = 1; text(g, HINT, 187.5, BAR.text, '600 16px', INK3, 1, -.2, 'center'); this.e.finger(this.p.fx.at(t), this.p.fy.at(t), cl(this.p.fo.at(t))); }
}
/* the three small phones: somebody who is faster than the motion */
const SPOT = [159, 302], finger = (p, t, x, y, stay = .04) => { p.fx.set(t - .1, x); p.fy.set(t - .1, y); p.fo.tween(t - .09, 1, .07); p.fo.tween(t + stay, 0, .12); };
const FAST = {
  same(c) { [1.4, 1.65, 1.9].forEach(t => { const [x, y] = c.p.corner(c.p.was(t).cols[0][0], 0); finger(c.p, t, x, c.p.corner(0, 0)[1]); c.tapX(t, c.p.was(t).cols[0][0]); }); },
  grab(c) { const p = c.p, pull = (i, a) => { const P = p.p[i], X = P.x.at(a), Y = P.y.at(a); P.y.set(a, Y); p.fx.set(a - .1, X + 20); p.fy.set(a - .1, Y); p.fo.tween(a - .09, 1, .07); p.fx.tween(a, X - 84, .24, IO); P.x.tween(a, X - 104, .24, IO); P.l.tween(a, -5, .24, IO); c.drop(a + .24, i, -1, -800); p.fo.tween(a + .24, 0, .1); }; pull(0, 1.2); pull(2, 1.6); },
  undo(c) { const [x, y] = c.p.corner(0, 0); finger(c.p, 1.4, x, y); c.tapX(1.4, 0); finger(c.p, 1.56, 54, BAR.key); c.p.undo(1.56); },
};
class FastCards extends Cards { constructor(host, way) { super(host); FAST[way](this); } }
/* the large phone is real: your pointer swipes the cards, taps an X, taps Undo and scrolls */
class LiveCards extends Cards {
  constructor(host) {
    super(host); const cv = this.e.cv, at = e => { const r = cv.getBoundingClientRect(); return [(e.clientX - r.left) / r.width * 375, (e.clientY - r.top) / r.height * 812]; }; this.t0 = performance.now(); cv.style.touchAction = 'none'; cv.style.cursor = 'grab';
    cv.onpointerdown = e => { const [x, y] = at(e); try { cv.setPointerCapture(e.pointerId); } catch {} this.down(this.now(), x, y); }; cv.onpointermove = e => { if (this.h) this.move(this.now(), ...at(e)); }; cv.onpointerup = cv.onpointercancel = e => { if (this.h) this.up(this.now()); };
    cv.addEventListener('wheel', e => { e.preventDefault(); const p = this.p, t = this.now(); p.s.set(t, cl(p.s.at(t) + e.deltaY, 0, p.max(p.was(t)))); }, { passive: false });
  }
  now() { return (performance.now() - this.t0) / 1000; }
  touch(t, x, y) { const w = this.p.was(t); let best = -1; for (const i of this.p.all(w)) { const P = this.p.pose(i, t); if (P.a > .4 && Math.abs(x - P.x) < GW / 2 && Math.abs(y - P.y) < SMALL.h / 2) best = i; } return best; }
  down(t, x, y) {
    const p = this.p, w = p.was(t); if (y > BAR.solid ?? 680) { const k = p.keys(w, t).find(k => Math.abs(x - k.x) < k.w / 2 && Math.abs(y - k.y) < 28); if (k) { p[k.id].tween(t, 1, .08); this.h = { key: k, x0: x, y0: y, x, y, log: [] }; } return; }
    const j = p.hitKey(t, x, y), i = j < 0 ? this.touch(t, x, y) : p.all(w)[j]; this.h = { i, X: j >= 0, x0: x, y0: y, x, y, s: p.s.at(t), log: [[t, x]] }; if (j >= 0) p.p[i].xp.tween(t, 1, .06);
  }
  move(t, x, y) {
    const h = this.h, p = this.p; h.x = x; h.y = y; if (h.key) return; h.log.push([t, x]); h.log = h.log.filter(q => t - q[0] < .09); const dx = x - h.x0, dy = y - h.y0;
    if (!h.axis && Math.hypot(dx, dy) > 6) { h.axis = Math.abs(dx) > Math.abs(dy) && h.i >= 0 ? 'x' : 'y'; if (h.X) p.p[h.i].xp.tween(t, 0, .1); if (h.axis === 'x') { const P = p.p[h.i]; h.px = P.x.at(t) - x; P.y.set(t, P.y.at(t)); P.zz.set(t, 1); } }
    if (h.axis === 'x') { const P = p.p[h.i], X = x + h.px; P.x.set(t, X); P.l.set(t, (X - p.place(h.i, p.was(t)).x) * .05); } if (h.axis === 'y') p.s.set(t, cl(h.s - dy, 0, p.max(p.was(t))));
  }
  up(t) {
    const h = this.h, p = this.p; this.h = null; if (h.key) { p[h.key.id].tween(t, 0, .2); if (h.key.id === 'ku' && Math.abs(h.x - h.key.x) < 40) p.undo(t); return; } if (h.X && !h.axis) { this.tapX(t, h.i); return; } if (h.axis !== 'x') return;
    const P = p.p[h.i], G = p.place(h.i, p.was(t)), [a, b] = [h.log[0], h.log.at(-1)], v = b[0] - a[0] > .005 ? cl((b[1] - a[1]) / (b[0] - a[0]), -2600, 2600) : 0, dx = P.x.at(t) - G.x; P.zz.set(t + .5, 0);
    if (Math.abs(dx) > 90 || (Math.abs(v) > 500 && v * dx > 0)) this.drop(t, h.i, Math.sign(dx), v); else { P.x.go(t, G.x, .4, .85, v); P.l.go(t, 0, .4, .85); P.y.go(t, G.y, .36); }
  }
  draw() { super.draw(this.now()); }
}
