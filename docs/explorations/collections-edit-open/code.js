const $ = i => document.getElementById(i), q = new URLSearchParams(location.search);
const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => { x = cl(x); return x * x * (3 - 2 * x); };
const win = (x, a, b) => sm((x - a) / (b - a)), bump = (x, a, b) => Math.sin(Math.PI * cl((x - a) / (b - a)));
const grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; };

/* ---- one value over time: a spring or an ease, retargeted at every tap, so any moment can be rebuilt ---- */
const quick = (() => { const x = u => 3 * u * (1 - u) ** 2 * .23 + 3 * u * u * (1 - u) * .32 + u ** 3, y = u => 3 * u * (1 - u) ** 2 + 3 * u * u * (1 - u) + u ** 3; return t => { if (t >= 1) return 1; if (t <= 0) return 0; let a = 0, b = 1; for (let i = 0; i < 22; i++) { const m = (a + b) / 2; x(m) < t ? a = m : b = m; } return y((a + b) / 2); }; })();
function follow(events, t, r, delay = 0, kind = 'spring') {
  let x = 0, v = 0, on = null;
  const go = until => { if (!on) return; const d = until - on.t;
    if (kind === 'ease') { x = mix(on.x, on.to, quick(d / on.r)); return; }
    const w = 2 * Math.PI / on.r, a = on.x - on.to, b = on.v + w * a, f = Math.exp(-w * d); x = on.to + (a + b * d) * f; v = (b - w * (a + b * d)) * f; };
  for (const e of events) { const at = e.t + (Array.isArray(delay) ? delay[e.to] : delay); if (at > t) break; go(at); on = { t: at, to: e.to, x, v, r: Array.isArray(r) ? r[e.to] : r }; }
  go(t); return Math.abs(x) < 4e-4 ? 0 : Math.abs(x - 1) < 4e-4 ? 1 : x;
}

/* ---- the page, from CollectionStack.swift and CollectionStackEdit.swift ---- */
const W = 327, HB = SIZE.h[0], TOP = 44 + SIZE.h[2], PITCH = HB + 10, HE = 60, EPITCH = 68, CARDS = SIZE.h[1], CW = 60, CH = SIZE.h[3], STEP = 51.6, FX = (W - 3 * STEP - CW) / 2;
const TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2], [5, -2, 4, -6]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1], [0, 2, -1, 4]];
/* sys: a collection you can't edit. lead: the ones above your own, F of them. The Gesture guide comes after your own. */
const OWN = ['c0', 'c1', 'c2', 'c3', 'c4', 'c5'], lay = langs => ['all', ...(langs === 'two' ? ['de', 'es'] : []), 'fav', ...OWN, 'guide'].map((id, i, ids) => {
  const own = OWN.indexOf(id), sys = own < 0, F = ids.indexOf('c0'), nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = (W - (24 + 8 + nw + 6 + cw)) / 2;
  return { id, i, sys, lead: i < F, j: i - F, fan: [0, 2, 1, 3][i % 4], nw, cw, rw: sys ? 0 : SIZE['row-' + id][0], ix: x0 + 12, nx: x0 + 32, cx: x0 + 38 + nw };
});
let TILES = lay('two'), F = 4;
const home = (T, k) => ({ x: FX + k * STEP + CW / 2, y: CARDS + DROPS[T.fan][k] + CH / 2, a: TILTS[T.fan][k], s: 1, o: 1, b: 0, dark: 0 });
const Yb = (T, S) => TOP + T.i * PITCH - S, Ye = T => TOP + T.j * EPITCH;
const R = { icon: 66, name: 92, y: 30, ny: 28.5, ks: 22 / 24, ns: 17 / 20 };

