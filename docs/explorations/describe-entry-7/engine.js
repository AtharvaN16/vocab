const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => { x = cl(x); return x * x * (3 - 2 * x); }, win = (x, a, b) => cl((x - a) / (b - a));
const bez = (a, b, c, d) => { const f = (p, r, t) => 3 * (1 - t) * (1 - t) * t * p + 3 * (1 - t) * t * t * r + t * t * t; return x => { x = cl(x); if (x === 0 || x === 1) return x; let lo = 0, hi = 1; for (let i = 0; i < 18; i++) { const m = (lo + hi) / 2; f(a, c, m) < x ? lo = m : hi = m; } return f(b, d, (lo + hi) / 2); }; };
const OUT = bez(.23, 1, .32, 1), IO = bez(.65, 0, .35, 1), LIN = x => cl(x);

/* One value over time. Any moment can be rebuilt, so the timeline runs both ways and a new touch starts from where things are. */
class Track {
  constructor(x) { this.x0 = x; this.ev = []; }
  state(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } else if (e.v) v = e.v; } return step(on, x, v, t); }
  at(t) { return this.ev.length && this.ev[0].t <= t ? this.state(t)[0] : this.x0; }
  goal(t) { let g = this.x0; for (const e of this.ev) { if (e.t > t) break; g = e.k === 'x' ? e.x : e.to; } return g; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); }
  go(t, to, r = .42, d = 1, v = 0) { this.add({ t, k: 's', to, r, d, v }); }
  tween(t, to, r, f = OUT) { this.add({ t, k: 'e', to, r, f }); }
  set(t, x) { this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
}
function step(e, x, v, t) {
  if (!e || e.k === 'x') return [x, 0]; const d = t - e.t; if (d <= 0) return [x, v];
  if (e.k === 'e') return d >= e.r ? [e.to, 0] : [mix(x, e.to, e.f(d / e.r)), 0];
  if (d > 6 * e.r) return [e.to, 0];
  const w = 2 * Math.PI / e.r, a = x - e.to; if (e.d >= 1) { const b = v + w * a, f = Math.exp(-w * d); return [e.to + (a + b * d) * f, (b - w * (a + b * d)) * f]; }
  const z = e.d, o = w * Math.sqrt(1 - z * z), f = Math.exp(-z * w * d), c = Math.cos(o * d), s = Math.sin(o * d); return [e.to + f * (a * c + (v + z * w * a) / o * s), f * (v * c - (z * w * v + w * w * a) / o * s)];
}

