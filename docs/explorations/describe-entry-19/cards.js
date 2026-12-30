/* ==== the 20 cards. You throw one out, then you tap the X of another one. gap: what the other cards do ==== */
const HOW = { rest(p, t, ids, w) { ids.forEach(i => { const P = p.p[i], G = p.place(i, w); for (const [k, x] of Object.entries({ x: G.x, y: G.y, k: G.k, l: 0, a: 1, nt: 1, tx: 1 })) { P[k].x0 = x; P[k].ev = []; } }); } };
const HINT = 'Swipe to remove from collection', THROW = { card: 0, at: 1.3 }, PRESS = { card: 3, at: 3.6 };
class CardView {
  constructor(host, gap) {
    this.e = new Easel(host); const p = this.p = new Pile(20, false, 'less', { grid: true, how: 'rest', say: 0, gap }); p.bar = { ...BAR, end: 668, solid: 676, clear: 590 }; for (const [k, x] of [['ch', 1], ['tt', 1], ['find', 0], ['pg', 1]]) { p[k].ev = []; p[k].x0 = x; }
    /* the throw: the card follows the finger, then flies on */
    const c = p.p[THROW.card], X = c.x.x0, Y = c.y.x0, t = THROW.at; p.fx.set(t - .2, X + 20); p.fy.set(t - .2, Y + 20); p.fo.tween(t - .18, 1, .12); p.fx.tween(t, X - 84, .3, IO); c.x.tween(t, X - 104, .3, IO); c.l.tween(t, -5, .3, IO); p.drop(t + .3, THROW.card, -1, -700); p.fo.tween(t + .3, 0, .16);
    /* the X of another card */
    const u = PRESS.at, [a, b] = p.corner(PRESS.card, u - .3); p.fx.set(u - .2, a); p.fy.set(u - .2, b); p.fo.tween(u - .16, 1, .1); p.p[PRESS.card].xp.tween(u - .1, 1, .08); p.fo.tween(u + .04, 0, .16); p.drop(u, PRESS.card, 0); p.p[PRESS.card].a.tween(u, 0, .16);
  }
  size(k, dpr) { const S = Math.round(k * dpr * 100) / 100; this.e.size(k, FACES[S] ??= new Faces(S)); }
  draw(t) { this.e.pile(this.p, t, ''); const g = this.e.g; g.globalAlpha = 1; text(g, HINT, 187.5, BAR.text, '600 16px', INK3, 1, -.2, 'center'); this.e.finger(this.p.fx.at(t), this.p.fy.at(t), cl(this.p.fo.at(t))); }
}
const FACES = {};
