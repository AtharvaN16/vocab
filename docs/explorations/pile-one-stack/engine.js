/* Same springs, places and numbers as the app: PileTrack.swift, WordPile.swift, CardTrack.swift */
const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => x * x * (3 - 2 * x), win = (x, a, b) => cl((x - a) / (b - a)), smooth = (x, a, b) => sm(win(x, a, b)), OUT = x => 1 - (1 - x) ** 3;
class Track {
  constructor(x) { this.x0 = x; this.ev = []; }
  state(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } else if (e.push) v += e.push * (e.to - x); } return step(on, x, v, t); }
  at(t) { return this.ev.length ? this.state(t)[0] : this.x0; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); }
  go(t, to, r, push = 0, v) { if (v !== undefined) { const x = this.at(t); push = Math.abs(to - x) > .001 ? cl(v / (to - x), 0, 17) : 0; } this.add({ t, k: 's', to, r, push }); }
  tween(t, to, r) { this.add({ t, k: 'e', to, r }); }
  set(t, x) { this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
}
function step(e, x, v, t) {
  if (!e || e.k === 'x') return [x, 0]; const d = t - e.t; if (d <= 0) return [x, v];
  if (e.k === 'e') return [mix(x, e.to, OUT(cl(d / e.r))), 0];
  const w = 2 * Math.PI / e.r, a = x - e.to, b = v + w * a, f = Math.exp(-w * d), y = e.to + (a + b * d) * f; return Math.abs(y - e.to) < .00001 && d > e.r ? [e.to, 0] : [y, (b - w * (a + b * d)) * f];
}
const SMALL = 244 / 327, OW = 327, OH = 471, OX = 187.5, OY = 475.5, SIDE = 341, STEP = 351, N = 6;
const REST = [[146, 398.7, -3], [229, 546.8, 2.5], [146, 650.8, -2.5], [229, 772.8, 3], [146, 980.6, -3.5], [229, 1116.8, 2.5]].map(([x, y, l]) => ({ x, y, l })), REACH = 558.5, HEAD = REST.map(r => r.y - OH * SMALL / 2);
const follow = (n, s) => { const top = HEAD[n] - 219; return top - s < -24 || top - s > 300 ? cl(top - 110, 0, REACH) : s; };

