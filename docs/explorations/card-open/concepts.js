const lead = o => 1 - Math.pow(Math.max(0, 1 - o), 1.29);
const CONCEPTS = {};

/* ---- Today: ADR 0038, same numbers ---- */
CONCEPTS.today = {
  name: 'Today', start(v) { v.o = new Val(0); },
  open(v) { v.o.go(1, .3, 0, 0, 12); }, close(v) { v.o.go(0, .28, 0, 0, 12); },
  draw(p) {
    const o = p.v.o.x; show(p.tint, clamp(o)); p.chrome(o); p.pile(1 - ramp(o, .7, .85), RISE * o); p.card(o);
    p.meaningAt(o, 6.5 * (mix(1, 28 / 30, o) - 1)); p.bodyAt(o); p.keysAt(o); p.footAt(o); p.wordAt(lead(o));
  },
};

/* ---- Edges: the card's own edge runs out and becomes the screen ---- */
CONCEPTS.edges = {
  name: 'Edges', line: 'The card’s edge runs out from your finger and becomes the page. It pushes the deck’s keys off the screen and pulls the page’s keys in.',
  why: ['One thing causes everything: the edge moves, so the keys move.', 'Closest to the Sudoku opening you liked.'], cost: ['The sides bend with speed, so the shape needs its own drawing code in the app.'],
  start(v) { v.o = new Val(0); v.s = [0, 0, 0, 0].map(() => new Val(0)); v.w = [0, 0, 0, 0].map(() => new Val(0)); },
  far(at) { return [at.y - CARD.y, CARD.x + CARD.w - at.x, CARD.y + CARD.h - at.y, at.x - CARD.x].map(d => Math.max(0, d) / 5200); },
  open(v, at) { v.o.go(1, .34, 0, 0, 10); const d = this.far(at); v.s.forEach((s, i) => s.go(1, .44, 0, d[i], 5)); v.w.forEach((w, i) => w.go(1, .5, 0, .2 + i * .05, 3)); },
  close(v) { v.o.go(0, .32, 0, .03, 9); v.s.forEach(s => s.go(0, .34, 0, 0, 7)); v.w.forEach(w => w.go(0, .14, 0, 0, 8)); },
  build(p) {
    p.room = make('div', p.under, 'lay'); p.roomFill = box(p.room, { x: 0, y: 0, w: 375, h: 812 }, grey(G.page));
    p.rimSvg = make('svg', p.under, 'word'); p.rimSvg.setAttribute('viewBox', '0 0 375 812'); p.rim = make('path', p.rimSvg); p.rim.setAttribute('fill', 'none'); p.rim.setAttribute('stroke-width', 26); p.rimSvg.style.filter = 'blur(11px)'; p.room.append(p.rimSvg);
    p.pageKeys = make('div', p.room, 'lay'); for (const e of [...Object.values(p.keys), p.tile, ...p.tabs]) p.pageKeys.append(e);
    p.lift = make('div', p.under, 'lay'); for (const e of Object.values(p.deck)) p.lift.append(e);
  },
  draw(p) {
    const { o, s, w } = p.v, at = p.touch, out = [CARD.y, 375 - CARD.x - CARD.w, 812 - CARD.y - CARD.h, CARD.x].map((d, i) => -(d + (i % 2 ? 34 : 40)) * s[i].x);
    const bow = s.map((e, i) => clamp(e.v * (i % 2 ? 58 : 214) * .021, -26, 34)), T = CARD.y + out[0], R = CARD.x + CARD.w - out[1], B = CARD.y + CARD.h - out[2], L = CARD.x + out[3];
    const bump = (u, c) => Math.sin(Math.PI / 2 * clamp(u < c ? u / c : (1 - u) / (1 - c)));
    const ax = clamp((at.x - CARD.x) / CARD.w, .22, .78), ay = clamp((at.y - CARD.y) / CARD.h, .22, .78), r = mix(28, 46, clamp(s[0].x)) * 1.38, k = r * .3;
    const topAt = x => T - bow[0] * bump(clamp((x - L) / (R - L)), ax), botAt = x => B + bow[2] * bump(clamp((x - L) / (R - L)), ax);
    const N = 18, pts = [];
    for (let i = 0; i <= N; i++) { const x = mix(L + r, R - r, i / N); pts.push(`${i ? 'L' : 'M'}${x.toFixed(2)} ${topAt(x).toFixed(2)}`); }
    const y0 = topAt(R - r), corner = (x1, y1, x2, y2, x3, y3) => pts.push(`C${[x1, y1, x2, y2, x3, y3].map(n => n.toFixed(2)).join(' ')}`);
    corner(R - k, y0, R, T + k, R, T + r);
    for (let i = 1; i <= N; i++) { const y = mix(T + r, B - r, i / N); pts.push(`L${(R + bow[1] * bump(i / N, ay)).toFixed(2)} ${y.toFixed(2)}`); }
    const y1 = botAt(R - r); corner(R, B - k, R - k, y1, R - r, y1);
    for (let i = 1; i <= N; i++) { const x = mix(R - r, L + r, i / N); pts.push(`L${x.toFixed(2)} ${botAt(x).toFixed(2)}`); }
    corner(L + k, botAt(L + r), L, B - k, L, B - r);
    for (let i = 1; i <= N; i++) { const y = mix(B - r, T + r, i / N); pts.push(`L${(L - bow[3] * bump(1 - i / N, ay)).toFixed(2)} ${y.toFixed(2)}`); }
    const yl = topAt(L + r); corner(L, T + k, L + k, yl, L + r, yl);
    const d = pts.join('') + 'Z', run = clamp(s[0].x), some = s.some(e => e.x > .002);
    show(p.tint, 0); show(p.discs.x, 0); show(p.discs.edit, 0); p.room.style.clipPath = `path("${d}")`; show(p.room, some ? 1 : 0); p.roomFill.style.background = grey(mix(G.card, G.page, ramp(run, .1, .9)));
    p.rim.setAttribute('d', d); p.rim.setAttribute('stroke', `rgba(255,255,255,${(.15 * ramp(run, 0, .12) * (1 - ramp(run, .7, 1))).toFixed(3)})`);
    const gap = 14;
    for (const [n, x, y, h, up] of [['lead', 44, 52, 48, 1], ['title', 187, 67, 18, 1], ['plus', 331, 52, 48, 1], ['cards', 48, 710, 56, 0], ['shuffle', 187, 706, 64, 0], ['study', 327, 710, 56, 0]]) {
      const push = some ? up ? Math.min(0, topAt(x) - gap - h - y) : Math.max(0, botAt(x) + gap - y) : 0; put(p.deck[n], 0, push); show(p.deck[n], up ? 1 - ramp(-push, 8, 40) : 1);
    }
    const inTop = x => some ? Math.max(0, topAt(x) + 18 - 52) : 200, inBot = x => some ? Math.min(0, botAt(x) - 24 - 48 - 714) : -200;
    for (const [n, x] of [['x', 42], ['ask', 281], ['save', 281], ['edit', 281]]) { const dy = inTop(x); put(p.keys[n], 0, dy); show(p.keys[n], some ? 1 - ramp(dy, 4, 34) : 0); }
    const under = some ? botAt(120) - (CARD.y + CARD.h + (RISE + GROW) * o.x) : 0; for (const e of [p.tile, ...p.tabs]) { put(e, 0, inBot(120)); show(e, ramp(under, 14, 58)); }
    p.pile(1 - ramp(run, .9, .98)); p.card(o.x); p.meaningAt(o.x); p.bodyAt(o.x); p.lines.forEach((e, i) => { put(e); soft(e, 0); p.write(e, w[i].x); if (!p.open) show(e, ramp(o.x, .55, .95)); });
    show(p.dots, ramp(o.x, .5, 1)); put(p.dots); p.wordAt(lead(o.x));
  },
};