/* the drawn state of one tile. p: 0 browse, 1 edit. The mark and the name are one object that travels. */
const rest = (T, S, p = 0) => ({
  x: 0, y: mix(Yb(T, S), T.sys ? Yb(T, S) : Ye(T), p), h: mix(HB, HE, p), r: mix(28, 16, p), g: mix(.105, .18, p), plate: 1, o: 1, b: 0, k: 1, z: T.i,
  ix: mix(T.ix, R.icon, p), iy: mix(34, R.y, p), is: mix(1, R.ks, p), nx: mix(T.nx, R.name, p), ny: mix(34, R.ny, p), ns: mix(1, R.ns, p),
  io: 1, no: 1, co: 1 - win(p, 0, .3), nb: 0, cards: [0, 1, 2, 3].map(k => home(T, k)), grip: 0, trash: 0, line: 0, gx: 0, tx: 0, row: 0, rb: 0, ry: 0,
});
const tools = (s, p, a = .5, b = .95) => { s.grip = s.trash = win(p, a, b); s.gx = -10 * (1 - s.grip); s.tx = 10 * (1 - s.trash); s.line = win(p, .72, 1); };

/* Today, as the app does it: the old face blurs out while the new row blurs in, on one 0.3 s spring */
function today(T, S, c) {
  const p = c.row(0), s = rest(T, S, 0); s.y = mix(Yb(T, S), T.sys ? Yb(T, S) - (S ? S * p : 0) : Ye(T), p);
  if (T.sys) { s.o = 1 - p; s.b = 6 * p; return s; }
  s.y = mix(Yb(T, S), Ye(T), p); s.h = mix(HB, HE, p); s.r = mix(28, 16, p); s.g = mix(.105, .18, p);
  s.io = s.no = s.co = 1 - p; s.nb = 6 * p; s.cards.forEach(k => { k.o = 1 - p; k.b = 6 * p; });
  s.row = s.grip = s.trash = p; s.line = p > 0 ? 1 : 0; s.lineO = p; s.rb = 6 * (1 - p); s.ry = s.h / 2 - 30; return s;
}
/* tiles stay in one column while they close, so nothing slides over anything */
function column(S, c, shut) {
  let y = TOP - S * (1 - win(c.row(0), .3, 1)); return TILES.map(T => { const p = c.row(T.i), [h, gap] = shut(T, p), at = y; y += h + gap; return { p, y: at, h }; });
}
/* one column that moves up while it closes: the tiles you can't edit leave under the header */
function rollUp(S, c, height, q = p => p) {
  let y = mix(TOP - S, TOP - F * EPITCH, q(c.row(0))); return TILES.map(T => { const p = c.row(T.i), h = height(p), at = y; y += h + mix(10, 8, p); return { p, y: at, h }; });
}
const under = (T, s, y, h, p) => { s.o = T.lead ? cl((y + h / 2 - 110) / 50) : 1 - win(p, 0, .4); };

/* where your own collections start, and if the name of the first one is on the screen at the tap */
const ownTop = S => TOP + F * PITCH - S, near = S => ownTop(S) + 34 < 770, RISE = 90;