class Phone {
  constructor(host, c, big = 0) { host.innerHTML = ''; this.c = c; this.C = CON[c]; this.easel = new Easel(host, big); this.reset(); }
  reset() { const T = x => new Track(x); this.past = [{ t: -1, open: -1, from: -1 }]; for (const k of ['s', 'pull', 'lift', 'over', 'at', 'ql', 'qx', 'qr', 'fo']) this[k] = T(0); this.fx = T(187); this.fy = T(420); this.pr = REST.map(() => T(0)); }
  was(t) { let w = this.past[0]; for (const x of this.past) if (x.t <= t) w = x; return w; }
  isOpen(t) { return this.was(t).open >= 0; }
  all() { return [this.s, this.pull, this.lift, this.over, this.at, this.ql, this.qx, this.qr, this.fx, this.fy, this.fo, ...this.pr]; }
  cut(t) { this.all().forEach(x => x.cut(t)); this.past = this.past.filter(w => w.t <= t); }
  note(t, w) { this.past = this.past.filter(x => x.t < t); this.past.push({ ...w, t }); }
  open(t, n) {
    const w = this.was(t), S = this.s.at(t); this.s.set(t, cl(S, 0, REACH)); this.pull.set(t, 0);
    if (w.from !== n && this.lift.at(t) > 0) for (const k of ['lift', 'over', 'ql', 'qx', 'qr']) this[k].set(t - 1e-4, 0);
    this.at.set(t, n); this.note(t, { open: n, from: n }); this.lift.go(t, 1, .38, 4); this.over.go(t, 1, .1, 4); this.ql.go(t, 1, .3); this.qx.go(t, 1, .3); this.qr.go(t + .08, 1, .34);
  }
  close(t, vy = 0) {
    const w = this.was(t); if (w.open < 0) return; this.note(t, { open: -1, from: w.open }); this.at.go(t, w.open, .32); this.lift.go(t, 0, .34, 4); this.over.go(t, 0, .2, 4); this.qr.go(t, 0, .24); this.ql.go(t, 0, .34, 4); this.qx.go(t + .1, 0, .3);
    const p = this.pull.at(t); this.pull.go(t, 0, .34, p > 1 ? cl(-vy / p, -12, 4) : 0);
  }
  turn(t, n, v) { n = cl(n, 0, N - 1); this.note(t, { open: n, from: n }); this.at.go(t, n, .32, 9, v); this.s.go(t, follow(n, this.s.at(t)), .5); }
  /* where a card lies in the pile */
  home(n, S) { const r = REST[n]; return { n, x: r.x, y: r.y - S, l: r.l, k: SMALL, o: 0, bl: 0, dim: 0, a: 1 }; }
  /* every card at one moment: the pile, what is in front of it, and the cards that must lie on the front card */
  pose(t) {
    const S = this.s.at(t), p = this.lift.at(t), pull = this.pull.at(t), at = this.at.at(t), w = this.was(t), sec = w.open >= 0 ? w.open : w.from, C = this.C, soft = smooth(p, 0, 1), live = p > (C.app ? .0005 : 0) && sec >= 0, lift = live ? p - .15 * cl(pull / 110) * (w.open >= 0 ? 1 : 0) : 0;
    const homes = REST.map((_, n) => this.home(n, S)), out = { pile: [], front: [], lids: [], a: 0, blur: 0, shade: false }; if (!live) { out.pile = homes; return out; }
    const go = (n, q, r, to) => { const h = homes[n]; return { ...h, ...to, x: mix(h.x, to.x, q), y: mix(h.y, to.y, r), l: h.l * (1 - r), k: mix(SMALL, to.k ?? 1, r), dim: (to.dim ?? 0) * r, o: r }; };
    const lead = k => ({ ...go(sec, lift, lift, { x: OX + k * (C.side || C.row ? SIDE : STEP), y: OY }), o: lift });
    const qr = this.qr.at(t), qs = n => (n < sec ? this.ql : this.qx).at(t);
    if (C.row) { out.front = homes.map((_, n) => { const qx = qs(n), k = cl(n - at, -2, 2), P = n === sec ? lead(n - at) : go(n, qx, qr, { x: OX + k * SIDE, y: OY }); P.dim = .3 * cl(Math.abs(n - at)) * (n === sec ? lift : qr); if (n === sec) P.y += pull; return P; }); return out; }
    const veil = P => ({ ...P, bl: 7 * soft, dim: .45 * soft }), gone = homes.map(() => 0);
    for (let n = 0; n < N; n++) {
      const k = n - at, far = Math.abs(k);
      if (C.side) {
        if (n === sec) { const P = lead(k); P.dim = .3 * cl(far) * lift; P.y += pull; out.front.push(P); gone[n] = 1; continue; }
        if (far > 1.98) continue; const P = go(n, qs(n), qr, { x: OX + k * SIDE, y: OY }); P.dim = .3 * cl(far) * qr; out.front.push(P); gone[n] = 1 - win(far, 1, 2);
      } else {
        if (far >= .995 || !(n === sec || p > .3)) continue; let P = { ...homes[n], x: OX + k * STEP, y: OY + pull, l: 0, k: 1 - .04 * far, o: 1 }; P.a = 1 - smooth(far, .6, 1); P.bl = 6 * win(far, .25, 1);
        if (n === sec) { const h = homes[n]; P = { ...P, x: mix(h.x, P.x, lift), y: mix(h.y, OY, lift) + pull, l: h.l * (1 - lift), k: P.k * mix(SMALL, 1, lift), o: lift }; } else P.a *= Math.min(1, p); out.front.push(P); gone[n] = 1 - Math.min(1, far);
      }
    }
    homes.forEach((h, n) => { if (gone[n] < 1) out.pile.push({ ...veil(h), a: 1 - gone[n] }); });
    const top = C.side ? Math.max(...out.front.filter(P => P.a > .5).map(P => P.n)) : sec, over = C.app ? smooth(p, 0, .24) : this.over.at(t); out.a = 1 - over; out.shade = !C.app; out.blur = C.app ? 0 : 7 * soft; if (out.a > .002) out.lids = homes.filter(h => h.n > top); return out;
  }
  draw(t, calm) { const E = this.easel; E.clean(); if (calm) this.calm(t); else E.scene(this.pose(t), this.pr.map(x => x.at(t))); E.edges(this.fx.at(t), this.fy.at(t), cl(this.fo.at(t))); }
  calm(t) { const E = this.easel, w = this.was(t), e = win(t - w.t, 0, .2), p = w.t < 0 ? 0 : w.open >= 0 ? (w.from === w.open && this.past.filter(x => x.t < w.t).at(-1)?.open >= 0 ? 1 : e) : 1 - e, n = w.open >= 0 ? w.open : w.from, S = this.s.at(t); E.scene({ pile: REST.map((_, i) => ({ ...this.home(i, S), dim: p })), front: n < 0 || p < .004 ? [] : [{ n, x: OX, y: OY + this.pull.at(t), l: 0, k: 1, o: 1, bl: 0, dim: 0, a: p }], lids: [], a: 0 }, REST.map(() => 0)); }
  hit(t, x, y) { const P = this.pose(t), all = [...P.pile, ...P.front]; return all.reverse().find(o => { const a = -o.l * Math.PI / 180, X = x - o.x, Y = y - o.y; return Math.abs(X * Math.cos(a) - Y * Math.sin(a)) < OW * o.k / 2 && Math.abs(X * Math.sin(a) + Y * Math.cos(a)) < OH * o.k / 2; })?.n ?? -1; }
  touch(t, x, y, up = .05) { this.fx.set(t - .14, x); this.fy.set(t - .14, y); this.fo.tween(t - .14, 1, .12); this.fo.tween(t + up, 0, .18); }
  tap(t, n) { this.touch(t, REST[n].x, HEAD[n] + 46 - this.s.at(t)); this.pr[n].tween(t - .06, 1, .12); this.pr[n].tween(t + .04, 0, .25); this.open(t, n); }
  swipe(t, n) { const d = .2, m = 14, from = this.was(t).open; this.touch(t, 300, 560, d); for (let i = 1; i <= m; i++) { const u = 190 * (i / m) ** 1.5; this.fx.set(t + d * i / m, 300 - u); this.at.set(t + d * i / m, from + u / STEP); } this.turn(t + d + .001, n, 3.6); }
  drop(t) { const d = .24, m = 18; this.touch(t, 187, 330, d); for (let i = 1; i <= m; i++) { const y = 135 * (i / m) ** 1.4; this.fy.set(t + d * i / m, 330 + y); this.pull.set(t + d * i / m, y); } this.close(t + d + .001, 500); }
  scene() { this.reset(); this.tap(.7, 1); this.swipe(2.2, 2); this.drop(3.6); this.tap(5.2, 3); this.touch(6.6, 42, 74); this.close(6.6); this.len = 8; return [[.7, 'Tap a card'], [2.2, 'Swipe to the next card'], [3.6, 'Pull down'], [5.2, 'Tap Synonyms'], [6.6, 'Tap ✕']]; }
}
