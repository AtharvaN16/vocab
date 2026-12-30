const WORDS = {
  s: { name: 'Sanguine', say: [['SANGG', 1], ['-gwin', 0]] },
  c: { name: 'Circumlocution', say: [['sir', 0], ['-kuhm', 0], ['-loh', 0], ['-KYOO', 1], ['-shuhn', 0]] },
};
let WORD = 's', CALM = false, LIGHT = true; /* CALM = reduced motion: nothing travels, two states fade into each other */
/* the app's curve for its long fades (EasedFade.veil) */
const VEIL = t => ((1 - t) ** 2 * (1 + 2 * t)) ** 1.6;
const LEANS = [-3, 2.5, -2.5, 3, -3.5, 2.5, -2.5], HALF = OH * SMALL / 2;
/* the springs of the app: a word opens in 0.3 and closes in 0.28 with a push, a card lifts in 0.38 and goes back in 0.34 */
const spring = { open: [.3, 12], close: [.28, 12], lift: [.38, 4], back: [.34, 4], roll: .4 };
const pullOf = x => Math.sign(x) * 812 * (1 - 1 / (Math.abs(x) * .55 / 812 + 1)), pushOf = y => Math.sign(y) * (1 / (1 - Math.min(.95, Math.abs(y) / 812)) - 1) * 812 / .55;

