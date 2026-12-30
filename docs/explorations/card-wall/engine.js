const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => x * x * (3 - 2 * x), win = (x, a, b) => cl((x - a) / (b - a));
const LIN = x => cl(x), SWEEP = x => Math.pow(cl(x), 1.5);

/* One value over time. Any moment can be rebuilt, so the timeline runs both ways and a new touch starts from where things are. */
class Track {
  constructor(x = 0) { this.x0 = x; this.ev = []; }
  state(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } else if (e.v) v = e.v; } return step(on, x, v, t); }
  at(t) { return this.ev.length ? this.state(t)[0] : this.x0; }
  goal(t) { let g = this.x0; for (const e of this.ev) { if (e.t > t) break; g = e.k === 'x' ? e.x : e.to; } return g; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); }
  go(t, to, r, v = 0) { this.add({ t, k: 's', to, r, v }); }
  tween(t, to, r, f) { this.add({ t, k: 'e', to, r, f }); }
  set(t, x) { this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
}
/* springs never bounce here: response r in seconds, damping 1 */
function step(e, x, v, t) {
  if (!e || e.k === 'x') return [x, 0]; const d = t - e.t; if (d <= 0) return [x, v];
  if (e.k === 'e') { const f = u => mix(x, e.to, e.f(cl(u / e.r))), h = .002; return [f(d), d >= e.r ? 0 : (f(d + h) - f(d)) / h]; }
  const w = 2 * Math.PI / e.r, a = x - e.to, b = v + w * a, f = Math.exp(-w * d); return [e.to + (a + b * d) * f, (b - w * (a + b * d)) * f];
}

const OPEN = .34, SHUT = .30, PUSH = 3.2, LINE = 110, FLICK = 500;
const FULL = { cx: 187.5, cy: 406, s: 1, l: 0, x0: 0, y0: 0, x1: 375, y1: 812, r: 46, g: 25 };
const DECK = { cx: 187.5, cy: 403, s: 1, l: 0, x0: 2, y0: 86, x1: 329, y1: 544, r: 28, g: 33 };
const el = (cls, html = '', tag = 'div') => { const e = document.createElement(tag); e.className = cls; e.innerHTML = html; return e; };
const put = (e, k, v) => { if (e['_' + k] !== v) { e['_' + k] = v; e.style[k] = v; } };

/* One phone. Every card is one page, seen through a window: small on the wall, the whole screen when it is open. */
class Phone {
  constructor(host, flow) {
    this.F = flow; this.scr = el('scr'); host.replaceChildren(this.scr);
    this.wall = el('wall', flow.wall()); this.veil = el('veil'); this.cards = el('cards');
    this.over = el('over', flow.over?.() ?? ''); this.dot = el('finger');
    this.scr.append(this.wall, this.cards, this.over, el('status'), this.dot);
    this.roll = this.wall.querySelector('.roll'); this.edges = el('edges', flow.edges?.() ?? ''); this.cards.append(this.edges, this.veil);
    this.C = flow.cards.map(c => {
      const box = el('c'), sh = el('sh'), face = el('f', `<div class="w">${c.word}</div><div class="d">${c.def}</div><div class="foot" style="top:${flow.foot ?? 432}px">${c.more ?? ''}</div>${flow.act ? '<div class="cap white go">Add</div>' : ''}${flow.bare ? '' : '<div class="key x"><i class="g" style="--m:var(--i-x)"></i></div>'}`), tick = el('tick', '<i class="g" style="--m:var(--i-check)"></i>');
      box.append(sh, face, tick); this.cards.append(box); return { c, box, sh, face, tick, x: face.querySelector('.key.x'), w: face.firstChild, d: face.children[1] };
    });
    this.homes = flow.homes(this); this.to = flow.open ?? FULL; this.most = flow.most ?? 0; this.reset();
  }
  reset() {
    const T = x => new Track(x); this.t = this.C.map(() => ({ p: T(), dx: T(), dy: T(), gx: T(187), gy: T(300), z: T(), pr: T(), seen: T(), key: T() })); this.s = T(); this.fx = T(187); this.fy = T(420); this.fo = T(); this.top = 0; this.lead = T(-1);
  }
  all() { return [this.s, this.fx, this.fy, this.fo, this.lead, ...this.t.flatMap(o => Object.values(o))]; }
  cut(t) { this.all().forEach(x => x.cut(t)); }

