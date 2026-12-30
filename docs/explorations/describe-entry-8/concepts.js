const PG = grey(.06), INK = grey(.88), INK3 = grey(.56), INK4 = grey(.42), KEY = '#A89ACC', ASK = NAME.gb + TAIL, BIG = '600 28px', LH = 36, LS = -.5, LEFT = 32;
/* ---- the Collections page ---- */
const TILE_H = 190.4, STEP = 200.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2], [5, -2, 4, -6]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1], [0, 2, -1, 4]];
function tile(g, id, y, fan) { if (y > 812 || y < -TILE_H) return; g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(24 + 86.1 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
const LIST = ['all', 'fav', 'c0', 'c1', 'c2'], list = (g, y) => LIST.forEach((id, j) => tile(g, id, y + j * STEP, j % 4));
function header(g, title = 1, key) { g.fillStyle = PG; g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 24, 50, 48, 48); disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); if (key !== undefined) { disc(g, 271, 74, 24 * (1 - .05 * key), grey(.18)); pic(g, 's-ask', 252, 55, 38, 38, .9); } if (title) text(g, 'Collections', 187.5, key === undefined ? 82.5 : 81, key === undefined ? '700 24px' : '700 20px', INK, title, -.4, 'center'); }

/* ---- one phone ---- */
class Phone {
  constructor(host, C) { this.C = C; this.host = host; this.big = new Easel(host); this.top = Object.create(Easel.prototype); this.top.cv = document.createElement('canvas'); host.append(this.top.cv); this.scene(); }
  size(k, faces) { this.big.size(k, faces); const S = faces.S, c = this.top.cv; this.S = S; c.width = Math.round(375 * S); c.height = Math.round(812 * S); c.style.width = 375 * k + 'px'; c.style.height = 812 * k + 'px'; this.top.g = c.getContext('2d'); this.page = leaf(c.width, c.height); this.soft = leaf(125, 271); this.sig = null; }
  scene() { const v = this.v = {}, T = (n, x = 0) => v[n] = new Track(x); ['open', 'typed', 'key', 'fx', 'fy', 'fo', 'press'].forEach(n => T(n)); T('fog'); T('lay', 1); this.marks = []; for (const [n, x] of Object.entries(this.C.tracks || {})) T(n, x); const end = this.C.scene(this, v); this.len = end; }
  at(n) { return this.v[n].at(this.t); }
  mark(t, n) { this.marks.push([t, n]); }
  tap(t, x, y, n) { const v = this.v; v.fx.set(t - .14, x); v.fy.set(t - .14, y); v.fo.tween(t - .14, 1, .1); v.fo.tween(t + .05, 0, .16); if (n) { v[n].tween(t - .06, 1, .09); v[n].tween(t + .05, 0, .2); } }
  slide(t, d, x0, y0, x1, y1, f = u => u * u * (3 - 2 * u)) { const v = this.v; v.fx.set(t - .14, x0); v.fy.set(t - .14, y0); v.fo.tween(t - .14, 1, .1); for (let j = 1; j <= 16; j++) { const u = f(j / 16); v.fx.set(t + d * j / 16, mix(x0, x1, u)); v.fy.set(t + d * j / 16, mix(y0, y1, u)); } v.fo.tween(t + d, 0, .16); }
  /* the approved pile starts here */
  words(t, o) { this.pile = new Pile(20, false, 'less', { grid: true, ...o }); this.pile.sy = TOPY; this.pile.arrive(t); this.pile.after = (q, w, T) => (this.C.saved || collections)(q, this, w, T); this.v.lay.tween(t, 0, .3, IO); if (t > 0) this.mark(this.pile.at1, 'Ready'); return this.pile.at1 + 2.1; }
  draw(t) {
    this.t = t; const p = this.pile, lay = this.at('lay'), S = this.S, G = this.top.g; if (t >= p.t0) this.big.pile(p, t, HINT); this.big.cv.style.visibility = t >= p.t0 ? '' : 'hidden';
    G.setTransform(1, 0, 0, 1, 0, 0); G.globalAlpha = 1; G.clearRect(0, 0, G.canvas.width, G.canvas.height);
    if (lay > .004) { const [c, q] = this.page; q.setTransform(S, 0, 0, S, 0, 0); q.globalAlpha = 1; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); this.C.page(q, this); const f = cl(this.at('fog')); if (f > .004) { const [m, b] = this.soft; b.filter = 'blur(2.6px)'; b.drawImage(c, 0, 0, 125, 271); q.setTransform(S, 0, 0, S, 0, 0); q.imageSmoothingQuality = 'high'; q.globalAlpha = f; q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = f * .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); } G.globalAlpha = lay; G.drawImage(c, 0, 0); }
    G.setTransform(S, 0, 0, S, 0, 0); G.globalAlpha = 1; this.C.over?.(G, this);
    G.globalAlpha = 1; this.top.finger(this.at('fx'), this.at('fy'), cl(this.at('fo')));
  }
}
const HINT = 'Swipe to remove from collection';