class Phone {
  constructor(host, id) { this.id = id; this.C = CON[id]; [this.cv] = leaf(1, 1); this.g = this.cv.getContext('2d', { alpha: false }); [this.lc, this.l] = leaf(1, 1); host.append(this.cv); if (this.C.lamp) this.lamp = lamp(...this.C.lamp); this.scene(); }
  size(k, dpr) { this.k = k; const S = this.S = k * dpr; for (const c of [this.cv, this.lc]) { c.width = Math.round(375 * S); c.height = Math.round(812 * S); } this.bare = leaf(this.lc.width, 320 * S); this.cv.style.width = 375 * k + 'px'; this.cv.style.height = 812 * k + 'px'; for (const g of [this.g, this.l]) g.imageSmoothingQuality = 'medium'; }
  /* the headword as large as this page allows, in its own room */
  title() { const C = this.C, W = WORDS[WORD].name, at = s => measure(W, `800 ${s}px`, -1.1 * s / 40), s = Math.min(C.size, C.size * C.room / (at(C.size) + (C.pair ? 1.0125 * C.size : 0))); return { W, s, w: at(s), at, d: Math.min(C.dock[1], C.dock[1] * C.dock[2] / (at(C.dock[1]) + this.beside(C.dock[1]).w)) }; }
  /* a wide word gets small a little sooner than it rises, so it passes between the keys and does not touch them */
  sizeAt(N, e) { return mix(N.s, N.d, 1 - (1 - e) ** (1 + .7 * win(N.w + this.beside(N.s).w, 231, 327))); }
  /* how far the word is on its way into the header: 0 large, 1 there. It leaves at the speed of the finger and slows down as it arrives. An open card has the large word above it */
  rise(s, p) { const C = this.C, u = win(s, 0, C.way); return ((3 - 2 * u) * u * u + C.way / (C.base - C.dock[0]) * u * (1 - u) ** 2) * (1 - sm(win(p, 0, .8))); }
  mv(k, t, to, r, v = 0) { CALM ? k.set(t, to) : k.go(t, to, r, 1, v); }
  scene() {
    const T = x => new Track(x), v = this.v = {}; for (const [n, x] of Object.entries({ o: 0, s: 0, p: 0, at: 0, pull: 0, li: 0, fog: 0, say: 0, fx: 187, fy: 420, fo: 0 })) v[n] = T(x); this.keys = Object.fromEntries(['x', 'ask', 'save', 'say', 'edit'].map(k => [k, T(0)])); this.voice = []; this.press = T(0); this.past = [{ t: -1, i: 0, open: false }]; this.marks = []; this.cuts = [];
    this.n = SIZE[WORD] ? Object.keys(SIZE[WORD]).length : 5; this.top = []; let y = this.C.top + 4; for (let i = 0; i < this.n; i++) { this.top.push(y); y += Math.min(2 * HALF + 22, Math.max(104, (SIZE[WORD]?.[i] ?? 180) * SMALL + 22)); } this.reach = Math.max(0, this.top.at(-1) + 2 * HALF - this.C.foot);
    const tap = (t, x, y) => { v.fx.set(t - .16, x); v.fy.set(t - .16, y); v.fo.tween(t - .16, 1, .1); v.fo.tween(t + .05, 0, .16); }, key = (t, k) => { const K = this.C.keys[k], [x, y] = K === 'word' ? this.speaker() : K; tap(t, x, y); this.keys[k].tween(t - .07, 1, .1); this.keys[k].tween(t + .05, 0, .2); };
    this.mark(0, 'The deck'); tap(.45, 200, 430); this.press.tween(.38, 1, .1); this.press.tween(.5, 0, .2); this.open(.48); this.mark(.45, 'Open the word');
    const far = this.reach; if (far > 30) {
      this.mark(2, 'Scroll slowly'); v.fx.set(1.84, 290); v.fy.set(1.84, 590); v.fo.tween(1.84, 1, .1); for (let j = 1; j <= 60; j++) { const q = 2 + 1.2 * j / 60, x = 130 * sm(j / 60); v.s.set(q, x); v.fy.set(q, 590 - x); } v.fo.tween(3.4, 0, .16);
      for (const [t0, a, b, y0, n] of [[4, 130, far, 590, 'Scroll to the end'], [5.6, far, 0, 330, 'Back to the top']]) { this.mark(t0, n); const D = (b - a) * .4, T0 = .24; v.fx.set(t0 - .16, 290); v.fy.set(t0 - .16, y0); v.fo.tween(t0 - .16, 1, .1); for (let j = 1; j <= 14; j++) { const u = (j / 14) ** 1.5, q = t0 + T0 * j / 14; v.s.set(q, a + D * u); v.fy.set(q, y0 - D * u); } v.fo.tween(t0 + T0, 0, .16); v.s.glide(t0 + T0, b, (b - a - D) / (1.5 * D / T0)); } }
    this.mark(7, 'Listen'); key(7, 'say'); v.s.set(6.9, 0); this.listen(7.03);
    const c = Math.min(2, this.n - 1), h = this.home(c); this.mark(9.2, 'Tap a card'); tap(9.2, h.x, h.y - HALF + 60); this.lift(9.23, c);
    this.mark(10.4, 'Swipe'); v.fx.set(10.24, 300); v.fy.set(10.24, 520); v.fo.tween(10.24, 1, .1); for (let j = 1; j <= 12; j++) { const u = (j / 12) ** 1.4, q = 10.4 + .2 * j / 12; v.at.set(q, c + .33 * u); v.fx.set(q, 300 - 110 * u); } v.fo.tween(10.6, 0, .16); this.turn(10.6, c + 1, 2.2);
    this.mark(11.6, 'Put it back'); key(11.6, 'x'); this.back(11.63); this.mark(12.8, 'Close the word'); key(12.8, 'x'); this.close(12.83); this.len = 14;
  }
  mark(t, n) { this.marks.push([t, n]); }
  was(t) { let w = this.past[0]; for (const x of this.past) if (x.t <= t) w = x; else break; return w; }
  set(t, p) { const w = { ...this.was(t), ...p, t }; this.past = this.past.filter(x => x.t < t); this.past.push(w); if (CALM) this.cuts.push(t); return w; }
  all() { return [...Object.values(this.v), ...Object.values(this.keys), this.press]; }
  cut(t) { this.all().forEach(x => x.cut(t)); this.past = this.past.filter(w => w.t <= t); this.marks = this.marks.filter(m => m[0] <= t); this.voice = this.voice.filter(x => x <= t); this.cuts = this.cuts.filter(x => x <= t); }
  settle(t) { const v = this.v; v.fo.tween(t, 0, .1); if (v.o.goal(t) > .5 && v.li.goal(t) < 1) v.li.tween(t, 1, .5); for (const k of Object.values(this.keys)) k.tween(t, 0, .1); this.press.tween(t, 0, .1); if (v.fog.goal(t) > 0) this.hush(t + .6); if (v.s.goal(t) !== v.s.at(t)) v.s.go(t, cl(v.s.goal(t), 0, this.reach), .4); }
  /* the motions */
  go(k, t, to, [r, push]) { this.mv(this.v[k], t, to, r, push * (to - this.v[k].at(t))); }
  open(t) { if (this.v.o.at(t) < .02) this.v.s.set(t, 0); this.set(t, { page: 1 }); this.go('o', t, 1, spring.open); this.v.li.tween(t + .08, 1, .9, SLOW); }
  close(t) { this.set(t, { page: 0 }); this.go('o', t, 0, spring.close); this.v.li.tween(t, 0, .22); this.hush(t); }
  lift(t, i) { this.set(t, { i, open: true }); this.v.at.set(t, i); this.mv(this.v.pull, t, 0, .38); this.go('p', t, 1, spring.lift); }
  back(t, speed = 0) { const y = this.v.pull.at(t); this.set(t, { open: false }); this.go('p', t, 0, spring.back); this.mv(this.v.pull, t, 0, .34, y > 1 ? cl(-speed / y, -12, 4) * -y : 0); }
  /* the next card comes in; the pile scrolls along behind it, so the card goes back to a place in view */
  turn(t, i, v = 0) { i = cl(i, 0, this.n - 1); const w = this.was(t); if (i !== w.i) this.set(t, { i, open: true }); this.mv(this.v.at, t, i, spring.roll, v); const top = this.top[i] - this.C.top - 4, s = this.v.s.at(t); if (top - s < 60 || top - s > 300) this.v.s.go(t, cl(top - 110, 0, this.reach), .5); }
  listen(t) { const v = this.v; this.voice = this.voice.filter(x => x < t - 1.2); this.voice.push(t); v.say.cut(t); v.fog.cut(t); v.say.tween(t, 1, .6, LIN); v.fog.tween(t, 1, .25); this.hush(t + 1.5); }
  hush(t) { this.v.fog.tween(t, 0, .5, SLOW); this.v.say.tween(t + .5, 0, .35); }
  /* where a card lies in the pile, without the scroll */
  home(i) { return { x: i % 2 ? 229 : 146, y: this.top[i] + HALF, l: LEANS[i % 7], k: SMALL }; }
  pose(t, i, w, s, p, at, pull) {
    const C = this.C, h = this.home(i), y = h.y - s, base = { i, x: h.x, y, l: h.l, k: h.k, a: 1, p: 0, up: 0 }; if (p < .0005) return base; const far = Math.abs(i - at), on = i === w.i;
    if (Math.abs(i - w.i) < 2 || p > .82 && far < 1.5) { const q = on ? p : 1 - (1 - p) ** 2, tug = .15 * cl(pull / 110); return { i, x: mix(h.x, 187.5 + (i - at) * (OW * .98 + 12), q), y: mix(y, C.open, on ? p : p * p) + (on ? pull - tug * (y - C.open) : 0), l: h.l * (1 - p), k: mix(SMALL, 1 - .04 * Math.min(1, far), p), a: 1, p, up: 1 }; }
    return { ...base, y: y + (i < w.i ? -460 : 460) * p, l: h.l * (1 + .6 * p), a: 1 - cl((p - .2) / .6) };
  }
  hit(t, x, y) { const w = this.was(t), v = this.v, L = [...Array(this.n).keys()].map(i => this.pose(t, i, w, v.s.at(t), v.p.at(t), v.at.at(t), v.pull.at(t))).reverse(); return L.find(P => { const a = -P.l * Math.PI / 180, X = x - P.x, Y = y - P.y; return P.a > .3 && Math.abs(X * Math.cos(a) - Y * Math.sin(a)) < OW * P.k / 2 && Math.abs(X * Math.sin(a) + Y * Math.cos(a)) < OH * P.k / 2; })?.i ?? -1; }
  /* beside the word on today's page, under it when the word stands in the middle */
  /* the speaker stands to the right of a centred word, and the two are centred together. C.side: a speaker of a fixed size (24 pt).
     C.pair: the speaker keeps today's proportion to the word (24 pt beside 40 pt), so it grows and shrinks with it, but it is never smaller than 17 pt; the gap is .3 of the word's size */
  beside(s) { const C = this.C; const z = Math.max(.7, s / 40), w = 28.5 * z; return C.pair ? { w: .3 * s + w, mid: .3 * s + w / 2, z } : { w: C.side ?? 0, mid: (C.side ?? 0) - 14.5, z: 1 }; }
  wordX(w, s) { return this.C.left ?? 187.5 - (w + this.beside(s).w) / 2; }
  speaker() { const C = this.C, N = this.title(); if (C.side || C.pair) return [this.wordX(N.w, N.s) + N.w + this.beside(N.s).mid, C.base - .3425 * N.s]; return C.left ? [34 + this.title().w + 34.6, this.C.base - 13.7] : [187.5, this.C.base + 32]; }
  draw(t) {
    const c = CALM ? this.cuts.filter(x => x <= t).at(-1) : undefined, u = c === undefined ? 1 : win(t, c, c + .22); this.frame(t); if (u >= 1) return; const [old, q] = this.old ??= leaf(1, 1), [now, m] = this.now ??= leaf(1, 1); for (const [a, b] of [[now, m], [old, q]]) { a.width = this.cv.width; a.height = this.cv.height; if (b === q) this.frame(c - .001); b.drawImage(this.cv, 0, 0); } const g = this.g; g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.drawImage(old, 0, 0); g.globalAlpha = sm(u); g.drawImage(now, 0, 0); g.globalAlpha = 1;
  }
  /* one card picture at a place; its text moves from the pile to the open card in steps that the app drew */
  card(g, P, a = 1, blank = false) {
    const D = cast(), n = IM[`${WORD}-${P.i}-14`] ? 14 : 7, f = cl(P.p) * n, k = Math.floor(f + (P.i > this.n - 4 ? .5 : 0)); g.save(); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); g.scale(P.k * (P.z ?? 1), P.k * (P.z ?? 1)); g.globalAlpha = a * P.a; g.drawImage(D.c, -OW / 2 - D.m, -OH / 2 - D.m); const b = blank ? null : IM[`${WORD}-${P.i}-${k}`]; if (b) g.drawImage(b, -OW / 2, -OH / 2, OW, OH); else { g.fillStyle = grey(G.plate); round(g, -OW / 2, -OH / 2, OW, OH, 28); g.fill(); } if (!blank && P.i <= this.n - 4 && f > k && k < n) { g.globalAlpha *= f - k; g.drawImage(IM[`${WORD}-${P.i}-${k + 1}`], -OW / 2, -OH / 2, OW, OH); } g.restore();
  }
  frame(t) {
    const g = this.g, l = this.l, S = this.S, C = this.C, v = this.v, w = this.was(t), at = k => v[k].at(t), o = at('o'), O = cl(o), s = at('s'), p = cl(at('p'), 0, 1.02), li = LIGHT ? at('li') : 0, fog = cl(at('fog')), gone = 1 - sm(win(O, 0, .42)), come = sm(win(O, .42, .92)), N = this.title(); g.setTransform(S, 0, 0, S, 0, 0); g.globalAlpha = 1;
    const ground = () => { g.fillStyle = grey(mix(G.deck, G.page, O)); g.fillRect(0, 0, 375, 812); if (C.lamp && li > .004) { g.globalAlpha = li; g.drawImage(this.lamp ??= lamp(...C.lamp), 0, 0, 375, 812); g.globalAlpha = 1; } }; ground();
    /* the rest of the deck behind the word that opens */
    if (gone > .004) { text(g, 'All words', 187.5, 84.2, '700 24px', INK, gone, -.4, 'center'); for (const [dy, inset, c] of [[22, 36, .11], [11, 18, .13]]) { const k = 1 - 2 * inset / OW; g.save(); g.globalAlpha = gone; g.translate(187.5, DECK.y + DECK.h + dy); g.scale(k, k); g.fillStyle = grey(c); round(g, -OW / 2, -200, OW, 200, 28); g.fill(); g.restore(); } }
    /* the word: from its place on the deck card to its place on this page. With a big word it goes on: up between the keys as you scroll */
    const e = this.rise(s, p), ps = this.sizeAt(N, e), pb = mix(C.base, C.dock[0], e), pw = N.w * ps / N.s, lead = 1 - Math.max(0, 1 - O) ** 1.29, deckS = Math.min(40, 40 * 263 / N.at(40)), size = mix(deckS, ps, lead), wx = mix(DECK.word[0], this.wordX(pw, ps), lead), wb = mix(DECK.word[1], pb, lead) + Math.max(0, -s);
    /* the speaker is one pair with the word: it travels with it */
    if (C.side || C.pair) { const b = this.beside(size); this.pair = [wx + N.w * size / N.s + b.mid, wb - .3425 * size, b.z]; }
    const word = (a, q = g) => { if (a < .004) return; q.save(); q.translate(wx, wb); q.scale(size / N.s, size / N.s); text(q, N.W, 0, 0, `800 ${N.s}px`, INK, a, -1.1 * N.s / 40); q.restore(); };
    /* the cards */
    const pull = at('pull'), sec = at('at'), poses = [...Array(this.n).keys()].map(i => this.pose(t, i, w, s, p, sec, pull)); l.setTransform(1, 0, 0, 1, 0, 0); l.globalCompositeOperation = 'source-over'; l.globalAlpha = 1; l.clearRect(0, 0, this.lc.width, this.lc.height); l.setTransform(S, 0, 0, S, 0, 0);
    const lay = (l, blank) => poses.forEach(P => {
      if (P.y - HALF * 1.5 > 900 || P.y + HALF * 1.5 < -60) return; if (o >= .9995) return this.card(l, P, 1, blank); if (P.i > 0 || p > .5) return this.card(l, { ...P, y: P.y + (1 - O) * (70 + 26 * P.i) }, come, blank);
      /* the deck card itself turns into the first card of the pile */
      const z = 1 - .02 * this.press.at(t) * (1 - O), x = mix(187.5, P.x, o), y = mix(DECK.y + DECK.h / 2, P.y, o), k = mix(1, P.k, o) * z, H = mix(DECK.h, OH, O), D = cast(); l.save(); l.translate(x, y); l.rotate(P.l * o * Math.PI / 180); l.scale(k, k); l.globalAlpha = O; l.drawImage(D.c, -OW / 2 - D.m, -H / 2 - D.m, OW + 2 * D.m, H + 2 * D.m); l.globalAlpha = 1; l.fillStyle = grey(mix(G.card, G.plate, O)); round(l, -OW / 2, -H / 2, OW, H, 28); l.fill(); pic(l, 'base', -OW / 2 - 12, -H / 2 - 12, OW + 24, DECK.h + 24, 1 - O); if (blank) return l.restore(); const q = mix(1, 22 / 30, o); pic(l, 'face-' + WORD, -OW / 2 + 32 * (1 - q), -H / 2 + 110 * (1 - q) - 23.5 * o, 325 * q, 457 * q, C.left || v.o.goal(t) > .5 ? gone : 1 - sm(win(O, 0, C.side || C.pair ? .08 : .2))); if (come > .004) { l.globalAlpha = come; const b = IM[`${WORD}-0-0`]; if (b) { l.save(); round(l, -OW / 2, -H / 2, OW, H, 28); l.clip(); l.drawImage(b, -OW / 2, -H / 2, OW, OH); l.restore(); } } l.restore();
    });
    lay(l);
    /* at the top the cards go on over the light, up to the edge of the screen. Only their text fades there, on the curve of the Collections page (C.fade: from, to):
       faint behind the word, all there below it. The place of the pronunciation, and of the large word above an opening card, stays free of text */
    const q = sm(cl(at('say') * 2)), up = sm(win(p, 0, .1)), shut = v.o.goal(t) < .5 && s > 0 ? sm(win(1 - O, 0, .04)) * (wb + .3 * size) : 0, ly = mix(...C.line2, e), y0 = Math.max(C.fade[0], mix(0, ly + 6, q), mix(0, 172, up), shut), y1 = Math.max(C.fade[1], mix(0, ly + 50, q), mix(0, 200, up), shut && shut + 34), end = Math.min(this.bare[0].height, Math.ceil(y1 * S));
    const long = c => { const m = c.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 16; j++) m.addColorStop(j / 16, `rgba(0,0,0,${1 - VEIL(1 - j / 16)})`); return m; };
    if (O > .02 && poses.some(P => P.a > .01 && P.y - HALF * 1.12 < y1)) {
      { const [c, m] = this.bare; m.setTransform(1, 0, 0, 1, 0, 0); m.globalCompositeOperation = 'source-over'; m.globalAlpha = 1; m.clearRect(0, 0, c.width, c.height); m.save(); m.beginPath(); m.rect(0, 0, c.width, end); m.clip(); m.setTransform(S, 0, 0, S, 0, 0); lay(m, true); m.globalCompositeOperation = 'destination-in'; m.fillStyle = long(m); m.fillRect(-10, -10, 400, y1 + 40); m.restore(); }
      l.globalCompositeOperation = 'destination-out'; l.fillStyle = long(l); l.fillRect(-10, -10, 400, y1 + 40);
      { l.globalCompositeOperation = 'lighter'; l.setTransform(1, 0, 0, 1, 0, 0); l.drawImage(this.bare[0], 0, 0, this.lc.width, end, 0, 0, this.lc.width, end); l.setTransform(S, 0, 0, S, 0, 0); }
      l.globalCompositeOperation = 'source-over';
    }
    const held = (1 - sm(win(p, .8, 1))) * sm(win(O, .4, .95)), more = sm(win(this.reach - s, 0, 110)) * (1 - sm(win(p, 0, .7)));
    if (held > .004) { l.globalCompositeOperation = 'destination-out'; const m = l.createLinearGradient(0, C.fall[0], 0, 812); for (let j = 0; j <= 14; j++) m.addColorStop(j / 14, `rgba(0,0,0,${held * more * C.fall[1] * sm(j / 14)})`); l.fillStyle = m; l.fillRect(-10, C.fall[0], 400, 830 - C.fall[0]); l.globalCompositeOperation = 'source-over'; }
    g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(this.lc, 0, 0); g.setTransform(S, 0, 0, S, 0, 0);
    /* the word and the keys are over the cards */
    if (fog < .004) { word(1); this.bar(g, t, O, 1); } else { this.bar(g, t, O, 1, 'say'); this.haze(); this.mist(g, fog); word(1); this.bar(g, t, O, 1, '', 'say'); }
    this.line(g, t, N, mix(...C.line2, e));
    pic(g, 'status', 0, 0, 375, 44); const fo = cl(at('fo')); if (fo > .004) { g.fillStyle = white(.3 * fo); g.beginPath(); g.arc(at('fx'), at('fy'), 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
  /* the app's fog while the voice plays: 70 % page grey and a blur */
  haze() { let from = this.cv; for (let i = 0; i < 4; i++) { const [c, q] = (this.steps ??= [])[i] ??= leaf(1, 1), w = Math.ceil(from.width / 2), h = Math.ceil(from.height / 2); if (c.width !== w) { c.width = w; c.height = h; } q.imageSmoothingQuality = 'high'; q.drawImage(from, 0, 0, w, h); from = c; } for (let i = 2; i >= 0; i--) { const [c, q] = this.steps[i]; q.imageSmoothingQuality = 'high'; q.drawImage(from, 0, 0, c.width, c.height); from = c; } }
  mist(g, a) { g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = a; g.drawImage(this.steps[0][0], 0, 0, this.cv.width, this.cv.height); g.setTransform(this.S, 0, 0, this.S, 0, 0); g.globalAlpha = .62 * a; g.fillStyle = grey(G.page); g.fillRect(0, 0, 375, 812); if (this.C.lamp && LIGHT) g.drawImage(this.lamp, 0, 0, 375, 812); g.globalAlpha = 1; }
  /* how the word is said: the parts write in one after the other */
  line(g, t, N, y) {
    const u = this.v.say.at(t); if (u < .004) return; const on = this.v.say.goal(t) > .5, S = WORDS[WORD].say, f = x => `${x ? 600 : 500} 20px`, W = S.map(([s, x]) => measure(s, f(x), -.2)), all = W.reduce((a, b) => a + b, 0); let x = this.C.left ?? 187.5 - all / 2;
    S.forEach(([s, hot], i) => { const q = on ? OUT(win(u * .6, .07 * i, .07 * i + .26)) : u; text(g, s, x, y + (on ? 6 * (1 - q) : 0), f(hot), hot ? INK2 : INK3, q, -.2); x += W[i]; });
  }
  /* the keys: each one starts as the key that the deck has in the same place */
  bar(g, t, O, a, but = '', only = '') {
    const K = this.C.keys, come = sm(win(O, .4, .95)), gone = 1 - sm(win(O, 0, .45)), used = new Set(), DK = { gear: [44, 76, 48, 48], plus: [331, 76, 48, 48], cards: [48, 738, 56, 56], shuffle: [187.5, 738, 128, 64], quiz: [327, 738, 56, 56] };
    const plate = (x, y, w, h, c) => { g.fillStyle = c; round(g, x - w / 2, y - h / 2, w, h, h / 2); g.fill(); }, mark = (n, x, y, z, a) => pic(g, n, x - 22 * z, y - 22 * z, 44 * z, 44 * z, a), old = (n, x, y, a) => pic(g, 'd-' + n, x - 28, y - 28, 56, 56, a);
    for (const [k, q] of Object.entries(K)) {
      const from = q === 'word' ? '' : q[4]; if (from && from !== 'out') used.add(from); if (k === but || only && k !== only) continue; const say = k === 'say' ? 'g-say' + this.wave(t) : 'g-' + k, z = 1 - .05 * this.keys[k].at(t);
      if (q === 'word') { const [x, y, big = 1] = this.pair ?? this.speaker(), B = 22 * z * big, u = this.C.left || this.pair ? 0 : sm(cl(this.v.say.at(t) * 3)); g.globalAlpha = come * (1 - u); pic(g, say, x - B, y - B, 2 * B, 2 * B, this.v.fog.at(t) > .3 ? 1 : .6); g.globalAlpha = 1; continue; }
      const top = q[1] < 200, d = DK[from], e = from === 'out' ? sm(win(O, .15, .9)) : O, X = d ? mix(d[0], q[0], O) : from === 'out' ? mix(187.5 + Math.sign(q[0] - 187.5) * 36, q[0], e) : q[0], Y = d ? mix(d[1], q[1], O) : q[1], wd = (d ? mix(d[2], q[2], O) : q[2]) * z, h = (d ? mix(d[3], q[3], O) : q[3]) * z; g.globalAlpha = d ? a : a * (from === 'out' ? sm(win(O, .15, .6)) : come);
      if (top) { plate(X, Y, wd, h, white(.113)); if (from === 'plus') { const A = g.globalAlpha; g.globalAlpha = A * (1 - O); plate(X, Y, wd, h, INK); g.globalAlpha = A; } } else { g.shadowColor = `rgba(0,0,0,${.28 * O})`; g.shadowBlur = 14 * this.S; g.shadowOffsetY = 3 * this.S; plate(X, Y, wd, h, grey(mix(G.key, G.tile, O))); g.shadowColor = 'transparent'; }
      if (d) old(from, X, Y, gone); mark(say, X, Y, (k === 'say' ? (top ? .82 : 1.12) : top ? 1 : 1.3) * z, d ? come : 1); g.globalAlpha = 1;
    }
    if (gone > .004 && !only) for (const [n, d] of Object.entries(DK)) if (!used.has(n)) { g.globalAlpha = gone; const out = d[1] > 400 ? 40 * O : 0; plate(d[0], d[1] + out, d[2], d[3], n === 'plus' ? INK : grey(G.key)); old(n, d[0], d[1] + out, 1); g.globalAlpha = 1; }
  }
  wave(t) { const b = this.voice.filter(x => x <= t).at(-1); return b === undefined || t > b + .9 ? '' : '-' + (1 + Math.floor((t - b) / .15) % 3); }
}
