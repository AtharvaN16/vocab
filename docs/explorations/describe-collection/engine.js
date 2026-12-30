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

/* one card: middle, size, corner, scale, lean, how much there is of it, grey, dim text, over the others, press, small text, open text, does not scroll */
const REST = { x: 0, y: 0, w: 0, h: 0, r: 20, k: 1, l: 0, a: 1, g: .149, dm: 0, up: 0, mt: 0, op: 0, f: 0 }, KEYS = Object.keys(REST), SOFTLY = new Set(['a', 'g', 'dm', 'mt', 'op', 'up']);
const SAVED_Y = 530, FANS = { x: 24 + 56.1 + 30, step: 51.6, tilt: [5, -2, 4, -6], drop: [0, 2, -1, 4] };

class Phone {
  constructor(id, n, calm) { this.C = CONCEPTS[id]; this.id = id; this.N = n; this.calm = calm; this.ids = WORDS.slice(0, n).map((_, i) => i); this.arrive(0); }
  arrive(t0) {
    const T = x => new Track(x), C = this.C; this.t0 = t0; this.first = { t: -1e6, view: 'choose', out: [], dir: {}, ...C.init(this) }; this.past = [this.first]; this.s = T(0); this.fx = T(187); this.fy = T(420); this.fo = T(0); this.sv = T(0); this.pg = T(0); this.ch = T(0); this.veil = T(0); this.key = T(0); this.un = T(0); this.lit = T(0);
    this.extra = C.extra ? C.extra(this) : []; this.p = this.ids.map(i => Object.fromEntries(KEYS.map(k => [k, T({ ...REST, ...C.pose(this, i, this.first) }[k])]))); this.p.forEach(o => { o.tx = T(0); o.pr = T(0); });
    this.pg.tween(t0, 1, .3, IO); this.ch.tween(t0 + 1.5, 1, .35);
    this.p.forEach((o, i) => { const at = C.place ? C.place(this, i) : i, d = .042 * Math.min(at, 9) * (1 - .035 * Math.min(at, 9)), a = o.a.x0, y = o.y.x0; o.a.x0 = 0; o.a.tween(t0 + .1 + d, a, .3); if (!this.calm) { o.y.x0 = y + 46; o.y.go(t0 + .1 + d, y, .62); } o.tx.tween(t0 + .65 + .03 * at, 1, .5, LIN); });
  }
  was(t) { let w = this.past[0]; for (const x of this.past) if (x.t <= t) w = x; else break; return w; }
  tracks() { return [this.s, this.fx, this.fy, this.fo, this.sv, this.pg, this.ch, this.veil, this.key, this.un, this.lit, ...this.extra, ...this.p.flatMap(o => Object.values(o))]; }
  kept(w) { return this.C.kept ? this.C.kept(this, w) : this.ids.filter(i => !w.out.includes(i)); }
  max(w) { return this.C.max ? Math.max(0, this.C.max(this, w)) : 0; }
  /* where a card belongs in a state */
  goal(i, w) {
    if (w.view === 'choose') return { ...REST, ...this.C.pose(this, i, w) };
    const f = w.view === 'closed' ? -1 : w.lead.indexOf(i); if (f < 0) return { a: 0 };
    return { x: FANS.x + f * FANS.step, y: SAVED_Y + 72 + FANS.drop[f] + 42.2, w: 60, h: 84.4, r: 5.2, k: 1, l: FANS.tilt[f], a: 1, g: .21, dm: 0, mt: 1, op: 0, up: 0, f: 1 };
  }
  aim(t, w, o = {}) {
    const S = this.s.at(t), ax = this.C.across ? 'x' : 'y';
    this.p.forEach((P, i) => {
      const G = this.goal(i, w), d = o.wait ? o.wait(i) : 0, r = o.r ?? .42; if (G.f !== undefined && G.f !== P.f.goal(t)) { P[ax].set(t - 1e-6, P[ax].at(t) + (G.f ? -S : S)); P.f.set(t, G.f); }
      if (this.calm && ((G.x !== undefined && Math.abs(P.x.goal(t) - G.x) > 1) || (G.y !== undefined && Math.abs(P.y.goal(t) - G.y) > 1))) { const a = G.a ?? P.a.goal(t), out = w.out.includes(i); P.a.tween(t, 0, .1); for (const k of KEYS) if (k !== 'a' && G[k] !== undefined) P[k].set(t + .1, G[k]); P.a.add({ t: t + .101, k: 'e', to: out && !this.C.inPlace ? 0 : a, r: .16, f: OUT }); return; }
      for (const k of KEYS) { if (G[k] === undefined || k === 'f') continue; if (Math.abs(P[k].goal(t) - G[k]) < 1e-6 && !o.again) continue; if (k === 'up') P.up.tween(t, G.up, G.up ? .1 : .3, G.up ? OUT : LIN); else if (SOFTLY.has(k)) P[k].tween(t + d, G[k], k === 'mt' || k === 'op' ? .28 : w.view === 'choose' ? .14 : k === 'a' && !G.a ? .16 : .24); else P[k].go(t + d, G[k], r, 1, o.v && o.v[i] && o.v[i][k] || 0); }
      if (o.again && P.tx.goal(t) < 1) P.tx.tween(t, 1, .3, LIN);
    });
    this.C.follow?.(this, t, w, o); const m = this.max(w); if (w.view === 'choose' && this.s.goal(t) > m) this.s.go(t, m, .5);
    this.un.tween(t, w.view === 'choose' && w.prev ? 1 : 0, .16); const sv = w.view === 'choose' ? 0 : 1; if (this.sv.goal(t) !== sv) this.sv.tween(t, sv, .42, IO); this.veil.tween(t, w.open >= 0 ? 1 : 0, .25);
  }
  set(t, patch, o) { const w = this.was(t), n = { ...w, ...patch, t, prev: w }; if (o?.quiet) n.prev = w.prev; this.past = this.past.filter(x => x.t < t); this.past.push(n); this.aim(t, n, o); }
  undo(t) { const w = this.was(t); if (!w.prev || w.view !== 'choose') return; let q = w.prev; const n = { ...q, t, open: -1 }; this.past = this.past.filter(x => x.t < t); this.past.push(n); this.aim(t, n, { r: .46 }); this.p.forEach(o => { if (o.up.at(t) > 0) o.up.set(t, 0); }); }
  /* take cards out, thrown to a side */
  drop(t, ids, dir, v = 0, o = {}) { const w = this.was(t); ids = ids.filter(i => !w.out.includes(i)); if (!ids.length) return; const V = {}; ids.forEach(i => { V[i] = { x: v }; }); this.set(t, { out: [...w.out, ...ids], dir: { ...w.dir, ...Object.fromEntries(ids.map(i => [i, dir])) }, open: -1, ...(this.C.gone?.(this, w, ids) || {}) }, { v: V, ...o }); }
  toggle(t, i, on, o) { const w = this.was(t), off = w.out.includes(i); if (on !== undefined && on === !off) return; this.set(t, { out: off ? w.out.filter(x => x !== i) : [...w.out, i], ...(this.C.touched?.(w, i, t) || {}) }, o); }
  save(t) {
    const w = this.was(t); if (w.view !== 'choose' || !this.kept(w).length) return;
    /* the four that travel are the ones you see */
    const far = i => { const P = this.pose(i, t); return (P.a < .4 ? 200 : 0) + Math.max(0, 130 - P.y, P.y - 700) + Math.max(0, -P.x, P.x - 375); }, lead = this.kept(w).map(i => [far(i), i]).sort((a, b) => a[0] - b[0]).slice(0, 4).map(x => x[1]).sort((a, b) => a - b);
    this.set(t, { view: 'saved', open: -1, lead }, { r: .56, wait: i => .025 * Math.max(0, lead.indexOf(i)) }); this.ch.tween(t, 0, .18);
  }
  close(t) { this.set(t, { view: 'closed', open: -1 }); this.ch.tween(t, 0, .18); }
  cut(t) { this.tracks().forEach(x => x.cut(t)); this.past = this.past.filter(w => w.t <= t); }
  settle(t) { this.aim(t, this.was(t), { again: true, r: .4 }); this.pg.tween(t, 1, .2); if (this.was(t).view === 'choose') this.ch.tween(t, 1, .2); }
  pose(i, t) { const o = this.p[i], P = {}; for (const k in o) P[k] = o[k].at(t); const S = this.s.at(t) * (1 - P.f); if (this.C.across) P.x -= S; else P.y -= S; return P; }
  z(i, w, P) { return (P.up > .02 ? 1000 : 0) + (w.view === 'saved' ? 500 - (w.lead ?? []).indexOf(i) : this.C.z ? this.C.z(this, i, w) : i); }
  hit(t, x, y) { const w = this.was(t); let best = -1, bz = -1e9; for (const i of this.ids) { const P = this.pose(i, t); if (P.a < .4) continue; const a = -P.l * Math.PI / 180, X = x - P.x, Y = y - P.y; if (Math.abs(X * Math.cos(a) - Y * Math.sin(a)) > P.w * P.k / 2 || Math.abs(X * Math.sin(a) + Y * Math.cos(a)) > P.h * P.k / 2) continue; const z = this.z(i, w, P); if (z > bz) { bz = z; best = i; } } return best; }

