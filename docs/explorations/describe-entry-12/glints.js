/* ==== every text shimmer in the app at one size. own: its own light today ==== */
const shared = (period = 2.4) => t => f => mix(APP.base, APP.peak, band(f, -.3 + 1.6 * (t % period) / period));
const GLINTS = [
  ['Ask AI', 'Thinking', 700, ['2.4 s', '2.4 s']],
  ['Word page', 'Generating examples…', 600, ['2.4 s', '2.4 s']],
  ['Word sheet', 'Looking up…', 600, ['2.4 s', '2.4 s']],
  ['Describe', ASK, 600, ['2.4 s, and the words fill', '2.4 s, and the words fill'], null, t => { const L = GLINTS.mine ??= new Shimmer(WAITS.normal, true); return f => L.tone(f, t % 2.4); }],
  ['Quiz', 'Generating quiz', 700, ['Its own light: 2.8 s, then a stop', 'Now the same: 2.4 s'], t => { const x = mix(-.5, 1.5, cl((t % 3.5) / 2.8)); return f => mix(.56, .88, cl(1 - Math.abs(f - x) / .3)); }],
  ['Pronunciation', 'luh-MEN-tuh-bul', 600, ['Its own light: 0.9 s', 'The same light, faster: 0.9 s'], t => { const u = sm((t % .9) / .9), x = mix(-.25, 1.25, u); return f => mix(.56, .88, .85 * sm(cl(1 - Math.abs(f - x) / .25))); }, shared(.9)],
];
class Glints {
  constructor(host, one) { this.one = one; this.cv = document.createElement('canvas'); host.append(this.cv); this.B = { end: 7.2 }; }
  size(w, h, S) { this.w = w; this.h = h; this.S = S; this.cv.width = w * S; this.cv.height = h * S; this.cv.style.width = w + 'px'; this.cv.style.height = h + 'px'; this.g = this.cv.getContext('2d'); }
  draw(t) { const { g, w, h, S } = this, row = h / GLINTS.length, narrow = w < 620, X = narrow ? 0 : 330; g.setTransform(S, 0, 0, S, 0, 0); g.clearRect(0, 0, w, h); GLINTS.forEach(([place, s, weight, notes, own, always], j) => { const y = row * (j + .5), F = `${weight} 30px`, W = measure(s, F, LS), f = ((!this.one && own) || always || shared())(t), m = g.createLinearGradient(X, 0, X + W, 0); for (let k = 0; k <= 60; k++) m.addColorStop(k / 60, grey(f(k / 60))); text(g, place, 0, y - (narrow ? 14 : 3), '700 17px', own ? INK : INK3); if (!narrow) text(g, notes[+this.one], 0, y + 18, '400 15px', own ? grey(.7) : INK4); text(g, s, X, y + (narrow ? 20 : 10), F, m, 1, LS); }); }
}
