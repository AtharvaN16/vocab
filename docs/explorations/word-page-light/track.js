const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => { x = cl(x); return x * x * (3 - 2 * x); }, win = (x, a, b) => cl((x - a) / (b - a));
const bez = (a, b, c, d) => { const f = (p, r, t) => 3 * (1 - t) * (1 - t) * t * p + 3 * (1 - t) * t * t * r + t * t * t; return x => { x = cl(x); if (x === 0 || x === 1) return x; let lo = 0, hi = 1; for (let i = 0; i < 18; i++) { const m = (lo + hi) / 2; f(a, c, m) < x ? lo = m : hi = m; } return f(b, d, (lo + hi) / 2); }; };
const OUT = bez(.23, 1, .32, 1), IO = bez(.77, 0, .175, 1), SLOW = bez(.65, 0, .35, 1), LIN = x => cl(x);

/* One value over time. Any moment can be rebuilt, so the timeline runs both ways and a new touch starts from where things are. */
class Track {
  constructor(x) { this.x0 = x; this.ev = []; }
  state(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } else if (e.v) v = e.v; } return step(on, x, v, t); }
  at(t) { return this.ev.length && this.ev[0].t <= t ? this.state(t)[0] : this.x0; }
  goal(t) { let g = this.x0; for (const e of this.ev) { if (e.t > t) break; g = e.k === 'x' ? e.x : e.to; } return g; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); }
  go(t, to, r = .42, d = 1, v = 0) { this.add({ t, k: 's', to, r, d, v }); }
  /* a flick: the speed of the finger dies out, r says how slowly */
  glide(t, to, r) { this.add({ t, k: 'd', to, r }); }
  tween(t, to, r, f = OUT) { this.add({ t, k: 'e', to, r, f }); }
  set(t, x) { this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
}
function step(e, x, v, t) {
  if (!e || e.k === 'x') return [x, 0]; const d = t - e.t; if (d <= 0) return [x, v];
  if (e.k === 'e') return d >= e.r ? [e.to, 0] : [mix(x, e.to, e.f(d / e.r)), 0];
  if (e.k === 'd') { const f = Math.exp(-d / e.r); return [e.to - (e.to - x) * f, (e.to - x) / e.r * f]; }
  if (d > 6 * e.r) return [e.to, 0];
  const w = 2 * Math.PI / e.r, a = x - e.to; if (e.d >= 1) { const b = v + w * a, f = Math.exp(-w * d); return [e.to + (a + b * d) * f, (b - w * (a + b * d)) * f]; }
  const z = e.d, o = w * Math.sqrt(1 - z * z), f = Math.exp(-z * w * d), c = Math.cos(o * d), s = Math.sin(o * d); return [e.to + f * (a * c + (v + z * w * a) / o * s), f * (v * c - (z * w * v + w * w * a) / o * s)];
}