const CONCEPTS = [
  { id: 'short', name: 'Pocket, shorter', line: 'What you can edit closes. The rest leaves together.', lag: .02, together: true,
    r: S => [.34, near(S) ? cl(.4 + (Math.abs(ownTop(S) - TOP) - 400) / 2000, .4, .5) : .4],
    all(S, c) { const P = c.page, shut = near(S); let y = mix(ownTop(S), TOP, c.own(0)); const top = y;
      return TILES.map(T => { const p = T.sys ? P : c.own(T.j), s = rest(T, S, T.sys ? 0 : shut ? p : 1);
        /* the ones you can't edit: one block, no motion of its own. It rides on your first collection, or moves up a little when none is on screen */
        if (T.sys) { s.y = !shut ? Yb(T, S) - RISE * P : T.lead ? top - (F - T.i) * PITCH : y; s.o = 1 - win(P, 0, shut ? .42 : .46); if (shut) s.o *= mix(1, cl((s.y - 58) / 44), win(P, 0, .12)); return s; }
        s.line = 1;
        /* none of yours on screen: they come as finished rows, from the side where they were */
        if (!shut) { s.y = Ye(T) + RISE * (1 - p); s.o = win(c.own(T.j, [.24, .4]), .14, .56); /* on Done the rows go first, so no name shows through a tile that comes back */ s.co = 0; s.cards.forEach(k => { k.o = 0; }); s.grip = s.trash = 1; return s; }
        s.y = y; y += s.h + mix(10, 8, p); const d = win(p, 0, .8); s.cards.forEach(k => { k.y += 58 * d; }); tools(s, p); s.gx = s.tx = 0; s.line = 1; s.lineO = s.grip; return s; }); } },
  { id: 'stay', name: 'Tiles stay', line: 'The tiles keep their size. The tools appear on them.', r: .3, lag: .02, together: true,
    all(S, c) { return TILES.map(T => { const p = c.row(T.i), s = rest(T, S, 0); if (T.sys) { s.o = mix(1, .4, p); return s; }
        s.g = mix(.105, .13, p); s.cards.forEach(k => { k.dark = .5 * p; }); s.co = 1 - win(p, 0, .5); s.grip = s.trash = win(p, .2, .9); s.gx = -10 * (1 - p); s.tx = 10 * (1 - p); s.ry = 4;
        s.line = 1; s.lineO = s.grip; s.lx = T.nx; s.ly = 47; s.lw = T.nw; return s; }); } },
  { id: 'pocket', name: 'Pocket', line: 'Each tile closes over its cards.', r: .5, lag: .03,
    all(S, c) { const col = rollUp(S, c, p => mix(HB, HE, p));
      return TILES.map((T, i) => { const { p, y, h } = col[i], s = rest(T, S, T.sys ? 0 : p); Object.assign(s, { y, h, r: mix(28, 16, p), g: mix(.105, .18, p) });
        const d = win(p, 0, .8); s.cards.forEach(k => { k.x = mix(k.x, W / 2, .3 * d); k.y += 58 * d; k.a *= 1 - .6 * d; k.dark = .55 * d; }); s.co = 1 - win(p, 0, .3);
        if (T.sys) { s.iy = s.ny = mix(34, 30, p); if (c.any) under(T, s, y, h, p); } else tools(s, p); return s; }); } },
  { id: 'disc', name: 'Into the disc', line: 'The cards go into the coloured disc.', r: .56, lag: .03,
    all(S, c) { const col = rollUp(S, c, p => mix(HB, HE, win(p, .15, 1)), p => win(p, .15, 1));
      return TILES.map((T, i) => { const { p, y, h } = col[i], u = win(p, .34, 1), s = rest(T, S, T.sys ? 0 : u); Object.assign(s, { y, h, r: mix(28, 16, p), g: mix(.105, .18, u) });
        s.cards.forEach((k, n) => { const e = .035 * n, dx = win(p, e, e + .4), dy = win(p, .12 + e, .52 + e); k.x = mix(k.x, s.ix, dx); k.y = mix(k.y, s.iy, dy); k.s = mix(1, .2, dy); k.a *= 1 - dx; k.o = 1 - win(dy, .8, 1); });
        s.is *= 1 + .24 * bump(p, .3, .85); s.co = 1 - win(p, 0, .25); if (T.sys) { if (c.any) under(T, s, y, h, p); } else tools(s, p, .6, .98); return s; }); } },
  { id: 'aside', name: 'Pulled aside', line: 'Everything moves left. The tools follow.', r: .46, lag: .025,
    all(S, c) { const col = column(S, c, (T, p) => { const u = win(p, .3, 1); return T.sys ? [mix(HB, 0, u), mix(10, 0, u)] : [mix(HB, HE, mix(p, u, .5)), mix(10, 8, u)]; });
      return TILES.map((T, i) => { const { p, y, h } = col[i], s = rest(T, S, T.sys ? 0 : p); Object.assign(s, { y, h: T.sys ? Math.max(h, 1) : h, g: T.sys ? .105 : mix(.105, .18, p) });
        if (T.sys) { s.h = HB; s.x = -(W + 40) * win(p, 0, .56); s.y = Yb(T, S); return s; }
        s.cards.forEach((k, n) => { const d = win(p, .03 * n, .62 + .05 * n); k.x -= 300 * d; k.a -= 5 * Math.sin(Math.PI * d); });
        tools(s, p, .4, .95); s.gx = 0; s.tx = 46 * (1 - win(p, .3, 1)); return s; }); } },
  { id: 'names', name: 'Only names stay', line: 'All but the names goes out of focus.', r: .68, lag: .02, together: true,
    all(S, c) { return TILES.map(T => { const p = c.row(T.i), u = win(p, .22, .92), out = win(p, 0, .42), back = win(p, .55, 1), s = rest(T, S, T.sys ? 0 : u);
        s.cards.forEach(k => { k.o = 1 - out; k.b = 10 * out; k.s = 1 - .06 * out; }); s.h = T.sys ? HB : mix(HB, HE, u); s.y = T.sys ? Yb(T, S) : mix(Yb(T, S), Ye(T), u); s.r = mix(28, 16, u);
        if (T.sys) { s.o = 1 - win(p, .1, .5); s.b = 8 * win(p, .1, .5); s.co = 1; return s; }
        s.plate = p < .5 ? 1 - out : back; s.g = p < .5 ? .105 : .18; s.co = 1 - win(p, 0, .3); tools(s, p, .6, 1); return s; }); } },
  { id: 'pile', name: 'One pile', line: 'The tiles gather, then deal out as rows.', r: .72, lag: .018, together: true,
    all(S, c) { const list = TILES.map(T => { const p = c.row(T.sys ? 0 : T.j), A = win(p, 0, .55), B = win(p, .45, 1), depth = T.sys ? 2 : Math.min(T.j, 2), s = rest(T, S, T.sys ? 0 : B), pileY = TOP + 8 * depth;
        s.y = mix(mix(Yb(T, S), pileY, A), T.sys ? pileY : Ye(T), B); s.h = mix(HB, HE, win(p, .1, .6)); s.r = mix(28, 16, win(p, .1, .6)); s.k = 1 - .045 * depth * A * (1 - B); s.g = mix(.105, .18, A);
        s.z = T.sys ? T.i - 20 : 10 - T.j; const d = win(p, 0, .4); s.cards.forEach(k => { k.y += 40 * d; k.o = 1 - win(p, .15, .45); }); s.co = 1 - win(p, 0, .25);
        if (T.sys) s.o = 1 - win(p, .12, .4); else tools(s, p, .62, .98); return s; });
      for (let i = F + 1; i < F + OWN.length; i++) { const s = list[i], a = list[i - 1], hid = cl((a.y + a.h - s.y) / 34); s.g = mix(s.g, .115, hid); s.io = Math.min(s.io, 1 - hid); s.no = s.io < 1 ? s.io : s.no; s.cards.forEach(k => { k.o *= 1 - hid; }); s.grip *= 1 - hid; s.trash *= 1 - hid; s.line *= 1 - hid; } return list; } },
  { id: 'key', name: 'From the pencil', line: 'Nothing moves. The edit page opens from the key.', r: .8, lag: 0, two: true,
    all(S, c, page) { return TILES.map(T => { const s = rest(T, S, page); if (page) { if (T.sys) s.o = 0; else { tools(s, 1); s.y = Ye(T); } } return s; }); } },
];
const TODAY = { id: 'today', name: 'Today', line: 'The old face blurs out while the new row blurs in.', r: .3, lag: 0, all: (S, c) => TILES.map(T => today(T, S, c)) };