/* ---- Drops: the card is liquid until it settles ---- */
const DROP_FRAG = `
uniform sampler2D grain, light; uniform vec4 card, word, tab, k0, k1, k2, k3; uniform float melt, wmelt, kmelt, done, ink3, ink12, wfade, move;
float box(vec2 p, vec4 r, float rad, float n){ vec2 c = r.xy + r.zw * .5, h = r.zw * .5; rad = min(rad, min(h.x, h.y)); vec2 q = abs(p - c) - h + rad; vec2 m = max(q, 0.); return pow(pow(m.x, n) + pow(m.y, n), 1. / n) + min(max(q.x, q.y), 0.) - rad; }
float join(float a, float b, float k){ if (k < .01) return min(a, b); float h = max(k - abs(a - b), 0.) / k; return min(a, b) - h * h * h * k / 6.; }
void main(){
  vec2 p = here();
  float dc = box(p, card, 36., 2.73), dw = box(p, word, 22., 2.4), dt = box(p, tab, 19., 2.5);
  float side = smoothstep(26., 64., p.x); float body = join(join(dc, dt, melt), dw, wmelt * side);
  float shade = .35 * done * (1. - smoothstep(-20., 22., box(p - vec2(0., 10.), card, 36., 2.73)));
  vec2 uv = (p - card.xy) / card.zw; vec3 g = texture(grain, clamp(uv, 0.002, .998)).rgb; vec4 l = texture(light, clamp(uv, 0.002, .998));
  vec3 skin = l.rgb + g * (1. - l.a); vec3 col = mix(skin, vec3(.149), done);
  float own = smoothstep(6., -6., dt - dc) * smoothstep(0., 30., p.y - card.y - card.w + 6.); col = mix(col, vec3(.2), own * smoothstep(.55, 1., done));
  float isw = smoothstep(8., -8., dw - dc); col = mix(col, vec3(.098), isw * wfade);
  float w = max(length(vec2(dFdx(body), dFdy(body))) , 1e-4); float a = clamp(.5 - body / w, 0., 1.);
  vec2 n = normalize(vec2(dFdx(body), -dFdy(body)) + 1e-5); float edge = smoothstep(1.6 , 0., -body) * a;
  col += edge * max(0., dot(n, normalize(vec2(-1., -1.)))) * (.09 + .2 * move) * (1. - done * .92) * (1. - isw * wfade);
  a *= 1. - isw * step(.98, wfade);
  vec4 res = vec4(col * a, a); res = res + vec4(0., 0., 0., shade) * (1. - res.a);
  float d1 = length(p - k1.xy) - k1.z, d2 = length(p - k2.xy) - k2.z, d3 = length(p - k3.xy) - k3.z; float ks = join(join(d3, d2, kmelt), d1, kmelt);
  float kw = max(length(vec2(dFdx(ks), dFdy(ks))), 1e-4); float ka = clamp(.5 - ks / kw, 0., 1.);
  vec3 kc = vec3(mix(ink3, ink12, smoothstep(-10., 10., d3 - min(d1, d2))));
  res = vec4(kc * ka, ka) + res * (1. - ka); o = res;
}`;
CONCEPTS.drops = {
  name: 'Drops', line: 'The card turns liquid for a moment. The word pulls free at the top, the tab drips off the bottom, and the white key drips into three.',
  why: ['Shows that the page is made from the card, piece by piece.', 'Same idea as the search box that splits in three.'], cost: ['The least calm of the five.', 'Needs a Metal shader.'],
  start(v) { v.o = new Val(0); v.w = new Val(0); v.t = new Val(0); v.k = [0, 0, 0].map(() => new Val(0)); v.z = new Val(0); },
  open(v) { v.o.go(1, .36, 0, 0, 10); v.w.go(1, .42, .08, .01, 7); v.t.go(1, .46, .22, .03, 4); v.k.forEach((k, i) => k.go(1, .44, .16, [.07, .03, 0][i], 6)); v.z.go(1, .4, 0, .2); },
  close(v) { v.o.go(0, .32, 0, .02, 9); v.w.go(0, .32, 0, 0, 8); v.t.go(0, .32, 0, 0, 8); v.k.forEach(k => k.go(0, .3, 0, 0, 8)); v.z.go(0, .16, 0, 0, 6); },
  build(p) {
    p.gl = new Shader(p.mid, DROP_FRAG); if (!p.gl.p) return;
    ready.push(() => { p.gl.texture('grain', p.grain); p.gl.texture('light', p.light); });
  },
  draw(p) {
    const { o, w, t, k, z } = p.v, g = p.gl, ox = o.x, press = p.press.x, still = [o, w, t, z, ...k].every(e => !e.q && Math.abs(e.x - e.to) < .0015); g.canvas.style.visibility = still ? 'hidden' : 'visible'; const home = still ? p.under : p.top; if (p.deck.plus.parentNode !== home) home.append(p.deck.plus);
    if (still) { CONCEPTS.today.draw.call(null, { __proto__: p, v: { o: { x: o.to } } }); return; }
    show(p.tint, clamp(ox)); p.chrome(ox * 1.6, .5); p.pile(1 - ramp(ox, .7, .85), RISE * ox);
    show(p.face, 0); show(p.plate, 0); put(p.cast, 0, RISE * ox); show(p.cast, 0);
    const shrink = (r, s) => [r[0] + r[2] * (1 - s) / 2, r[1] + r[3] * (1 - s) / 2, r[2] * s, r[3] * s], c = shrink([24, CARD.y + RISE * ox, 327, CARD.h + GROW * ox], press);
    const lw = lead(clamp(w.x, 0, 1.2)), s = mix(44, 40, lw), wx = mix(WORD0.x, WORD1.x, lw), wy = mix(WORD0.y, WORD1.y, w.x), wide = mix(180, 163, lw), gone = ramp(w.x, .72, 1);
    const pad = mix(14, 2, gone), padY = mix(13, -10, gone);
    g.set('card', ...c); g.set('word', wx - Math.min(pad, 9), wy - s * .72 - padY, wide + pad + Math.min(pad, 9), s * .74 + 2 * padY); g.set('wfade', ramp(w.x, .5, .94)); g.set('wmelt', 60 * (1 - ramp(w.x, .55, .98)) * ramp(w.x, 0, .08));
    const tq = ramp(t.x, .45, 1); g.set('tab', mix(86, 24, tq), mix(CARD.y + CARD.h - 62, 714, t.x), mix(96, 150, tq), 48); g.set('melt', 70 * (1 - ramp(t.x, .72, 1)) * ramp(t.x, 0, .06));
    g.set('done', clamp(ox)); g.set('move', ramp(Math.abs(w.v) + Math.abs(t.v), .4, 6));
    const kx = [229, 281, 333].map((x, i) => mix(331, x, k[i].x)), ky = i => mix(76, 74, clamp(k[i].x)), kr = i => mix(24, 22, clamp(k[i].x));
    [0, 1, 2].forEach(i => g.set('k' + (i + 1), kx[i], ky(i), kr(i) * (i < 2 ? mix(.8, 1, clamp(k[i].x)) : 1), 0)); g.set('kmelt', 30 * (1 - ramp(k[0].x, .7, 1)) * ramp(k[0].x, 0, .04));
    const whiteOut = ramp(k[2].x, .05, .62); g.set('ink3', mix(.88, .2, whiteOut)); g.set('ink12', mix(.88, .2, whiteOut)); g.draw();
    p.keysAt(ox); show(p.discs.edit, 0); put(p.deck.plus, kx[2] - 331, ky(2) - 76); show(p.deck.plus, 1 - ramp(k[2].x, 0, .3)); show(p.keys.edit, ramp(k[2].x, .55, .95)); put(p.keys.edit, kx[2] - 333, ky(2) - 74); 
    ['ask', 'save'].forEach((n, i) => { put(p.keys[n], kx[i] - [229, 281][i], ky(i) - 74); show(p.keys[n], ramp(k[i].x, .6, .98)); });
    p.meaningAt(ox); p.bodyAt(ox); show(p.dots, ramp(ox, .5, 1)); put(p.dots);
    show(p.tile, 0); put(p.tabs[0], 8 * (1 - tq), mix(CARD.y + CARD.h - 62, 714, t.x) - 714); show(p.tabs[0], ramp(t.x, .6, .98)); [1, 2].forEach(i => { put(p.tabs[i], 10 * (1 - z.x)); show(p.tabs[i], ramp(z.x, 0, 1)); });
    p.wordAt(lw, 0, wy - mix(WORD0.y, WORD1.y, lw));
  },
};

