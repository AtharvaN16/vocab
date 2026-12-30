const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => x * x * (3 - 2 * x), win = (x, a, b) => cl((x - a) / (b - a));
const bez = (a, b, c, d) => { const f = (p, r, t) => 3 * (1 - t) * (1 - t) * t * p + 3 * (1 - t) * t * t * r + t * t * t; return x => { x = cl(x); if (x === 0 || x === 1) return x; let lo = 0, hi = 1; for (let i = 0; i < 20; i++) { const m = (lo + hi) / 2; f(a, c, m) < x ? lo = m : hi = m; } return f(b, d, (lo + hi) / 2); }; };
const OUT = bez(.23, 1, .32, 1), IO = bez(.65, 0, .35, 1), FALL = bez(.36, 0, .85, .6), RISE = bez(.1, .45, .5, 1), LIN = x => cl(x);

/* One value over time. Any moment can be rebuilt, so the timeline runs both ways and a new tap starts from where things are. */
class Track {
  constructor(x) { this.x0 = x; this.ev = []; }
  state(t) { let x = this.x0, v = 0, on = null; for (const e of this.ev) { if (e.t > t) break; [x, v] = step(on, x, v, e.t); on = e; if (e.k === 'x') { x = e.x; v = 0; } else if (e.v) v = e.v; } return step(on, x, v, t); }
  at(t) { return this.ev.length ? this.state(t)[0] : this.x0; }
  goal(t) { let g = this.x0; for (const e of this.ev) { if (e.t > t) break; g = e.k === 'x' ? e.x : e.to; } return g; }
  add(e) { this.ev = this.ev.filter(o => o.t < e.t); this.ev.push(e); }
  go(t, to, r = .42, d = 1, v = 0) { this.add({ t, k: 's', to, r, d, v }); }
  tween(t, to, r, f = OUT) { this.add({ t, k: 'e', to, r, f }); }
  set(t, x) { this.add({ t, k: 'x', x }); }
  cut(t) { this.ev = this.ev.filter(e => e.t <= t); }
}
function step(e, x, v, t) {
  if (!e || e.k === 'x') return [x, 0]; const d = t - e.t; if (d <= 0) return [x, v];
  if (e.k === 'e') { const f = u => mix(x, e.to, e.f(u / e.r)), h = .002; return [f(d), d >= e.r ? 0 : (f(d + h) - f(d)) / h]; }
  const w = 2 * Math.PI / e.r, a = x - e.to; if (e.d >= 1) { const b = v + w * a, f = Math.exp(-w * d); return [e.to + (a + b * d) * f, (b - w * (a + b * d)) * f]; }
  const z = e.d, o = w * Math.sqrt(1 - z * z), f = Math.exp(-z * w * d), c = Math.cos(o * d), s = Math.sin(o * d); return [e.to + f * (a * c + (v + z * w * a) / o * s), f * (v * c - (z * w * v + w * w * a) / o * s)];
}

const el = (cls, style = '', html = '', tag = 'div') => { const e = document.createElement(tag); e.className = cls; e.style.cssText = style; e.innerHTML = html; return e; };
const grey = v => { v = Math.round(v); return `rgb(${v},${v},${v})`; }, sym = (n, s) => `<i class="g" style="width:${s}px;height:${s}px;--m:url(${IMG[n]})"></i>`, bold = s => s.replace(/\*(.+?)\*/g, '<b>$1</b>');
const PLUS = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round"><path d="M7.2 12h9.6M12 7.2v9.6"/></svg>';
const chips = rows => `<div class="chips">${rows.map(w => w[0] === '*' ? `<div class="chip">${w.slice(1)}</div>` : `<div class="chip new">${PLUS}${w}</div>`).join('')}</div>`, says = l => l.map(x => `<div class="say i">${bold(x)}</div>`).join('');
const LIST = [
  ['', '<div class="def">Cheerfully hopeful, even when things look bad.</div>', says(['She stayed *sanguine* all through the trial.', 'He took a *sanguine* view of his debts.'])],
  ['', '<div class="def">Of a deep blood red.</div>', says(['A *sanguine* light filled the hall at dusk.', 'The flag was a *sanguine* red, stitched with gold.'])],
  ['', '<div class="def">Flushed with health; ruddy.</div>', says(['His *sanguine* face shone in the cold.'])],
  ['Synonyms', chips(['*Hopeful', 'Buoyant', 'Optimistic', 'Assured', '*Ruddy', 'Florid', 'Rosy', '*Confident']), ''],
  ['Antonyms', chips(['Despondent', '*Gloomy', 'Pallid', 'Wan']), ''],
  ['', `<div class="org">From <span class="root"><svg viewBox="0 0 26 26" aria-hidden="true">${LATIN}</svg><b>Latin</b></span> sanguis, blood, which was once thought to make people cheerful.</div>`, `<div class="say" style="margin-bottom:12px">Same root</div>${chips(['*Sangfroid', 'Sangria', 'Consanguinity'])}`],
];