  /* ---- what a touch does; the script and the reader use the same calls ---- */
  open(t, i) {
    const T = this.t[i]; if (T.p.at(t) < .002) { T.dx.set(t, 0); T.dy.set(t, 0); } else { T.dx.go(t, 0, OPEN); T.dy.go(t, 0, OPEN); }
    T.z.set(t, 100 + ++this.top); this.lead.set(t, i); T.pr.go(t, 0, .2); T.p.go(t, 1, OPEN, PUSH);
  }
  shut(t, i, vx = 0, vy = 0) {
    const T = this.t[i], x = T.dx.at(t), y = T.dy.at(t); T.p.go(t, 0, SHUT, -PUSH); T.dx.go(t, x + vx * .05, SHUT, vx); T.dy.go(t, y + vy * .05, SHUT, vy); T.seen.set(t, 1); this.lead.set(t, -1);
  }
  grab(t, i, x, y) {
    const T = this.t[i], p = T.p.at(t), d = T.dy.at(t), h = T.dx.at(t); T.p.set(t, p); T.dx.set(t, h); T.dy.set(t, d); if (Math.abs(d) < .5) { T.gx.set(t, x); T.gy.set(t, y); } return { i, p: Math.max(.25, p), x, y, h, d };
  }
  pull(t, g, x, y) { const T = this.t[g.i], d = g.d + (y - g.y) / g.p; T.dx.set(t, g.h + (x - g.x) / g.p * cl((d + 30) / 60)); T.dy.set(t, d < 0 ? d * .15 : d); }
  drop(t, g, vx, vy) {
    const T = this.t[g.i], d = T.dy.at(t); if (vy > -200 && (d > LINE || (vy > FLICK && d > 16))) return this.shut(t, g.i, vx, vy), true;
    T.p.go(t, 1, OPEN); T.dx.go(t, 0, OPEN, vx); T.dy.go(t, 0, OPEN, vy); return false;
  }
  lit(t) { const i = this.lead.at(t); return i >= 0 ? i : -1; }

  /* ---- the script ---- */
  tapAt(t, x, y) { this.fx.set(t - .1, x); this.fy.set(t - .1, y); this.fo.go(t - .1, 1, .12); this.fo.go(t + .02, 0, .2); }
  demoTap(t, i) { const h = this.homes[i]; this.tapAt(t, h.cx + 14, h.cy + 10); this.t[i].pr.go(t - .1, 1, .14); this.open(t, i); }
  demoPull(t, i, [x, y], [x2, y2], r) {
    const T = this.t[i]; this.fx.set(t - .12, x); this.fy.set(t - .12, y); this.fo.go(t - .12, 1, .14); this.grab(t, i, x, y);
    this.fx.tween(t, x2, r, SWEEP); this.fy.tween(t, y2, r, SWEEP); T.dx.tween(t, x2 - x, r, SWEEP); T.dy.tween(t, y2 - y, r, SWEEP);
    const e = t + r, [, vx] = T.dx.state(e - .001), [, vy] = T.dy.state(e - .001); this.drop(e, { i }, vx, vy); this.fo.go(e, 0, .2);
  }

