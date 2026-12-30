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
  words(t, o) { this.pile = new Pile(20, false, 'less', o); this.pile.sy = 130; this.pile.arrive(t); this.pile.after = (q, w, T) => this.C.saved?.(q, this, w, T); this.v.lay.tween(t, 0, .3, IO); this.mark(this.pile.at1, 'Ready'); return this.pile.at1 + 2.1; }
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
const come = (p, t0, ids, w, from) => { const L = p.o.load; ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), t = t0 + found(L, Math.min(j, SEEN)); if (from && j >= SEEN) put(P, t0 + L, { ...G, nt: 1 }); else { put(P, t, { l: G.l, a: 0, nt: 1, ...(from || { x: G.x, y: G.y + 40, k: K * .97 }) }); P.a.tween(t + .001, 1, from ? .1 : .2); fly(P, t + .001, G, from ? .6 : .5); } P.tx.tween(j < SEEN ? t0 + found(L, SEEN) + .5 + .04 * j : t0 + L, 1, .35, LIN); }); };
const HOW = { names: (...a) => come(...a), pack: (...a) => come(...a, { x: 187.5, y: 716 + H / 2, k: K, l: 0 }) };

/* ==== the sentence ==== */
const Y1 = 154, Y2 = 194, TOPY = 238, STEP_Y = 40, WHITE = '#0b0b0b', EX = ['wine tasting', 'ghost stories', 'old insults'];
const wide = s => measure(s, BIG, LS), GAP1 = wide('a a') - wide('aa'), say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS);
/* one word goes and the next one comes, as in the first round: u = 0, 1, 2 … is a word at rest */
const swap = (g, L, u, x, y, c, a = 1) => { const i = Math.min(L.length - 1, Math.floor(u + 1e-6)), f = cl(u - i), n = Math.min(i + 1, L.length - 1); if (f < .5) say(g, L[i], x, y, c, a * (1 - sm(win(f, 0, .5)))); else say(g, L[n], x, y, c, a * sm(win(f, .5, 1))); return mix(wide(L[i]), wide(L[n]), sm(f)); };
const caret = (g, P, x, y, still) => { if (still || Math.floor(P.t * 1.9) % 2 === 0) { g.fillStyle = '#3b7bff'; round(g, x, y - 25, 3, 32, 1.5); } };
const keyboard = (g, P) => { const kb = P.at('kb'); if (kb > .004) pic(g, 'keyboard', 0, 477 + 345 * (1 - cl(kb)), 375, 335); };
/* the words you write: a faint idea, then your own words, then the title */
function own(g, P, y, a = 1) {
  const ty = Math.round(P.at('typed')), fl = P.at('fly'), ed = P.at('ed'), L = P.C.ideas ?? EX, s = (P.C.ask ?? ASK).slice(0, ty), all = P.C.ask ?? ASK;
  if (!ty) { swap(g, L, P.at('ex'), LEFT, y, INK, a * (1 - ed)); if (ed > .004) say(g, L[Math.round(P.at('ex'))], LEFT, y, grey(.3), a * ed); }
  else { const wl = wide(all), k = mix(1, 20 / 28, fl); g.save(); g.translate(mix(LEFT, 187.5 - wl * k / 2, fl), mix(y, 81, fl)); g.scale(k, k); text(g, s, 0, 0, fl > .5 ? '700 28px' : BIG, INK, 1, LS); g.restore(); }
  if (ed > .5 && fl < .01 && P.at('kb') > .5) caret(g, P, LEFT + (ty ? wide(s) + 1 : -3), y, ty > 0 && ty < all.length);
}
/* a white key with words on it: f = 0 grey, 1 white */
const pill = (g, x, y, w, h, s, f, a, press = 0, z = 1) => { if (a < .004) return; g.save(); g.globalAlpha = a; g.translate(x + w / 2, y); const k = z * (1 - .04 * press); g.scale(k, k); g.fillStyle = grey(mix(.18, .88, f)); round(g, -w / 2, -h / 2, w, h, h / 2); g.globalAlpha = a; if (f < 1) say2(g, s, INK, 1 - sm(win(f, 0, .5))); say2(g, s, WHITE, sm(win(f, .5, 1))); g.restore(); }, say2 = (g, s, c, a) => text(g, s, 0, 10, BIG, c, a, LS, 'center');