/* a real card in the app is 325 x 457; in the pile it is the same card, smaller */
const CW = 325, CH = 457, K = 186 / CW, W = CW * K, H = CH * K, MINI_K = 60 / CW, TOP = 124, COL = [99.5, 275.5], LOAD = 1.5;
/* the grid: the cards do not touch. SMALL is the deck card itself, 157.5 of its 325 points wide; BOX is the shorter one of the last round. key: from the corner to the middle of the X */
const GW = 157.5, GG = 12, SMALL = { h: GW * CH / CW, r: 28 * GW / CW, key: 25 }, BOX = { h: 148, r: 24, key: 24, box: 1 };
/* how a card is removed. disc: grey of the circle at rest and under the finger (null: no circle at rest), ink: grey of the X, s: size of the X, key: from the corner to its middle */
const LOOK = {
  today: { r: 16, disc: [.24, .34], ink: .88, s: .58, key: 25 }, plain: { r: 16, disc: [null, .24], ink: .6, s: .7, key: 22 }, quiet: { r: 16, disc: [.18, .28], ink: .6, s: .58, key: 25 }, small: { r: 12, disc: [.24, .34], ink: .88, s: .45, key: 21 },
  edit: { r: 16, disc: [.24, .34], ink: .88, s: .58, key: 25 }, select: { r: 16, tick: 1, key: 25, hint: 'Tap the words you don’t want' }, none: { r: 16, flick: 1, key: 25, hint: 'Swipe to remove from collection' },
};
const GAP = { less: { step: 206, off: 64 }, more: { step: 164, off: 56 } };
const LEAN = [-3, 2.4, 2, -2.6, -2.2, 3.1, 3, -1.8, -3.2, 2.2, 1.8, -3, -2, 2.8, 2.6, -2.2];
const POOL = [...SETS.gb, ...SETS.au], BASE = { gb: 0, au: SETS.gb.length }, MOST = { gb: SETS.gb.length, au: SETS.au.length }, NAME = { gb: 'British', au: 'Australian' }, TAIL = ' slang', OTHER = { gb: 'au', au: 'gb' }, END = POOL.length;
const SAVED_Y = 530, FANS = { x: 24 + 56.1 + 30, step: 51.6, tilt: [5, -2, 4, -6], drop: [0, 2, -1, 4] };
const COUNTS = [10, 20, 30], KEYS = ['x', 'y', 'k', 'l', 'a', 'lf'], MORE = 'More options', EDIT = 'Edit prompt';
/* where the keys, the text and the end of the cards are */
const BAR = { key: 744, text: 693, end: 660, solid: 680, clear: 548 };
const CUT = 'Remove words', BAR_GRID = { ...BAR, end: 694, solid: 706, clear: 620 };
/* the text in the sheet while somebody changes the first word */
const typed = (from, u) => { const a = NAME[from], b = NAME[OTHER[from]], n = Math.round(u); return n <= a.length ? a.slice(0, a.length - n) : b.slice(0, n - a.length); }, typedLen = NAME.gb.length + NAME.au.length;

