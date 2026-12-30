const PG = grey(.06), INK = grey(.88), INK3 = grey(.56), INK4 = grey(.42), DARK = '#0b0b0b', ASK = NAME.gb + TAIL, BIG = '600 28px', LS = -.5, LEFT = 32, Y1 = 154, Y2 = 194;
const FIRST = 'Create a collection of', THEN = 'Finding words for', IDEAS = ['wine terms', 'old insults'], HINT = 'Swipe to remove from collection';
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);

/* ---- the Collections page ---- */
const TILE_H = 190.4, STEP = 200.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1]];
function tile(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(110.1 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
function collections(g) { g.fillStyle = PG; g.fillRect(0, 0, 375, 812); ['all', 'fav', 'c0'].forEach((id, j) => tile(g, id, 238 + j * STEP, j)); g.fillStyle = PG; g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 24, 50, 48, 48); disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); text(g, 'Collections', 187.5, 82.5, '700 24px', INK, 1, -.4, 'center'); }

/* ---- the light. It crosses your words in 2.2 s. The next one comes in while the tail of the last one goes out ---- */
const PASS = 2.2, PERIOD = 2.4, IN = 28, PAST = 12, TILT = Math.tan(20 * Math.PI / 180), RUN = .75;
/* front and tail in points; core: the brightest point; dark: a letter without light; glow: the light around the letters */
const LIGHTS = { fill: { name: 'Ask AI’s, and it fills' }, app: { name: 'Ask AI’s, as it is' }, last: { name: 'Last round', front: 13, tail: 46, core: 1, dark: .34, glow: .5 } };
/* when the AI has each of the 20 words, in seconds after the light starts */
const WAITS = {
  normal: { name: 'Normal', line: '2 s', at: j => .1 + 1.3 * j / 19 },
  slow: { name: 'Slow', line: '6 s', at: j => j < 7 ? .15 + .16 * j : j < 14 ? 2.6 + .2 * (j - 7) : 4.6 + .18 * (j - 14) },
};
class Light {
  constructor(W, w) {
    this.w = w; this.W = W; this.v = (w + IN + PAST) / PASS; this.done = W.at(19); const n = Math.floor(this.done / PERIOD), u = this.done - n * PERIOD, left = w + PAST - this.pos(this.done), need = left / this.v;
    /* the answer is there: the light runs on from where it is, faster, so you do not wait for a full pass */
    this.fast = n > 0 && need > RUN ? 2 * (left - this.v * RUN) / (RUN * RUN) : 0; this.full = this.done + (this.fast ? RUN : need); this.last = n;
    /* how far the letters stay bright after each pass: as far as the AI has words when the tail of the light leaves them */
    this.edge = Array.from({ length: n }, (_, k) => { let s = 0; while (s < w && this.have(k * PERIOD + (s + IN + 46) / this.v) > s / w) s += 1; return s; });
  }
  have(t) { let j = 0; while (j < 20 && this.W.at(j) <= t) j++; return j / 20; }
  pos(t) { if (t < 0) return -1e3; const n = Math.floor(t / PERIOD); if (this.fast !== undefined && t > this.done) { const d = t - this.done; return this.pos(this.done - 1e-6) + this.v * d + this.fast * d * d / 2; } return -IN + this.v * (t - n * PERIOD); }
  pass(t) { return Math.min(this.last, Math.max(0, Math.floor(t / PERIOD))); }
  /* the letter at s: how bright it stays, and how much light is on it now */
  look(s, t, L) {
    const x = s - this.pos(t), n = this.pass(t), kept = k => k < 0 ? 0 : k === this.last ? 1 : 1 - sm(win(s, this.edge[k] - 10, this.edge[k] + 10)), behind = sm(win(-x, -.4 * L.front, .8 * L.front)), late = n === this.last ? sm((t - this.done) / .4) : 1;
    const before = kept(n - 1), after = n === this.last ? Math.max(1 - sm(win(s - this.pos(this.done), -12, 0)), 0) * (1 - late) : 0, lit = mix(before, Math.max(before, kept(n) * (1 - after)), behind);
    const glow = x => Math.exp(-Math.pow(Math.abs(x) / (x > 0 ? L.front : L.tail), x > 0 ? 2 : 1.4)), old = n ? glow(s + IN - this.v * (t - (n - 1) * PERIOD)) : 0;
    return [n === this.last && this.done < PERIOD ? mix(before, 1, behind) : lit, Math.max(glow(x), old)];
  }
}