/* ==== step 1: the key that starts it. The sentence is the same in all of them ==== */
const TAP = 3.6, GO = 5.7;
const start = {
  tracks: { ex: 0, fly: 0, kb: 0, ed: 0, pl: 0, ing: 0 },
  page(g, P) { list(g, TOPY); header(g); if (P.at('fog') < .004) this.lines(g, P); },
  over(g, P) { this.under?.(g, P); if (P.at('fog') > .003 && P.t < P.pile.t0 + .56) this.lines(g, P); keyboard(g, P); this.more?.(g, P); },
  lines(g, P) { const a = 1 - sm(win(P.at('fly'), 0, .35)); say(g, 'Find words for', LEFT, Y1, INK4, a); own(g, P, Y2); },
  /* two more ideas come by, then you tap the words and write */
  write(P, v) { v.ex.tween(1.1, 1, .7, LIN); P.mark(1.1, 'Next idea'); v.ex.tween(2.4, 2, .7, LIN); P.mark(2.4, 'Next idea'); P.tap(TAP, 110, Y2 - 10, 'press'); P.mark(TAP, 'Tap the words'); v.fog.tween(TAP, 1, .3); v.kb.go(TAP, 1, .5, .9); v.ed.tween(TAP, 1, .22, LIN); v.typed.tween(TAP + .7, ASK.length, .85, LIN); P.mark(TAP + .7, 'Write'); },
  send(P, v, x, y, o = {}) { P.tap(GO, x, y, 'key'); P.mark(GO, 'Go'); const t = GO + .05; v.kb.go(t, 0, .4); v.fly.go(t + .05, 1, .55); const e = P.words(t + .15, { how: 'names', load: 2, ...o }); P.pile.tt.set(0, 0); P.pile.tt.set(t + .7, 1); return e; },
};
/* a white key that says what it does, and ends as the Save key */
const wideKey = (g, P, x, y, w, h, f, l) => { const z = 1 - .03 * P.at('key'), show = (s, a, c) => text(g, s, 0, 6.5, '600 18px', c, a, -.1, 'center'), c = f > .5 ? WHITE : INK; g.save(); g.translate(x, y); g.scale(z, z); g.fillStyle = grey(mix(.2, .88, f)); round(g, -w / 2, -28, w, h, 28); show('Find words', 1 - sm(win(l, 0, .5)), WHITE); show('Finding words', sm(win(l, .5, 1)) * (1 - sm(win(l, 1, 1.5))), c); show('Save 20', sm(win(l, 1.5, 2)), WHITE); g.restore(); };
const VERB = 'Find words', WV = wide(VERB);
const go = {
  verb: { ...start, name: 'The words light up', line: 'Nothing new comes on the page. “Find words” is grey while you look. When you write, the same two words become the white key.',
    scene(P, v) { this.write(P, v); v.pl.go(TAP, 1, .4); return this.send(P, v, 24 + (WV + 28) / 2, Y1 - 10); },
    lines(g, P) { const p = P.at('pl'), q = cl(p), a = 1 - sm(win(P.at('fly'), 0, .14)), x0 = LEFT + 6 * p; if (q > .004) { g.save(); g.globalAlpha = a * sm(win(q, 0, .5)); const w = WV + 28 * p, z = 1 - .04 * P.at('key'), h = mix(34, 42, q); g.translate(x0 + WV / 2, Y1 - 10); g.scale(z, z); g.fillStyle = INK; round(g, -w / 2, -h / 2, w, h, h / 2); g.restore(); g.globalAlpha = 1; } const z = 1 - .04 * P.at('key'); g.save(); g.translate(x0 + WV / 2, Y1 - 10); g.scale(z, z); g.translate(-WV / 2, 10); say(g, VERB, 0, 0, INK4, a * (1 - sm(win(q, .1, .5)))); say(g, VERB, 0, 0, WHITE, a * sm(win(q, .3, .7))); g.restore(); say(g, 'for', LEFT + WV + GAP1 + 20 * p, Y1, INK4, a); own(g, P, Y2); } },
  last: { ...start, name: 'Go, the last word', line: 'Go ends the sentence. It is there from the start, so one tap gets the words for the idea you see. When you write, it turns white and stays after your last letter.',
    tracks: { ...start.tracks, gx: LEFT + wide(EX[0]) + 16, gc: 0 },
    scene(P, v) { this.write(P, v); [1.1, 2.4].forEach((t, j) => v.gx.tween(t + .1, LEFT + wide(EX[j + 1]) + 16, .5, IO)); v.gc.tween(TAP, 1, .25, LIN); for (let n = 1; n <= ASK.length; n++) v.gx.go(TAP + .7 + .85 * (n - 1.5) / ASK.length, LEFT + wide(ASK.slice(0, Math.min(n + 1, ASK.length))) + 16, .22); return this.send(P, v, LEFT + wide(ASK) + 16 + (wide('Go') + 30) / 2, Y2 - 10); },
    lines(g, P) { start.lines.call(this, g, P); pill(g, P.at('gx'), Y2 - 10, wide('Go') + 30, 42, 'Go', P.at('gc'), 1 - sm(win(P.at('fly'), 0, .35)), P.at('key')); } },
  pack: { ...start, name: 'The pack', line: 'The cards wait behind the keyboard. The white one in front is the key. Tap it: the pack goes down, gives you the cards, and the white card becomes Save.',
    tracks: { ...start.tracks, py: 411, pk: 0, pw: 264, ph: 360, pf: 1, pn: 0, kl: 0 },
    scene(P, v) { this.write(P, v); v.pk.go(TAP + .12, 1, .5, .86); const e = this.send(P, v, 187.5, 446, { how: 'pack', say: 0 }), t = GO + .05, R = P.pile.at1; v.py.go(t, 716, .42); v.kl.tween(t, 1, .24, LIN); v.pn.tween(P.pile.t0 + found(2, 3), 1, .3); v.pn.tween(P.pile.t0 + found(2, SEEN), 2, .3); v.pw.go(R, 187, .42); v.ph.go(R, 56, .42); v.kl.tween(R, 2, .25, LIN); return e; },
    under(g, P) { if (P.t < P.pile.t0) this.cards(g, P); }, more(g, P) { if (P.t >= P.pile.t0) this.cards(g, P); },
    cards(g, P) { if (P.t < TAP || P.t > P.pile.at1 + .82) return; const y = P.t < GO + .05 ? 477 + 345 * (1 - cl(P.at('kb'))) + mix(34, -66, P.at('pk')) : P.at('py'), w = P.at('pw'), h = P.at('ph'), n = P.at('pn'); g.save(); g.shadowColor = 'rgba(0,0,0,.45)'; g.shadowBlur = 16 * P.S; [[4.5, 17, .24, 1], [-3.5, 9, .33, 2]].forEach(([l, d, c, m]) => { const out = cl(n - m + 1); g.save(); g.translate(187.5, y - d + 60 * out + 180); g.rotate(l * Math.PI / 180); g.globalAlpha = 1 - out; g.fillStyle = grey(c); round(g, -130, -180, 260, 360, 28); g.restore(); }); g.restore(); g.save(); g.shadowColor = `rgba(0,0,0,${.4 * sm(win(h, 60, 200))})`; g.shadowBlur = 16 * P.S; g.fillStyle = INK; const z = 1 - .02 * P.at('key'); g.translate(187.5, y + 28); g.scale(z, z); round(g, -w / 2, -28, w, h, 28); g.restore(); const l = P.at('kl'), show = (s, a) => text(g, s, 187.5, y + 28 + 6.5 + 6 * sm(win(h, 60, 200)), '600 18px', WHITE, a, -.1, 'center'); show('Find words', 1 - sm(win(l, 0, .5))); show('Finding words', sm(win(l, .5, 1)) * (1 - sm(win(l, 1, 1.5)))); show('Save 20', sm(win(l, 1.5, 2))); } },
  top: { ...start, name: 'The key at the top', line: 'The two keys at the top stay. While you write, X means stop and the pencil becomes a white search key. Nothing new to learn, but it is far from your thumb.',
    scene(P, v) { this.write(P, v); v.pl.tween(TAP, 1, .25, LIN); return this.send(P, v, 327, 74); },
    more(g, P) { const p = P.at('pl'); if (p < .004 || P.t > P.pile.t0 + .56) return; const a = 1 - sm(win(P.at('fly'), 0, .5)); pic(g, 'k-close', 24, 50, 48, 48, p); if (a < .004) return; const z = 1 - .06 * P.at('key'); g.save(); g.globalAlpha = a; g.translate(327, 74); g.scale(z, z); disc(g, 0, 0, 24, grey(mix(.18, .88, p))); pic(g, 'g-pencil', -15, -15, 30, 30, 1 - sm(win(p, 0, .5))); g.globalAlpha = a * sm(win(p, .5, 1)); lens(g, 0, 0, WHITE); g.restore(); } },
  one: { ...start, name: 'The last round', line: 'A wide key comes up with the keyboard. After the tap it says “Finding words”, then it becomes Save.', tracks: { ...start.tracks, ky: 880, kw: 327, kf: 1, kl: 0 },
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
const inOrder = (o, L) => Object.fromEntries(L.split(' ').map(k => [k, o[k]]));
const STEPS = { go: { name: 'The Go key', con: inOrder(go, 'pack verb last top one') }, more: { name: 'More in the sentence', con: inOrder(more, 'ending sort kind use tongue only') } };