/* ==== while you wait: a card comes when its name is known; the meanings follow ==== */
const SEEN = 6, found = (L, j) => .35 + (L - .95) * j / 19; /* the AI writes about 20 names in this time; only the first 6 cards are on the screen */
const put = (P, t, o) => { for (const k in o) P[k].set(t, o[k]); }, fly = (P, t, G, r, d = 1) => { for (const k of ['x', 'y', 'k', 'l']) P[k].go(t, G[k], r, d); };
const come = (p, t0, ids, w, from) => { const L = p.o.load, N = SEEN; ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), t = t0 + found(L, Math.min(j, N)); if (from && j >= N) put(P, t0 + L, { ...G, nt: 1 }); else { put(P, t, { l: G.l, a: 0, nt: 1, ...(from || { x: G.x, y: G.y + 40, k: K * .97 }) }); P.a.tween(t + .001, 1, from ? .1 : .2); fly(P, t + .001, G, from ? .6 : .5); } P.tx.tween(j < N ? t0 + found(L, N) + .5 + .04 * j : t0 + L, 1, .35, LIN); }); };
const rise = (p, t0, ids, w, dy, r = .56) => ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), n = Math.min(j, SEEN), t = t0 + .045 * n * (1 - .03 * n); put(P, t, { ...G, y: G.y + dy, a: 0, nt: 1, tx: 1 }); P.a.tween(t + .001, 1, .2); fly(P, t + .001, G, r); });
const HOW = {
  names: (...a) => come(...a), pack: (p, ...a) => come(p, ...a, { x: 187.5, y: 720 + p.dim[1] / 2, k: K, l: 0 }),
  /* the first two cards are there already: they were the key */
  row(p, t0, ids, w) { ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), T = t0 + ROW; if (j < 2) { put(P, T, { ...G, nt: 0 }); P.nt.tween(T + .06 * j, 1, .25, LIN); } else { const t = T + .1 + .08 * (Math.min(j, SEEN) - 2); put(P, t, { ...G, y: G.y + 40, a: 0, nt: 1 }); P.a.tween(t + .001, 1, .2); fly(P, t + .001, G, .5); } P.tx.tween(t0 + 1.35 + .04 * Math.min(j, 8), 1, .35, LIN); }); },
  /* empty cards first; each word gets sharp when the AI has it */
  focus(p, t0, ids, w) { ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), n = Math.min(j, SEEN), t = t0 + .03 * n; put(P, t, { ...G, y: G.y + 24, a: 0 }); P.a.tween(t + .001, 1, .22); fly(P, t + .001, G, .5); P.nt.tween(t0 + .15 + found(p.o.load, 1.6 * n), 1, .4, LIN); P.tx.tween(t0 + p.o.load - .3 + .05 * n, 1, .4, LIN); }); },
  /* one card, then two, then four. The words come when the four are there */
  divide(p, t0, ids, w) {
    const L = p.o.load, R = t0 + L, gx = p.gx = new Track(0), gy = p.gy = new Track(0), up = new Track(40), a = new Track(0); up.go(t0, 0, .5); a.tween(t0, 1, .22); gx.go(t0 + .38 * L, GG, .46); gy.go(t0 + .68 * L, GG, .46);
    p.under = (g, t, F) => { if (t < t0 || t >= R) return; const X = gx.at(t), Y = gy.at(t), y = up.at(t); g.globalAlpha = a.at(t); blocks(g, F.S, [BLOCK[0], BLOCK[1] + y, BLOCK[2], BLOCK[3]], X, Y, mix(28, SMALL.r, (X + Y) / 2 / GG), grey(.13)); g.globalAlpha = a.at(t) * (1 - sm(win(X, 0, 4))) * (.75 + .25 * Math.cos((t - t0) * 4.4)); rune(g, 187.5, BLOCK[1] + BLOCK[3] / 2 + y, 64, grey(.3), 3.2); g.globalAlpha = 1; };
    ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w); if (j < 4) { put(P, R, { ...G, nt: 0 }); P.nt.tween(R + .04 * j, 1, .25, LIN); } else { const t = R + .05 * (Math.min(j, SEEN) - 3); put(P, t, { ...G, y: G.y + 56, a: 0, nt: 1 }); P.a.tween(t + .001, 1, .22); fly(P, t + .001, G, .5); } P.tx.tween(R + .16 + .04 * Math.min(j, 7), 1, .3, LIN); });
  },
  bars(p, t0, ids, w) { p.bring(t0 + .1, ids, w); },
  /* face-down cards shuffle, then they are dealt */
  shuffle(p, t0, ids, w) {
    const [cw, ch] = p.dim, rad = p.grid ? p.form.r : 28 * K, R = t0 + p.o.load, D = { x: 187.5, y: 366, k: K, l: 0 }, wait = j => .05 * j * (1 - .022 * j), last = SEEN + 1, m = Math.max(1, Math.floor((p.o.load - .45) / .54)), gap = (p.o.load - .45) / m; p.turn = new Track(0); for (let n = 0; n < m; n++) p.turn.go(t0 + .45 + n * gap, n + 1, .4);
    p.under = (g, t, F) => { const a = sm((t - t0 - .05) / .22), up = 40 * Math.exp(-9 * Math.max(0, t - t0 - .05)), left = last - ids.filter((_, j) => j < last && R + wait(j) <= t).length; if (left < 1) return; const u = p.turn.at(t), b = Math.floor(u + .001), card = (o, veil) => { const c = { ...D, y: D.y + up, a, fl: 0, asp: 1, sz: o.k ? o.k / K : 1, xp: 0, zz: 1, tx: 0, nt: 0, ink: 0, lf: 0, pr: 0, up: 0, ...o }; p.card(g, 0, p.grid ? { ...c, k: K } : c, F, 0); if (veil > .01) { g.save(); g.globalAlpha = a * veil; g.fillStyle = grey(.06); g.translate(o.x ?? D.x, (o.y ?? D.y) + up); g.rotate((o.l || 0) * Math.PI / 180); const s = (o.k ?? D.k) / K; round(g, -cw * s / 2, -ch * s / 2, cw * s, ch * s, rad * s); g.restore(); } };
      const low = d => ({ k: D.k * (1 - .07 * d), y: D.y + 21 * d }); if (left > 2) card(low(2), .62); if (left > 1) card(low(1), .36); if (t >= R) { card({}, 0); return; }
      const two = [b, b + 1].map(id => { const q = cl(u - id, -1, 1), x = -Math.sin(Math.PI * q), d = (1 - Math.cos(Math.PI * q)) / 2; return { d, o: { x: D.x + x * .52 * cw, l: x * 2.5, ...low(d) } }; }).sort((a, b) => b.d - a.d); two.forEach(c => { if (c.d < .985) card(c.o, .36 * c.d); }); };
    ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w); if (j >= last) { put(P, R, { ...G, nt: 1, tx: 1 }); return; } const t = R + wait(j); put(P, t, { ...D, a: 1, fl: 0, nt: 1, tx: 1, zz: 1 }); fly(P, t + .001, G, .55); P.fl.tween(t + .001, 1, .34, IO); P.zz.set(t + .22, 0); });
  },
  light(p, t0, ids, w) { rise(p, t0 + p.o.load + .18, ids, w, 56); },
  /* the four small cards of the tile open into their places */
  tile(p, t0, ids, w) { ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), n = Math.min(j, SEEN); if (j < 4) { put(P, t0, { ...mini(j, TOPY), a: 1, nt: 1, tx: 1, lf: 1 }); fly(P, t0 + .03 * j + .001, G, .56); P.lf.tween(t0 + .1, 0, .2); return; } const t = t0 + .1 + .035 * (n - 4); put(P, t, { ...G, y: G.y + 56, a: 0, nt: 1, tx: 1 }); P.a.tween(t + .001, 1, .22); fly(P, t + .001, G, .56); }); },
};
const mini = (j, y) => ({ x: FANS.x + j * FANS.step, y: y + 72 + FANS.drop[j] + 42.2, k: MINI_K, l: FANS.tilt[j] });

