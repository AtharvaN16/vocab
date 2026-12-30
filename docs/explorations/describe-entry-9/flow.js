const PG = grey(.06), INK = grey(.88), INK4 = grey(.42), DARK = '#0b0b0b', ASK = NAME.gb + TAIL, BIG = '600 28px', LS = -.5, LEFT = 32, Y1 = 154, Y2 = 194;
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);

/* ---- the Collections page, behind the fog ---- */
const TILE_H = 190.4, STEP = 200.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1]];
function tile(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(110.1 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
function collections(g) { ['all', 'fav', 'c0'].forEach((id, j) => tile(g, id, 238 + j * STEP, j)); g.fillStyle = PG; g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'k-close', 24, 50, 48, 48); disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); text(g, 'Collections', 187.5, 82.5, '700 24px', INK, 1, -.4, 'center'); }

/* ---- the choreography. Every start hangs on a moment, not on a number ---- */
const TAP = .9, PERIOD = 2.4, SOFT = 26;
/* when the AI has each of the 20 words, in seconds after the light starts */
const WAITS = {
  normal: { name: 'Normal', wait: 2.4, at: j => .3 + 1.85 * j / 19 },
  slow: { name: 'Slow', wait: 6, at: j => j < 7 ? 1.5 + .18 * j : j < 13 ? 3.5 + .16 * (j - 7) : 4.9 + .13 * (j - 13) },
};
const ORDER = [0, .06, .112, .156, .192, .222]; /* the six cards you can see: the gaps get shorter */
const beats = W => { const go = TAP + .05, light = go + .3, full = light + W.wait, cards = full + .06, act = cards + .5; return { go, light, full, cards, act, end: act + 2.4 }; };

const HOW = { light(p, _, ids, w) { const C = p.o.cards + .1; ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), t = C + (ORDER[j] ?? 0), far = j < 6; P.xa.x0 = 0; for (const k of ['x', 'k', 'l', 'nt', 'tx']) P[k].set(t, { ...G, nt: 1, tx: 1 }[k]); P.y.set(t, G.y + (far ? 56 - 4 * j : 0)); P.a.set(t, 0); P.a.tween(t + .001, 1, .22); if (far) P.y.go(t + .001, G.y, .56); P.xa.tween(p.o.act, 1, .22, LIN); }); } };