/* ---- Wave: the card is still water ---- */
const WAVE_FRAG = `
uniform sampler2D deck, page; uniform vec2 at0, at1, press; uniform vec3 ring0, ring1; uniform float dent, base, wide;
/* ring: radius, strength, what it leaves behind (0 deck, 1 page) */
void pass(vec2 p, vec2 at, vec3 ring, vec2 lamp, inout vec2 move, inout float shine, inout float side){
  if (ring.x < 0.) return;
  vec2 q = p - at; float r = max(length(q), .001); vec2 n = q / r; float x = (r - ring.x) / wide;
  float env = x > 0. ? exp(-x * x * 5.) : exp(x * .95), a = x * 3.1416 * 1.15, fall = ring.y / (1. + ring.x * .0016);
  float slope = cos(a) * env; move += n * sin(a) * env * fall; shine += (slope * dot(n, lamp) * .105 + max(0., slope) * .02) * fall / 15.;
  side = mix(side, ring.z, 1. - smoothstep(-.2, .1, x));
}
void main(){
  vec2 p = here(), lamp = normalize(vec2(-.6, -1.)), move = vec2(0.); float shine = 0., side = base;
  pass(p, at0, ring0, lamp, move, shine, side); pass(p, at1, ring1, lamp, move, shine, side);
  vec2 q = p - press; float r = max(length(q), .001), well = dent * (r / 46.) * exp(.5 - r * r / 4232.);
  move += q / r * well * 7.; shine -= well * dot(q / r, lamp) * .055 + dent * exp(-r * r / 4232.) * .018;
  vec2 uv = (p - move) / vec2(375., 812.);
  o = vec4(max(mix(texture(deck, uv).rgb, texture(page, uv).rgb, side) + shine, 0.), 1.);
}`;
CONCEPTS.wave = {
  name: 'Wave', line: 'The card is still water. Your finger makes a dent, and when you let go one ring runs out. Behind the ring is the page.',
  why: ['Starts exactly where you touched, so every tap looks a little different.', 'The press itself already feels alive.'], cost: ['The word changes place under the ring and does not travel.', 'The whole screen runs through a shader.'],
  start(v) { v.dent = new Val(0); },
  down(p) { p.v.dent.go(1, .16); p.spot = p.at; }, cancel(p) { p.v.dent.go(0, .4, .3); },
  send(p, from, to) { const far = Math.max(...[[0, 0], [375, 0], [0, 812], [375, 812]].map(([x, y]) => Math.hypot(x - from.x, y - from.y))) + 60; if (p.rings.length > 1) p.base = p.rings.shift().to; p.rings.push({ t: 0, from, to, far }); },
  open(v, at, p) { v.dent.go(0, .34, .35); this.send(p, at, 1); },
  close(v, at, p) { this.send(p, { x: 42, y: 74 }, 0); },
  step(p, h) { for (const r of p.rings) { r.t += h; r.R = 10 + 1750 * r.t - 420 * r.t * r.t; } while (p.rings[0] && p.rings[0].R > p.rings[0].far + 420) p.base = p.rings.shift().to; },
  build(p) {
    p.gl = new Shader(p.scr, WAVE_FRAG, 3); p.gl.canvas.style.zIndex = 4; if (!p.gl.p) return;
    ready.push(() => { p.gl.texture('deck', deckPicture(p)); p.gl.texture('page', pagePicture(p)); });
    const reset = p.reset; p.reset = function () { reset.call(this); this.rings = []; this.base = 0; this.spot = this.touch; };
  },
  draw(p) {
    /* the real parts always rest underneath; the water lies on top and fades in with the touch, and away once the ring has left the screen */
    const g = p.gl, dent = p.v.dent.x, end = p.rings[p.rings.length - 1], still = !end && Math.abs(dent) < .002, over = end && Math.abs(dent) < .02 ? ramp((end.R ?? 10) - end.far, 180, 400) : 0, wet = p.rings.length > 1 ? 1 : Math.max(ramp(Math.abs(dent), .002, .15), end ? ramp(end.t, 0, .05) : 0);
    CONCEPTS.today.draw.call(null, { __proto__: p, v: { o: { x: end && wet > .998 ? end.to : p.base } } }); show(g.canvas, still ? 0 : wet * (1 - over)); if (still) return;
    for (const i of [0, 1]) { const r = p.rings[i]; if (r) g.set('at' + i, r.from.x, r.from.y); g.set('ring' + i, r ? r.R ?? 10 : -1, r ? 15 * (1 - ramp(r.R ?? 10, r.far * .9, r.far + 400)) * ramp(r.t, 0, .03) : 0, r ? r.to : 0); }
    g.set('press', p.spot.x, p.spot.y); g.set('dent', dent); g.set('base', p.base); g.set('wide', 80); g.draw();
  },
};