/* ==== the sentence ==== */
const Y1 = 154, Y2 = 194, TOPY = 238, STEP_Y = 40, WHITE = '#0b0b0b', EX = ['wine tasting', 'ghost stories', 'old insults'];
const wide = s => measure(s, BIG, LS), GAP1 = wide('a a') - wide('aa'), say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS);
/* one word goes and the next one comes, as in the first round: u = 0, 1, 2 … is a word at rest */
const swap = (g, L, u, x, y, c, a = 1) => { const i = Math.min(L.length - 1, Math.floor(u + 1e-6)), f = cl(u - i), n = Math.min(i + 1, L.length - 1); if (f < .5) say(g, L[i], x, y, c, a * (1 - sm(win(f, 0, .5)))); else say(g, L[n], x, y, c, a * sm(win(f, .5, 1))); return mix(wide(L[i]), wide(L[n]), sm(f)); };
const caret = (g, P, x, y, still) => { if (still || Math.floor(P.t * 1.9) % 2 === 0) { g.fillStyle = '#3b7bff'; round(g, x, y - 25, 3, 32, 1.5); } };
const keyboard = (g, P) => { const kb = P.at('kb'); if (kb > .004) pic(g, 'keyboard', 0, 477 + 345 * (1 - cl(kb)), 375, 335); };
/* the sentence goes where it stands. Nothing flies to the top: the title comes in its own place */
const gone = P => 1 - sm(P.at('fly')), leave = (P, v, t) => { v.kb.go(t, 0, .4); v.fly.tween(t, 1, .2, LIN); }, titled = (P, t) => { P.pile.tt.set(0, 0); P.pile.tt.tween(t, 1, .3, IO); };
/* the words you write: a faint idea, then your own words */
function own(g, P, y, a = 1) {
  const ty = Math.round(P.at('typed')), ed = P.at('ed'), L = P.C.ideas ?? EX, s = (P.C.ask ?? ASK).slice(0, ty), all = P.C.ask ?? ASK;
  if (!ty) { swap(g, L, P.at('ex'), LEFT, y, INK, a * (1 - ed)); if (ed > .004) say(g, L[Math.round(P.at('ex'))], LEFT, y, grey(.3), a * ed); }
  else say(g, s, LEFT, y, INK, a * gone(P));
  if (ed > .5 && P.at('fly') < .01 && P.at('kb') > .5) caret(g, P, LEFT + (ty ? wide(s) + 1 : -3), y, ty > 0 && ty < all.length);
}
/* a white key with words on it: f = 0 grey, 1 white */
const pill = (g, x, y, w, h, s, f, a, press = 0, z = 1) => { if (a < .004) return; g.save(); g.globalAlpha = a; g.translate(x + w / 2, y); const k = z * (1 - .04 * press); g.scale(k, k); g.fillStyle = grey(mix(.18, .88, f)); round(g, -w / 2, -h / 2, w, h, h / 2); g.globalAlpha = a; if (f < 1) say2(g, s, INK, 1 - sm(win(f, 0, .5))); say2(g, s, WHITE, sm(win(f, .5, 1))); g.restore(); }, say2 = (g, s, c, a) => text(g, s, 0, 10, BIG, c, a, LS, 'center');