class Phone {
  constructor(host, W) {
    this.big = new Easel(host); this.top = Object.create(Easel.prototype); this.top.cv = document.createElement('canvas'); host.append(this.top.cv); const B = this.B = beats(W), v = this.v = {};
    for (const [n, x] of Object.entries({ lay: 1, kb: 1, ky: 433, kw: 327, white: 1, label: 0, dim: 0, fill: 0, out: 0, side: 0, key: 0, fo: 0 })) v[n] = new Track(x);
    /* 1. the tap: keyboard, key and fog are one move */
    v.fo.tween(TAP - .14, 1, .1); v.fo.tween(TAP + .05, 0, .16); v.key.tween(TAP - .06, 1, .09); v.key.tween(B.go, 0, .2);
    v.kb.go(B.go, 0, .44); v.ky.go(B.go, BAR.key, .44); v.kw.go(B.go, 187, .44); v.white.tween(B.go, 0, .22, LIN); v.label.tween(B.go, 1, .26, LIN); v.lay.tween(B.go, 0, .3, IO); v.dim.tween(B.go + .06, 1, .3, IO);
    /* 2. the light follows the words that the AI has */
    for (let j = 0; j < 20; j++) v.fill.go(B.light + W.at(j), (j + 1) / 20, .5);
    /* 3. the last letter is lit: the sentence goes, the cards come */
    v.out.tween(B.cards, 1, .24); const p = this.pile = new Pile(20, false, 'less', { grid: true, how: 'light', say: 0, cards: B.cards, act: B.act }); p.arrive(B.go); p.ch.ev = []; p.tt.x0 = 0; p.tt.ev = []; p.tt.tween(B.cards + .14, 1, .3, IO);
    /* 4. the cards are there: everything that you can press comes together */
    v.white.tween(B.act, 1, .26, LIN); v.label.tween(B.act, 2, .26, LIN); v.side.go(B.act, 1, .42);
  }
  size(k, faces) { this.big.size(k, faces); const S = this.S = faces.S, c = this.top.cv; c.width = Math.round(375 * S); c.height = Math.round(812 * S); c.style.width = 375 * k + 'px'; c.style.height = 812 * k + 'px'; this.g = this.top.g = c.getContext('2d'); this.back = null; }
  at(n) { return this.v[n].at(this.t); }
  /* the page under the fog does not change, so it is drawn once */
  fogged() { if (this.back) return this.back; const S = this.S, [c, q] = leaf(375 * S, 812 * S), [m, b] = leaf(125, 271); q.scale(S, S); q.fillStyle = PG; q.fillRect(0, 0, 375, 812); collections(q); b.filter = 'blur(2.6px)'; b.drawImage(c, 0, 0, 125, 271); q.imageSmoothingQuality = 'high'; q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); return this.back = c; }
  /* one light. Behind its front the words are bright; before it they are dark, and the app's shimmer runs through them */
  light(g) {
    const w = wide(ASK), dim = this.at('dim'), front = mix(-SOFT, w + SOFT, this.at('fill')), on = sm(dim) * (1 - sm(win(front, w, w + SOFT))), low = mix(.88, .34, dim), since = this.t - this.B.light, u = (since / PERIOD + .12) % 1, c = mix(-.3, 1.3, u) * w, bell = x => Math.exp(-x * x * 2.2);
    const m = g.createLinearGradient(LEFT, 0, LEFT + w, 0); for (let j = 0; j <= 32; j++) { const x = w * j / 32, lit = 1 - sm((x - front + SOFT) / (2 * SOFT)), dark = low + .26 * sm(since / .35) * bell((x - c) / (.2 * w)) * on; m.addColorStop(j / 32, grey(Math.min(.95, mix(dark, .88, lit) + .07 * bell((x - front) / SOFT) * on))); } return m;
  }
  key(g) {
    const l = this.at('label'), f = this.at('white'), sd = this.at('side'), a = sm(win(sd, .1, .7)), y = this.at('ky'), show = (s, a, c) => text(g, s, 0, 6.5, '600 18px', c, a, -.1, 'center');
    if (a > .004) { const k = mix(.9, 1, sd), ring = (x, f) => { g.save(); g.globalAlpha = a; g.translate(x, y); g.scale(k, k); disc(g, 0, 0, 28, grey(.2)); f(); g.restore(); }; ring(mix(68, 54, sd), () => pic(g, 'g-undo', -18, -18, 36, 36, .3)); ring(mix(307, 321, sd), () => pic(g, 'g-pencil', -18.35, -18.35, 36.7, 36.7)); }
    const z = 1 - .03 * this.at('key'), w = this.at('kw'); g.save(); g.translate(187.5, y); g.scale(z, z); g.fillStyle = grey(mix(.2, .88, f)); round(g, -w / 2, -28, w, 56, 28); show('Find words', 1 - sm(win(l, 0, .45)), DARK); show('Finding words', sm(win(l, .55, 1)) * (1 - sm(win(l, 1, 1.45))), grey(.62)); show('Save 20', sm(win(l, 1.55, 2)), DARK); g.restore();
  }
  draw(t) {
    this.t = t; const S = this.S, g = this.g, B = this.B, lay = this.at('lay'); this.big.pile(this.pile, t, ''); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.clearRect(0, 0, g.canvas.width, g.canvas.height);
    if (lay > .004) { g.globalAlpha = lay; g.drawImage(this.fogged(), 0, 0); g.globalAlpha = 1; } g.setTransform(S, 0, 0, S, 0, 0);
    const out = this.at('out'); if (out < .996) { if (out > .01) g.filter = `blur(${(out * 6 * S).toFixed(2)}px)`; say(g, 'Find words for', LEFT, Y1, INK4, 1 - out); say(g, ASK, LEFT, Y2, t < B.go ? INK : this.light(g), 1 - out); g.filter = 'none'; }
    if (t < B.go && Math.floor(t * 1.9) % 2 === 0) { g.fillStyle = '#3b7bff'; round(g, LEFT + wide(ASK) + 1, Y2 - 25, 3, 32, 1.5); }
    const kb = this.at('kb'); if (kb > .004) pic(g, 'keyboard', 0, 477 + 345 * (1 - kb), 375, 335); this.key(g); this.top.finger(187.5, 433, cl(this.at('fo')));
  }
}
