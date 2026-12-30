/* ---- maths ---- */
const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => x * x * (3 - 2 * x), win = (x, a, b) => cl((x - a) / (b - a)), rgb = v => { v = Math.round(v); return `rgb(${v},${v},${v})`; };
const bez = (x1, y1, x2, y2) => x => { if (x <= 0) return 0; if (x >= 1) return 1; let a = 0, b = 1, u = x; const f = (p, r, s) => 3 * (1 - s) ** 2 * s * p + 3 * (1 - s) * s * s * r + s ** 3; for (let i = 0; i < 24; i++) { u = (a + b) / 2; if (f(x1, x2, u) < x) a = u; else b = u; } return f(y1, y2, u); }, OUT = bez(.23, 1, .32, 1), INOUT = bez(.77, 0, .175, 1);
/* One value over time. A spring, an ease or a finger can move it, and any moment can be rebuilt for the timeline. */
class Track {
  constructor(x) { this.x0 = x; this.ev = []; }
  at(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } } return step(on, x, v, t)[0]; }
  goal(t) { let g = this.x0; for (const e of this.ev) { if (e.t > t) break; g = e.k === 'x' ? e.x : e.to; } return g; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); return this; }
  go(t, to, r) { return this.add({ t, k: 's', to, r }); }
  ramp(t, to, r) { return this.add({ t, k: 'r', to, r }); }
  ease(t, to, r) { return this.add({ t, k: 'e', to, r }); }
  set(t, x) { return this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
}
function step(e, x, v, t) {
  if (!e || e.k === 'x') return [x, 0]; const d = t - e.t;
  if (e.k === 'o') return [mix(x, e.to, OUT(cl(d / e.r))), 0]; if (e.k === 'e') return [mix(x, e.to, sm(cl(d / e.r))), 0]; if (e.k === 'r') return [x + Math.sign(e.to - x) * Math.min(Math.abs(e.to - x), d / e.r), 0];
  const w = 2 * Math.PI / e.r, a = x - e.to, b = v + w * a, f = Math.exp(-w * d); return [e.to + (a + b * d) * f, (b - w * (a + b * d)) * f];
}
const el = (cls, style = '', html = '', tag = 'div') => { const e = document.createElement(tag); e.className = cls; e.style.cssText = style; e.innerHTML = html; return e; };
const sym = (n, s, extra = '') => `<i class="g" style="width:${s}px;height:${s}px;--m:url(${IMG[n]});${extra}"></i>`;
const esc = s => s.replace(/&/g, '&amp;').replace(/</g, '&lt;'), lit = s => esc(s).replace(/sanguine/gi, m => `<b>${m}</b>`);
/* the app's sparkle: four points, the sides are arcs of 1.2 x the reach */
const star = (s, flat) => `<svg width="${s}" height="${s}" viewBox="0 0 48 48"><path fill="${flat || 'url(#lilac)'}" d="M24 3A25.2 25.2 0 0 0 45 24A25.2 25.2 0 0 0 24 45A25.2 25.2 0 0 0 3 24A25.2 25.2 0 0 0 24 3Z"/></svg>`;

Track.prototype.out = function (t, to, r) { return this.add({ t, k: 'o', to, r }); };

/* ---- text: how high, how wide, where each letter stands ---- */
let ruler; const seen = new Map(), memo = (key, f) => { if (!seen.has(key)) seen.set(key, f()); return seen.get(key); };
const piece = (k, x) => k === 'e' ? lit(x) : esc(x);
const inside = (k, x) => (piece(k, x) || 'x').replace(/ $/, '\u00a0'), lay = (k, x) => { ruler.className = 't a ' + k; ruler.innerHTML = inside(k, x); };
const tall = (k, x) => memo('h' + k + x, () => { lay(k, x); return ruler.offsetHeight; }), wide = (cls, x) => memo(cls + '|' + x, () => { ruler.className = 'a ' + cls; ruler.innerHTML = x; return ruler.getBoundingClientRect().width; });
const letters = (k, x) => memo('l' + k + x, () => { lay(k, x); const o = ruler.getBoundingClientRect(), r = document.createRange(), out = [], walk = document.createTreeWalker(ruler, 4); let n; if (x) while (n = walk.nextNode()) for (let i = 0; i < n.length; i++) { r.setStart(n, i); r.setEnd(n, i + 1); const b = r.getBoundingClientRect(); out.push({ x: b.left - o.left, y: b.top - o.top, w: b.width, h: b.height }); } return out; });
const caretAt = (k, x, i) => { const L = letters(k, x), h = { d: 32, e: 21, o: 26 }[k]; if (!L.length) return { x: 0, y: .5, h }; const end = i >= L.length || x[i] === ' ' && i > 0, l = L[end ? Math.min(i, L.length) - 1 : i]; return { x: l.x + (end ? l.w : 0), y: l.y + l.h / 2 - h / 2, h }; };
const near = (k, x, px, py) => { let best = 0, d = 1e9; letters(k, x).forEach((l, i) => { const v = Math.abs(l.y + l.h / 2 - py) * 100; [[l.x, i], [l.x + l.w, i + 1]].forEach(([e, n]) => { const c = v + Math.abs(e - px); if (c < d) { d = c; best = n; } }); }); return best; };
const wordAt = (x, i) => { for (const m of x.matchAll(/[A-Za-z’'-]+/g)) if (i >= m.index && i <= m.index + m[0].length) return { a: m.index, b: m.index + m[0].length }; return null; }, snap = (x, i) => { const w = wordAt(x, i); return !w ? i : i - w.a < 2 && i - w.a < w.b - i ? w.a : w.b; };
const lineH = (d, w) => 26 + 22 * cl(Math.round(memo('fld' + w + d, () => { ruler.className = 'fld'; ruler.style.width = w + 'px'; ruler.innerHTML = esc(d) || 'x'; const h = ruler.offsetHeight; ruler.style.width = ''; return h; }) / 22), 1, 3);

const show = (e, p) => { p = cl(p); e.style.opacity = p; e.style.visibility = p < .004 ? 'hidden' : 'inherit'; }, soft = (e, r) => { e.style.filter = r > .05 ? `blur(${r.toFixed(2)}px)` : 'none'; }, fogged = (e, f, a = 1) => { show(e, a * (1 - FOG * f)); soft(e, BLUR * f); }, move = (e, x, y, k = 1) => { e.style.transform = `translate(${x}px,${y}px)` + (k === 1 ? '' : ` scale(${k})`); }, text = (e, html) => { if (e.last !== html) e.innerHTML = e.last = html; };
const CARET = o => `<i class="caret"${o ? '' : ' style="opacity:0"'}></i>`;