const SW = 244, SH = SW * 470 / 327, OW = 327, OH = 470, OX = 187.5, OY = 476, LEANS = [-3, 2.5, -2.5, 3, -3.5, 2.5];
/* the numbers of one card: middle, size, lean, how open its text is, shade, blur, how much there is of it, how far it is over the others, page, words */
const REST = { x: 0, y: 0, w: SW, h: SH, l: 0, o: 0, sh: 0, bl: 0, a: 1, up: 0, pg: 0, wd: 0, pr: 0, tx: 1 }, KEYS = Object.keys(REST);

class Phone {
  constructor(host, c, big = 0) {
    host.innerHTML = ''; this.c = c; this.C = CON[c]; this.S = host; this.easel = new Easel(host, big); this.N = LIST.length; this.reset();
  }
  reset() {
    const T = x => new Track(x); this.past = [{ t: -1, open: this.C.first ?? -1, order: LIST.map((_, n) => n), side: LIST.map((_, n) => n % 2), lean: [...LEANS] }]; this.s = T(0); this.pull = T(0); this.fx = T(187); this.fy = T(420); this.fo = T(0); this.z = LIST.map((_, n) => T(2 * n + 2));
    this.p = LIST.map((_, n) => Object.fromEntries(KEYS.map(k => [k, T({ ...REST, ...this.home(n, this.past[0]) }[k])])));
  }
  was(t) { let w = this.past[0]; for (const x of this.past) if (x.t <= t) w = x; return w; }
  isOpen(t) { return this.was(t).open >= 0; }
  need(n) { return Math.max(104, PARTS[n].head + PARTS[n].top.h * SW / OW + 22); }
  /* where a card lies when it is in the pile */
  home(n, w) { if (this.C.home) return this.C.home(this, n, w); let top = 200; for (const k of w.order) { if (k === n) break; if (!(w.gone === k)) top += this.need(k); } return { x: w.side[n] ? 229 : 146, y: top + SH / 2, l: w.lean[n], w: SW, h: SH, o: 0 }; }
  max(t) { const w = this.was(t); return this.C.home ? 0 : Math.max(0, this.home(w.order.at(-1), w).y + SH / 2 - 734); }
  all() { return [this.s, this.pull, this.fx, this.fy, this.fo, ...this.z, ...this.p.flatMap(o => Object.values(o))]; }
  cut(t) { this.all().forEach(x => x.cut(t)); this.past = this.past.filter(w => w.t <= t); }
  mv(n, t, to, r, d = 1, push = 0) { for (const k in to) this.p[n][k].go(t, to[k], r, d, push ? push * (to[k] - this.p[n][k].at(t)) : 0); }
  tw(n, t, to, r, f) { for (const k in to) this.p[n][k].tween(t, to[k], r, f); }
  /* i = the card to open, -1 = put it back */
  act(t, i) {
    [...this.z, ...this.p.flatMap(o => Object.values(o))].forEach(x => x.cut(t)); const w = this.was(t), S = this.s.at(t), now = { ...w, t, open: i, from: w.open }; this.s.set(t, S); delete now.gone; this.past = this.past.filter(x => x.t < t); this.past.push(now); if (w.open >= 0) this.pull.go(t, 0, .34);
    const lead = i >= 0 ? i : w.open, others = LIST.map((_, n) => n).filter(n => n !== lead); this.C.move(this, { t, i: lead, open: i >= 0, w: now, was: w, S, others, over: others.filter(n => n > lead), under: others.filter(n => n < lead), home: n => this.home(n, now), OPEN: { x: OX, y: OY + S, w: OW, h: OH, l: 0, o: 1 } });
  }
  draw(t, calm) {
    const w = this.was(t), S = this.s.at(t), pull = this.pull.at(t), hint = (this.C.hint ?? .15) * cl(pull / 110), pose = this.p.map(o => Object.fromEntries(KEYS.map(k => [k, o[k].at(t)]))), busy = pose.map(P => P.up > .001);
    pose.forEach((P, n) => {
      if (hint > .001) { const H = this.home(n, w); for (const k of ['x', 'y', 'w', 'h', 'l', 'sh', 'bl']) P[k] = mix(P[k], H[k] ?? 0, hint); if (P.pg > .001) P.pg = mix(P.pg, 0, hint); } P.y -= S; if (pull && (w.open === n || w.from === n)) P.y += pull;
    });
    if (calm) return this.calm(t, w, S, pull);
    this.C.look?.(this, pose, w); const all = [];
    pose.forEach((P, n) => {
      const z = this.z[n].at(t), up = P.up, add = (z, P, o = {}) => all.push([z, n, P, o]);
      if (P.wd > .001) { const H = { ...REST, ...this.home(n, w), pr: P.pr }; H.y -= S; add(z, H, { text: 0, alpha: 1 - sm(win(P.wd, 0, .32)) }); add(100, P, { plate: sm(win(P.wd, .42, 1)) }); return; }
      if (up <= .996 && !(this.C.fade && up > .24)) add(z, P); if (!busy[n]) return;
      if (this.C.fade) add(100, P, { alpha: sm(win(up, 0, .24)) }); else add(100, P, { line: up > .996 ? undefined : mix(this.shown(n, w) * P.h / SH, P.h + 40, up) });
    });
    this.paint(all, this.C.foot ? 1 - Math.max(0, ...pose.map(P => cl(P.o))) : 1, t);
  }
  paint(all, foot, t) { const E = this.easel; E.clean(); all.sort((a, b) => a[0] - b[0]).forEach(([, n, P, o]) => E.card(n, P, o)); E.edges(foot, this.fx.at(t), this.fy.at(t), cl(this.fo.at(t))); }
  /* the card under a finger */
  hit(t, x, y) { const S = this.s.at(t), z = n => this.p[n].up.at(t) > .5 ? 100 : this.z[n].at(t); return LIST.map((_, n) => n).sort((a, b) => z(b) - z(a)).find(n => { const o = this.p[n], v = k => o[k].at(t), a = -v('l') * Math.PI / 180, X = x - v('x'), Y = y - v('y') + S - this.pull.at(t) * (this.was(t).open === n ? 1 : 0); return v('a') > .3 && Math.abs(X * Math.cos(a) - Y * Math.sin(a)) < v('w') / 2 && Math.abs(X * Math.sin(a) + Y * Math.cos(a)) < v('h') / 2; }) ?? -1; }
  /* how much of a card the next one leaves free */
  shown(n, w) { const k = w.order.indexOf(n); return k < 0 || k === w.order.length - 1 ? SH : this.need(n); }
  calm(t, w, S, pull) { const e = win(t - w.t, 0, .2), p = w.t < 0 ? 0 : w.open >= 0 ? e : 1 - e, i = w.open >= 0 ? w.open : w.from, all = LIST.map((_, n) => { const P = { ...REST, ...this.home(n, w) }; P.y -= S; if (!this.C.home) P.sh = .8 * p; return [2 * n + 2, n, P, {}]; }); if (i >= 0 && !this.C.home && p > .004) all.push([100, i, { ...REST, x: OX, y: OY + pull, w: OW, h: OH, o: 1 }, { alpha: p }]); this.paint(all, 1, t); }
  touch(t, x, y) { this.fx.set(t - .14, x); this.fy.set(t - .14, y); this.fo.tween(t - .14, 1, .12); this.fo.tween(t + .05, 0, .18); }
  tap(t, n) { const P = this.p[n], y = P.y.at(t) - this.s.at(t); this.touch(t, P.x.at(t), y - SH / 2 + 46); P.pr.tween(t - .06, 1, .12); P.pr.tween(t + .04, 0, .25); this.act(t, n); }
  drop(t) { const d = .26, m = 20; this.fx.set(t - .14, 187); this.fy.set(t - .14, 330); this.fo.tween(t - .14, 1, .12); for (let i = 1; i <= m; i++) { const y = 135 * (i / m) ** 1.4; this.fy.set(t + d * i / m, 330 + y); this.pull.set(t + d * i / m, y); } this.fo.tween(t + d, 0, .18); this.act(t + d + .001, -1); }
  scene() {
    this.reset(); const one = this.C.home, M = [[.7, 'Tap a card'], [2.2, one ? 'Tap the first card' : 'Pull down'], [3.9, 'Tap Synonyms'], [5.4, one ? 'Tap the first card' : 'Tap ✕']]; this.tap(.7, 1); if (one) this.tap(2.2, 0); else this.drop(2.2); this.tap(3.9, 3); if (one) this.tap(5.4, 0); else { this.touch(5.4, 42, 74); this.act(5.4, -1); } this.len = 7.2; this.C.again?.(this, 6.5); return M;
  }
  /* how long the card itself takes, and how long until everything is still */
  time(t) { const w = this.was(t), i = w.open >= 0 ? w.open : w.from, last = n => { let L = 0; const P = this.p[n], G = ['x', 'y', 'w', 'a'].map(k => [k, P[k].at(t + 1.4), k === 'a' ? .04 : 2]); for (let s = 0; s < 1.3; s += .01) { const a = P.a.at(t + s), y = P.y.at(t + s); if (n !== i && (a < .03 || y > 1000)) continue; if (G.some(([k, g, e]) => Math.abs(P[k].at(t + s) - g) > e)) L = s + .01; } return L; }; return [last(i), Math.max(...LIST.map((_, n) => last(n)))]; }
}