/* ---- Letters: a wave of size runs through the word ---- */
CONCEPTS.letters = {
  name: 'Letters', line: 'The word comes first. Its letters lift off the card one after another, each one swells as it passes, and the page forms under them.',
  why: ['It is an app about words, so the word is what performs.', 'Nothing else asks for attention.'], cost: ['Each letter is drawn on its own in the app.', 'Long words in two lines need a simpler version.'],
  start(v) { v.o = new Val(0); v.b = new Val(0); v.l = PATHS.w44.map(() => new Val(0)); v.w = [0, 0, 0, 0].map(() => new Val(0)); },
  open(v) { v.o.go(1, .38, 0, .02, 7); v.b.go(1, .4, 0, .1, 6); v.l.forEach((l, i) => l.go(1, .46, .12, i * .021, 6)); v.w.forEach((w, i) => w.go(1, .5, 0, .24 + i * .05, 3)); },
  close(v) { const n = v.l.length; v.o.go(0, .34, 0, 0, 8); v.b.go(0, .24, 0, 0, 10); v.l.forEach((l, i) => l.go(0, .34, 0, (n - 1 - i) * .012, 7)); v.w.forEach(w => w.go(0, .14, 0, 0, 8)); },
  draw(p) {
    const { o, l, w, b } = p.v, ox = o.x; show(p.tint, clamp(ox)); p.chrome(ox); p.pile(1 - ramp(ox, .7, .85), RISE * ox); p.card(ox); p.meaningAt(ox); p.bodyAt(b.x, -RISE * (1 - ox));
    p.lines.forEach((e, i) => { put(e); soft(e, 0); p.write(e, w[i].x); if (!p.open) show(e, ramp(o.x, .55, .95)); }); p.keysAt(ox); p.footAt(ox);
    const swell = i => 1 + (p.open ? .62 : .26) * Math.sin(Math.PI * clamp(l[i].x)) ** 1.5, size = i => mix(44, 40, clamp(l[i].x)) * swell(i);
    let x = mix(WORD0.x, WORD1.x, clamp(l[0].x));
    const at = PATHS.w44.map((g, i) => { const next = PATHS.w44[i + 1], adv0 = next ? next.x - g.x : 0, adv1 = next ? PATHS.w40[i + 1].x - PATHS.w40[i].x : 0, here = x, q = l[i].x; x += mix(adv0, adv1, clamp(q)) * (.75 * swell(i) + .25 * (next ? swell(i + 1) : 1)); return { x: here, y: mix(WORD0.y, WORD1.y, q) + (swell(i) - 1) * 9, s: size(i), ink: mix(mix(1, .88, clamp(q)), 1, (swell(i) - 1) * 1.4) }; });
    p.setWord(i => at[i]); const last = l[l.length - 1].x; put(p.speaker, at[at.length - 1].x - WORD1.x - PATHS.w40[at.length - 1].x, mix(WORD0.y, WORD1.y, last) - WORD1.y); show(p.speaker, ramp(last, .7, 1));
  },
};

