/* The app's four section marks as one body: three pieces of 160 points each, so any mark can turn into any other. Same 48 pt box and the same colours as SectionMotif.swift. */
const SHAPES = (() => {
  const N = 160, lift = (h, a) => hex(h).map(x => x + (255 - x) * a), W = [255, 255, 255];
  const even = (pts, from) => { const P = [...pts, pts[0]], L = [0]; for (let i = 1; i < P.length; i++) L.push(L[i - 1] + Math.hypot(P[i][0] - P[i - 1][0], P[i][1] - P[i - 1][1])); const all = L.at(-1), out = []; for (let k = 0, j = 1; k < N; k++) { const d = all * k / N; while (L[j] < d) j++; const u = (d - L[j - 1]) / (L[j] - L[j - 1] || 1); out.push([mix(P[j - 1][0], P[j][0], u), mix(P[j - 1][1], P[j][1], u)]); } pts.forEach((p, i) => { const l = pts.at(i - 1), r = pts[(i + 1) % pts.length], t = Math.abs(Math.sin(Math.atan2(p[1] - l[1], p[0] - l[0]) - Math.atan2(r[1] - p[1], r[0] - p[0]))); if (t < .4) return; let j = 0, m = 1e9; out.forEach((o, n) => { const d = Math.hypot(o[0] - p[0], o[1] - p[1]); if (d < m) { m = d; j = n; } }); out[j] = [...p]; }); let b = 0, best = 1e9; out.forEach((p, i) => { const d = Math.hypot(p[0] - from[0], p[1] - from[1]); if (d < best) { best = d; b = i; } }); return out.map((_, i) => out[(i + b) % N]); };
  const star = [...Array(16)].map((_, k) => { const a = Math.PI * k / 8 - Math.PI / 2, r = k % 2 ? 13.5 : 21; return [24 + Math.cos(a) * r, 24 + Math.sin(a) * r]; });
  const arc = (cx, cy, r, a, b, n = 24) => [...Array(n + 1)].map((_, i) => { const t = mix(a, b, i / n); return [cx + Math.cos(t) * r, cy + Math.sin(t) * r]; });
  const wave = y => { const h = 3.3, q = h * Math.SQRT2, D = Math.PI / 4, P = [0, 1, 2, 3, 4].map(k => [8 + 8 * k, k % 2 ? y - 8 : y]); return [...arc(...P[0], h, D, 5 * D), ...arc(...P[1], h, -3 * D, -D), [P[2][0], P[2][1] - q], ...arc(...P[3], h, -3 * D, -D), ...arc(...P[4], h, -D, 3 * D), [P[3][0], P[3][1] + q], ...arc(...P[2], h, D, 3 * D), [P[1][0], P[1][1] + q]]; };
  const half = left => left ? arc(22.5, 24, 15, Math.PI / 2, 1.5 * Math.PI, 60) : arc(25.5, 24, 15, -Math.PI / 2, Math.PI / 2, 60);
  const drop = (x, y) => [[x, y + 7.875], [x - 9.5, y - 7.875], [x + 9.5, y - 7.875]];
  const tone = (a, m, b) => ({ deep: [lift(a, .15), lift(b, .25)], middle: [lift(a, .15), lift(m, .12)], light: [W, lift(a, .15)] });
  const B = tone('#A9C6FF', '#6F8DF5', '#3A4ED2'), G = tone('#BDEED2', '#6CC99D', '#2A9068'), R = tone('#FFC2C6', '#EE5A66', '#B71C33'), C = tone('#FFD6C2', '#E2906A', '#B0582F');
  const s = even(star, [24, 3]), hi = [24, 0], w1 = even(wave(20.5), [24, 14]), w2 = even(wave(35.5), [24, 29]), h2 = even(half(false), [25.5, 9]);
  return {
    def: { p: [s, s, s], c: [B.deep, B.deep, B.deep], o: [[24, 24, 14], [24, 24, 14], [24, 24, 14]] }, syn: { p: [w1, w2, w2], c: [G.deep, G.middle, G.middle], o: [[24, 15, 9.6], [24, 33, 9.6], [24, 33, 9.6]] },
    ant: { p: [even(half(true), [22.5, 9]), h2, h2], c: [R.deep, R.light, R.light], o: [[14.5, 24, 10.4], [33.5, 24, 10.4], [33.5, 24, 10.4]] },
    org: { p: [even(drop(13.5, 32.875), [13.5, 24]), even(drop(24, 15.125), [24, 7]), even(drop(34.5, 32.875), [34.5, 25])], c: [C.middle, C.deep, C.middle], o: [[13.5, 31, 7], [24, 13.5, 7], [34.5, 31, 7]] },
  };
})();
const BIG = Object.fromEntries(Object.entries(SHAPES).map(([k, m]) => [k, `"data:image/svg+xml,${encodeURIComponent(`<svg xmlns="http://www.w3.org/2000/svg" viewBox="3 3 42 42">${m.p.map(p => `<path d="M${p.map(q => q.map(x => x.toFixed(2)).join(' ')).join('L')}Z"/>`).join('')}</svg>`)}"`]));
const GRAIN = new Image(); GRAIN.src = IMG.grain;