/* ==== step 1: the key that starts it. The sentence is the same in all of them ==== */
const TAP = 3.6, GO = 5.7, ROW = .56; /* ROW: when the two halves of the key lie in the first row */
const start = {
  tracks: { ex: 0, fly: 0, kb: 0, ed: 0, pl: 0, ing: 0 },
  page(g, P) { list(g, TOPY); header(g); if (P.at('fog') < .004) this.lines(g, P); },
  over(g, P) { this.under?.(g, P); if (P.at('fog') > .003 && P.t < P.pile.t0 + .56) this.lines(g, P); keyboard(g, P); this.more?.(g, P); },
  lines(g, P) { const a = gone(P); say(g, 'Find words for', LEFT, Y1, INK4, a); own(g, P, Y2); },
  /* two more ideas come by, then you tap the words and write */
  write(P, v) { v.ex.tween(1.1, 1, .7, LIN); P.mark(1.1, 'Next idea'); v.ex.tween(2.4, 2, .7, LIN); P.mark(2.4, 'Next idea'); P.tap(TAP, 110, Y2 - 10, 'press'); P.mark(TAP, 'Tap the words'); v.fog.tween(TAP, 1, .3); v.kb.go(TAP, 1, .5, .9); v.ed.tween(TAP, 1, .22, LIN); v.typed.tween(TAP + .7, ASK.length, .85, LIN); P.mark(TAP + .7, 'Write'); },
  send(P, v, x, y, o = {}) { P.tap(GO, x, y, 'key'); P.mark(GO, 'Go'); const t = GO + .05; leave(P, v, t); const e = P.words(t + .15, { how: 'names', load: 2, ...o }); titled(P, t + .22); return e; },
};
/* a white key that says what it does, and ends as the Save key */
const wideKey = (g, P, x, y, w, h, f, l) => { const z = 1 - .03 * P.at('key'), show = (s, a, c) => text(g, s, 0, 6.5, '600 18px', c, a, -.1, 'center'), c = f > .5 ? WHITE : INK; g.save(); g.translate(x, y); g.scale(z, z); g.fillStyle = grey(mix(.2, .88, f)); round(g, -w / 2, -28, w, h, 28); show('Find words', 1 - sm(win(l, 0, .5)), WHITE); show('Finding words', sm(win(l, .5, 1)) * (1 - sm(win(l, 1, 1.5))), c); show('Save 20', sm(win(l, 1.5, 2)), WHITE); g.restore(); };
const VERB = 'Find words', WV = wide(VERB);
const go = {
  split: { ...start, name: 'The key divides', line: 'The key is exactly as wide as one row of the grid. Tap it: it divides into the first two cards, and the other cards follow under them.',
    tracks: { ...start.tracks, ky: 880, kf: 1, gp: 0, mv: 0 },
    scene(P, v) { this.write(P, v); v.ky.go(TAP, 433, .5, .9); const e = this.send(P, v, 187.5, 433, { how: 'row' }), t = GO + .05; v.kf.tween(t, 0, .2, LIN); v.gp.go(t, GG, .34); v.mv.go(t + .05, 1, .44); return e; },
    more(g, P) { if (P.t >= P.pile.t0 + ROW || P.at('ky') > 860) return; const m = P.at('mv'), f = P.at('kf'), h = mix(56, SMALL.h, m), y = mix(P.at('ky'), BLOCK[1] + SMALL.h / 2, m), z = 1 - .02 * P.at('key') * (1 - cl(m)); g.save(); g.translate(187.5, y); g.scale(z, z); blocks(g, P.S, [-163.5, -h / 2, 327, h], P.at('gp'), 0, mix(28, SMALL.r, cl(m)), grey(mix(.13, .88, f))); text(g, 'Find words', 0, 6.5, '600 18px', WHITE, 1 - sm(win(1 - f, 0, .35)), -.1, 'center'); g.restore(); } },
  verb: { ...start, name: 'The words light up', line: 'Nothing new comes on the page. “Find words” is grey while you look. When you write, the same two words become the white key.',
    scene(P, v) { this.write(P, v); v.pl.go(TAP, 1, .4); return this.send(P, v, 24 + (WV + 28) / 2, Y1 - 10); },
    lines(g, P) { const p = P.at('pl'), q = cl(p), a = gone(P), x0 = LEFT + 6 * p; if (q > .004) { g.save(); g.globalAlpha = a * sm(win(q, 0, .5)); const w = WV + 28 * p, z = 1 - .04 * P.at('key'), h = mix(34, 42, q); g.translate(x0 + WV / 2, Y1 - 10); g.scale(z, z); g.fillStyle = INK; round(g, -w / 2, -h / 2, w, h, h / 2); g.restore(); g.globalAlpha = 1; } const z = 1 - .04 * P.at('key'); g.save(); g.translate(x0 + WV / 2, Y1 - 10); g.scale(z, z); g.translate(-WV / 2, 10); say(g, VERB, 0, 0, INK4, a * (1 - sm(win(q, .1, .5)))); say(g, VERB, 0, 0, WHITE, a * sm(win(q, .3, .7))); g.restore(); say(g, 'for', LEFT + WV + GAP1 + 20 * p, Y1, INK4, a); own(g, P, Y2); } },
  last: { ...start, name: 'Go, the last word', line: 'Go ends the sentence. It is there from the start, so one tap gets the words for the idea you see. When you write, it turns white and stays after your last letter.',
    tracks: { ...start.tracks, gx: LEFT + wide(EX[0]) + 16, gc: 0 },
    scene(P, v) { this.write(P, v); [1.1, 2.4].forEach((t, j) => v.gx.tween(t + .1, LEFT + wide(EX[j + 1]) + 16, .5, IO)); v.gc.tween(TAP, 1, .25, LIN); for (let n = 1; n <= ASK.length; n++) v.gx.go(TAP + .7 + .85 * (n - 1.5) / ASK.length, LEFT + wide(ASK.slice(0, Math.min(n + 1, ASK.length))) + 16, .22); return this.send(P, v, LEFT + wide(ASK) + 16 + (wide('Go') + 30) / 2, Y2 - 10); },
    lines(g, P) { start.lines.call(this, g, P); pill(g, P.at('gx'), Y2 - 10, wide('Go') + 30, 42, 'Go', P.at('gc'), gone(P), P.at('key')); } },
  pack: { ...start, name: 'The pack', line: 'The cards wait behind the keyboard, straight as in your deck. The white one in front is the key. Tap it: the pack goes down and deals the grid, row by row, and the white card becomes Save.',
    tracks: { ...start.tracks, py: 411, pk: 0, pw: 264, ph: 360, pf: 1, pn: 0, kl: 0 },
    scene(P, v) { this.write(P, v); v.pk.go(TAP + .12, 1, .5, .86); const e = this.send(P, v, 187.5, 446, { how: 'pack', say: 0 }), t = GO + .05, R = P.pile.at1; v.py.go(t, 716, .42); v.kl.tween(t, 1, .24, LIN); v.pn.tween(P.pile.t0 + found(2, 3), 1, .3); v.pn.tween(P.pile.t0 + found(2, SEEN), 2, .3); v.pw.go(R, 187, .42); v.ph.go(R, 56, .42); v.kl.tween(R, 2, .25, LIN); return e; },
    under(g, P) { if (P.t < P.pile.t0) this.cards(g, P); }, more(g, P) { if (P.t >= P.pile.t0) this.cards(g, P); },
    cards(g, P) { if (P.t < TAP || P.t > P.pile.at1 + .82) return; const y = P.t < GO + .05 ? 477 + 345 * (1 - cl(P.at('kb'))) + mix(34, -66, P.at('pk')) : P.at('py'), w = P.at('pw'), h = P.at('ph'), n = P.at('pn'); g.save(); g.shadowColor = 'rgba(0,0,0,.45)'; g.shadowBlur = 16 * P.S; [[18, 18, .16, 1], [9, 9, .24, 2]].forEach(([l, d, c, m]) => { const out = cl(n - m + 1); g.save(); g.translate(187.5, y - d + 60 * out + 180); g.globalAlpha = 1 - out; g.fillStyle = grey(c); round(g, l - 132, -180, 264 - 2 * l, 360, 28); g.restore(); }); g.restore(); g.save(); g.shadowColor = `rgba(0,0,0,${.4 * sm(win(h, 60, 200))})`; g.shadowBlur = 16 * P.S; g.fillStyle = INK; const z = 1 - .02 * P.at('key'); g.translate(187.5, y + 28); g.scale(z, z); round(g, -w / 2, -28, w, h, 28); g.restore(); const l = P.at('kl'), show = (s, a) => text(g, s, 187.5, y + 28 + 6.5 + 6 * sm(win(h, 60, 200)), '600 18px', WHITE, a, -.1, 'center'); show('Find words', 1 - sm(win(l, 0, .5))); show('Finding words', sm(win(l, .5, 1)) * (1 - sm(win(l, 1, 1.5)))); show('Save 20', sm(win(l, 1.5, 2))); } },
  top: { ...start, name: 'The key at the top', line: 'The two keys at the top stay. While you write, X means stop and the pencil becomes a white search key. Nothing new to learn, but it is far from your thumb.',
    scene(P, v) { this.write(P, v); v.pl.tween(TAP, 1, .25, LIN); return this.send(P, v, 327, 74); },
    more(g, P) { const p = P.at('pl'); if (p < .004 || P.t > P.pile.t0 + .56) return; const a = gone(P); pic(g, 'k-close', 24, 50, 48, 48, p); if (a < .004) return; const z = 1 - .06 * P.at('key'); g.save(); g.globalAlpha = a; g.translate(327, 74); g.scale(z, z); disc(g, 0, 0, 24, grey(mix(.18, .88, p))); pic(g, 'g-pencil', -15, -15, 30, 30, 1 - sm(win(p, 0, .5))); g.globalAlpha = a * sm(win(p, .5, 1)); lens(g, 0, 0, WHITE); g.restore(); } },
  one: { ...start, name: 'Wide key', line: 'A wide key comes up with the keyboard. After the tap it says “Finding words”, then it becomes Save.', tracks: { ...start.tracks, ky: 880, kw: 327, kf: 1, kl: 0 },
    scene(P, v) { this.write(P, v); v.ky.go(TAP, 433, .5, .9); const e = this.send(P, v, 187.5, 433, { say: 0 }), t = GO + .05, R = P.pile.at1; v.ky.go(t, BAR.key, .46); v.kw.go(t, 187, .46); v.kf.tween(t, 0, .2, LIN); v.kl.tween(t, 1, .24, LIN); v.kf.tween(R, 1, .25, LIN); v.kl.tween(R, 2, .25, LIN); return e; },
    more(g, P) { if (P.t > P.pile.at1 + .82 || P.at('ky') > 860) return; wideKey(g, P, 187.5, P.at('ky'), P.at('kw'), 56, P.at('kf'), P.at('kl')); } },
};
const lens = (g, x, y, c) => { g.save(); g.translate(x, y); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = 'round'; g.beginPath(); g.arc(-1.8, -1.8, 7.2, 0, 7); g.moveTo(3.6, 3.6); g.lineTo(9, 9); g.stroke(); g.restore(); };