/* ---- drawing ---- */
const img = (n, cls = 'a') => { const e = new Image(); e.src = SRC[n]; e.className = cls; e.alt = ''; e.draggable = false; const z = SIZE[n]; if (z) { e.style.width = z[0] + 'px'; e.style.height = z[1] + 'px'; } return e; };
const div = (cls, css = '') => { const e = document.createElement('div'); e.className = cls; e.style.cssText = css; return e; };
const set = (e, k, v) => { const m = e.__s || (e.__s = {}); if (m[k] !== v) { m[k] = v; e.style[k] = v; } };
const look = (e, o, b = 0) => { o = cl(o); set(e, 'opacity', o.toFixed(3)); set(e, 'visibility', o < .004 ? 'hidden' : 'inherit'); set(e, 'filter', b > .1 && o > .004 ? `blur(${b.toFixed(2)}px)` : 'none'); };
const n2 = x => +x.toFixed(2);
/* Apple's continuous corner, the same curve as RoundedRectangle(style: .continuous) */
function shape(w, h, r) { r = Math.min(r, h / 3.06); const a = 1.52866483 * r, b = 1.08849296 * r, c = .86840694 * r, d = .63149379 * r, e = .37282383 * r, f = .16905956 * r, g = .07491139 * r, P = (...v) => v.map(n2).join(' ');
  return `M${P(a, 0)}L${P(w - a, 0)}C${P(w - b, 0, w - c, 0, w - d, g)}C${P(w - e, f, w - f, e, w - g, d)}C${P(w, c, w, b, w, a)}L${P(w, h - a)}C${P(w, h - b, w, h - c, w - g, h - d)}C${P(w - f, h - e, w - e, h - f, w - d, h - g)}C${P(w - c, h, w - b, h, w - a, h)}L${P(a, h)}C${P(b, h, c, h, d, h - g)}C${P(e, h - f, f, h - e, g, h - d)}C${P(0, h - c, 0, h - b, 0, h - a)}L${P(0, a)}C${P(0, b, 0, c, g, d)}C${P(f, e, e, f, d, g)}C${P(c, 0, b, 0, a, 0)}Z`; }