/* mixes two colours around the colour wheel, so green turns into red through gold and never through grey */
const wheel = (() => { const to = ([r, g, b]) => { r /= 255; g /= 255; b /= 255; const M = Math.max(r, g, b), m = Math.min(r, g, b), l = (M + m) / 2, d = M - m; if (!d) return [null, 0, l]; const h = M === r ? (g - b) / d : M === g ? 2 + (b - r) / d : 4 + (r - g) / d; return [((h * 60) + 360) % 360, d / (1 - Math.abs(2 * l - 1)), l]; }; return (A, B, t) => { t = cl(t); if (t === 0) return A; if (t === 1) return B; const a = to(A), b = to(B), ha = a[0] ?? b[0] ?? 0, hb = b[0] ?? a[0] ?? 0, d = ((hb - ha + 540) % 360) - 180, h = (ha + d * t + 360) % 360, s = mix(a[1], b[1], t), l = mix(a[2], b[2], t), c = s * (1 - Math.abs(2 * l - 1)), f = n => { const k = (n + h / 30) % 12; return 255 * (l - s * Math.min(l, 1 - l) * Math.max(-1, Math.min(k - 3, 9 - k, 1))); }; return [f(0), f(8), f(4)]; }; })();
/* draws the body between two marks; u may pass 0 and 1 a little, so a spring can overshoot */
class Mark {
  constructor(host, size, px) { this.size = size; this.pad = 24; this.cv = add(host, el('a', '', '', 'canvas')); this.S = px; const W = Math.round((size + 2 * this.pad) * px); this.cv.width = this.cv.height = W; this.cv.style.width = this.cv.style.height = size + 2 * this.pad + 'px'; this.g = this.cv.getContext('2d'); this.tmp = document.createElement('canvas'); this.tmp.width = this.tmp.height = W; this.q = this.tmp.getContext('2d'); }
  draw(a, b, u, turn = 0) {
    const key = [a, b, u.toFixed(4), turn.toFixed(4), GRAIN.complete].join(); if (key === this.key) return; this.key = key; const { g, q, S, size, pad } = this, W = this.cv.width, k = size / 42, A = SHAPES[a], B = SHAPES[b], round = a === b ? 0 : Math.sin(Math.PI * cl(u)) ** .85, cs = Math.cos(turn), sn = Math.sin(turn);
    g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, W, W);
    for (let n = 0; n < 3; n++) {
      if (n < 2 && A.p[n] === A.p[n + 1] && B.p[n] === B.p[n + 1]) continue;
      const oa = A.o[n], ob = B.o[n], ox = mix(oa[0], ob[0], u), oy = mix(oa[1], ob[1], u), or = mix(oa[2], ob[2], u);
      let P = A.p[n].map((p, i) => { const X = p[0] - 24, Y = p[1] - 24, q = [24 + X * cs - Y * sn, 24 + X * sn + Y * cs]; if (a === b) return q; const r = B.p[n][i], w = -Math.PI / 2 + 2 * Math.PI * i / 160 + 0, m = [mix(q[0], r[0], u), mix(q[1], r[1], u)]; return [mix(m[0], ox + Math.cos(w) * or, round), mix(m[1], oy + Math.sin(w) * or, round)]; });
      if (round > .01) for (let j = 0; j < 4; j++) P = P.map((p, i) => { const l = P[(i + 159) % 160], r = P[(i + 1) % 160], h = .5 * round; return [mix(p[0], (l[0] + r[0]) / 2, h), mix(p[1], (l[1] + r[1]) / 2, h)]; });
      const path = new Path2D(); P.forEach(([x, y], i) => { const xx = (x - 3) * k + pad, yy = (y - 3) * k + pad; i ? path.lineTo(xx, yy) : path.moveTo(xx, yy); }); path.closePath();
      const col = j => `rgb(${wheel(A.c[n][j], B.c[n][j], a === b ? 0 : u).map(x => Math.round(cl(x, 0, 255))).join(',')})`;
      q.setTransform(1, 0, 0, 1, 0, 0); q.globalCompositeOperation = 'source-over'; q.clearRect(0, 0, W, W); q.setTransform(S, 0, 0, S, 0, 0);
      const f = q.createLinearGradient(pad, pad, pad + size, pad + size); f.addColorStop(0, col(0)); f.addColorStop(1, col(1)); q.fillStyle = f; q.fill(path);
      q.globalCompositeOperation = 'source-atop';
      if (GRAIN.complete && GRAIN.width) { const t = q.createPattern(GRAIN, 'repeat'); t.setTransform(new DOMMatrix().scale(128 / 384)); q.globalAlpha = .13; q.fillStyle = t; q.fillRect(0, 0, size + 2 * pad, size + 2 * pad); q.globalAlpha = 1; }
      const out = new Path2D(); out.rect(-200, -200, size + 500, size + 500); out.addPath(path); for (const [c, bl, y] of [['rgba(0,0,0,.55)', 9, 4], ['rgba(0,0,0,.5)', 1.6, 1]]) { q.shadowColor = c; q.shadowBlur = bl * S; q.shadowOffsetY = y * S; q.fillStyle = '#000'; q.fill(out, 'evenodd'); } q.shadowColor = 'transparent'; q.shadowBlur = q.shadowOffsetY = 0;
      g.setTransform(S, 0, 0, S, 0, 0); g.save(); g.translate(0, 1); g.fillStyle = 'rgba(255,255,255,.16)'; g.fill(path); g.restore(); g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(this.tmp, 0, 0);
    }
  }
}