/* ==== step 2: one more word you can change. The number is always 20 ==== */
const PICK = 2.2, CHOOSE = 3.5, FLAG = { English: 'f-us', French: 'f-fr', German: 'f-de', Spanish: 'f-es', Korean: 'f-kr' };
/* pre [slot] post, on one line; the choices open under the slot, at the same size */
const slotted = o => ({
  tracks: { ex: 0, fly: 0, kb: 0, ed: 0, op: 0, ch: 0, dn: 0 }, topy: o.y ? TOPY + STEP_Y : TOPY, ...o,
  scene(P, v) { const y = this.y ?? Y1, x = LEFT + (this.pre ? wide(this.pre) + GAP1 : 0); P.pile = new Pile(20, false, 'less', {}); P.pile.t0 = 1e6; v.ex.tween(1, 1, .7, LIN); P.mark(1, 'Next idea'); P.tap(PICK, x + 34, y - 10, 'press'); P.mark(PICK, 'Tap the word'); v.fog.tween(PICK, 1, .28); v.op.go(PICK, 1, .42); P.tap(CHOOSE, x + 46, y + this.to * 46 - 10, 'key'); P.mark(CHOOSE, 'Choose'); v.dn.go(CHOOSE + .02, 1, .4); v.fog.tween(CHOOSE + .04, 0, .3); return CHOOSE + 2.6; },
  page(g, P) { list(g, this.topy); header(g); if (P.at('fog') < .004) this.lines(g, P); },
  over(g, P) { if (P.at('fog') > .003) this.lines(g, P); },
  lines(g, P) {
    const op = P.at('op'), dn = P.at('dn'), y = this.y ?? Y1, open = cl(op) * (1 - cl(dn)), rest = dn > .001 ? sm(win(dn, .72, 1)) : 1 - sm(win(op, 0, .35)), L = this.words, x = LEFT + (this.pre ? wide(this.pre) + GAP1 : 0), w = mix(wide(L[0]), wide(L[this.to]), sm(cl(dn)));
    if (this.pre) say(g, this.pre, LEFT, y, INK4); if (this.post) say(g, this.post, x + w + GAP1, y, INK4, rest);
    if (this.y) { say(g, 'Find words for', LEFT, Y1, INK4); swap(g, EX, P.at('ex'), LEFT, Y2, INK); } else swap(g, EX, P.at('ex'), LEFT, Y2, INK, rest);
    const come0 = sm(win(op, .3, .72)); L.forEach((s, j) => { const mine = j === this.to, come = sm(win(op, .3 + .08 * j, .72 + .06 * j)), row = y + j * 46 - (j ? 10 * (1 - come) : 0), a = j === 0 ? 1 - sm(win(dn, 0, .3)) : mine ? come : come * (1 - sm(win(dn, 0, .3))); if (a < .004) return; const Y = mine ? mix(row, y, dn) : row, on = j === 0 ? 1 : mine ? cl(dn * 1.6) : 0; say(g, s, x, Y, grey(mix(.62, .88, on)), a); if (FLAG[s]) { const X = x + wide(s) + 12; g.save(); g.beginPath(); g.arc(X + 12.5, Y - 9.5, 12.5, 0, 7); g.clip(); pic(g, FLAG[s], X, Y - 22, 25, 25, a * (j ? 1 - sm(win(dn, 0, .3)) : come0)); g.restore(); } });
  },
});
const TAILS = ['for wine tasting', 'from Hamlet', 'that sound like rain', 'to describe a smile'];
const more = {
  only: { ...start, name: 'Only the idea', line: 'Your sentence. One thing to change, and it is always 20 words.',
    scene(P, v) { this.write(P, v); P.pile = new Pile(20, false, 'less', {}); P.pile.t0 = 1e6; return TAP + 3; } },
  ending: { ...start, name: 'The whole ending', line: 'The small word is yours too. The ideas show what you can ask: for, from, like, to describe. No extra control, and no menu. If you write only an idea, “for” would come back by itself.', ideas: TAILS, ask: 'used by pirates',
    scene(P, v) { P.pile = new Pile(20, false, 'less', {}); P.pile.t0 = 1e6; for (let j = 1; j < 4; j++) { v.ex.tween(1.1 * j, j, .7, LIN); P.mark(1.1 * j, 'Next idea'); } const t = 4.7; P.tap(t, 110, Y2 - 10, 'press'); P.mark(t, 'Tap the words'); v.fog.tween(t, 1, .3); v.kb.go(t, 1, .5, .9); v.ed.tween(t, 1, .22, LIN); v.typed.tween(t + .7, this.ask.length, .95, LIN); P.mark(t + .7, 'Write'); return t + 3; },
    lines(g, P) { say(g, 'Find words', LEFT, Y1, INK4); own(g, P, Y2); } },
  sort: { name: 'What sort', line: 'One word says what sort of words you get. Useful could give tannin and bouquet, rare could give vinous and foxy.', ...slotted({ pre: 'Find', words: ['useful', 'rare', 'old', 'funny'], post: 'words for', to: 1 }) },
  kind: { name: 'Kind of word', line: 'The sentence does not get longer: “words” itself can change. Verbs could give swirl, decant and uncork.', ...slotted({ pre: 'Find', words: ['words', 'verbs', 'adjectives', 'phrases'], post: 'for', to: 1 }) },
  use: { name: 'Where you use it', line: 'A third line says where you will use the words. It is clear, but the list starts 40 points lower.', ...slotted({ pre: 'to use in', words: ['conversation', 'writing', 'a speech'], y: 234, to: 1 }) },
  tongue: { name: 'Language', line: 'The four languages you can already save words in. The flags show only while you choose.', ...slotted({ pre: 'Find', words: ['English', 'French', 'German', 'Spanish', 'Korean'], post: 'words for', to: 1 }) },
};