/* the app's own shimmer, AIPacing: grey .54, .94 at the middle of the band, .3 of the width to each side, 2.4 s from -.3 to 1.3. fill: letters behind it stay bright */
const APP = { base: .54, peak: .94, half: .3, period: 2.4 }, band = (f, x) => cl(1 - Math.abs(f - x) / APP.half);
class Shimmer {
  constructor(W, fill) {
    this.W = W; this.fill = fill; this.v = 1.6 / APP.period; this.done = W.at(19); const n = this.last = Math.floor(this.done / APP.period), left = 1.3 - this.pos(this.done), need = left / this.v;
    if (!fill) { this.full = Math.max(APP.period, this.done); return; } this.fast = n && need > RUN ? 2 * (left - this.v * RUN) / (RUN * RUN) : 0; this.full = this.done + (this.fast ? RUN : need);
    this.edge = Array.from({ length: n }, (_, k) => { let f = 0; while (f < 1 && Light.prototype.have.call(this, k * APP.period + (f + .6) / this.v) > f) f += .005; return f; });
  }
  pos(t) { if (this.fast !== undefined && t > this.done) { const d = t - this.done; return -.3 + this.v * (this.done - this.last * APP.period) + this.v * d + this.fast * d * d / 2; } return -.3 + this.v * (t - Math.floor(t / APP.period) * APP.period); }
  tone(f, t) {
    if (t < 0) return APP.base; const x = this.pos(t), n = Math.min(this.last, Math.floor(t / APP.period)), kept = k => k < 0 ? 0 : k === this.last ? 1 : 1 - sm(win(f, this.edge[k] - .05, this.edge[k] + .05)); let base = APP.base;
    if (this.fill) { const late = n === this.last && this.last ? sm((t - this.done) / .4) : 1, now = Math.max(kept(n - 1), kept(n) * (f > this.pos(this.done) ? 1 : late)); base = mix(APP.base, .88, f < x ? now : kept(n - 1)); } return mix(base, APP.peak, band(f, x));
  }
}

/* ---- the choreography. Every start hangs on a moment, not on a number ---- */
const WORDS = 2.2, TAP = 4.15, ORDER = [0, .06, .112, .156, .192, .222]; /* the six cards you can see: the gaps get shorter */
const beats = L => { const go = TAP + .05, light = go + .34, full = light + L.full, cards = full + .08, act = cards + .5, hint = act + .55; return { open: 0, go, light, full, cards, act, hint, end: hint + 2.9 }; };
const HOW = { light(p, _, ids, w) { const C = p.o.cards + .1; ids.forEach((i, j) => { const P = p.p[i], G = p.place(i, w), t = C + (ORDER[j] ?? 0), far = j < 6; P.xa.x0 = 0; for (const k of ['x', 'k', 'l', 'nt', 'tx']) P[k].set(t, { ...G, nt: 1, tx: 1 }[k]); P.y.set(t, G.y + (far ? 56 - 4 * j : 0)); P.a.set(t, 0); P.a.tween(t + .001, 1, .22); if (far) P.y.go(t + .001, G.y, .56); P.xa.tween(p.o.act, 1, .22, LIN); }); } };
/* one card shows that it can go: almost half its width to the side, a short stop, and back */
const PULL = { card: 3, by: 72, lean: 3, out: .42, stay: .14, back: .5 };