class Pile {
  constructor(n, calm, gap, o = {}) { this.o = { how: 'names', load: 1.5, late: 0, say: 1, ...o }; this.v = 'two'; this.sy = SAVED_Y; this.n0 = n; this.calm = calm; this.gap = GAP[gap]; this.grid = !!this.o.grid; this.look = this.o.box ? 'today' : this.o.x || 'today'; const X = LOOK[this.look]; this.form = this.o.box ? { ...BOX, X } : { ...SMALL, X, key: X.key }; this.flick = this.grid && !!X.flick; this.tip = this.grid ? X.hint : 0; this.bar = this.grid && !this.tip ? BAR_GRID : BAR; this.dim = this.grid ? [GW, this.form.h] : [W, H]; this.arrive(0); }
  card(...a) { if (this.grid) drawTile(this.form, ...a); else drawCard(...a); }
  arrive(t0) {
    const T = x => new Track(x); this.t0 = t0; this.g = {}; for (const [k, x] of Object.entries({ s: 0, fx: 187, fy: 420, fo: 0, sv: 0, pg: 0, ch: 0, un: 0, hint: 0, fog: 0, menu: 0, sheet: 0, ty: 0, nm: 0, find: 0, tt: 1, sh: 0, ku: 0, ks: 0, kp: 0, kn: 0, kt: 0, fm: 0, ed: 0, rm: 0 })) this.g[k] = T(x); Object.assign(this, this.g);
    const ids = Array.from({ length: this.n0 }, (_, i) => i), w = { t: -1e6, view: 'pile', set: 'gb', found: { gb: this.n0, au: 0 }, cols: [[], []], out: [], dir: {}, over: '', sel: [], cutN: 1, ed: 0, from: 'gb', n: this.n0, mode: 'add' }; this.fill(w.cols, ids); this.past = [w];
    this.p = Array.from({ length: END + 1 }, () => ({ x: T(187.5), y: T(1200), k: T(K), l: T(0), a: T(0), lf: T(0), up: T(0), tx: T(0), pr: T(0), f: T(0), nt: T(0), asp: T(1), ink: T(0), fl: T(1), zz: T(0), sz: T(1), xp: T(0), xa: T(this.look === 'edit' ? 0 : 1), on: T(0) }));
    const R = this.at1 = t0 + this.o.load + this.o.late; this.pg.tween(t0, 1, .3, IO); HOW[this.o.how](this, t0, ids, w); if (this.o.say) this.find.tween(t0 + .15, 1, .35); this.ready(R, w); this.hint.tween(R + .3, 1, .4, LIN);
    if (!this.calm && !this.grid) this.nudge(R + .85, 0, 30);
  }
  /* the words are there: the keys come back, the text about finding goes */
  ready(t, w) { this.find.tween(t, 0, .2); this.ch.tween(t + .5, 1, .3); }
  was(t) { let w = this.past[0]; for (const x of this.past) if (x.t <= t) w = x; else break; return w; }
  fill(cols, ids) { ids.forEach(i => cols[cols[0].length <= cols[1].length ? 0 : 1].push(i)); }
  slot(c, r, seed) { if (this.grid) return { x: 24 + GW / 2 + c * (GW + GG), y: TOP + 6 + this.form.h / 2 + r * (this.form.h + GG), k: K, l: 0, a: 1, lf: 0 }; return { x: COL[c], y: TOP + H / 2 + r * this.gap.step + c * this.gap.off, k: K, l: LEAN[seed % LEAN.length], a: 1, lf: 0 }; }
  place(i, w) { const c = w.cols[0].includes(i) ? 0 : 1, r = w.cols[c].indexOf(i); return r < 0 ? null : this.slot(c, r, i); }
  left(w) { return Math.max(0, MOST[w.set] - w.found[w.set]); }
  next(w) { const c = w.cols[0].length <= w.cols[1].length ? 0 : 1; return this.slot(c, w.cols[c].length, c ? 1 : 2); }
  all(w) { return [...w.cols[0], ...w.cols[1]].sort((a, b) => a - b); }
  kept(w, t) { return this.all(w).filter(i => this.p[i].tx.at(t) > .1); }
  max(w) { let y = Math.max(...w.cols.map((c, j) => c.length ? this.slot(j, c.length - 1, 0).y : 0)); if (this.v === 'end' && this.left(w)) y = Math.max(y, this.next(w).y); return Math.max(0, y + this.dim[1] / 2 + 6 - this.bar.end); }
  goal(i, w) {
    if (w.view !== 'pile') { const f = w.view === 'saved' ? w.lead.indexOf(i) : -1; return f < 0 ? { a: 0 } : { x: FANS.x + f * FANS.step, y: this.sy + 72 + FANS.drop[f] + 42.2, k: MINI_K, l: FANS.tilt[f], a: 1, lf: 1, f: 1 }; }
    if (w.out.includes(i)) return this.grid && !this.flick ? { a: 0 } : { x: 187.5 + w.dir[i] * 430, l: w.dir[i] * 13, a: 1 };
    return this.place(i, w) || { a: 0 };
  }
  aim(t, w, o = {}) {
    const S = this.s.at(t);
    for (let i = 0; i < END; i++) {
      if (o.skip?.includes(i)) continue; const P = this.p[i], G = this.goal(i, w), d = o.wait?.(i) || 0, r = o.r ?? .42, f = G.f || 0; if (f !== P.f.goal(t)) { P.y.set(t - 1e-6, P.y.at(t) + (f ? -S : S)); P.f.set(t, f); }
      if (this.calm) { const moves = ['x', 'y', 'k'].some(k => G[k] !== undefined && Math.abs(P[k].goal(t) - G[k]) > 1); if (moves) { const out = w.out.includes(i); P.a.tween(t, 0, .1); if (!out) { for (const k of KEYS) if (k !== 'a' && G[k] !== undefined) P[k].set(t + .1, G[k]); P.a.add({ t: t + .101, k: 'e', to: G.a, r: .16, f: OUT }); } } else if (P.a.goal(t) !== G.a) P.a.tween(t, G.a, .16); continue; }
      if (this.grid && !this.flick && P.sz.goal(t) !== (w.out.includes(i) ? .9 : 1)) P.sz.go(t, w.out.includes(i) ? .9 : 1, .3);
      if (!G.a && P.a.goal(t) > 0 && w.view === 'pile' && !this.grid) P.y.go(t, P.y.at(t) + 90, .5);
      for (const k of KEYS) { if (G[k] === undefined || (Math.abs(P[k].goal(t) - G[k]) < 1e-6 && !o.again)) continue; if (k === 'a' || k === 'lf') P[k].tween(t + d, G[k], G[k] ? .2 : .16); else P[k].go(t + d, G[k], r, 1, o.v?.[i]?.[k] || 0); }
      if (P.up.goal(t)) P.up.tween(t, 0, .3, LIN); if (o.again && G.a && P.tx.goal(t) < 1) P.tx.tween(t, 1, .3, LIN);
    }
    this.un.tween(t, w.prev && w.view === 'pile' ? 1 : 0, .16); const m = this.max(w); if (w.view === 'pile' && !o.hold && this.s.goal(t) > m) this.s.go(t, m, .5);
    const sv = w.view === 'pile' ? 0 : 1; if (this.sv.goal(t) !== sv) this.sv.tween(t, sv, .42, IO); if (w.view !== 'pile') this.ch.tween(t, 0, .18);
    const nm = w.set === 'gb' ? 0 : 1; if (this.nm.goal(t) !== nm) this.nm.tween(t, nm, .35, LIN);
    if (this.v === 'end' && !o.noTail) this.tail(t, w);
  }
  /* the last card of the pile: find more */
  tail(t, w, on) { const P = this.p[END], show = w.view === 'pile' && this.left(w) > 0, G = this.next(w); if (on || (show && P.a.goal(t) < 1)) { for (const k of ['x', 'y', 'l', 'k']) P[k].set(t, G[k]); P.tx.set(t, 1); P.a.tween(t, show ? 1 : 0, .25); return; } P.a.tween(t, show ? 1 : 0, .16); if (show) for (const k of ['x', 'y', 'l']) if (Math.abs(P[k].goal(t) - G[k]) > .01) this.calm ? P[k].set(t, G[k]) : P[k].go(t, G[k], .42); }
  /* empty cards come in, then their words */
  bring(t, ids, w, from) {
    ids.forEach((i, j) => { const P = this.p[i], G = this.place(i, w), n = Math.min(j, 9), d = .042 * n * (1 - .035 * n), at = from || { ...G, y: G.y + 56 }; for (const k of ['x', 'y', 'l']) P[k].set(t, this.calm ? G[k] : at[k]); P.k.set(t, K); P.lf.set(t, 0); P.up.set(t, 0); P.f.set(t, 0); P.tx.set(t, 0); P.a.set(t, from && !this.calm ? 1 : 0); if (!from || this.calm) P.a.tween(t + d + .001, 1, .24); if (!this.calm) for (const k of ['x', 'y', 'l']) if (Math.abs(at[k] - G[k]) > .01) P[k].go(t + d + .001, G[k], from ? .5 : .6); P.tx.tween(t + LOAD + .045 * n, 1, .5, LIN); });
  }
  /* the ticks, the X keys and the keys at the bottom follow the state */
  sync(t, w) { const n = w.sel.length ? 1 : 0; this.p.forEach((P, i) => { const g = w.sel.includes(i) ? 1 : 0; if (P.on.goal(t) !== g) P.on.tween(t, g, g ? .18 : .14); if (this.look === 'edit' && P.xa.goal(t) !== w.ed) P.xa.tween(t, w.ed, w.ed ? .2 : .14); }); if (this.rm.goal(t) !== n) this.rm.tween(t, n, .2, LIN); if (this.ed.goal(t) !== w.ed) this.ed.tween(t, w.ed, .2, LIN); }
  /* choose a card, or not any more */
  choose(t, i) { const w = this.was(t); if (w.out.includes(i)) return; const sel = w.sel.includes(i) ? w.sel.filter(j => j !== i) : [...w.sel, i]; this.sync(t, this.set(t, { sel, cutN: sel.length || w.cutN }, { quiet: 1 })); }
  edit(t, ed) { this.sync(t, this.set(t, { ed }, { quiet: 1 })); }
  dropAll(t) { const w = this.was(t); let c = w.cols.map(x => x.filter(j => !w.sel.includes(j))); while (Math.abs(c[0].length - c[1].length) > 1) c[0].length > c[1].length ? c[1].push(c[0].pop()) : c[0].push(c[1].pop()); this.set(t, { out: [...w.out, ...w.sel], cols: c }); const n = this.was(t); n.sel = []; this.rm.tween(t, 0, .2, LIN); w.sel.forEach(i => this.p[i].on.set(t + .2, 0)); }
  set(t, patch, o = {}) { const w = this.was(t), n = { ...w, ...patch, t, prev: o.quiet ? w.prev : w }; this.past = this.past.filter(x => x.t < t); this.past.push(n); if (!o.quiet) this.aim(t, n, o); return n; }
  undo(t) { const w = this.was(t); if (!w.prev || w.view !== 'pile') return; const q = w.prev, n = { ...q, t, over: '', sel: [], cutN: w.cutN, ed: w.ed }, swap = q.set !== w.set || w.fresh; this.past = this.past.filter(x => x.t < t); this.past.push(n); this.sync(t, n); this.aim(t, n, { r: .46, hold: swap, wait: swap ? i => this.place(i, n) ? .1 : 0 : null }); this.p.forEach(o => { if (o.up.at(t) > 0) o.up.set(t, 0); }); if (swap) { this.s.set(t + .1, w.s0 ?? 0); this.find.tween(t, 0, .1); this.hint.tween(t, 1, .2); this.ch.tween(t, 1, .2); } this.fm.tween(t, 0, .15, LIN); }
  drop(t, i, dir, v = 0) { const w = this.was(t); if (w.out.includes(i)) return; const c = w.cols.map(x => x.filter(j => j !== i)); while (Math.abs(c[0].length - c[1].length) > 1) c[0].length > c[1].length ? c[1].push(c[0].pop()) : c[0].push(c[1].pop()); this.set(t, { out: [...w.out, i], dir: { ...w.dir, [i]: dir }, cols: c }, { v: { [i]: { x: v } } }); }
  /* words nobody has seen yet, from one description */
  fresh(w, set, n) { const a = w.found[set], k = Math.min(n, MOST[set] - a); return Array.from({ length: k }, (_, j) => BASE[set] + a + j); }
  more(t, n = 10, set) {
    const w = this.was(t), S = set || w.set, ids = this.fresh(w, S, n); if (!ids.length) return; const cols = w.cols.map(c => [...c]), from = this.v === 'end' ? this.next(w) : null; this.fill(cols, ids);
    const q = this.set(t, { cols, found: { ...w.found, [S]: w.found[S] + ids.length }, over: '' }, { noTail: true }); this.bring(t, ids, q, from); this.fm.tween(t + .1, 1, .2, LIN); this.fm.tween(t + LOAD, 0, .25, LIN); if (this.v === 'end') { this.p[END].a.tween(t, 0, .12); this.tailLater(t + LOAD + .4, q); }
    const first = this.place(ids[0], q).y, to = Math.min(this.max(q), Math.max(0, first - 330)); if (Math.abs(to - this.s.at(t)) > 30) this.calm ? this.s.set(t, to) : this.s.tween(t + .05, to, cl(Math.abs(to - this.s.at(t)) / 1400, .5, 1), IO);
  }
  tailLater(t, w) { this.tail(t, w, 1); }
  redo(t, set, n) {
    const w = this.was(t); let ids = this.fresh(w, set, n); if (ids.length < n) ids = [...ids, ...Array.from({ length: MOST[set] }, (_, j) => BASE[set] + j).filter(i => !ids.includes(i))].slice(0, n); const cols = [[], []]; this.fill(cols, ids);
    const q = this.set(t, { set, cols, out: [], dir: {}, found: { ...w.found, [set]: Math.min(MOST[set], Math.max(w.found[set] + n, n)) }, over: '', fresh: 1, s0: this.s.at(t) }, { noTail: true, hold: true, skip: ids }); if (this.v === 'end') { this.p[END].a.tween(t, 0, .16); this.tailLater(t + LOAD + .75, q); }
    this.s.set(t + .18, 0); this.bring(t + .2, ids, q); this.ch.tween(t, 0, .15); this.hint.tween(t, 0, .15); this.hint.tween(t + LOAD + .5, 1, .4, LIN); this.find.tween(t + .25, 1, .3); this.ready(t + LOAD + .2, q);
  }
  open(t, over) { const w = this.was(t); this.set(t, { over, ...(over === 'sheet' ? { from: w.set, n: this.v === 'sheet' ? 10 : w.n, mode: 'add' } : {}) }, { quiet: 1 }); if (over === 'sheet') { this.ty.set(t, 0); this.sheet.go(t, 1, .5, .86); this.menu.tween(t, 0, .16); } if (over === 'menu') this.menu.go(t, 1, .34, .82); this.fog.tween(t, 1, .25); }
  shut(t) { const w = this.was(t); if (!w.over) return; this.set(t, { over: '' }, { quiet: 1 }); this.sheet.go(t, 0, .4); this.menu.tween(t, 0, .16); this.fog.tween(t, 0, .25); }
  type(t) { const on = this.ty.goal(t) > 0; this.ty.tween(t, on ? 0 : typedLen, on ? .2 : 1.15, LIN); }
  send(t) { const w = this.was(t), set = this.ty.goal(t) > 0 ? OTHER[w.from] : w.from; this.shut(t); this.v === 'sheet' && w.mode === 'add' ? this.more(t + .18, w.n, set) : this.redo(t + .1, set, w.n); }
  save(t) { const w = this.was(t), K0 = this.kept(w, t); if (w.view !== 'pile' || !K0.length) return; this.noKeys(t); const far = i => { const P = this.pose(i, t); return (P.a < .4 ? 200 : 0) + Math.max(0, 170 - P.y, P.y - 640); }, lead = K0.map(i => [far(i), i]).sort((a, b) => a[0] - b[0]).slice(0, 4).map(x => x[1]).sort((a, b) => a - b); this.set(t, { view: 'saved', over: '', lead, count: K0.length }, { r: .56, wait: i => .025 * Math.max(0, lead.indexOf(i)), hold: 1 }); }
  close(t) { this.set(t, { view: 'closed', over: '' }, { hold: 1 }); }
  tracks() { return [...Object.values(this.g), ...this.p.flatMap(o => Object.values(o))]; }
  cut(t) { this.tracks().forEach(x => x.cut(t)); this.past = this.past.filter(w => w.t <= t); }
  settle(t) { const w = this.was(t); if (w.view === 'pile') this.sync(t, w); this.aim(t, w, { again: true, r: .4 }); this.pg.tween(t, 1, .2); if (w.view === 'pile') { this.ch.tween(t, 1, .2); this.hint.tween(t, 1, .2); this.find.tween(t, 0, .2); if (w.over === 'sheet') this.sheet.go(t, 1, .5, .86); } }
  pose(i, t) { const o = this.p[i], P = {}; for (const k in o) P[k] = o[k].at(t); P.y += this.sh.at(t) * P.f - this.s.at(t) * (1 - P.f); return P; }
  z(i, w, P) { if (P.up > .02) return 5000 + i; if (this.grid && !this.flick && w.out.includes(i)) return -200; if (P.zz > .5) return (P.zz > 1.5 ? 6000 : 3500) - i; if (w.view === 'saved') return 4000 - w.lead.indexOf(i); if (i === END) return 3000; const c = w.cols[0].includes(i) ? 0 : 1, r = w.cols[c].indexOf(i); return r < 0 ? (w.out.includes(i) ? 4000 : i - 100) : r * 2 + c; }
  hit(t, x, y) { const w = this.was(t); let best = -1, bz = -1e9; for (let i = 0; i <= END; i++) { const P = this.pose(i, t); if (P.a < .4 || P.y < -300 || P.y > 1100) continue; const a = -P.l * Math.PI / 180, X = x - P.x, Y = y - P.y; if (Math.abs(X * Math.cos(a) - Y * Math.sin(a)) > this.dim[0] * P.k / K / 2 || Math.abs(X * Math.sin(a) + Y * Math.cos(a)) > this.dim[1] * P.k / K / 2) continue; const z = this.z(i, w, P); if (z > bz) { bz = z; best = i; } } return best; }
  noKeys(t) { this.p.forEach(P => P.xa.tween(t, 0, .12)); }
  /* the key in the corner of a card of the grid */
  corner(i, t) { const P = this.pose(i, t); return [P.x + GW / 2 - this.form.key, P.y + this.form.h / 2 - this.form.key]; }
  hitKey(t, x, y) { const L = this.form.X; return this.grid && L.disc && (this.look !== 'edit' || this.was(t).ed) ? this.all(this.was(t)).findIndex(i => { const [a, b] = this.corner(i, t); return Math.max(Math.abs(x - a), Math.abs(y - b)) < 24; }) : -1; }
  /* a small lean to a side: this card can go */
  nudge(t, i, far = 14) { if (this.calm) return; const o = this.p[i], X = o.x.goal(t), L = o.l.goal(t), d = X < 187 ? -1 : 1, D = far > 20 ? .26 : .11; o.x.tween(t, X + d * far, D); o.l.tween(t, L + d * far * .07, D); o.x.go(t + D + (far > 20 ? .1 : 0), X, .4, .8); o.l.go(t + D + (far > 20 ? .1 : 0), L, .4, .8); }