/* ==== the new tile, and the page behind the cards when you save ==== */
const F20 = '700 20px', L20 = LS * 20 / 28, idle = (g, a = 1) => { say(g, 'Find words for', LEFT, Y1, INK4, a); say(g, EX[0], LEFT, Y2, INK, a); };
function newTile(g, y, count, tone = .105, z = 1, a = 1) { const w = measure(ASK, F20, L20), x = 187.5 - (w + 88) / 2; g.save(); g.globalAlpha *= a; g.translate(187.5, y + TILE_H / 2); g.scale(z, z); g.translate(-187.5, -y - TILE_H / 2); g.fillStyle = grey(tone); round(g, 24, y, 327, TILE_H, 28); pic(g, 'icon-c4', x, y + 22, 24, 24); text(g, ASK, x + 32, y + 41, F20, INK, 1, L20); text(g, String(count), x + 40 + w, y + 41, F20, INK4, 1, -.3); g.restore(); }
function collections(q, P, w, T) { q.globalAlpha = 1; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); idle(q); list(q, TOPY + STEP); newTile(q, TOPY, w.count ?? 20); header(q); }

/* ==== tab 2: while you wait ==== */
let WAIT = 2.4;
const wait = {
  names: { name: 'Names first', line: 'No empty cards. A card comes into the grid when the AI has its word, left, right, then the next row. You can read after about half a second. The meanings follow.', how: 'names' },
  focus: { name: 'Into focus', line: 'The grid is there at once, empty and calm. Each word gets sharp in its card when the AI has it. Nothing moves while you read.', how: 'focus', late: .15 },
  divide: { name: 'One card divides', line: 'You see one card of your deck. While the AI works it divides into two, then into four: that is the grid. Then all the words come.', how: 'divide', late: .3 },
  shuffle: { name: 'Shuffle and deal', line: 'One pack, face down, in the shuffle you know from the deck. When the words are ready, it deals them into the grid, row by row.', how: 'shuffle', late: .4 },
  light: { name: 'Your words fill up', line: 'The sentence stays. Your own words go dark, and light fills them from left to right while the AI finds the 20 words.', how: 'light', late: .2,
    scene(P, v) { const t = this.written(P, v), R = t + .15 + WAIT; v.kb.go(t, 0, .4); v.dim.tween(t, 1, .2, LIN); for (let j = 1; j <= 20; j++) v.fill.go(t + .15 + found(WAIT, j - 1), j / 20, .3); const e = P.words(t + .15, { how: 'light', load: WAIT, late: .35, say: 0 }); v.fly.tween(R, 1, .2, LIN); titled(P, R + .2); return e; },
    lines(g, P) { const a = gone(P), d = P.at('dim'), f = P.at('fill'), w = wide(ASK); swap(g, ['Find words for', 'Finding words for'], d, LEFT, Y1, INK4, a); if (d < .01) { own(g, P, Y2); return; } const m = g.createLinearGradient(LEFT - 24, 0, LEFT + w + 24, 0), at = (mix(-24, w + 24, f) + 24) / (w + 48), lo = grey(mix(.88, .3, sm(d))); m.addColorStop(0, f > .002 ? INK : lo); m.addColorStop(cl(at - 24 / (w + 48)), f > .002 ? INK : lo); m.addColorStop(cl(at + 24 / (w + 48)), f > .998 ? INK : lo); m.addColorStop(1, f > .998 ? INK : lo); say(g, ASK, LEFT, Y2, m, a); },
    over(g, P) { if (P.t < P.pile.t0 + WAIT + .25) this.lines(g, P); keyboard(g, P); } },
  tile: { name: 'On its tile', line: 'You go back to your collections. The new one is there and fills up, so you can do something else. Tap it, and its four small cards become the first four of the grid.',
    scene(P, v) { const t = this.written(P, v); P.find0 = t + .15; v.kb.go(t, 0, .4); v.fly.tween(t, 1, .2, LIN); v.fog.tween(t, 0, .3); v.ins.go(t + .05, 1, .5); v.rs.tween(t + .3, 1, .25); const T = t + .15 + WAIT + .7; P.mark(t + .15 + WAIT, 'Ready'); P.tap(T, 187.5, TOPY + 100, 'pt'); const e = P.words(T + .06, { how: 'tile', load: 0, late: .35, say: 0 }); P.marks.pop(); P.mark(T, 'Open'); titled(P, T + .2); return e; },
    lines(g, P) { say(g, 'Find words for', LEFT, Y1, INK4); if (P.at('fly') < .99) own(g, P, Y2); say(g, EX[0], LEFT, Y2, INK, P.at('rs')); },
    page(g, P) { const n = P.at('ins'), T = P.t - P.find0, c = Math.min(20, Math.max(0, Math.floor(1 + 19 * (T - .35) / (WAIT - .95)))); if (n > .01) { newTile(g, TOPY, T > .35 ? c : 0, .105, mix(.96, 1, cl(n)) * (1 - .02 * P.at('pt')), sm(win(n, .02, .4))); g.globalAlpha = 1; if (P.t < P.pile.t0) this.minis(g, P); } list(g, TOPY + STEP * n); header(g); if (P.at('fog') < .004) this.lines(g, P); },
    minis(g, P) { const F = P.big.faces, T = P.t - P.find0; for (let j = 3; j >= 0; j--) { const u = T - .4 - .2 * j; if (u < 0) continue; const q = 1 - Math.exp(-11 * u) * (1 + 11 * u), m = mini(j, TOPY); drawCard(g, j, { ...m, y: m.y + 16 * (1 - q), k: m.k * mix(.94, 1, q), a: sm(u / .16), fl: 1, asp: 1, nt: 1, tx: sm((T - WAIT) / .3), ink: 0, lf: 1, pr: 0, up: 0 }, F, 0); } g.globalAlpha = 1; },
    over(g, P) { if (P.at('fog') > .003) this.lines(g, P); keyboard(g, P); const p = P.pile; if (P.t >= p.t0 && P.at('lay') > .004) p.p.map((_, i) => [i, p.pose(i, P.t)]).filter(a => a[1].a > .004).sort((a, b) => p.z(a[0], p.was(P.t), a[1]) - p.z(b[0], p.was(P.t), b[1])).forEach(([i, q]) => { if (i < 4) p.card(g, i, q, P.big.faces, 0); }); g.globalAlpha = 1; } },
  bars: { name: 'Grey bars', line: 'The skeleton you know: empty cards with grey bars, and all the words at the end.', how: 'bars', late: 0 },
};
const waiting = { ...start, tracks: { ...start.tracks, dim: 0, fill: 0, r: 0, ra: 0, ins: 0, rs: 0, pt: 0, blue: 0 },
  written(P, v) { for (const [k, x] of Object.entries({ fog: 1, kb: 1, ed: 1, typed: ASK.length })) v[k].x0 = x; P.tap(.8, 325.5, 712, 'blue'); P.mark(.8, 'Go'); return .85; },
  send2(P, v, t) { leave(P, v, t); const e = P.words(t + .15, { how: this.how, load: WAIT, late: this.late || 0 }); titled(P, t + .22); return e; },
  scene(P, v) { return this.send2(P, v, this.written(P, v)); } };