class Phone {
  constructor(host, W) {
    this.big = new Easel(host); this.top = Object.create(Easel.prototype); this.top.cv = document.createElement('canvas'); host.append(this.top.cv); this.light = Phone.light === 'last' ? new Light(W, wide(ASK)) : new Shimmer(W, Phone.light === 'fill'); const B = this.B = beats(this.light), v = this.v = {};
    for (const [n, x] of Object.entries({ lay: 1, fog: 0, idea: 0, ed: 0, typed: 0, kb: 0, line: 0, dim: 0, out: 0, save: 0, sy: 20, hint: 0, key: 0, fx: 110, fy: Y2 - 10, fo: 0 })) v[n] = new Track(x);
    /* 1. an idea goes, the next one comes; you tap the words and write */
    v.idea.tween(.8, 1, .7, LIN); this.tap(WORDS, 110, Y2 - 10); v.fog.tween(WORDS, 1, .3); v.kb.go(WORDS, 1, .5, .9); v.ed.tween(WORDS, 1, .22, LIN); v.typed.tween(WORDS + .65, ASK.length, .85, LIN);
    /* 2. the tap: the key and the keyboard go down as one; the first line changes */
    this.tap(TAP, 187.5, 433); v.key.tween(TAP - .06, 1, .09); v.key.tween(B.go, 0, .2); v.kb.go(B.go, 0, .44); v.line.tween(B.go + .04, 1, .4, LIN); v.dim.tween(B.go + .04, 1, .34, IO);
    /* 4. the last letter is bright: the sentence goes, the cards come */
    v.lay.tween(B.cards, 0, .24, IO); v.out.tween(B.cards, 1, .24); const p = this.pile = new Pile(20, false, 'less', { grid: true, how: 'light', say: 0, cards: B.cards, act: B.act }); p.bar = { ...BAR, end: 668, solid: 676, clear: 590 }; p.arrive(B.go); p.ch.ev = []; p.tt.x0 = 0; p.tt.ev = []; p.tt.tween(B.cards + .14, 1, .3, IO); v.save.tween(B.act, 1, .22); v.sy.go(B.act, 0, .42);
    /* 5. the sentence above the key, and one card shows what it means */
    v.hint.tween(B.hint, 1, .35, LIN); const c = p.p[PULL.card], X = p.slot(1, 1).x, t = B.hint + .15, b = t + PULL.out + PULL.stay; c.x.tween(t, X + PULL.by, PULL.out, IO); c.l.tween(t, PULL.lean, PULL.out, IO); c.x.go(b, X, PULL.back, .82); c.l.go(b, 0, PULL.back, .82);
  }
  tap(t, x, y) { const v = this.v; v.fx.set(t - .15, x); v.fy.set(t - .15, y); v.fo.tween(t - .14, 1, .1); v.fo.tween(t + .05, 0, .16); }
  size(k, faces) { this.big.size(k, faces); const S = this.S = faces.S, c = this.top.cv; c.width = Math.round(375 * S); c.height = Math.round(812 * S); c.style.width = 375 * k + 'px'; c.style.height = 812 * k + 'px'; this.g = this.top.g = c.getContext('2d'); this.pages = null; this.band = leaf((wide(ASK) + 80) * S, 90 * S); }
  at(n) { return this.v[n].at(this.t); }
  /* the page, sharp and under the fog: it stands still, so each is drawn once */
  page(fog) {
    if (!this.pages) { const S = this.S, [a, p] = leaf(375 * S, 812 * S), [b, q] = leaf(375 * S, 812 * S), [m, s] = leaf(125, 271); p.scale(S, S); collections(p); s.filter = 'blur(2.6px)'; s.drawImage(a, 0, 0, 125, 271); q.scale(S, S); q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); this.pages = [a, b]; } return this.pages[fog];
  }
  /* a gradient that leans with the light */
  ramp(g, x, y, f) { const w = this.light.w, c = 1 / (1 + TILT * TILT), a = -40, b = w + 40, m = g.createLinearGradient(x + a, y, x + a + (b - a) * c, y + (b - a) * c * TILT), N = 72; for (let j = 0; j <= N; j++) m.addColorStop(j / N, f(mix(a, b, j / N))); return m; }
  words(g, a) {
    const t = this.t - this.B.light, d = this.at('dim'), L = LIGHTS[Phone.light], y = Y2 - 10; if (d < .004) { say(g, ASK, LEFT, Y2, INK, a); return; }
    if (!L.glow) { const w = wide(ASK), m = g.createLinearGradient(LEFT, 0, LEFT + w, 0), N = 60; for (let j = 0; j <= N; j++) m.addColorStop(j / N, grey(mix(.88, this.light.tone(j / N, t), d))); say(g, ASK, LEFT, Y2, m, a); return; }
    say(g, ASK, LEFT, Y2, this.ramp(g, LEFT, y, s => { const [lit, e] = this.light.look(s, t, L); return grey(mix(mix(mix(.88, L.dark, d), .88, lit), L.core, e)); }), a);
    if (t < 0) return; const S = this.S, [c, q] = this.band; q.setTransform(1, 0, 0, 1, 0, 0); q.clearRect(0, 0, c.width, c.height); q.setTransform(S, 0, 0, S, 0, 0);
    say(q, ASK, 40, 55, this.ramp(q, 40, 45, s => `rgba(255,255,255,${this.light.look(s, t, L)[1].toFixed(3)})`)); g.save(); g.globalCompositeOperation = 'lighter'; for (const [r, k] of [[3, .45], [10, .8]]) { g.globalAlpha = a * L.glow * k; g.filter = `blur(${(r * S).toFixed(1)}px)`; g.drawImage(c, LEFT - 40, Y2 - 55, c.width / S, c.height / S); } g.restore();
  }
  sentence(g) {
    const out = this.at('out'), a = 1 - out, l = this.at('line'), n = Math.round(this.at('typed')), ed = this.at('ed'), u = this.at('idea'); if (out > .996) return; if (out > .01) { g.save(); g.filter = `blur(${(out * 6 * this.S).toFixed(2)}px)`; }
    say(g, FIRST, LEFT, Y1, INK4, a * (1 - sm(win(l, 0, .42)))); say(g, THEN, LEFT, Y1, INK4, a * sm(win(l, .42, 1)));
    if (n === ASK.length) this.words(g, a); else if (n) say(g, ASK.slice(0, n), LEFT, Y2, INK); else { const s = IDEAS[u < .5 ? 0 : 1], b = u < .5 ? 1 - sm(win(u, 0, .5)) : sm(win(u, .5, 1)); say(g, s, LEFT, Y2, grey(mix(.88, .3, ed)), b); }
    if (out > .01) g.restore(); if (ed > .5 && this.t < this.B.go && ((n > 0 && n < ASK.length) || Math.floor(this.t * 1.9) % 2 === 0)) { g.fillStyle = '#3b7bff'; round(g, LEFT + (n ? wide(ASK.slice(0, n)) + 1 : -3), Y2 - 25, 3, 32, 1.5); }
  }
  /* the keyboard and the key on it move as one thing */
  board(g) { const d = 420 * (1 - this.at('kb')); if (d > 400) return; pic(g, 'keyboard', 0, 477 + d, 375, 335); capsule(g, 187.5, 433 + d, 327, 'Find words', 1, 1, this.at('key')); }
  bar(g) { const a = this.at('save'); if (a < .004) return; const y = BAR.key + this.at('sy'); g.save(); g.globalAlpha = a; disc(g, 54, y, 28, grey(.2)); pic(g, 'g-undo', 36, y - 18, 36, 36, .3); disc(g, 321, y, 28, grey(.2)); pic(g, 'g-pencil', 302.65, y - 18.35, 36.7, 36.7); g.restore(); capsule(g, 187.5, y, 187, 'Save 20', 1, a); text(g, HINT, 187.5, BAR.text, '600 16px', INK3, this.at('hint'), -.2, 'center'); }
  draw(t) {
    this.t = t; const S = this.S, g = this.g, lay = this.at('lay'), f = this.at('fog'); this.big.pile(this.pile, t, ''); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.clearRect(0, 0, g.canvas.width, g.canvas.height);
    if (lay > .004) { if (f < .996) g.drawImage(this.page(0), 0, 0); g.globalAlpha = f * lay; if (f > .004) g.drawImage(this.page(1), 0, 0); g.globalAlpha = 1; } g.setTransform(S, 0, 0, S, 0, 0);
    this.sentence(g); this.board(g); this.bar(g); this.top.finger(this.at('fx'), this.at('fy'), cl(this.at('fo')));
  }
}
Phone.light = 'fill';