  /* what can be pressed at the bottom */
  keys(w, t) {
    const n = this.kept(w, t).length, save = w.sel.length ? { id: 'ks', label: `Remove ${w.sel.length}`, cut: 1, on: 1, do: t => this.dropAll(t) } : { id: 'ks', label: `Save ${n}`, on: 1, off: !n, do: t => this.save(t) }, undo = { id: 'ku', glyph: 'undo', off: !w.prev, do: t => this.undo(t) };
    return [{ ...undo, x: 54, w: 56 }, { ...save, x: 187.5, w: 187 }, { id: 'kp', glyph: 'pencil', x: 321, w: 56, do: t => w.over ? this.shut(t) : w.ed ? this.edit(t, 0) : this.open(t, 'menu') }].map(k => ({ ...k, y: BAR.key }));
  }
  picks(w) { if (this.look === 'edit' && this.grid) { const W = Math.round(Math.max(...[CUT, EDIT, MORE].map(l => measure(l, '600 18px', -.1)))) + 52; return [CUT, EDIT, MORE].map((label, j) => ({ label, w: W, x: 349 - W / 2, y: BAR.key - 68 * (j + 1), do: t => { this.shut(t); if (!j) this.edit(t + .04, 1); } })); } const L = [{ label: EDIT, do: t => this.open(t, 'sheet') }, ...(this.left(w) ? [{ label: MORE, do: t => { this.shut(t); this.more(t); } }] : [])], W = Math.round(Math.max(...[EDIT, MORE].map(l => measure(l, '600 18px', -.1)))) + 52; return L.map((p, j) => ({ ...p, w: W, x: 349 - W / 2, y: BAR.key - 68 * (j + 1) })); }

}
/* parts of the sheet you can press */
const SHEET = v => ({ counts: COUNTS.map((n, i) => ({ n, x: 28 + i * 68, y: 375, w: 62 })), modes: v === 'sheet' ? [{ id: 'add', name: 'Keep', x: 28, y: 293, w: 78 }, { id: 'new', name: 'Replace', x: 112, y: 293, w: 100 }] : [] });
