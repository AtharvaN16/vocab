/* ==== the 20 cards. The same three words go in each version: one swipe, then two taps on an X. gap: what the other cards do ==== */
const HOW = { rest(p, t, ids, w) { ids.forEach(i => { const P = p.p[i], G = p.place(i, w); for (const [k, x] of Object.entries({ x: G.x, y: G.y, k: G.k, l: 0, a: 1, nt: 1, tx: 1 })) { P[k].x0 = x; P[k].ev = []; } }); } };
const HINT = 'Swipe to remove from collection', GOES = [[0, 1.5, 'swipe'], [3, 2.9, 'x'], [2, 4, 'x']], REST = .9, HOLE = -1;
class CardView {
  constructor(host, gap) {
    this.e = new Easel(host); this.gap = gap; const p = this.p = new Pile(20, false, 'less', { grid: true, how: 'rest', say: 0, gap: gap === 'wait' ? 'col' : gap }); p.bar = { ...BAR, end: 668, solid: 676, clear: 590 }; for (const [k, x] of [['ch', 1], ['tt', 1], ['find', 0], ['pg', 1]]) { p[k].ev = []; p[k].x0 = x; }
    p.all = w => [...w.cols[0], ...w.cols[1]].filter(i => i >= 0).sort((a, b) => a - b); this.slots = []; p.under = (g, t) => this.slots.forEach(s => { const a = s.a.at(t); if (a < .004) return; g.save(); g.globalAlpha = a; g.fillStyle = grey(.085); round(g, s.x - GW / 2, s.y - SMALL.h / 2, GW, SMALL.h, SMALL.r); g.restore(); });
    /* the last card comes up from under the keys into the empty place, above the others */
    p.hop = (t, P, G) => { const u = t + .14; P.x.set(u, G.x); P.y.set(u, 820); P.zz.set(u, 1); P.y.go(u + .001, G.y, .52); P.zz.set(u + .9, 0); };
    for (const [i, t, how] of GOES) how === 'swipe' ? this.swipe(i, t) : this.press(i, t);
    /* the empty places close together, after the finger has been away for a moment */
    if (gap === 'wait') { const t = GOES.at(-1)[1] + REST, w = p.was(t), cols = w.cols.map(c => c.filter(i => i >= 0)); while (Math.abs(cols[0].length - cols[1].length) > 1) cols[0].length > cols[1].length ? cols[1].push(cols[0].pop()) : cols[0].push(cols[1].pop()); this.move(t, w, cols); this.slots.forEach(s => s.a.tween(t, 0, .2)); }
  }
  /* the nearest card starts first, the next ones 30 ms later each */
  move(t, w, cols, more = {}, v = {}) { const p = this.p, order = i => { const c = cols.findIndex(c => c.includes(i)); return c < 0 ? 0 : .03 * Math.min(3, Math.max(0, cols[c].slice(0, cols[c].indexOf(i)).filter(j => w.cols[c]?.indexOf(j) !== cols[c].indexOf(j)).length)); }; p.set(t, { ...more, cols }, { r: this.gap === 'hole' ? .42 : .36, wait: order, v }); }
  drop(t, i, dir, v = 0) { const p = this.p, w = p.was(t), G = p.place(i, w); let cols; if (this.gap === 'wait') { cols = w.cols.map(c => c.map(j => j === i ? HOLE : j)); const a = new Track(0); a.tween(t, 1, .2); this.slots.push({ x: G.x, y: G.y, a }); } else cols = p.close_(w, i); this.move(t, w, cols, { out: [...w.out, i], dir: { ...w.dir, [i]: dir } }, { [i]: { x: v } }); }
  swipe(i, t) { const p = this.p, c = p.p[i], a = t - .3, X = c.x.at(a), Y = c.y.at(a); p.fx.set(a - .2, X + 20); p.fy.set(a - .2, Y + 20); p.fo.tween(a - .18, 1, .12); p.fx.tween(a, X - 84, .3, IO); c.x.tween(a, X - 104, .3, IO); c.l.tween(a, -5, .3, IO); this.drop(t, i, -1, -700); p.fo.tween(t, 0, .16); }
  press(i, t) { const p = this.p, [a, b] = p.corner(i, t - .2); p.fx.set(t - .2, a); p.fy.set(t - .2, b); p.fo.tween(t - .16, 1, .1); p.p[i].xp.tween(t - .1, 1, .08); p.fo.tween(t + .04, 0, .16); this.drop(t, i, 0); p.p[i].a.tween(t, 0, .16); }
  size(k, dpr) { const S = Math.round(k * dpr * 100) / 100; this.e.size(k, FACES[S] ??= new Faces(S)); }
  draw(t) { this.e.pile(this.p, t, ''); const g = this.e.g; g.globalAlpha = 1; text(g, HINT, 187.5, BAR.text, '600 16px', INK3, 1, -.2, 'center'); this.e.finger(this.p.fx.at(t), this.p.fy.at(t), cl(this.p.fo.at(t))); }
}
const FACES = {};
