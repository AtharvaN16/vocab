const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, win = (x, a, b) => cl((x - a) / (b - a)), sm = x => { x = cl(x); return x * x * (3 - 2 * x); };
const bez = (a, b, c, d) => { const f = (p, r, t) => 3 * (1 - t) * (1 - t) * t * p + 3 * (1 - t) * t * t * r + t * t * t; return x => { x = cl(x); if (x === 0 || x === 1) return x; let lo = 0, hi = 1; for (let i = 0; i < 18; i++) { const m = (lo + hi) / 2; f(a, c, m) < x ? lo = m : hi = m; } return f(b, d, (lo + hi) / 2); }; };
const SWIPE = x => { x = cl(x); return x * (2 - x); }, OUT = bez(.23, 1, .32, 1), DRAWER = bez(.32, .72, 0, 1), spring = (t, d = .45) => { if (t <= 0) return 0; const w = 2 * Math.PI / d; return 1 - Math.exp(-w * t) * (1 + w * t); };
/* on between a and b: comes in d seconds, leaves in e */
const span = (t, a, b = 1e9, d = .2, e = .16) => OUT((t - a) / d) * (1 - OUT((t - b) / e));
let calm = matchMedia('(prefers-reduced-motion: reduce)').matches;
const node = (to, cls, css = '', tag = 'div') => { const e = document.createElement(tag); e.className = cls; e.style.cssText = css; to.append(e); return e; };
/* one style write only when the value changes */
const set = (e, o, m = '', f = '') => { o = +cl(o).toFixed(3); if (e._o !== o) { e._o = o; e.style.opacity = o; e.style.visibility = o < .004 ? 'hidden' : 'visible'; } if (o < .004) return; if (calm) m = f = ''; if (e._m !== m) { e._m = m; e.style.transform = m; } if (e._f !== f) { e._f = f; e.style.filter = f; } };
const blur = b => b > .15 ? `blur(${b.toFixed(2)}px)` : '', up = y => Math.abs(y) > .05 ? `translateY(${y.toFixed(2)}px)` : '';

class Phone {
  constructor(host, con, k) {
    this.con = con; this.host = host; host.style.setProperty('--k', k); this.rings = [0, 1].map(() => node(host, 'ring')); this.ph = node(host, 'ph'); this.in = node(this.ph, 'in');
    con.make(this); this.dot = node(this.in, 'dot'); this.taps = con.taps || []; this.knock = con.knock ?? 1;
  }
  pic(n, to = this.in) { const [x, y, w, h] = SIZE[n]; return node(to, 'l', `left:${x}px;top:${y}px;width:${w}px;height:${h}px;background-image:url(${IMG[n]})`); }
  bar(dark, to = this.in) { return node(to, 'home', `background:${dark ? '#111' : '#e6e6e6'}`); }
  layer(css = '', to = this.in) { return node(to, 'cover', css); }
  status(dark, to = this.in) { const s = this.pic('status', to); if (dark) s.style.filter = 'invert(1)'; return s; }
  /* another app below everything */
  other(n) { const g = this.layer(); this.pic(n, g); this.status(1, g); this.bar(1, g); return this.base = g; }
  /* a page of Rune: opens like an app, closes the same way, faster */
  app(css = 'background:#0f0f0f') { return this.layer(css + ';border-radius:46px;overflow:hidden'); }
  open(e, t, a, b = 1e9) { const u = spring(t - a, .5), v = OUT((t - b) / .32); set(e, OUT((t - a) / .22) * (1 - v), `scale(${(mix(.88, 1, u) * mix(1, .92, v)).toFixed(4)})`); }
  /* the person goes back to the other app: a swipe to the right along the bottom edge */
  back(e, t, at) { const f = SWIPE((t - at) / .26), u = calm ? 0 : t < at + .26 ? .46 * f : mix(.46, 1, spring(t - at - .26, .38)), gone = t > at + 1.2; if (calm) { set(e, 1 - OUT((t - at) / .3)); return; } set(e, gone ? 0 : 1, `translateX(${(391 * u).toFixed(1)}px)`); set(this.base, 1, gone ? '' : `translateX(${(391 * (u - 1)).toFixed(1)}px)`); }
  /* letters of the word, with a caret in front */
  write(e, caret, t, times, wide, x) { const n = times.filter(a => t >= a).length; set(e, n ? 1 : 0); e.style.clipPath = `inset(-6px ${Math.max(0, SIZE[e._n][2] - 1 - wide[n]).toFixed(1)}px -6px 0)`; const idle = n ? t - times[n - 1] : t; caret.style.left = x + wide[n] + 1 + 'px'; return idle % 1 < .55 || (n && n < times.length); }
  keys(t, a, b, times, enter) { const k = this.kb ??= (() => { const g = this.layer('background:none'); this.pic(this.con.light ? 'keysLight' : 'keyboard', g); this.cap = node(g, 'hit'); if (this.con.light) { this.cap.style.background = 'rgba(0,0,0,.16)'; node(g, 'tick'); } return g; })(); const u = DRAWER((t - a) / .4) * (1 - DRAWER((t - b) / .32)); set(k, calm ? span(t, a, b, .2, .2) : u > 0 ? 1 : 0, up(335 * (1 - u)));
    const i = times.findLastIndex(x => t >= x), hit = enter && t > enter - .05 ? [282.5, 691, 86, t - enter] : i >= 0 ? [...keyAt('caprice'[i]), t - times[i]] : null; set(this.cap, hit ? 1 - sm(win(hit[3], .06, .24)) : 0); if (hit) { this.cap.style.left = hit[0] + 'px'; this.cap.style.top = hit[1] + 'px'; this.cap.style.width = hit[2] + 'px'; } }
  draw(t) {
    this.con.draw(this, t); let b = 0; const T = this.knock;
    this.rings.forEach((r, i) => { const s = t - T - i * .24; b += s > 0 ? Math.sin(Math.PI * cl(s / .17)) : 0; const u = OUT(s / .6); set(r, s > 0 ? .75 * (1 - cl(s / .6)) : 0, `scale(${mix(1, 1.075, u).toFixed(4)}, ${mix(1, 1.035, u).toFixed(4)})`); });
    const m = calm || b < .001 ? '' : `scale(${(1 - .018 * b).toFixed(4)})`; if (this._b !== m) this.ph.style.transform = this._b = m;
    const f = this.taps.find(([a]) => t > a - .3 && t < a + .4); if (f) { const go = f[3] ? SWIPE((t - f[0]) / .26) : 0, end = f[3] ? .2 : 0; const u = OUT((t - f[0] + .28) / .2) * (1 - OUT((t - f[0] - .06 - end) / .2)); this.dot.style.left = f[1] + (f[3] || 0) * go + 'px'; this.dot.style.top = f[2] + 'px'; set(this.dot, u, `scale(${mix(1.3, 1, u).toFixed(3)})`); } else set(this.dot, 0);
  }
  now(t) { let s = this.con.marks[0]; for (const m of this.con.marks) if (t >= m[0] - 1e-6) s = m; return s; }
}
const ROWS = [['qwertyuiop', 6.5, 52], ['asdfghjkl', 24.9, 106], ['zxcvbnm', 61.7, 160]], keyAt = c => { for (const [r, x, y] of ROWS) { const i = r.indexOf(c); if (i >= 0) return [x + i * 36.8, 477 + y, 30.8]; } };