  /* ---- drawing ---- */
  home(i, t) { const h = this.homes[i]; return this.most ? { ...h, cy: h.cy - this.s.at(t) } : h; }
  pose(i, t) {
    const T = this.t[i], p = T.p.at(t), H = this.home(i, t), O = this.to, pr = T.pr.at(t); if (p < .0005) return [{ ...H, s: H.s * (1 - .03 * pr) }, 0];
    const dx = T.dx.at(t), dy = T.dy.at(t), q = 1 - Math.exp(-Math.max(0, dy) / 260), k = 1 - .42 * q, gx = T.gx.at(t), gy = T.gy.at(t), P = { ...O };
    if (dy || dx) { P.s = O.s * k; P.y1 = mix(O.y1, O.y1 - 150, q); P.r = mix(O.r, 34, cl(q * 3)); P.g = mix(O.g, H.g, q); P.l = H.l * .4 * q;
      /* the point that was touched stays under the finger */
      P.cx = gx + dx + (O.cx - gx) * k; P.cy = gy + dy + (O.cy - gy) * k - (O.y1 - P.y1) / 2 * P.s; }
    const R = {}; for (const n in P) R[n] = mix(H[n], P[n], p); R.r = mix(H.r / H.s, P.r, p); R.r0 = 1; R.s *= 1 - .03 * pr * (1 - cl(p)); return [R, p];
  }
  draw(t, calm) {
    const all = this.C.map((_, i) => this.pose(i, t)), deep = Math.max(...all.map(x => x[1])); this.C.forEach((C, i) => {
      const T = this.t[i]; let [R, p] = all[i], a = this.F.leave && p < .001 ? 1 - sm(win(deep, 0, .7)) : 1; if (calm && p > .0005) { a = Math.abs(2 * cl(p) - 1); R = p > .5 ? { ...this.to, r0: 1 } : this.home(i, t); }
      const r = R.r0 ? R.r : R.r / R.s, mx = (R.x0 + R.x1) / 2, my = (R.y0 + R.y1) / 2, f = n => +n.toFixed(3);
      put(C.box, 'transform', `translate(${f(R.cx)}px,${f(R.cy)}px) rotate(${f(R.l)}deg) scale(${f(R.s)}) translate(${f(-mx)}px,${f(-my)}px)`); put(C.box, 'zIndex', p > .001 ? String(T.z.at(t)) : '0'); put(C.box, 'opacity', String(f(a)));
      put(C.face, 'clipPath', `inset(${f(R.y0)}px ${f(375 - R.x1)}px ${f(812 - R.y1)}px ${f(R.x0)}px round ${f(r)}px)`); put(C.face, 'background', `rgb(${Math.round(R.g)},${Math.round(R.g)},${Math.round(R.g)})`);
      for (const [n, v] of [['left', R.x0], ['top', R.y0], ['width', R.x1 - R.x0], ['height', R.y1 - R.y0], ['borderRadius', r]]) put(C.sh, n, f(v) + 'px'); put(C.sh, 'opacity', String(f(mix(this.F.shade ?? .4, 1, cl(p * 4)))));
      if (C.x) put(C.x, 'opacity', String(f(sm(win(p, .72, 1)) * cl(1 - T.dy.at(t) / 70))));
      const seen = this.F.fades ? T.seen.at(t) * (1 - cl(p * 2)) : 0; put(C.w, 'opacity', String(f(1 - .5 * seen))); put(C.d, 'opacity', String(f(1 - .5 * seen)));
      const ok = this.F.ticks ? T.key.at(t) * (1 - cl(p * 3)) : 0; put(C.tick, 'opacity', String(f(ok))); if (ok) put(C.tick, 'transform', `translate(${f(R.x1 - 62)}px,${f(R.y1 - 62)}px)`);
      if (this.F.ticks) { const b = C.face.querySelector('.go'); if (b) { const on = T.key.at(t) > .5; if (b._on !== on) { b._on = on; b.innerHTML = on ? '<i class="g" style="--m:var(--i-check)"></i>Added' : 'Add'; } } }
    });
    const p = cl(deep); this.F.dress?.(this, p, t); put(this.veil, 'opacity', String((.45 * p).toFixed(3))); if (this.most) { const y = `translateY(${(-this.s.at(t)).toFixed(2)}px)`; this.roll && put(this.roll, 'transform', y); }
    put(this.dot, 'opacity', String(cl(this.fo.at(t)).toFixed(3))); put(this.dot, 'transform', `translate(${this.fx.at(t).toFixed(1)}px,${this.fy.at(t).toFixed(1)}px)`);
  }
  hit(x, y, t) { for (let i = this.C.length - 1; i >= 0; i--) { const h = this.home(i, t), a = -h.l * Math.PI / 180, u = x - h.cx, v = y - h.cy; if (Math.abs(u * Math.cos(a) - v * Math.sin(a)) <= (h.x1 - h.x0) * h.s / 2 && Math.abs(u * Math.sin(a) + v * Math.cos(a)) <= (h.y1 - h.y0) * h.s / 2) return i; } return -1; }
  /* the card that is on its way, under the finger */
  flying(x, y, t) { let best = -1, z = 0; this.t.forEach((T, i) => { const [R, p] = this.pose(i, t); if (p < .02) return; const w = (R.x1 - R.x0) * R.s / 2, h = (R.y1 - R.y0) * R.s / 2, k = T.z.at(t); if (Math.abs(x - R.cx) < w && Math.abs(y - R.cy) < h && k > z) { best = i; z = k; } }); return best; }
}