  /* ---- the demo's finger ---- */
  finger(t, x, y, hold = .05) { this.fx.set(t - .12, x); this.fy.set(t - .12, y); this.fo.tween(t - .12, 1, .1); this.fo.tween(t + hold, 0, .16); }
  move(t, d, x0, y0, x1, y1, f = u => u * u * (3 - 2 * u)) { this.finger(t, x0, y0, d); for (let j = 1; j <= 14; j++) { const u = f(j / 14); this.fx.set(t + d * j / 14, mix(x0, x1, u)); this.fy.set(t + d * j / 14, mix(y0, y1, u)); } }
  swipe(t, i, dir) { const P = this.pose(i, t), o = this.p[i], d = .2, X = o.x.at(t), L = o.l.at(t), f = u => u ** 1.7; this.move(t, d, P.x - dir * 26, P.y, P.x + dir * 92, P.y + 4, f); o.up.tween(t, 1, .08); for (let j = 1; j <= 14; j++) { const q = 118 * f(j / 14) * dir; o.x.set(t + d * j / 14, X + q); o.l.set(t + d * j / 14, L + q * .045); } this.C.lose ? this.C.lose(this, t + d + .001, i, dir, dir * 950) : this.drop(t + d + .001, [i], dir, dir * 950); }
  press(t, i) { const P = this.pose(i, t); this.finger(t, P.x + (this.C.touchX ?? 0), P.y); this.p[i].pr.tween(t - .08, 1, .1); this.p[i].pr.tween(t + .03, 0, .2); }
  tapKey(t, x, y, act) { this.finger(t, x, y); if (y > 700) { this.key.tween(t - .08, 1, .1); this.key.tween(t + .03, 0, .2); } act(t); }
  scroll(t, d, to) { const w = this.was(t), S = this.s.at(t), T = Math.min(this.max(w), to), n = T - S, ax = this.C.across; if (Math.abs(n) < 4) return; this.s.tween(t, T, d + .25, bez(.3, .1, .2, 1)); const q = cl(Math.abs(n), 60, 260) * Math.sign(n); ax ? this.move(t, d * .6, 187 + q / 2, 300, 187 - q / 2, 300) : this.move(t, d * .6, 250, 420 + q / 2, 250, 420 - q / 2); }
  scene() { const t = this.t0, M = [[t, 'The words come in']]; this.C.scene(this, t, (x, name) => M.push([x, name])); const s = t + 7.3; this.tapKey(s, ...(this.C.saveAt || [187, 744]), x => this.save(x)); M.push([s, 'Save']); this.len = t + 10; return M; }
}
