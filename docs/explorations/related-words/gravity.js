/* ---------- 5 Gravity: synonyms fall, antonyms rise ---------- */
/* A small box solver after Box2D Lite: separating axes, clipped contacts, impulses that start from the last step. */
const TH = 54, corners = b => { const c = Math.cos(b.a), s = Math.sin(b.a); return [[-b.hw, -b.hh], [b.hw, -b.hh], [b.hw, b.hh], [-b.hw, b.hh]].map(([x, y]) => [b.x + c * x - s * y, b.y + s * x + c * y]); };
function touch(A, B) {
  if (Math.hypot(A.x - B.x, A.y - B.y) > Math.hypot(A.hw, A.hh) + Math.hypot(B.hw, B.hh)) return [];
  const axes = b => { const c = Math.cos(b.a), s = Math.sin(b.a); return [[c, s], [-s, c]]; }, reach = (b, n) => { const [u, v] = axes(b); return b.hw * Math.abs(u[0] * n[0] + u[1] * n[1]) + b.hh * Math.abs(v[0] * n[0] + v[1] * n[1]); };
  let best = null; const dx = B.x - A.x, dy = B.y - A.y; [[A, 0], [A, 1], [B, 0], [B, 1]].forEach(([b, k], q) => { const n = axes(b)[k], d = dx * n[0] + dy * n[1], o = reach(A, n) + reach(B, n) - Math.abs(d); if (best === null || (best.o > 0 && (o <= 0 || o < best.o * .95 - .05))) best = { o, n: d < 0 ? [-n[0], -n[1]] : n, ref: b, k, q }; });
  if (best.o <= 0) return [];
  const flip = best.ref === B, r = best.ref, i = flip ? A : B, n = flip ? [-best.n[0], -best.n[1]] : best.n, c = corners(i); let pick = 0, low = 1e9; for (let e = 0; e < 4; e++) { const p = c[e], u = c[(e + 1) % 4], m = [u[1] - p[1], p[0] - u[0]], l = Math.hypot(...m), d = (m[0] * n[0] + m[1] * n[1]) / l; if (d < low) { low = d; pick = e; } }
  let seg = [[...c[pick], pick * 2], [...c[(pick + 1) % 4], pick * 2 + 1]]; const t = [-n[1], n[0]], half = best.k ? r.hw : r.hh, side = r.x * t[0] + r.y * t[1];
  for (const [s, lim] of [[1, side + half], [-1, -side + half]]) { const f = seg.map(p => s * (p[0] * t[0] + p[1] * t[1]) - lim), out = seg.filter((_, j) => f[j] <= 0); if (f[0] * f[1] < 0) { const u = f[0] / (f[0] - f[1]); out.push([mix(seg[0][0], seg[1][0], u), mix(seg[0][1], seg[1][1], u), 8 + (s > 0 ? 0 : 1)]); } seg = out; if (seg.length < 2) return []; }
  const face = r.x * n[0] + r.y * n[1] + (best.k ? r.hh : r.hw); return seg.map(p => ({ x: p[0], y: p[1], sep: p[0] * n[0] + p[1] * n[1] - face, id: best.q * 16 + p[2] })).filter(p => p.sep <= 0).map(p => ({ ...p, n: best.n }));
}
CONCEPTS.fall = {
  name: 'Gravity', shared: true, flight: .5, line: 'The words have weight. Synonyms fall and stack up. Antonyms rise and hang from the top. The swipe between them switches gravity off in the middle.',
  tryIt: ['Pick up a word and throw it', 'Swipe sideways and stop half way: the words float', 'Hold a word to add it: it lands with weight'], cost: ['Slower to read than a list, and the order changes each time.', 'Playful. It may be too playful for this page.'],
  PULL: 2500, IN: 10,
  init(S) { const list = (l, up) => l.map(([w, , on], i) => { const hw = (32 + tw(w, 20, -.2) + (on ? 0 : 23)) / 2, hh = TH / 2, m = hw * hh / 1500; return { w, up, x: i % 2 ? CW - 26 - hw : 26 + hw, y: 0, a: 0, vx: 0, vy: 0, va: 0, hw, hh, m, I: m * (hw * hw + hh * hh) / 3, out: true, calm: 0, i }; }); S.c = { b: [...list(W().syn, 0), ...list(W().ant, 1)], ws: {}, g: 0 }; },
  drop(b, S) { const way = b.up ? 1 : -1; b.y = (b.up ? CH : 0) + way * (60 + b.i * 78); b.x = b.i % 2 ? CW - 24 - b.hw - (b.i * 13) % 20 : 24 + b.hw + (b.i * 17) % 24; b.a = (b.i % 2 ? -1 : 1) * (.1 + (b.i * 7 % 5) * .035); b.vx = b.va = 0; b.vy = 0; b.out = false; b.calm = 0; },
  flat(S) { const o = {}; [1, 2].forEach(i => { let x = 24, y = 36; for (const [w] of listOf(i)) { const b = S.c.b.find(b => b.w === w); if (x > 24 && x + 2 * b.hw > 309) { x = 24; y += 62; } o[w] = [x + b.hw, y + 27]; x += 2 * b.hw + 8; } }); return o; },
  hit(S, x, y) { const i = here(); if (calm()) { const o = this.flat(S); return S.c.b.find(b => b.up === +(i === 2) && Math.abs(x - o[b.w][0]) < b.hw && Math.abs(y - o[b.w][1]) < 27)?.w ?? null; } for (const b of S.c.b) { if (b.out || b.up !== +(i === 2)) continue; const c = Math.cos(b.a), s = Math.sin(b.a), dx = x - b.x, dy = y - b.y; if (Math.abs(c * dx + s * dy) < b.hw + 3 && Math.abs(-s * dx + c * dy) < b.hh + 3) return b.w; } return null; },
  where(w) { return S => { if (calm()) { const [x, y] = this.flat(S)[w]; return [P + x, CY + y]; } const b = S.c.b.find(b => b.w === w); return [P + b.x + 14, CY + b.y]; }; },
  claim(S, p) { return !!p.w && !calm(); }, grab(S, p) { const b = S.c.b.find(b => b.w === p.w), c = Math.cos(b.a), s = Math.sin(b.a), dx = p.x0 - P - b.x, dy = p.y0 - CY - b.y; p.gx = c * dx + s * dy; p.gy = -s * dx + c * dy; this.wake(S); }, drag() {}, end(S) { this.wake(S); },
  wake(S) { for (const b of S.c.b) b.calm = 0; }, tap(S, w) { if (w && !S.hold[w].saved.to) lookUp(w); },
  added(S, w) { const me = S.c.b.find(b => b.w === w), way = me.up ? -1 : 1; for (const b of S.c.b) if (b.up === me.up && !b.out) { b.calm = 0; if (b !== me) { b.vy -= way * 230; b.va += (b.x < me.x ? -1 : 1) * .5; } } me.vy += way * 900; me.m *= 2.2; me.I *= 2.2; },
  step(S) {
    const c = S.c, bs = c.b, on = [1, 2].map(i => S.on[i].x > .5 || (rel(S.a) && rel(other()))); if (calm()) return;
    const arrived = S.on[1].x + S.on[2].x > .62, g = 1 - 2 * S.q, tilt = S.tilt.x * Math.PI / 180, gx = this.PULL * Math.sin(-tilt) * 1.6 * -1, gy = this.PULL * (Math.abs(g) < .12 ? 0 : (g - Math.sign(g) * .12) / .88);
    if (Math.abs(gy - c.g) > 5 || Math.abs(S.tilt.v) > .5) this.wake(S); c.g = gy;
    const live = [];
    for (const b of bs) {
      if (b.out) { if (arrived && (b.up ? S.q > .56 : S.q < .44)) this.drop(b, S); else continue; }
      if (b.up ? b.y > CH + 90 && gy > 0 : b.y < -90 && gy < 0) { if (Math.abs(b.y) > 900 || (b.up ? S.q < .4 : S.q > .6)) { b.out = true; continue; } }
      live.push(b); if (b.calm > .3) { b.vx = b.vy = b.va = 0; continue; }
      const near = 1 - cl(Math.abs(g) * 2.4), dir = b.up ? Math.min(gy, 0) || gy : gy; b.vy += dir * H; b.vx += gx * H; const air = Math.exp(-H * mix(.15, 1.2, near)); b.vx *= air; b.vy *= air;
      let a = b.a % (2 * Math.PI); if (a > Math.PI) a -= 2 * Math.PI; if (a < -Math.PI) a += 2 * Math.PI; b.va += (-a * mix(420, 5, near) - b.va * mix(16, .8, near)) * H; if (near > .4) { b.vx += Math.sin(b.i * 2.1 + S.n * H * 1.3) * 26 * H; b.vy += Math.cos(b.i * 1.7 + S.n * H * 1.1) * 26 * H; b.va += Math.sin(b.i + S.n * H) * .5 * H; }
    }
    const p = S.ptr; let held = null; if (p?.mine) { held = bs.find(b => b.w === p.w); const co = Math.cos(held.a), si = Math.sin(held.a), rx = co * p.gx - si * p.gy, ry = si * p.gx + co * p.gy, dx = p.x - P - held.x - rx, dy = p.y - CY - held.y - ry, k = 1500, d = 62, fx = dx * k - (held.vx - held.va * ry) * d, fy = dy * k - (held.vy + held.va * rx) * d; held.vx += fx * H; held.vy += fy * H - c.g * H; held.va += (rx * fy - ry * fx) * held.m / held.I * H * .35; held.va *= Math.exp(-H * 6); held.calm = 0; }
    const cs = [], ws = {};
    const add = (A, B, k, q) => { const rA = [k.x - A.x, k.y - A.y], rB = B ? [k.x - B.x, k.y - B.y] : null, n = k.n, t = [n[1], -n[0]], cr = (r, u) => r[0] * u[1] - r[1] * u[0], im = b => b.calm > .3 ? 0 : 1 / b.m, iI = b => b.calm > .3 ? 0 : 1 / b.I, mass = u => 1 / Math.max(1e-6, im(A) + iI(A) * cr(rA, u) ** 2 + (B ? im(B) + iI(B) * cr(rB, u) ** 2 : 0)), old = c.ws[q] || [0, 0]; const o = { A, B, rA, rB, n, t, mn: mass(n), mt: mass(t), bias: Math.min(260, 42 * Math.max(0, -k.sep - .4)), pn: old[0], pt: old[1], q, imA: im(A), iA: iI(A), imB: B ? im(B) : 0, iB: B ? iI(B) : 0 }; push(o, n, o.pn); push(o, t, o.pt); cs.push(o); };
    const push = (o, u, j) => { const { A, B, rA, rB } = o; A.vx -= u[0] * j * o.imA; A.vy -= u[1] * j * o.imA; A.va -= (rA[0] * u[1] - rA[1] * u[0]) * j * o.iA; if (B) { B.vx += u[0] * j * o.imB; B.vy += u[1] * j * o.imB; B.va += (rB[0] * u[1] - rB[1] * u[0]) * j * o.iB; } };
    const speed = (o, u) => { const { A, B, rA, rB } = o; return ((B ? B.vx - B.va * rB[1] : 0) - A.vx + A.va * rA[1]) * u[0] + ((B ? B.vy + B.va * rB[0] : 0) - A.vy - A.va * rA[0]) * u[1]; };
    const I = this.IN; live.forEach((b, i) => { corners(b).forEach(([x, y], k) => { const w = (sep, n, q) => { if (sep < 0) add(b, null, { x, y, n, sep }, b.w + q + k); }; w(x - I, [-1, 0], 'l'); w(CW - I - x, [1, 0], 'r'); if (!b.up && y < CH + 60) w(CH - I - y, [0, 1], 'f'); if (b.up && y > -60) w(y - I, [0, -1], 'c'); }); for (let j = i + 1; j < live.length; j++) { const o = live[j]; if (o.up !== b.up || (b.calm > .3 && o.calm > .3)) continue; const hits = touch(b, o); if (hits.length && (b.calm > .3) !== (o.calm > .3)) { const m = b.calm > .3 ? o : b, z = m === b ? o : b; if (Math.hypot(m.vx, m.vy) > 60) z.calm = 0; } hits.forEach(k => add(b, o, k, b.w + o.w + k.id)); } });
    for (let it = 0; it < 12; it++) for (const o of cs) { let j = o.mn * (o.bias - speed(o, o.n)); const pn = Math.max(0, o.pn + j); j = pn - o.pn; o.pn = pn; push(o, o.n, j); let f = -o.mt * speed(o, o.t); const lim = .38 * o.pn, pt = cl(o.pt + f, -lim, lim); f = pt - o.pt; o.pt = pt; push(o, o.t, f); }
    for (const o of cs) ws[o.q] = [o.pn, o.pt]; c.ws = ws;
    for (const b of live) { if (b.calm > .3) continue; const v = Math.hypot(b.vx, b.vy); b.va = cl(b.va, -9, 9); if (v > 3200) { b.vx *= 3200 / v; b.vy *= 3200 / v; } b.x += b.vx * H; b.y += b.vy * H; b.a += b.va * H; b.calm = v < 9 && Math.abs(b.va) < .09 && b !== held && Math.abs(gy) > 200 ? b.calm + H : 0; }
  },
  make(c, slots) { const f = el('face'); slots[1].append(f); c.t = [...W().syn, ...W().ant].map(([w]) => { const t = mk(w, 20, -.2); t.e.style.borderRadius = '18px'; f.append(t.e); return t; }); },
  draw(c, S) {
    const flat = calm() ? this.flat(S) : null;
    c.t.forEach((t, i) => { const b = S.c.b[i], u = 1 - cl(S.hold[t.w].saved.x), wd = b.hw * 2, own = [...W().syn, ...W().ant][i][2]; if (flat) { const [x, y] = flat[t.w]; t.e.style.transform = `translate(${x - b.hw}px,${y - 27}px)`; fade(t.e, b.up ? win(S.q, .5, 1) : 1 - win(S.q, 0, .5)); } else { t.e.style.display = b.out ? 'none' : ''; const held = S.ptr?.mine && S.ptr.w === t.w; t.e.style.transform = `translate(${(b.x - b.hw).toFixed(2)}px,${(b.y - b.hh).toFixed(2)}px) rotate(${b.a.toFixed(4)}rad) scale(${pressOf(t.w)})`; t.e.style.zIndex = held ? 5 : 1; t.e.style.background = held ? '#3c3c3c' : ''; }
      t.e.style.width = wd + 'px'; t.e.style.height = TH + 'px'; ink(t, { width: wd, x: own ? 16 : 16 + 11.5 + 11.5 * u, y: 15, plusX: 23, plusY: 27, plusSize: 1.1, dim: 150 }); });
  },
  demo() { arrive(.6); const s = W().syn.map(x => x[0]); mark(3, 'Throw'); path(3, this.where(s.at(-1)), [[.4, -30, -90], [.25, -150, -120], [.16, -20, -60]]); mark(4.9, 'Hold'); press(4.9, this.where(s[2]), 1.15); mark(6.7, 'Tilt'); if (!calm()) { ev(6.7, 'tilt', { to: 13 }); ev(7.6, 'tilt', { to: -11 }); ev(8.4, 'tilt', { to: 0 }); } mark(9.6, 'Slow swipe'); path(9.6, pt(310, CY + 40), [[.7, -178, 0], [1.3, -184, 0], [.5, -290, 0]]); mark(14.6, 'Synonyms'); swipe(14.6, pt(80, CY + 330), 200, 0, .16); return 17.4; },
};
