/* ==== every text shimmer in the app, with its own numbers, at one size ==== */
const GLINTS = [
  ['Ask AI', 'The island, while it thinks', 'Thinking', 700, t => f => mix(.54, .94, band(f, -.3 + 1.6 * (t % 2.4) / 2.4))],
  ['Word page', 'After Generate or Look up', 'Generating examples…', 600, t => f => mix(.54, .94, band(f, -.3 + 1.6 * (t % 2.4) / 2.4))],
  ['Word sheet', 'While it looks up a word', 'Looking up…', 600, t => f => mix(.54, .94, band(f, -.3 + 1.6 * (t % 2.4) / 2.4))],
  ['Quiz', 'Its own: 2.8 s, then a stop of 0.7 s', 'Generating quiz', 700, t => { const x = mix(-.5, 1.5, cl((t % 3.5) / 2.8)); return f => mix(.56, .88, cl(1 - Math.abs(f - x) / .3)); }],
  ['Pronunciation', 'Its own: 0.9 s, while the voice speaks', 'luh-MEN-tuh-bul', 600, t => { const u = sm((t % .9) / .9), x = mix(-.25, 1.25, u); return f => mix(.56, .88, .85 * sm(cl(1 - Math.abs(f - x) / .25))); }],
  ['This page, last round', 'One more that is new', ASK, 600, t => { const L = GLINTS.last ??= new Light(WAITS.normal, wide(ASK)); return f => { const [lit, e] = L.look(f * L.w, t % 2.4, LIGHTS.last); return mix(mix(.34, .88, lit), 1, e); }; }],
  ['This page, now', 'The one of Ask AI, and it fills', ASK, 600, t => { const L = GLINTS.now ??= new Shimmer(WAITS.normal, true); return f => L.tone(f, t % 2.4); }],
];
class Glints {
  constructor(host) { this.cv = document.createElement('canvas'); host.append(this.cv); this.B = { end: 8.4 }; }
  size(w, h, S) { this.w = w; this.h = h; this.S = S; this.cv.width = w * S; this.cv.height = h * S; this.cv.style.width = w + 'px'; this.cv.style.height = h + 'px'; this.g = this.cv.getContext('2d'); }
  draw(t) { const { g, w, h, S } = this, row = h / GLINTS.length, narrow = w < 620, X = narrow ? 0 : 330; g.setTransform(S, 0, 0, S, 0, 0); g.clearRect(0, 0, w, h); GLINTS.forEach(([place, note, s, weight, make], j) => { const y = row * (j + .5), F = `${weight} 30px`, W = measure(s, F, LS), f = make(t), m = g.createLinearGradient(X, 0, X + W, 0); for (let k = 0; k <= 60; k++) m.addColorStop(k / 60, grey(f(k / 60))); text(g, place, 0, y - (narrow ? 14 : 3), '700 17px', INK); if (!narrow) text(g, note, 0, y + 18, '400 15px', INK3); text(g, s, X, y + (narrow ? 20 : 10), F, m, 1, LS); }); }
}
