const CW = 325, CH = 457, RATIO = CH / CW, INK = grey(.88), KEYY = 744, HINT = 'Swipe to remove from collection';
const NAMES = { short: 'Wine tasting', long: 'A long dinner with wine people' }; let NAME = 'short';
const LEANS = [-3, 3.4, 4.2, 2.6, -5, -4.4, -5.6, 3.2, 3.6, 2.2, -3.4, -2.8, -3.8, 4.4, 3, 2.8, -2.4, -4.6, -3.2, 3.8, 2.4];
let CALM = false; /* reduced motion: nothing travels, two states fade into each other */
/* where the eight cards lie in the small tile, from its top left corner */
const SPOTS = [[50, 56, -4], [49, 146, 3], [52, 226, -5], [150, -32, -4], [178, 204, 4], [280, 30, 4], [282, 114, -3.5], [279, 202, 3]], SMALL = 88;

/* the name on as many lines as it needs, as large as it can be */
function setName(max, lines, from, least, lead = .98) {
  const W = NAMES[NAME].split(' '); for (let s = from; ; s -= 1) { const f = `800 ${s}px`, ls = -s * .025, sp = measure(' ', f, ls), out = [[]]; let w = 0; for (const x of W) { const n = measure(x, f, ls); if (out.at(-1).length && w + sp + n > max) { out.push([]); w = 0; } out.at(-1).push([x, n]); w += (w ? sp : 0) + n; } if ((out.length <= lines && out.every(l => l.reduce((a, x) => a + x[1], 0) + sp * (l.length - 1) <= max + .5)) || s <= least) return { size: s, lead: s * lead, lines: out.map(l => { let x = 0; const o = l.map(([t, n]) => { const p = { t, x }; x += n + sp; return p; }); return { w: x - sp, words: o }; }) }; }
}
/* every word of the name with its place; y is the first baseline */
const placeName = (N, x, y, align) => N.lines.flatMap((l, j) => l.words.map(w => ({ t: w.t, x: x + w.x - (align === 'center' ? l.w / 2 : 0), y: y + j * N.lead, s: N.size, j })));
/* the same name for the tile, with the same line breaks: on the way it only gets smaller, no word changes its line */
function tileName(words) {
  const L = []; for (const w of words) (L[w.j] ??= []).push(w.t); const from = L.length > 1 ? 23 : 20; for (let s = from; ; s -= .5) { const f = `800 ${s}px`, ls = -s * .025, sp = measure(' ', f, ls), lines = L.map(a => { let x = 0; const words = a.map(t => { const p = { t, x }; x += measure(t, f, ls) + sp; return p; }); return { w: x - sp, words }; }); if (lines.every(l => l.w <= 140) && lines.length * s * 1.04 <= 84 || s <= 12) return { size: s, lead: s * 1.04, lines }; }
}

/* the springs of the app: a page opens in 0.42 and goes back a little faster, a gap closes in 0.42, the pile arrives in 0.6. No bounce. */
const OPEN = .42, CLOSE = .38, GAP = .42, COME = .6, KICK = 3;
/* the pull of a scroll past its end, as on the phone, and back */
const pull = x => Math.sign(x) * 812 * (1 - 1 / (Math.abs(x) * .55 / 812 + 1)), unpull = y => Math.sign(y) * (1 / (1 - Math.min(.95, Math.abs(y) / 812)) - 1) * 812 / .55;