for (const k in wait) wait[k] = { ...waiting, ...wait[k] };

/* ==== tab 3: how the words lie ==== */
const still = { page() {}, there(P, o) { P.words(-6, o); P.marks = []; P.pile.tt.x0 = 1; }, key(P, t, k) { const p = P.pile; P.tap(t, k.x, k.y); p[k.id].tween(t - .06, 1, .09); p[k.id].tween(t + .05, 0, .2); },
  roll(P, t, far) { const s = P.pile.s, f = u => u * u * (3 - 2 * u); P.slide(t, .32, 250, 520, 250, 520 - far * .7); for (let j = 1; j <= 12; j++) s.set(t + .32 * j / 12, far * .7 * f(j / 12)); s.go(t + .321, far, .7); P.mark(t, 'Scroll'); },
  undo(P, t) { this.key(P, t, { id: 'ku', x: 54, y: BAR.key }); P.pile.undo(t + .05); P.mark(t, 'Undo'); } };
const flow = { ...still, scene(P, v) {
  this.there(P, { gap: this.gap }); const p = P.pile, cardAt = (t, c, r) => p.was(t).cols[c][r];
  const x = (t, c, r) => { const i = cardAt(t, c, r), [X, Y] = p.corner(i, t - .14); P.tap(t, X, Y); p.p[i].xp.tween(t - .06, 1, .09); p.p[i].xp.tween(t + .06, 0, .2); p.drop(t + .05, i); P.mark(t, 'Tap the X'); };
  const swipe = (t, c, r, dir) => { const i = cardAt(t, c, r), q = p.pose(i, t - .14), o = p.p[i], X = o.x.at(t), f = u => u ** 1.6, D = 74; P.slide(t, .2, q.x, q.y - 40, q.x + dir * D, q.y - 36, f); o.up.tween(t, 1, .08); for (let j = 1; j <= 12; j++) { const u = dir * D * f(j / 12); o.x.set(t + .2 * j / 12, X + u); o.l.set(t + .2 * j / 12, u * .045); } p.drop(t + .201, i, dir, dir * 620); P.mark(t, 'Swipe'); };
  x(1.2, 1, 0); swipe(2.5, 0, 1, -1); this.undo(P, 3.9); this.roll(P, 5, 220); swipe(6.5, 1, 2, 1); return 8.2; } };
const lie = {
  col: { ...flow, gap: 'col', name: 'Column moves up', line: 'The cards under it move up, and the other column stays still. So little moves, and only straight up.' },
  next: { ...flow, gap: 'next', name: 'All move one place', line: 'As on the Home Screen: every card behind it moves one place, so the order stays. But cards cross from side to side.' },
  hole: { ...flow, gap: 'hole', name: 'The place fills', line: 'The last word of the 20 comes into the empty place. No other card moves, but the order changes.' },
};