/* ---- Focus: a camera moves in ---- */
CONCEPTS.focus = {
  name: 'Focus', line: 'You lean in. The word stays sharp, everything around it goes out of focus and drifts past you, and the page comes into focus behind it.',
  why: ['The calmest of the five, and closest to your blur-and-fade style.', 'The definition changes its line breaks while it is out of focus, so you never see the swap.'], cost: ['Large blurs cost the most graphics power on an older iPhone.'],
  start(v) { v.o = new Val(0); v.near = new Val(0); v.back = new Val(0); },
  open(v) { v.o.go(1, .46, 0, 0, 7); v.near.go(1, .34, 0, 0, 7); v.back.go(1, .52, 0, .08, 4); },
  close(v) { v.o.go(0, .4, 0, 0, 7); v.back.go(0, .26, 0, 0, 8); v.near.go(0, .42, 0, .05, 5); },
  build(p) {
    p.nearLay = make('div', p.under, 'lay'); for (const e of Object.values(p.deck)) p.nearLay.append(e);
    p.farLay = make('div', p.top, 'lay'); p.top.insertBefore(p.farLay, p.top.firstChild); for (const e of [...Object.values(p.keys), p.tile, ...p.tabs, p.dots]) p.farLay.append(e);
    p.text0 = make('div', p.top, 'lay'); p.text0.append(p.meaning); p.text1 = make('div', p.top, 'lay'); for (const e of [p.def, ...p.lines]) p.text1.append(e); p.top.append(p.word); p.top.append(p.speaker);
  },
  draw(p) {
    const { o, near, back } = p.v, ox = o.x, n = clamp(near.x), k = clamp(back.x), eye = p.touch, zoom = (e, s) => { e.style.transformOrigin = `${mix(187, eye.x, .5)}px ${mix(400, eye.y, .5)}px`; e.style.transform = `scale(${s.toFixed(5)})`; };
    show(p.tint, clamp(ox)); show(p.discs.x, 0); show(p.discs.edit, 0); for (const e of Object.values(p.deck)) { put(e); show(e, 1); }
    zoom(p.nearLay, 1 + .52 * n); soft(p.nearLay, 22 * n); show(p.nearLay, 1 - ramp(n, .1, .9));
    p.pile(1 - ramp(n, .1, .75), RISE * ox + 22 * n, 6 * n); soft(p.far, 12 * n); soft(p.near, 9 * n);
    p.card(ox); const mid = Math.sin(Math.PI * clamp(ox)); zoom(p.surface, p.press.x * (1 + .045 * mid)); soft(p.surface, 7 * mid);
    for (const e of [p.meaning, p.def, ...p.lines]) { soft(e, 0); show(e, 1); } put(p.meaning, 0, RISE * ox); for (const e of [p.def, ...p.lines]) { put(e, 0, -RISE * (1 - ox)); e.style.maskImage = e.style.webkitMaskImage = 'none'; }
    zoom(p.text0, 1 + .1 * n); soft(p.text0, 16 * n); show(p.text0, 1 - ramp(n, .25, .85));
    zoom(p.text1, 1 - .05 * (1 - k)); soft(p.text1, 14 * (1 - k)); show(p.text1, ramp(k, .12, .8));
    for (const e of [...Object.values(p.keys), p.tile, ...p.tabs, p.dots]) { put(e); show(e, 1); } zoom(p.farLay, 1 - .13 * (1 - k)); soft(p.farLay, 12 * (1 - k)); show(p.farLay, ramp(k, .1, .85));
    p.wordAt(lead(ox));
  },
};
const ORDER = ['today', 'edges', 'letters', 'focus', 'wave', 'drops'];