class Phone {
  constructor(host, C) { this.C = C; [this.cv, this.g] = leaf(1, 1); this.g = this.cv.getContext('2d', { alpha: false }); [this.lc, this.l] = leaf(1, 1); [this.mc, this.m] = leaf(1, 1); host.append(this.cv); this.scene(); }
  size(k, dpr) { this.k = k; this.base = null; const S = this.S = k * dpr; for (const c of [this.cv, this.lc, this.mc]) { c.width = Math.round(375 * S); c.height = Math.round(812 * S); } this.cv.style.width = 375 * k + 'px'; this.cv.style.height = 812 * k + 'px'; /* medium: the high setting costs up to 45 ms a frame here and looks the same, the pictures are already at their size */ this.g.imageSmoothingQuality = this.l.imageSmoothingQuality = this.m.imageSmoothingQuality = 'medium'; this.px = Math.ceil(this.C.w * S); /* every picture once before the first play, so no frame waits for one */ for (const t of [1.5, 3.6, 5.35, 6.2, 7.2]) this.draw(t); }
  /* a value goes to its place; with reduced motion it is there at once and draw() fades the two states */
  mv(k, t, to, r, d = 1, v = 0) { CALM ? k.set(t, to) : k.go(t, to, r, d, v); }
  blend(t, page) { if (CALM) this.cuts.push({ t, page }); }
  /* the whole story on one clock: the words come, one goes, a scroll there and back, save, open again */
  scene() {
    const C = this.C, T = x => new Track(x); this.v = {}; for (const [n, x] of Object.entries({ o: 1, s: 0, li: 0, nm: 0, ch: 0, un: 0, ks: 0, ku: 0, tp: 0, fx: 187, fy: 500, fo: 0 })) this.v[n] = T(x); this.fit = C.fit(); const v = this.v, h = this.h;
    const lanes = C.lanes.map(() => []); for (let i = 0; i < 20; i++) lanes[C.order[i % C.order.length]].push(i); this.past = [{ t: -1, lanes, map: {} }]; this.marks = []; this.cuts = [];
    const w = this.past[0]; this.c = WORDS.map((_, i) => { const p = this.slot(w, i); return { x: T(p.x), y: T(p.y), l: T(p.l), a: T(1), lt: T(0), up: T(0), pr: T(0) }; });
    this.mark(0, 'The words come'); v.li.tween(0, 1, 1.1, SLOW); v.nm.tween(0, 1, .5); v.ch.tween(.05, 1, .25);
    /* solid cards from below the glass; the first one starts first, the gaps between the starts get shorter */
    WORDS.map((_, i) => ({ i, p: this.slot(w, i) })).filter(e => e.p.y < 812 + h / 2).sort((a, b) => C.near ? C.near(a.p) - C.near(b.p) : a.p.y - b.p.y).forEach(({ i, p }, j) => {
      const c = this.c[i], lane = this.laneOf(w, i), r = w.lanes[lane].indexOf(i);
      if (CALM) { c.a.x0 = 0; c.a.tween(.1, 1, .25); c.lt.tween(.1, 1, .4); return; }
      if (C.fan) { const n = Math.min(j, 9), d = .28 + .055 * n * (1 - .03 * n); c.a.x0 = 0; c.y.x0 = p.y + 64; c.l.x0 = p.l * .3; c.a.tween(d, 1, .24); c.y.go(d, p.y, COME); c.l.go(d, p.l, COME); return; }
      const f = C.from?.(p, lane, r, h) ?? { x: mix(187.5, p.x, .75), y: 812 + h / 2 + 24, l: p.l + Math.sign(p.l) * 7 }, d = .12 + .28 * (1 - Math.exp(-j / 4)); for (const k of ['x', 'y', 'l']) { c[k].x0 = f[k]; c[k].go(d, p[k], COME); } c.lt.tween(d + .3, 1, .6, SLOW);
    });
    for (const c of this.c) if (!c.lt.ev.length) c.lt.x0 = 1;
    const tap = (t, x, y) => { v.fx.set(t - .16, x); v.fy.set(t - .16, y); v.fo.tween(t - .16, 1, .1); }, lift = t => v.fo.tween(t, 0, .16);
    let t = 2; const i = this.nearest(t, ...(C.target ?? [289, 400])), c = this.c[i], X = c.x.at(t), Y = c.y.at(t), L = c.l.at(t); this.mark(t, 'Remove a word'); tap(t, X, Y); c.up.tween(t, 1, .1); for (let j = 1; j <= 12; j++) { const u = (j / 12) ** 1.6, q = t + .2 * j / 12; c.x.set(q, X + 90 * u); c.l.set(q, L + 4 * u); v.fx.set(q, X + 90 * u); } lift(t + .2); this.drop(t + .2, i, 1, 720);
    const far = Math.min(this.max(this.was(t + .3)), C.scroll ?? 430); if (far > 40) { this.mark(3.1, 'Scroll'); for (const [t0, a, b, y0] of [[3.1, 0, far, 560], [4.2, far, 0, 300]]) { const D = (b - a) * .4, T0 = .24; tap(t0, 262, y0); for (let j = 1; j <= 14; j++) { const u = (j / 14) ** 1.5, q = t0 + T0 * j / 14; v.s.set(q, a + D * u); v.fy.set(q, y0 - D * u); } lift(t0 + T0); v.s.glide(t0 + T0, b, (b - a - D) / (1.5 * D / T0)); } }
    t = 5.3; tap(t, 200, KEYY + 4); v.ks.tween(t - .06, 1, .09); v.ks.tween(t + .05, 0, .2); lift(t + .05); v.s.set(t - .2, 0); this.save(t); this.mark(t, 'Save');
    t = 6.4; tap(t, 187, 430); v.tp.tween(t - .06, 1, .1); v.tp.tween(t + .03, 0, .2); lift(t + .04); this.open(t + .03); this.mark(t, 'Open again'); this.len = 7.4;
  }
  /* the light with its grain, one picture at the size of the glass */
  lit() { const [cv, g] = leaf(this.cv.width, this.cv.height); g.drawImage(this.C.img ??= light(this.C.ground), 0, 0, cv.width, cv.height); g.fillStyle = g.createPattern(grain(), 'repeat'); g.fillRect(0, 0, cv.width, cv.height); return cv; }
  mark(t, n) { this.marks.push([t, n]); }
  was(t) { let w = this.past[0]; for (const x of this.past) if (x.t <= t) w = x; else break; return w; }
  set(t, p) { const w = { ...this.was(t), ...p, t }; this.past = this.past.filter(x => x.t < t); this.past.push(w); return w; }
  laneOf(w, i) { return w.lanes.findIndex(l => l.includes(i)); }
  slot(w, i) { const c = this.laneOf(w, i); if (c < 0) return null; const r = w.lanes[c].indexOf(i), p = this.C.slot(c, r, this.fit); return { ...p, l: p.l ?? LEANS[(i * 5 + c) % LEANS.length] * (this.C.calm ?? 1) }; }
  get h() { return this.C.w * RATIO; }
  kept(w) { return w.lanes.flat().length; }
  max(w) { let y = 0; w.lanes.forEach((l, c) => { if (l.length) y = Math.max(y, this.C.slot(c, l.length - 1, this.fit).y + this.h / 2); }); return Math.max(0, y + 8 - (this.C.end ?? 660)); }
  nearest(t, x, y) { const w = this.was(t), s = this.v.s.at(t); return w.lanes.flat().map(i => [Math.hypot(this.c[i].x.at(t) - x, this.c[i].y.at(t) - s - y), i]).sort((a, b) => a[0] - b[0])[0][1]; }
  aim(t, w, but = -1, r = GAP) { for (let i = 0; i < 20; i++) { if (i === but) continue; const p = this.slot(w, i), c = this.c[i]; if (!p) continue; for (const k of ['x', 'y', 'l']) if (Math.abs(c[k].goal(t) - p[k]) > .01 || Math.abs(c[k].at(t) - p[k]) > .01) this.mv(c[k], t, p[k], r); if (c.a.goal(t) < 1) c.a.tween(t, 1, .2); if (c.lt.goal(t) < 1) c.lt.tween(t, 1, .4); if (c.up.goal(t)) c.up.tween(t, 0, .3, LIN); } const m = this.max(w); if (this.v.s.goal(t) > m) this.mv(this.v.s, t, m, GAP); }
  /* one card goes, only its own row of cards closes up */
  drop(t, i, dir, vx = 0) { const w = this.was(t), lanes = w.lanes.map(l => l.filter(j => j !== i)), long = lanes.reduce((a, l, c) => l.length > lanes[a].length ? c : a, 0), short = lanes.reduce((a, l, c) => l.length < lanes[a].length ? c : a, 0); if (lanes[long].length - lanes[short].length > 1) lanes[short].push(lanes[long].pop()); const n = this.set(t, { lanes, prev: w }), c = this.c[i]; this.blend(t); c.up.set(t, 1); this.mv(c.x, t, 187 + dir * 430, .42, 1, vx); this.mv(c.l, t, dir * 14, .42); this.aim(t, n, i); this.v.un.tween(t, 1, .16); }
  undo(t) { const w = this.was(t); if (!w.prev) return; const n = this.set(t, { lanes: w.prev.lanes, prev: w.prev.prev }); this.blend(t); this.aim(t, n); if (!n.prev) this.v.un.tween(t, 0, .16); }
  /* where every card lies in the tile. A card keeps its column and its place in it, so no two cards cross. The cards before the eye fill the tile, the others lie on past its edge. */
  gather(t) {
    const C = this.C, w = this.was(t), s = this.v.s.at(t), map = {};
    if (C.fan) { const all = w.lanes.flat().map(i => ({ i, x: this.c[i].x.at(t), y: this.c[i].y.at(t) - s })).sort((a, b) => Math.abs(a.y - 420) - Math.abs(b.y - 420)).slice(0, 5); FAN.forEach(([x, y, l], j) => { if (!all.length) return; const X = x / TILE.w * 375, Y = 90 + (y + 30) / (TILE.h + 60) * 560; all.sort((a, b) => Math.hypot(a.x - X, a.y - Y) - Math.hypot(b.x - X, b.y - Y)); map[all.shift().i] = { x: TILE.x + x, y: TILE.y + y, l, w: 60, j }; }); return map; }
    const cols = w.lanes.map((_, c) => c).sort((a, b) => C.slot(a, 0, this.fit).x - C.slot(b, 0, this.fit).x), sets = cols.length === 2 ? [[3, 0, 1, 2], [5, 6, 7, 4]] : [[0, 1, 2], [3, 4], [5, 6, 7]];
    cols.forEach((c, q) => { const list = w.lanes[c], sp = sets[q].map(j => SPOTS[j]), n = Math.min(sp.length, list.length), y = list.map(i => this.slot(w, i).y - s); let k = 0, best = 1e9; for (let a = 0; a + n <= list.length; a++) { const e = Math.abs((y[a] + y[a + n - 1]) / 2 - 400); if (e < best) { best = e; k = a; } }
      list.forEach((i, r) => { const d = r - k, e = sp[cl(d, 0, n - 1)], off = d < 0 ? d * 100 : d >= n ? (d - n + 1) * 100 : 0; map[i] = { x: TILE.x + e[0], y: TILE.y + e[1] + off, l: this.slot(w, i).l * .75, w: SMALL }; }); });
    return map;
  }
  /* the page and all that lies on it is one thing with one spring; from rest it starts with a push, on the way it keeps its speed */
  turn(t, to) { const [x] = this.v.o.state(t), C = this.C; this.blend(t, true); if (C.fan) return this.mv(this.v.o, t, to, .56); this.mv(this.v.o, t, to, to ? OPEN : CLOSE, 1, Math.abs(x - (1 - to)) < .001 ? (to ? KICK : -KICK) : 0); }
  save(t) { const v = this.v; this.set(t, { map: this.gather(t) }); v.s.set(t, v.s.at(t)); this.turn(t, 0); v.ch.tween(t, 0, .09); }
  open(t) { this.turn(t, 1); this.v.ch.tween(t + .1, 1, .2); }
  cut(t) { [...Object.values(this.v), ...this.c.flatMap(c => Object.values(c))].forEach(x => x.cut(t)); this.past = this.past.filter(w => w.t <= t); this.marks = this.marks.filter(m => m[0] <= t); this.cuts = this.cuts.filter(x => x.t <= t); }
  settle(t) { const w = this.was(t), v = this.v; this.aim(t, w); for (const k of ['li', 'nm']) if (v[k].goal(t) < 1 || v[k].at(t) < 1) v[k].tween(t, 1, .4); if (v.o.goal(t) > .5) v.ch.tween(t, 1, .2); for (const k of ['fo', 'ks', 'tp']) v[k].tween(t, 0, .1); }
  order(w, i) { const c = this.laneOf(w, i); return c < 0 ? 900 : this.C.slot(c, w.lanes[c].indexOf(i), this.fit).y; }
  hit(t, x, y) { const w = this.was(t), s = this.v.s.at(t); let best = -1, z = -1e9; for (const i of w.lanes.flat()) { const c = this.c[i], X = x - c.x.at(t), Y = y - c.y.at(t) + s, a = -c.l.at(t) * Math.PI / 180; if (Math.abs(X * Math.cos(a) - Y * Math.sin(a)) > this.C.w / 2 || Math.abs(X * Math.sin(a) + Y * Math.cos(a)) > this.h / 2) continue; const o = this.order(w, i); if (o > z) { z = o; best = i; } } return best; }
  draw(t) {
    const k = CALM ? this.cuts.filter(x => x.t <= t).at(-1) : undefined, u = k ? win(t, k.t, k.t + (k.page ? .3 : .2)) : 1; if (u >= 1) return this.frame(t);
    const [old, q] = this.old ??= leaf(1, 1), g = this.g, first = !k.page || u < .4; if (first) { this.frame(k.t - .001); old.width = this.cv.width; old.height = this.cv.height; q.drawImage(this.cv, 0, 0); } if (!k.page) this.frame(t); else if (!first) this.frame(t);
    g.setTransform(1, 0, 0, 1, 0, 0); if (k.page) { g.globalAlpha = first ? sm(u / .4) : 1 - sm((u - .4) / .6); g.fillStyle = grey(.06); g.fillRect(0, 0, this.cv.width, this.cv.height); g.globalAlpha = 1; const S = this.S; g.setTransform(S, 0, 0, S, 0, 0); pic(g, 'status', 0, 0, 375, 44); disc(g, 48, 74, 24, grey(.18)); glyph(g, 'g-close', 48, 74); } else { g.globalAlpha = 1 - sm(u); g.drawImage(old, 0, 0); g.globalAlpha = 1; }
  }
  frame(t) {
    const g = this.g, l = this.l, S = this.S, C = this.C, v = this.v, w = this.was(t), at = k => v[k].at(t), o = at('o'), O = cl(o), s = at('s'), li = at('li'); g.setTransform(S, 0, 0, S, 0, 0); g.globalAlpha = 1;
    const R = { x: mix(TILE.x, 0, o), y: mix(TILE.y, 0, o), w: mix(TILE.w, 375, o), h: mix(TILE.h, 812, o), r: mix(28, 46, O) }, low = R.y + R.h - 812, clip = q => { if (o < .999) { round(q, R.x, R.y, R.w, R.h, R.r); q.clip(); } };
    if (o < .999) { C.fan ? collections(g) : collections(g, R); if (C.fan) { g.fillStyle = grey(.06); g.globalAlpha = .75 * sm(O); g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; } pic(g, 'status', 0, 0, 375, 44); }
    /* a finger on the tile presses the whole tile */
    const Z = 1 - .03 * at('tp') * (1 - O), M = [S * Z, 0, 0, S * Z, S * 187.5 * (1 - Z), S * 425.6 * (1 - Z)]; g.setTransform(...M);
    /* the ground: from the tile to the whole page */
    g.save(); clip(g); g.fillStyle = grey(C.fan ? mix(.105, .06, O) : .06); g.fillRect(R.x - 1, R.y - 1, R.w + 2, R.h + 2);
    if (C.ground === 'flat') { g.globalAlpha = sm(li * 1.6); g.fillStyle = WINE; g.fillRect(R.x - 1, R.y - 1, R.w + 2, R.h + 2); g.globalAlpha = 1; } else if (typeof C.ground !== 'string') { const z = 1 + .16 * (1 - li), W = (R.w + 2) * z, H = (R.h + 2) * z; g.globalAlpha = li; g.drawImage(this.base ??= this.lit(), R.x - 1 - (W - R.w - 2) / 2, R.y - 1 - (H - R.h - 2) * .6, W, H); g.globalAlpha = 1; }
    /* the soft edges belong to the page at rest. They pull back to its real edge at once, so no card is see-through on the way */
    const Q = sm(win(O, .7, 1)), veils = (q, c, d, a = C.top?.[0] ?? 90, b = C.top?.[1] ?? 128) => { if (Q < .001) return; q.globalCompositeOperation = 'destination-out'; const veil = (y0, y1) => { const m = q.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(0,0,0,${1 - sm(j / 10)})`); q.fillStyle = m; }; const y0 = R.y + a * Q, y1 = R.y + b * Q + .01, y2 = low + mix(812, c, Q), y3 = low + mix(812, d, Q) - .01; veil(y0, y1); q.fillRect(0, -10, 375, y1 + 10); veil(y2, y3); q.fillRect(0, y3, 375, 830 - y3); q.globalCompositeOperation = 'source-over'; };
    const ids = [...Array(20).keys()].map(i => ({ i, up: this.c[i].up.at(t), ...this.pose(t, w, i, s) })).filter(p => p.a > .004 && p.y > -260 && p.y < 1080), sorted = q => [...ids].sort((a, b) => this.order(q, a.i) - this.order(q, b.i));
    /* light behind each card */
    if (C.halo) { const G = glow(); for (const p of ids) { const k = p.w / 186; g.save(); g.globalAlpha = p.a * li * this.c[p.i].lt.at(t) * mix(.95, .72, O); g.translate(p.x, p.y); g.rotate(p.l * Math.PI / 180); g.drawImage(G.cv, -p.w / 2 - G.m * k, -p.w * RATIO / 2 - G.m * k, p.w + 2 * G.m * k, p.w * RATIO + 2 * G.m * k); g.restore(); } if (Q > .001) for (const [y0, y1, y, h] of [[90, 190, -10, 200], [720, 480, 480, 350]]) { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(15,15,15,${Q * (1 - sm(j / 10))})`); g.fillStyle = m; g.fillRect(0, y, 375, h); } }
    this.name(g, t, o, s, w); g.restore();
    /* the cards, soft where they leave the page */
    const paint = (q, p, a, sh) => { const c = this.c[p.i], H = p.w * RATIO, k = p.w / 186, z = 1 - .03 * c.pr.at(t) + .02 * p.up * p.o, D = shadow(); q.save(); q.translate(p.x, p.y); q.rotate(p.l * Math.PI / 180); q.scale(z, z); if (sh > .004) { q.globalAlpha = a * sh; q.drawImage(D.cv, -p.w / 2 - D.m * k, -H / 2 - D.m * k, p.w + 2 * D.m * k, H + 2 * D.m * k); } q.globalAlpha = a; q.drawImage(card(p.i, this.px), -p.w / 2, -H / 2, p.w, H); if (p.o < .999 && C.lift) { q.globalAlpha = a * .09 * (1 - p.o); q.fillStyle = '#fff'; round(q, -p.w / 2, -H / 2, p.w, H, 28 * p.w / CW); q.fill(); } q.restore(); };
    const layer = (q, cv, state) => { q.setTransform(1, 0, 0, 1, 0, 0); q.globalCompositeOperation = 'source-over'; q.globalAlpha = 1; q.clearRect(0, 0, cv.width, cv.height); q.setTransform(...M); q.save(); clip(q); for (const p of sorted(state)) paint(q, p, p.a, 1 - p.up); q.restore(); veils(q, ...(C.foot ?? [690, 590])); };
    layer(l, this.lc, w);
    /* when a card gets a new place in the order, the old and the new order fade, so no edge jumps to the front */
    const before = this.past[this.past.indexOf(w) - 1], u = win(t, w.t, w.t + .16); if (before && u < 1 && before.lanes !== w.lanes) { layer(this.m, this.mc, before); l.setTransform(1, 0, 0, 1, 0, 0); l.globalCompositeOperation = 'destination-out'; l.globalAlpha = 1 - u; l.fillStyle = '#000'; l.fillRect(0, 0, this.lc.width, this.lc.height); l.globalCompositeOperation = 'lighter'; l.drawImage(this.mc, 0, 0); l.globalCompositeOperation = 'source-over'; l.globalAlpha = 1; l.setTransform(...M); }
    /* a card in the hand lies above the others: a second picture of it comes in on top */
    l.save(); clip(l); for (const p of ids) if (p.up > .004) paint(l, p, p.a * p.up, 1); l.restore();
    g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(this.lc, 0, 0); g.setTransform(S, 0, 0, S, 0, 0);
    /* X is the same key on both pages and never blinks; the keys at the bottom ride on the edge of the page */
    pic(g, 'status', 0, 0, 375, 44); disc(g, 48, 74, 24, white(.128)); glyph(g, 'g-close', 48, 74); const ch = at('ch');
    if (ch > .004) { g.globalAlpha = ch; g.save(); g.translate(0, low); text(g, HINT, 187.5, 693, '600 16px', white(C.hint ?? .56), 1, -.2, 'center'); for (const [x, k, p, a] of [[54, 'g-undo', at('ku'), mix(.3, 1, at('un'))], [321, 'g-edit', 0, 1]]) { disc(g, x, KEYY, 28 * (1 - .05 * p), white(.149)); glyph(g, k, x, KEYY, a); } const z = 1 - .03 * at('ks'); g.translate(187.5, KEYY); g.scale(z, z); g.fillStyle = C.key ?? INK; round(g, -93.5, -28, 187, 56, 28); g.fill(); this.count(g, t, w, 'Save ', '', 0, 6.5, '600 18px', '#0b0b0b', -.1); g.restore(); g.globalAlpha = 1; }
    const fo = cl(at('fo')); if (fo > .004) disc(g, at('fx'), at('fy'), 23 * mix(1.25, 1, fo), white(.3 * fo));
  }
  /* the number rolls to its new value, the words beside it make room */
  count(g, t, w, pre, post, x, y, font, color, ls, a = 1) {
    const n = this.kept(w), b = this.past[this.past.indexOf(w) - 1], p = b ? this.kept(b) : n, u = p === n || CALM ? 1 : OUT(win(t, w.t, w.t + .28)), W = q => measure(String(q), font, ls), wn = mix(W(p), W(n), u), wa = measure(pre, font, ls), wb = post ? measure(post, font, ls) : 0, x0 = x - (wa + wn + wb) / 2, dir = n < p ? 1 : -1;
    text(g, pre, x0, y, font, color, a, ls); if (post) text(g, post, x0 + wa + wn, y, font, color, a, ls); text(g, String(n), x0 + wa, y - dir * 9 * (1 - u), font, color, a * u, ls); if (u < 1) text(g, String(p), x0 + wa, y + dir * 9 * u, font, color, a * cl(1 - 1.6 * u), ls);
  }
  pose(t, w, i, s) {
    const c = this.c[i], a = { x: c.x.at(t), y: c.y.at(t) - s, l: c.l.at(t), w: this.C.w, a: c.a.at(t), o: 1 }, o0 = this.v.o.at(t); if (o0 > .9999 && this.v.o.goal(t) === 1) return a; const m = w.map[i], o = m?.j ? this.v.o.at(t - .025 * m.j) : o0; a.o = o;
    if (!m) { if (this.C.fan) a.a *= sm(win(o, .5, .95)); return a; } return { x: mix(m.x, a.x, o), y: mix(m.y, a.y, o), l: mix(m.l, a.l, o), w: mix(m.w, a.w, o), a: a.a, o };
  }
  /* the name is one text on both sides: large on the page, small in the tile */
  name(g, t, o, s, w) {
    const C = this.C, F = this.fit, O = cl(o), n = this.kept(w), nm = this.v.nm.at(t), rise = CALM ? 0 : 1 - nm, move = C.stay ? 0 : s, cx = TILE.x + TILE.w / 2 + (C.fan ? 2 : 0), small = this.sn?.k === NAME ? this.sn : this.sn = { k: NAME, ...(C.fan ? setName(260, 3, 20, 17, 1.12) : tileName(F.words)) }, b = placeName(small, cx, C.fan ? TILE.y + 41 : TILE.y + 80 - small.lines.length * small.lead / 2 + small.size * .78, 'center');
    const ink = C.ink ?? INK, fadeTop = (y, home) => C.fan || C.stay ? 1 : mix(1, sm(win(y, Math.min(122, home) - 48, Math.min(122, home) - 2)), O);
    let foot = 0; F.words.forEach((p, j) => { const q = b[j], size = mix(q.s, p.s, o), y = mix(q.y, p.y - move, o) + rise * 26, k = size / p.s, u = sm(O); foot = y; g.save(); g.translate(mix(cx + (q.x - cx) * size / q.s, 187.5 + (p.x - 187.5) * k, u), y); g.scale(k, k); text(g, p.t, 0, 0, `${C.fan ? 700 : 800} ${p.s}px`, ink, nm * fadeTop(y, p.y), -p.s * .025); g.restore(); });
    if (F.over) this.count(g, t, w, '', ' words for', F.over[0], F.over[1] - move + rise * 18, '600 16px', C.ink2 ?? white(.62), -.2, nm * sm(win(O, .7, 1)) * fadeTop(F.over[1] - move, F.over[1]));
    if (C.fan) pic(g, 'icon-c4', cx - small.lines[0].w / 2 - 32, TILE.y + 22, 24, 24, sm(win(O, .35, 0)));
    text(g, String(n), C.fan ? cx + small.lines[0].w / 2 + 6 : cx, C.fan ? TILE.y + 41 : foot + 20, C.fan ? '600 20px' : '600 15px', C.ink2 ?? white(C.fan ? .36 : .55), sm(win(O, .35, 0)), -.2, C.fan ? 'left' : 'center');
  }
}
const FAN = [0, 1, 2, 3].map(k => [86.1 + k * 51.6, 72 + DROPS[2][k] + 42.2, TILTS[2][k]]);