/* ==== tab 4: after you tap Save ==== */
const SAVE = 1.1, seen = (p, t) => p.all(p.was(t)).map(i => [p.pose(i, t), i]).filter(([P]) => P.a > .4 && P.y > 40 && P.y < 720).map(a => a[1]);
const saving = { ...still, over(g, P) { if (P.t > SAVE + .05) pic(g, 'status', 0, 0, 375, 44); }, tracks: { nw: 0, tl: 1 }, scene(P, v) { this.there(P); this.key(P, SAVE, { id: 'ks', x: 187.5, y: BAR.key }); P.mark(SAVE, 'Save'); return this.go(P, v, SAVE + .05, P.pile); } };
/* the cards that you can see come together */
const gather = (p, t, y, k) => { const w = p.was(t), S = seen(p, t), lead = S.slice(0, 4), s = p.s.at(t), n = p.all(w).length; p.noKeys(t); p.set(t, { view: 'gather', lead, count: n }, { quiet: 1 }); p.ch.tween(t, 0, .18); p.hint.tween(t, 0, .15); p.all(w).forEach(i => { const P = p.p[i], j = S.indexOf(i); if (j < 0) { P.a.tween(t, 0, .1); return; } const d = t + .012 * j; P.x.go(d, 187.5, .44); P.y.go(d, y + s, .44); P.l.go(d, [0, 2.6, -2.4, 1.4][j % 4], .44); P.k.go(d, k, .44); P.zz.set(t + .13, 1); }); return lead; };
const PLATE = (g, n, dy, w) => { const z = 1 - w / 327; g.save(); g.translate(187.5, 631.8 + dy); g.scale(z, z); g.translate(-187.5, -631.8); pic(g, n, 0, 150, 375, 506); g.restore(); };
/* your new collection, opened: the page round the card */
const deckPage = (q, plates) => { q.globalAlpha = 1; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); plates(); pic(q, 'status', 0, 0, 375, 44); text(q, ASK, 187.5, 81, F20, INK, 1, -.3, 'center'); for (const [n, x, y, w, h] of [['lead', 20, 52, 48, 48], ['plus', 307, 52, 48, 48], ['cards', 20, 710, 56, 56], ['shuffle', 123.67, 706, 128, 64], ['study', 299, 710, 56, 56]]) pic(q, 'd-' + n, x, y, w, h); };
const last = {
  one: { ...saving, tracks: { ...saving.tracks, jn: 0, sm: 0, bw: 0 }, name: 'Four become one', line: 'Four cards and their gaps are almost as large as one card of your deck: 455 and 460 points high. So the gaps close, and the four are your new deck, with the first word in front.',
    go(P, v, t, p) { const w = p.was(t), S = seen(p, t), lead = S.slice(0, 4); P.from = lead.map(i => [i, p.pose(i, t)]); p.noKeys(t); p.set(t, { view: 'gather', lead, count: p.all(w).length }, { quiet: 1 }); p.ch.tween(t, 0, .18); p.all(w).forEach(i => lead.includes(i) ? p.p[i].a.set(t, 0) : p.p[i].a.tween(t, 0, .14)); v.sm.tween(t + .02, 1, .38, IO); v.jn.tween(t + .02, 1, .44, IO); v.bw.tween(t + .32, 1, .28, IO); p.sv.tween(t + .28, 1, .4, IO); P.mark(t + .32, 'The deck'); return t + 2.4; },
    rect(P) { const u = P.at('jn'); return [24, mix(BLOCK[1], DECK[1], u), 327, mix(BLOCK[3], DECK[3], u)]; },
    over(g, P) { const t = SAVE + .05; if (P.t < t) return; pic(g, 'status', 0, 0, 375, 44); text(g, ASK, 187.5, 81, F20, INK, 1, -.3, 'center'); const u = P.at('jn'), R = this.rect(P), gap = GG * (1 - P.at('sm')); blocks(g, P.S, R, gap, gap, mix(SMALL.r, 28 * 327 / CW, P.at('sm')), grey(.13)); const a = 1 - sm((P.t - t) / .16); if (a > .004) P.from.forEach(([i, q], j) => drawTile(SMALL, g, i, { ...q, x: q.x + (j % 2 ? -1 : 1) * (GG - gap) / 2, y: q.y + R[1] - BLOCK[1], a, xa: P.t - t < .1 ? 1 - (P.t - t) / .1 : 0, bare: 1 }, P.big.faces, 0)); g.globalAlpha = P.at('bw'); if (g.globalAlpha > .004) sheetWord(g, P.from[0][0], 24, R[1], 327); g.globalAlpha = 1; },
    saved(q, P) { deckPage(q, () => { const y = last.one.rect(P)[1] - DECK[1]; q.save(); q.translate(0, y); PLATE(q, 'far', 22, 72); PLATE(q, 'near', 11, 36); q.restore(); }); } },
  grow: { ...saving, name: 'The first card grows', line: 'The first word’s card grows over the others until it is the card of your new deck. Only one thing moves.',
    go(P, v, t, p) { const w = p.was(t), S = seen(p, t), o = p.p[S[0]]; p.noKeys(t); p.set(t, { view: 'gather', lead: S.slice(0, 4), count: p.all(w).length }, { quiet: 1 }); p.ch.tween(t, 0, .18); o.zz.set(t, 1); o.k.go(t, 327 / CW, .52); o.x.go(t, 187.5, .52); o.y.go(t, 402.9 + p.s.at(t), .52); p.all(w).filter(i => i !== S[0]).forEach(i => p.p[i].a.tween(t + .04, 0, .24)); p.sv.tween(t + .14, 1, .4, IO); P.mark(t + .05, 'The deck'); return t + 2.2; },
    over: (g, P) => last.deck.over(g, P), saved(q, P, w) { last.deck.saved(q, P, w); } },
  deck: { ...saving, name: 'One pack, then the deck', line: 'The last round: the cards come together in a pack, and the pack becomes the deck with the first word in front.',
    go(P, v, t, p) { const lead = gather(p, t, 380, K), T = t + .36; p.sv.tween(T, 1, .4, IO); const o = p.p[lead[0]], s = p.s.at(t); o.k.go(T, 327 / CW, .52); o.y.go(T, 402.9 + s, .52); o.l.go(T, 0, .4); seen(p, t).slice(1).forEach(i => { p.p[i].l.go(T, 0, .4); p.p[i].y.go(T, 402.9 + s, .52); p.p[i].k.go(T, .86 * 327 / CW, .52); p.p[i].a.tween(T + .22, 0, .2, LIN); }); P.mark(T, 'The deck'); return T + 2.2; },
    over(g, P) { if (P.t < SAVE + .05) return; pic(g, 'status', 0, 0, 375, 44); text(g, ASK, 187.5, 81, F20, INK, 1, -.3, 'center'); },
    saved(q, P, w) { deckPage(q, () => { const c = P.pile.pose(w.lead[0], P.t), z = c.k * CW / 327; q.save(); q.translate(c.x, c.y); q.scale(z, z); q.translate(-187.5, -402.9); PLATE(q, 'far', 22, 72); PLATE(q, 'near', 11, 36); q.restore(); }); } },
  tile: { ...saving, name: 'Straight to its tile', line: 'As it is built now: you go back to your collections. The first four cards of the grid become the four small cards of the new tile.',
    go(P, v, t, p) { p.save(t); return t + 2.6; } },
  quiet: { ...saving, name: 'Nothing flies', line: 'The cards fade where they are. Your collections come back, and the new tile is there. It is a little brighter at first, so you see which one is new.',
    go(P, v, t, p) { const w = p.was(t), S = seen(p, t); p.set(t, { view: 'gather', lead: S.slice(0, 4), count: p.all(w).length }, { quiet: 1 }); p.ch.tween(t, 0, .18); p.hint.tween(t, 0, .15); p.all(w).forEach(i => p.p[i].a.tween(t, 0, .2)); p.sv.tween(t, 1, .36, IO); v.nw.go(t + .08, 1, .5); v.tl.tween(t + .75, 0, 1, IO); P.mark(t + .75, 'New tile settles'); return t + 3; },
    saved(q, P, w) { q.globalAlpha = 1; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); idle(q); list(q, TOPY + STEP); const z = mix(.96, 1, P.at('nw')); newTile(q, TOPY, w.count ?? 20, mix(.105, .17, P.at('tl')), z); q.save(); q.translate(187.5, TOPY + TILE_H / 2); q.scale(z, z); q.translate(-187.5, -TOPY - TILE_H / 2); for (let j = 3; j >= 0; j--) drawCard(q, w.lead?.[j] ?? j, { ...mini(j, TOPY), a: 1, fl: 1, asp: 1, nt: 1, tx: 1, ink: 0, lf: 1, pr: 0, up: 0 }, P.big.faces, 0); q.restore(); q.globalAlpha = 1; header(q); } },
};
const inOrder = (o, L) => Object.fromEntries(L.split(' ').map(k => [k, o[k]]));
const TABS = {
  entry: { name: 'Entry', subs: { go: ['Go key', inOrder(go, 'split pack verb last top one')], more: ['Sentence', inOrder(more, 'ending sort kind use tongue only')] } },
  load: { name: 'Loading', con: inOrder(wait, 'names focus divide shuffle light tile bars') },
  words: { name: 'Words', con: lie },
  end: { name: 'End', con: inOrder(last, 'one grow deck tile quiet') },
};