class List {
  constructor(host) {
    this.e = div('list'); host.append(this.e);
    this.t = TILES.map(T => { const t = { e: div('tile'), plate: div('plate'), cards: [], T }; t.e.append(t.plate);
      for (let k = 3; k >= 0; k--) { const c = t.cards[k] = { e: div('mini') }; c.e.append(img(`mini-${T.id}-${k}`)); c.dark = div('dark'); c.e.append(c.dark); t.e.append(c.e); }
      t.icon = img('icon-' + T.id); t.name = img('name-' + T.id, 'a left'); t.count = img('count-' + T.id); t.e.append(t.icon, t.name, t.count);
      if (!T.sys) { t.mark = img('icon-' + T.id); t.row = img('row-' + T.id, 'a left'); t.grip = img('grip'); t.trash = img('trash'); t.line = div('dash', `width:${T.rw}px`); t.e.append(t.mark, t.row, t.grip, t.trash, t.line); }
      this.e.append(t.e); return t; });
  }
  draw(states) {
    states.forEach((s, i) => { const t = this.t[i], T = t.T, away = s.o < .004 || s.y > 820 || s.y + s.h < -10 || s.x < -W - 30; set(t.e, 'visibility', away ? 'hidden' : 'inherit'); if (away) return;
      set(t.e, 'transform', `translate(${n2(24 + s.x)}px,${n2(s.y)}px) scale(${s.k.toFixed(4)})`); set(t.e, 'transformOrigin', `50% ${n2(s.h)}px`); set(t.e, 'zIndex', String(s.z + 30)); set(t.e, 'opacity', s.o.toFixed(3)); set(t.e, 'filter', s.b > .1 ? `blur(${s.b.toFixed(2)}px)` : 'none');
      set(t.e, 'clipPath', s.h < .5 ? 'inset(100%)' : `path("${shape(W, s.h, s.r)}")`); set(t.e, 'height', n2(s.h) + 'px'); set(t.plate, 'background', grey(s.g)); set(t.plate, 'opacity', s.plate.toFixed(3));
      s.cards.forEach((k, n) => { const c = t.cards[n], gone = k.o < .004 || k.y - 60 * k.s > s.h; look(c.e, gone ? 0 : k.o, k.b); if (gone) return; set(c.e, 'transform', `translate(${n2(k.x - 44)}px,${n2(k.y - 56.2)}px) rotate(${n2(k.a)}deg) scale(${k.s.toFixed(4)})`); set(c.dark, 'opacity', k.dark.toFixed(3)); });
      const done = !T.sys && Math.abs(s.nx - R.name) < .01 && s.no === 1;
      look(t.icon, s.io, s.nb); set(t.icon, 'transform', `translate(${n2(s.ix - 12)}px,${n2(s.iy - 12)}px) scale(${s.is.toFixed(4)})`);
      look(t.name, done ? 0 : s.no, s.nb); set(t.name, 'transform', `translate(${n2(s.nx)}px,${n2(s.ny - 12)}px) scale(${s.ns.toFixed(4)})`);
      look(t.count, s.co, s.nb); set(t.count, 'transform', `translate(${n2(s.nx + (T.nw + 6) * s.ns)}px,${n2(s.ny - 12)}px) scale(${s.ns.toFixed(4)})`);
      if (T.sys) return;
      const y = s.ry; look(t.mark, s.row, s.rb); set(t.mark, 'transform', `translate(54px,${n2(18 + y)}px) scale(${R.ks})`); look(t.row, done ? 1 : s.row, done ? 0 : s.rb); set(t.row, 'transform', `translate(${R.name}px,${n2(R.ny - 10.17 + y)}px)`);
      look(t.grip, s.grip, s.rb); set(t.grip, 'transform', `translate(${n2(22.5 + s.gx)}px,${n2(21 + y)}px)`); look(t.trash, s.trash, s.rb); set(t.trash, 'transform', `translate(${n2(279 + s.tx)}px,${n2(8 + y)}px)`);
      look(t.line, s.lineO ?? 1, s.lineO === undefined ? 0 : s.rb); set(t.line, 'transform', `translate(${n2(s.lx ?? R.name)}px,${n2(s.ly ?? 41 + y)}px)`); set(t.line, 'width', (s.lw ?? T.rw) + 'px'); set(t.line, 'clipPath', `inset(0 ${n2(100 * (1 - s.line))}% 0 0)`); });
  }
}
const FADE = (() => { const veil = t => ((1 - t) ** 2 * (1 + 2 * t)) ** 1.6; return `linear-gradient(${Array.from({ length: 17 }, (_, i) => `rgba(15,15,15,${(1 - veil(1 - i / 16)).toFixed(3)}) ${(i / 16 * 100).toFixed(1)}%`).join(',')})`; })();

