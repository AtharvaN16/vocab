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

const FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif', grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; };
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
const [, ruler] = leaf(1, 1), measure = (s, font, ls = 0) => { ruler.font = `${font} ${FONT}`; ruler.letterSpacing = ls + 'px'; return ruler.measureText(s).width; };
function text(g, s, x, y, font, color, a = 1, ls = 0, align = 'left') { if (a < .004) return; g.font = `${font} ${FONT}`; g.letterSpacing = ls + 'px'; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = color; const A = g.globalAlpha; g.globalAlpha = A * a; g.fillText(s, x, y); g.globalAlpha = A; }
const round = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); g.fill(); };
const IM = {}; const loadAll = () => Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); IM[k] = i; }));
const pic = (g, n, x, y, w, h, a = 1) => { if (a < .004) return; const A = g.globalAlpha; g.globalAlpha = A * a; g.drawImage(IM[n], x, y, w, h); g.globalAlpha = A; };
const disc = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
function glyph(g, n, x, y, c, s = 1) { g.save(); g.translate(x, y); g.scale(s, s); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = g.lineJoin = 'round'; g.beginPath(); if (n === 'x') { g.moveTo(-6.5, -6.5); g.lineTo(6.5, 6.5); g.moveTo(6.5, -6.5); g.lineTo(-6.5, 6.5); } if (n === 'up') { g.moveTo(0, 7.5); g.lineTo(0, -7); g.moveTo(-6.3, -1); g.lineTo(0, -7.3); g.lineTo(6.3, -1); } g.stroke(); g.restore(); }
const fade = (g, y0, y1, a = 1, v = 15) => { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(${v},${v},${v},${a * (1 - sm(j / 10))})`); g.fillStyle = m; g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); };
function capsule(g, x, y, w, label, on, a, press = 0, off, k = 1) { if (a < .004) return; g.save(); g.globalAlpha *= a; g.translate(x, y); const z = k * (1 - .03 * press); g.scale(z, z); g.fillStyle = on ? grey(off ? .3 : .88) : grey(.2); round(g, -w / 2, -28, w, 56, 28); text(g, label, 0, 6.5, '600 18px', on ? (off ? grey(.1) : '#0b0b0b') : grey(.88), 1, -.1, 'center'); g.restore(); }
const PG = grey(.06), INK = grey(.88), INK3 = grey(.56), INK4 = grey(.42);
/* ---- the Collections page ---- */
const TILE_H = 190.4, STEP = 200.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1]];
function tile(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(110.1 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
function collections(g) { g.fillStyle = PG; g.fillRect(0, 0, 375, 812); ['all', 'fav', 'c0'].forEach((id, j) => tile(g, id, 238 + j * STEP, j)); g.fillStyle = PG; g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 24, 50, 48, 48); disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); text(g, 'Collections', 187.5, 82.5, '700 24px', INK, 1, -.4, 'center'); }