class Phone {
  constructor(host, concept) {
    this.c = concept; const S = this.S = div('scr'); host.append(S);
    if (concept.two) { this.pa = div('layer'); this.pb = div('layer'); S.append(this.pa, this.pb); this.a = new List(this.pa); this.b = new List(this.pb); } else this.a = new List(S);
    const f = div('fade', `background:${FADE}`); S.append(f); const st = img('status'); st.style.cssText = 'width:375px;height:44px;opacity:.92'; S.append(st);
    const mid = (e, x, y, n) => { e.style.left = x - SIZE[n][0] / 2 + 'px'; e.style.top = y - SIZE[n][1] / 2 + 'px'; S.append(e); return e; };
    this.t1 = mid(img('t-browse'), 187.5, 74, 't-browse'); this.t2 = mid(img('t-edit'), 187.5, 74, 't-edit'); this.x = mid(img('k-close'), 48, 74, 'k-close');
    this.key = document.createElement('button'); this.key.className = 'key'; this.key.setAttribute('aria-label', 'Edit or Done'); this.white = div('white'); this.g1 = img('g-pencil', 'g'); this.g2 = img('g-check', 'g'); this.key.append(this.white, this.g1, this.g2); S.append(this.key);
    this.key.onclick = e => { e.stopPropagation(); tap(); };
    if (concept.id === 'stay') { this.low = div('low', `background:${FADE}`); S.append(this.low); }
    this.add = img('new'); this.add.style.left = '4px'; this.add.style.top = 812 - 34 - 8 - 56 - 20 + 'px'; S.append(this.add);
    this.dot = div('dot'); S.append(this.dot);
  }
  draw(ev, t, S, calm) {
    const C = this.c, r = calm ? .3 : typeof C.r === 'function' ? C.r(S) : C.r, now = C.id === 'today' && !calm, first = Math.floor(S / PITCH), nth = (n, r2 = r) => { const d = C.lag * cl(n, 0, 5); return follow(ev, t, r2, C.together ? [0, d] : d); }, c = { row: i => nth(i - first), own: (j, r2) => nth(j - Math.max(0, first - F), r2) }, P = c.page = follow(ev, t, r); c.any = P > 0;
    if (calm) { const E = CONCEPTS.find(x => x.two), s = C.id === 'stay' ? C.all(S, { row: () => +(P >= .5) }) : E.all(S, c, +(P >= .5)); const f = Math.abs(2 * P - 1); (this.pa || this.a.e).style.opacity = 1; this.a.e.style.opacity = f; if (this.pb) { this.pb.style.visibility = 'hidden'; this.pa.style.webkitMaskImage = this.pa.style.maskImage = 'none'; } this.a.draw(s); }
    else if (C.two) { this.a.e.style.opacity = 1; this.a.draw(C.all(S, c, 0)); this.b.draw(C.all(S, c, 1)); const e = 70, R0 = mix(-30, 800, sm(P) * .4 + P * .6), at = 'circle at 327px 74px', soft = [0, .1, .28, .5, .72, .9, 1].map((o, i) => [o, i / 6]);
      const g = inv => `radial-gradient(${at},${soft.map(([o, u]) => `rgba(0,0,0,${inv ? o : 1 - o}) ${n2(Math.max(0, R0 + e * u))}px`).join(',')})`; set(this.pb, 'visibility', P > 0 ? 'inherit' : 'hidden'); set(this.pa, 'visibility', P < 1 ? 'inherit' : 'hidden'); const mid = P > 0 && P < 1; for (const [e2, inv] of [[this.pa, 1], [this.pb, 0]]) { set(e2, 'maskImage', mid ? g(inv) : 'none'); set(e2, 'webkitMaskImage', mid ? g(inv) : 'none'); } }
    else { this.a.e.style.opacity = 1; this.a.draw(C.all(S, c)); }
    const H = follow(ev, t, .2, 0, 'ease');
    if (now) { look(this.t1, 1 - H); look(this.t2, H); } else { look(this.t1, 1 - win(H, 0, .6)); look(this.t2, win(H, .4, 1)); }
    look(this.x, 1 - H, 2 * H); set(this.x, 'transform', `scale(${n2(1 - .04 * H)})`); set(this.white, 'opacity', H.toFixed(3));
    look(this.g1, 1 - H, 4 * H); look(this.g2, H, 4 * (1 - H)); set(this.g1, 'transform', `scale(${n2(1 - .4 * H)})`); set(this.g2, 'transform', `scale(${n2(.6 + .4 * H)})`);
    const K = now || calm ? P : win(P, .45, 1); look(this.add, now || calm ? K : K > 0 ? 1 : 0, now ? 6 * (1 - K) : 0); set(this.add, 'transform', now || calm ? 'none' : `translateY(${n2(112 * (1 - K))}px)`);
    if (this.low) set(this.low, 'opacity', K.toFixed(3)); const e = ev.filter(e => e.t <= t + .16).pop(), d = e ? t - e.t : 9; set(this.dot, 'opacity', (e && !e.own ? win(d, -.16, -.04) * (1 - win(d, .06, .26)) : 0).toFixed(3)); set(this.key, 'transform', `scale(${n2(1 - .06 * (e ? win(d, -.05, 0) * (1 - win(d, .05, .2)) : 0))})`);
  }
}

/* ---- the clock ---- */
const DEMO = [{ t: .7, to: 1 }, { t: 2.5, to: 0 }], opt = { speed: q.get('speed') || '1', from: q.get('from') || 'top', langs: q.get('langs') || 'two', calm: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'on' : 'off' };
let ev = DEMO, len = 4.1, t = 0, playing = !q.has('t'), live = false, view = q.get('c') || 'all', phones = [];
const S0 = () => opt.from === 'top' ? 0 : F * PITCH + 51.2;
function fill() { TILES = lay(opt.langs); F = TILES.findIndex(T => !T.sys); }
function tap() { const at = t, on = ev.filter(e => e.t <= at).pop()?.to || 0; ev = ev.filter(e => e.t <= at).concat({ t: at, to: 1 - on, own: 1 }); live = true; len = at + 1.6; playing = true; $('back').hidden = false; marks(); frame(); }
function marks() { $('marks').innerHTML = ev.map(e => `<button style="left:${e.t / len * 100}%" data-t="${e.t}">${e.to ? 'Edit' : 'Done'}</button>`).join(''); $('marks').querySelectorAll('button').forEach(b => b.onclick = () => { t = +b.dataset.t; playing = false; frame(); }); $('range').max = len; }
function frame() { phones.forEach(p => p.draw(ev, t, S0(), opt.calm === 'on')); $('range').value = t; $('time').textContent = t.toFixed(2) + ' s'; $('glyph').setAttribute('d', playing ? 'M15 14h5v16h-5zM24 14h5v16h-5z' : 'M17 13.5v17l14-8.5z'); $('play').setAttribute('aria-label', playing ? 'Pause' : 'Play'); }
function build() {
  const all = view === 'all', main = document.querySelector('main'); main.className = all ? 'all' : 'one'; const stage = $('stage'); stage.innerHTML = ''; phones = [];
  (all ? [TODAY, ...CONCEPTS] : [TODAY, CONCEPTS.find(c => c.id === view)]).forEach(c => { const f = document.createElement('figure'), w = div('pw'), cap = document.createElement(all && c !== TODAY ? 'button' : 'div'); cap.className = 'cap'; cap.innerHTML = `<b>${c.name}</b><span>${c.line}</span>`; f.append(w, cap); stage.append(f); phones.push(new Phone(w, c)); if (all && c !== TODAY) { cap.onclick = w.onclick = () => go(c.id); } });
  $('names').innerHTML = [['all', 'All'], ...CONCEPTS.map(c => [c.id, c.name])].map(([id, n]) => `<button class="tg" data-c="${id}" aria-pressed="${id === view}">${n}</button>`).join(''); $('names').querySelectorAll('button').forEach(b => b.onclick = () => go(b.dataset.c));
  size(); frame();
}
function go(v) { view = v; reset(); build(); scrollTo(0, 0); }
function reset() { ev = DEMO; len = 4.1; t = 0; live = false; playing = true; $('back').hidden = true; marks(); }
function size() { document.querySelectorAll('.pw').forEach(w => w.firstChild.style.setProperty('--k', w.clientWidth / 375)); }
document.querySelectorAll('[data-k]').forEach(g => { const k = g.dataset.k, paint = () => g.querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === opt[k])); g.querySelectorAll('button').forEach(b => b.onclick = () => { opt[k] = b.dataset.v; paint(); if (k === 'langs') { fill(); build(); } else frame(); }); paint(); });
$('play').onclick = () => { if (!playing && t >= len - .01) t = 0; playing = !playing; frame(); };
$('range').oninput = e => { playing = false; t = +e.target.value; frame(); };
$('back').onclick = () => { reset(); frame(); };
$('moreBtn').onclick = () => { const m = $('more'), o = m.hidden; m.hidden = !o; $('moreBtn').setAttribute('aria-expanded', o); };
addEventListener('resize', size); addEventListener('keydown', e => { if (e.code === 'Space' && e.target.tagName !== 'BUTTON') { e.preventDefault(); $('play').click(); } });
if (q.has('t')) t = +q.get('t'); fill(); marks(); build();
let last = 0; requestAnimationFrame(function loop(n) { const d = Math.min(.05, (n - last) / 1000); last = n; if (playing) { t += d * +opt.speed; if (t >= len) { if (live) { t = len; playing = false; } else t = 0; } frame(); } requestAnimationFrame(loop); });
window.seek = (x, c) => { playing = false; t = x; if (c && c !== view) { view = c; build(); } frame(); };
