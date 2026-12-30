const $ = id => document.getElementById(id), root = document.documentElement, main = document.querySelector('main');
if (!getComputedStyle(root).getPropertyValue('--background').trim()) {
  root.classList.add('alone');
  const fit = () => root.style.setProperty('--phone', window.clearArea ? (clearArea.height - 16 - 32) * 375 / 812 + 'px' : Math.max(150, Math.min(400, (innerHeight - 80) * 375 / 812, (innerWidth - 390) / 2)) + 'px');
  const tile = () => root.style.setProperty('--tile', Math.max(250, Math.min(330, (innerHeight - 300) / 2 * 375 / 548)) + 'px');
  fit(); tile(); addEventListener('resize', () => { fit(); tile(); });
}
const blobUrl = b => URL.createObjectURL(b), W_ = Object.fromEntries(WORDS.map((w, i) => [w, i]));
const IMG = { ...SRC };
let blobs = true;
const toBlob = v => { const s = atob(v.split(',')[1]), a = new Uint8Array(s.length); for (let i = 0; i < s.length; i++) a[i] = s.charCodeAt(i); return new Blob([a], { type: v.slice(5, v.indexOf(';')) }); };
const load = async u => { const i = new Image(); i.src = u; await i.decode(); return i; };
const urlOf = c => blobs ? blobUrl(toBlob(c.toDataURL())) : c.toDataURL();

/* values from CardPile.swift, SwipeCard.swift, DeckView.flip and CardLightPool */
const W = 327, H = 457.8, CX = 187.5, CY = 402.9, T = W + 32, LINE = .35, SLACK = 15, GLIDE = .099, FLICK = 700, SLOP = 8, STEP = 1 / 1200, LEN = 7;
const REST = -.3, PEAK = .05, RIM = .08, RAD = .95 * Math.hypot(W, H);
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), smooth = u => { u = clamp(u); return u * u * (3 - 2 * u); }, mix = (a, b, t) => a + (b - a) * t;
const hash = n => { const s = Math.sin(n * 127.1 + 11.7) * 43758.5453; return s - Math.floor(s); };
const depth = p => (1 - clamp(p)) ** 2;

class Spring {
  constructor(x, to, v, d = .3, b = 0) { Object.assign(this, { x, to, v }); this.tune(d, b); }
  tune(d, b) { this.k = (2 * Math.PI / d) ** 2; this.c = 4 * Math.PI * (1 - b) / d; }
  step(h, e = .1) { this.v += (-this.k * (this.x - this.to) - this.c * this.v) * h; this.x += this.v * h; return Math.abs(this.x - this.to) < e && Math.abs(this.v) < e * 30; }
}
const state = { speed: '1', sound: 'off', touch: 'on', calm: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'on' : 'off' };
const calm = () => state.calm === 'on';

/* ---------- the deck: today's swipe, with small additions per concept ---------- */
class Deck {
  constructor(order, i) { this.order = order; this.i = i; this.t = 0; this.x = 0; this.vx = 0; this.side = 0; this.home = null; this.fly = []; this.rise = null; this.down = null; this.armed = false; this.press = new Spring(1, 1, 0, .2); this.taps = 0; }
  wrap(i) { const n = this.order.length; return ((i % n) + n) % n; }
  touch(fx, fy) { this.down = { fx, fy, caught: Math.abs(this.x) > 8 && !!this.home }; if (this.down.caught) this.home = null; else this.press.to = .98; }
  move(fx, fy) {
    const d = this.down; if (!d) return; const raw = fx - d.fx;
    if (!d.locked) { if (Math.abs(raw) < SLOP) return; d.locked = true; d.slop = clamp(raw, -SLOP, SLOP); d.base = this.x; this.home = null; this.press.to = 1; }
    d.raw = raw; this.x = d.base + raw - d.slop; this.side = Math.sign(this.x) || this.side;
    this.armed = Math.abs(d.base + raw) > W * LINE - (this.armed ? SLACK : 0);
  }
  lift(v) {
    const d = this.down; this.down = null; this.press.to = 1; if (!d) return false;
    const reach = d.locked ? d.base + d.raw : 0, dir = Math.sign(reach), along = v * dir, armed = this.armed; this.armed = false;
    const past = Math.max(0, Math.abs(reach) + along * GLIDE) > W * LINE - (armed ? SLACK : 0);
    if (!d.locked || Math.abs(reach) < SLOP || !(along > FLICK || past)) { if (this.x) this.home = new Spring(this.x, 0, d.locked ? v : 0, .3, calm() ? 0 : .2); return false; }
    this.launch(dir, v); return dir;
  }
  launch(dir, v, d = .3) {
    const f = { word: this.i, x0: this.x, t0: this.t, deep: depth(this.risen), s: new Spring(this.x, dir * T, v, d), dir, n: this.taps };
    this.fly.push(f); this.rise = f; this.i = this.wrap(this.i - dir); this.x = 0; this.side = 0; this.home = null; this.taps++; return f;
  }
  far(f) { return clamp(Math.abs(f.s.x) / T); }
  step(h) {
    const was = this.x; this.t += h; this.press.step(h, .001);
    if (this.home) { if (this.home.step(h)) { this.home = null; this.x = 0; this.side = 0; } else this.x = this.home.x; }
    for (const f of this.fly) f.done = this.flyStep(f, h) || (calm() && this.t - f.t0 > .2);
    if (this.rise?.done) this.rise = null;
    this.fly = this.fly.filter(f => !f.done); this.vx = this.home ? this.home.v : this.vx;
  }
  flyStep(f, h) { return f.s.step(h); }
  get drag() { return this.side ? clamp(this.x * this.side / T) : 0; }
  get risen() { return this.rise ? this.far(this.rise) : 1; }
}

/* 1 Momentum: the third fast flick in a row starts a run that slows onto a word; a touch stops it */
class RunDeck extends Deck {
  constructor(o, i) { super(o, i); this.quick = 0; this.last = -9; this.run = null; this.pace = 0; this.q = 0; }
  touch(x, y) { if (this.run) { this.run = null; this.quick = -9; } super.touch(x, y); }
  lift(v) {
    const dir = super.lift(v); if (!dir) { this.quick = 0; return dir; }
    this.quick = Math.abs(v) > FLICK && this.t - this.last < .6 && this.quick >= 0 ? this.quick + 1 : 1; this.last = this.t;
    if (this.quick >= 3 && !calm()) { this.run = { dir, v: 13.5, next: .9 }; this.quick = 0; } return dir;
  }
  step(h) {
    super.step(h); const r = this.run;
    if (r) { r.v *= Math.exp(-h / 1.12); r.next -= h * r.v; if (r.next <= 0) { const e = clamp((r.v - 2.3) / 11); this.launch(r.dir, r.dir * mix(300, 2100, e), mix(.42, .3, e)); r.next += 1; if (r.v < 2.6) this.run = null; } }
    this.pace += ((r ? r.v / 13.5 : 0) - this.pace) * (1 - Math.exp(-h * 9));
    const q = this.side ? depth(this.drag) : this.rise ? depth(this.risen) : 0; this.q += (q - this.q) * (1 - Math.exp(-h * mix(400, 14, clamp(this.pace * 2.5))));
  }
}

/* 2 Bend: the card is springy; speed and distance bend it, letting go lets it snap flat */
class BendDeck extends Deck {
  constructor(o, i) { super(o, i); this.bend = new Spring(0, 0, 0, .34, .5); this.tilt = 0; this.lag = 0; this.px = 0; }
  touch(x, y) { super.touch(x, y); this.grab = { x: x - 24 - W / 2 - this.x, y: y - 174 - H / 2 }; }
  launch(dir, v, d) { const f = super.launch(dir, v, d); f.bend = this.bend; f.tilt = this.tilt; f.grab = this.grab; this.bend = new Spring(0, 0, 0, .34, .5); this.px = 0; this.lag = 0; return f; }
  goal(x, v) { return 1.0 * smooth(Math.abs(x) / 180) + .55 * clamp(Math.abs(v) / 2400); }
  step(h) {
    super.step(h); const v = (this.x - this.px) / h; this.px = this.x; this.lag += (v - this.lag) * (1 - Math.exp(-h * 22));
    if (this.grab && this.side) this.tilt = -this.grab.y / H * 1.0 * this.side;
    const free = !!this.home; this.bend.tune(free ? .3 : .22, free ? .55 : .15); this.bend.to = free ? 0 : this.goal(this.x, this.lag); this.bend.step(h, .0004);
    for (const f of this.fly) { f.bend.tune(.24, .1); f.bend.to = this.goal(f.s.x, f.s.v); f.bend.step(h, .0004); }
  }
}

/* 5 Acts it out: a few words leave in character, the rest leave as today */
class ActDeck extends Deck {
  constructor(o, i) { super(o, i); this.ang = 0; this.av = 0; this.px = 0; this.pv = 0; this.lag = 0; this.y = 0; this.rain = 0; this.wet = 0; }
  is(name, i = this.i) { return this.order[i] === W_[name]; }
  touch(x, y) { super.touch(x, y); this.grab = { x: x - 24 - W / 2 - this.x, y: y - 174 - H / 2 }; }
  launch(dir, v, d) {
    const f = super.launch(dir, v, d);
    if (this.is('Precarious', f.word) && !calm()) Object.assign(f, { fall: { x: f.x0, y: 0, vx: v * .35, vy: -120, a: this.ang, av: this.av }, grab: this.grab });
    if (this.is('Petrichor', f.word)) this.wetUntil = this.t;
    this.ang = 0; this.av = 0; this.px = 0; this.lag = 0; return f;
  }
  far(f) { return f.fall ? clamp((this.t - f.t0) / .36) ** .8 : super.far(f); }
  flyStep(f, h) { if (!f.fall) return f.s.step(h); const g = f.fall; g.vy += 3900 * h; g.x += g.vx * h; g.y += g.vy * h; g.a += g.av * h; return g.y > 1150; }
  step(h) {
    super.step(h); const v = (this.x - this.px) / h; this.px = this.x; const was = this.lag; this.lag += (v - this.lag) * (1 - Math.exp(-h * 30)); const acc = (this.lag - was) / h;
    const rainy = this.is('Petrichor') && (this.down || this.x) ? smooth(Math.abs(this.x) / 70) : 0; this.rain += (rainy - this.rain) * (1 - Math.exp(-h * (rainy > this.rain ? 7 : 3)));
    if (this.is('Precarious') && this.grab && this.side && !calm()) {
      const g = this.grab, L = Math.hypot(g.x, g.y), hang = Math.atan2(-g.x, -g.y), on = this.home ? 0 : smooth((Math.abs(this.x) - 6) / 60);
      const pull = 62 * on * Math.sin(hang - (-this.ang)) , back = this.home ? 260 : 0, whip = -acc / L * .55 * Math.cos(this.ang) * on * Math.sign(-g.y);
      this.av += (-pull + whip - back * this.ang - (this.home ? 20 : 4.6) * this.av) * h; this.ang += this.av * h;
    } else { this.ang = 0; this.av = 0; }
  }
}

/* ---------- drawing ---------- */
const DPR = Math.max(2, devicePixelRatio || 1), CLIP = `path("${PATHS.card}")`, CLIPQ = CLIP.replace(/"/g, '&quot;'), EDGE = new Path2D(PATHS.rim);
const STOPS = Array.from({ length: 9 }, (_, i) => { const s = 1 - i / 8; return `rgba(255,255,255,${(PEAK * s * s * (3 - 2 * s)).toFixed(5)}) ${i * 12.5}%`; }).join(',');
const LET = {}, PIC = {};
let RIMS, redraw;
const rim = (cx, gain, k = 2) => {
  const c = document.createElement('canvas'); c.width = W * k; c.height = Math.round(H * k); const g = c.getContext('2d'), l = Math.max(Math.hypot(cx, REST), .001), fx = cx / l / 2, fy = REST / l / 2;
  const grad = g.createLinearGradient((.5 + fx) * W, (.5 + fy) * H, (.5 - fx) * W, (.5 - fy) * H); grad.addColorStop(0, `rgba(255,255,255,${RIM * gain})`); grad.addColorStop(.4, 'rgba(255,255,255,0)');
  g.scale(k, k); g.strokeStyle = grad; g.lineWidth = 1; g.stroke(EDGE); return c;
};
function findLetters(i) {
  if (LET[i]) return; const im = PIC['text-' + i], c = document.createElement('canvas'), w = 654, h = 280; c.width = w; c.height = h; const g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(im, 0, 0); const px = g.getImageData(0, 0, w, h), d = px.data, al = (x, y) => d[(y * w + x) * 4 + 3];
  const row = y => { for (let x = 0; x < w; x++) if (al(x, y) > 8) return true; return false; };
  let top = 0; while (!row(top)) top++; let bottom = top; for (;;) { while (row(bottom)) bottom++; let n = bottom; while (n < bottom + 12 && !row(n)) n++; if (n >= bottom + 12) break; bottom = n; }
  const lab = new Int16Array(w * h).fill(-1), parts = []; let edge = [];
  for (let y = top; y < bottom; y++) for (let x = 0; x < w; x++) if (al(x, y) > 110 && lab[y * w + x] < 0) {
    const id = parts.length, q = [y * w + x], part = { id, a: x, b: x }; lab[q[0]] = id; while (q.length) { const k = q.pop(), X = k % w; part.a = Math.min(part.a, X); part.b = Math.max(part.b, X); edge.push(k); for (const n of [k - 1, k + 1, k - w, k + w]) if (lab[n] < 0 && d[n * 4 + 3] > 110) { lab[n] = id; q.push(n); } } parts.push(part);
  }
  while (edge.length) { const next = []; for (const k of edge) for (const n of [k - 1, k + 1, k - w, k + w]) if (lab[n] < 0 && d[n * 4 + 3] > 0) { lab[n] = lab[k]; next.push(n); } edge = next; }
  const L = []; for (const p of parts.sort((p, q) => (q.b - q.a) - (p.b - p.a))) { const m = (p.a + p.b) / 2, o = L.find(o => m > o.a && m < o.b || (o.a + o.b) / 2 > p.a && (o.a + o.b) / 2 < p.b); if (o) { o.ids.push(p.id); o.a = Math.min(o.a, p.a); o.b = Math.max(o.b, p.b); } else L.push({ ids: [p.id], a: p.a, b: p.b }); }
  L.sort((p, q) => p.a - q.a); const word = WORDS[i]; if (L.length !== word.length) console.warn('letters touch', word, L.length);
  const y0 = top - 2, hh = bottom - top + 4;
  LET[i] = { top: y0 / 2, h: hh / 2, l: L.map((p, k) => { const x0 = p.a - 3, ww = p.b - p.a + 7, o = document.createElement('canvas'); o.width = ww; o.height = hh; const og = o.getContext('2d'), out = og.createImageData(ww, hh); for (let y = 0; y < hh; y++) for (let x = 0; x < ww; x++) { const s = (y + y0) * w + x + x0; if (x + x0 >= 0 && p.ids.includes(lab[s])) for (let j = 0; j < 4; j++) out.data[(y * ww + x) * 4 + j] = d[s * 4 + j]; } og.putImageData(out, 0, 0); return { c: word[k], x: x0 / 2, w: ww / 2, url: urlOf(o) }; }) };
}
const letterCss = (i, l) => `left:${l.x}px;top:${LET[i].top}px;width:${l.w}px;height:${LET[i].h}px;background-image:url(${l.url});background-size:100% 100%`;

class Phone {
  constructor(box, order, split) {
    this.box = box; this.order = order; this.split = split; const all = order.map((_, k) => k);
    const plate = c => `<div class="plate ${c}"><img class="shadowed" src="${IMG[c === 'p1' ? 'near' : 'far']}" alt=""><div class="flat" style="clip-path:${CLIPQ};background:rgb(33,33,33);opacity:0"></div></div>`;
    const text = w => split ? `<div class="full def" style="background-image:url(${IMG['text-' + w]});background-size:${W}px ${H}px;clip-path:inset(${LET[w].top + LET[w].h}px 0 0 0)"></div>` + LET[w].l.map(l => `<div class="ltr" style="${letterCss(w, l)}"></div>`).join('') : `<img class="full" src="${IMG['text-' + w]}" alt="" decoding="sync">`;
    const card = w => `<div class="card" style="display:none"><div class="press"><div class="slot"><img class="shadowed" src="${IMG.base}" alt=""><div class="soft"><div class="lit" style="clip-path:${CLIPQ}"><div class="wash" style="width:${2 * RAD}px;height:${2 * RAD}px;left:${W / 2 - RAD + REST * W}px;top:${H / 2 - RAD + REST * H}px;background:radial-gradient(circle closest-side,${STOPS})"></div></div><img class="full" src="${RIMS.rest}" alt=""><img class="full flare" src="${RIMS.flare}" alt="" style="opacity:0">${text(w)}</div><div class="veil" style="clip-path:${CLIPQ}"></div></div></div></div>`;
    box.innerHTML = `<div class="scr"><img class="bg" src="${IMG.screen}" alt=""><img class="strip" src="${IMG.strip}" alt="">${plate('p3')}${plate('p2')}${plate('p1')}${[...all, ...all].map(k => card(order[k])).join('')}<div class="dot"></div></div>`;
    this.scr = box.querySelector('.scr'); this.dot = box.querySelector('.dot'); this.plates = [1, 2, 3].map(n => box.querySelector('.p' + n));
    this.cards = [...box.querySelectorAll('.card')].map(e => { const q = s => e.querySelector(s); return { e, press: q('.press'), slot: q('.slot'), soft: q('.soft'), wash: q('.wash'), flare: q('.flare'), veil: q('.veil'), def: q('.def'), l: [...e.querySelectorAll('.ltr')] }; });
    this.N = order.length; new ResizeObserver(() => { this.fit(); redraw?.(); }).observe(box); this.fit();
  }
  fit() { const s = this.box.clientWidth / 375; if (!s) return; this.k = s; this.scr.style.transform = `scale(${s}) translateY(${main.classList.contains('all') ? -114 : 0}px)`; this.sized?.(); }
  card(k, z, o) {
    const { x = 0, y = 0, rot = 0, at = '50% 50%', deep = 0, press = 1, alpha = 1, smear = 0, scale = 1, blur: more = 0, fog = 0, light = 0 } = o, c = this.cards[k], out = Math.min(1, (1 - deep) / .01), blur = 2 * deep * out;
    const s = c.e.style; s.display = 'block'; s.zIndex = z; s.opacity = alpha; s.transformOrigin = at; s.transform = `translate(${x}px,${y}px) rotate(${rot}deg) scale(${scale})`; s.filter = smear ? `url(#mb${smear})` : more > .1 ? `blur(${more}px)` : 'none'; c.press.style.transform = `scale(${press})`;
    c.slot.style.transform = `translateY(${11 * deep}px) scale(${1 - 36 / W * deep})`; c.soft.style.filter = blur >= .1 ? `blur(${blur}px)` : 'none';
    c.veil.style.background = fog ? 'rgb(15,15,15)' : ''; c.veil.style.opacity = fog || (deep > 0 ? 1 - out * (1 - .42 * deep) : 0);
    c.wash.style.transform = light ? `translate(${-x * light}px,0) ` : ''; c.wash.style.opacity = 1; c.flare.style.opacity = light ? smooth(Math.abs(x) / 160) * light : 0; return c;
  }
  plate(k, inset, drop, near, o) { const e = this.plates[k]; e.style.zIndex = 3 - k; e.style.transform = `translateY(${drop}px) scale(${1 - 2 * inset / W})`; e.style.opacity = o; e.lastChild.style.opacity = near; }
  pile(q, moving) { this.plate(2, 36, 22, 0, 1); this.plate(1, 18 + 18 * q, 11 + 11 * q, 1 - q, moving ? 1 : 0); this.plate(0, 18, 11, 1, moving ? 0 : 1); }
  clear() { for (const c of this.cards) c.e.style.display = 'none'; }
  finger(f) { this.dot.style.opacity = f && state.touch === 'on' ? 1 : 0; if (f) this.dot.style.transform = `translate(${f.x}px,${f.y}px)`; }
  draw(d, f) { this.clear(); this.finger(f); if (this.gl) this.gl.canvas.style.display = calm() ? 'none' : 'block'; if (this.extra) this.extra.style.display = calm() ? 'none' : 'block'; calm() ? this.basic(d) : this.scene(d); }
  scene(d) { this.basic(d); }
  basic(d) {
    const p = calm() ? 0 : d.side ? d.drag : d.rise ? d.risen : 0; this.pile(depth(p), p > 0); const c = calm();
    if (d.side && d.x * d.side > 0) this.tidy(this.card(d.wrap(d.i - d.side), 10, { deep: c ? 0 : depth(d.drag) }));
    this.tidy(this.card(d.i, 20, { x: d.x, deep: c ? 0 : depth(d.risen), press: d.press.x }));
    d.fly.forEach((f, j) => this.tidy(this.card(f.word + this.N, 30 + j, { x: c ? f.x0 : f.s.x, alpha: c ? 1 - smooth((d.t - f.t0) / .2) : 1 })));
  }
  tidy(c) { if (!this.split) return c; for (const l of c.l) { l.style.opacity = 1; l.style.transform = l.style.filter = ''; } c.def.style.opacity = 1; c.def.style.filter = c.def.style.transform = ''; return c; }
}

class RunPhone extends Phone {
  scene(d) {
    const run = clamp(d.pace * 2.5), moving = d.side || d.rise || run > .02; this.pile(moving ? d.q : 0, moving);
    if (d.side && d.x * d.side > 0) this.card(d.wrap(d.i - d.side), 10, { deep: depth(d.drag) });
    this.card(d.i, 20, { x: d.x, deep: depth(d.risen), press: d.press.x });
    d.fly.forEach((f, j) => {
      const p = d.far(f), v = Math.abs(f.s.v) * run, wild = f.n > 0 && run > 0 ? run : 0, h = hash(f.n) - .5;
      this.card(f.word + this.N, 80 - j, { x: f.s.x, y: h * 26 * p * wild, rot: (hash(f.n + 50) - .5) * 5 * p * wild, deep: f.deep * depth(p), smear: v > 1500 ? 3 : v > 900 ? 2 : v > 420 ? 1 : 0, light: run });
    });
  }
}

class LettersPhone extends Phone {
  constructor(box, order) { super(box, order, true); this.over = document.createElement('div'); this.over.className = 'over'; this.over.style.zIndex = 60; this.scr.append(this.over); this.pairs = {}; this.extra = this.over; }
  pair(a, b) {
    const key = a + '>' + b; if (this.pairs[key]) return this.pairs[key]; const A = LET[a], B = LET[b], all = [];
    A.l.forEach((l, i) => B.l.forEach((m, j) => { if (l.c.toLowerCase() === m.c.toLowerCase()) all.push([Math.abs(l.x - m.x) + (l.c === m.c ? 0 : 12), i, j]); })); all.sort((p, q) => p[0] - q[0]);
    const ua = new Set, ub = new Set, got = []; for (const [, i, j] of all) if (!ua.has(i) && !ub.has(j)) { ua.add(i); ub.add(j); got.push([i, j]); } got.sort((p, q) => p[0] - q[0]);
    const box = document.createElement('div'); box.className = 'over'; box.innerHTML = got.map(([i, j]) => `<div class="ltr" style="${letterCss(a, A.l[i])}"></div>` + (A.l[i].c !== B.l[j].c ? `<div class="ltr" style="${letterCss(b, B.l[j])}"></div>` : '')).join(''); this.over.append(box);
    let k = 0; const parts = got.map(([i, j]) => { const one = { i, j, a: box.children[k++], dx: B.l[j].x + B.l[j].w / 2 - A.l[i].x - A.l[i].w / 2, dy: B.top - A.top }; if (A.l[i].c !== B.l[j].c) one.b = box.children[k++]; return one; });
    for (const p of parts) { const hit = parts.filter(o => (o.i - p.i) * (o.j - p.j) < 0); p.arc = hit.length ? (hit.every(o => Math.abs(p.dx) >= Math.abs(o.dx)) ? -26 : 14) : -6; }
    return this.pairs[key] = { box, parts, ua, ub };
  }
  scene(d) {
    this.basic(d); for (const k in this.pairs) this.pairs[k].box.style.display = 'none';
    let from, to, p, A, B; if (d.side && d.x * d.side > 0) { from = d.i; to = d.wrap(d.i - d.side); p = d.drag; A = this.cards[from]; B = this.cards[to]; } else if (d.rise) { from = d.rise.word; to = d.i; p = d.far(d.rise); A = this.cards[from + this.N]; B = this.cards[to]; } else return;
    const P = this.pair(this.order[from], this.order[to]), n = P.parts.length, dir = d.side || d.rise.dir; P.box.style.display = 'block'; P.box.style.transform = 'translate(24px,174px)';
    P.parts.forEach((s, k) => {
      const rank = n > 1 ? (dir < 0 ? k : n - 1 - k) / (n - 1) : 0, e = smooth((p - .06 - .2 * rank) / .68), up = Math.sin(Math.PI * e), y = s.dy * e + s.arc * up, sc = 1 + .05 * up;
      A.l[s.i].style.opacity = 0; B.l[s.j].style.opacity = 0; s.a.style.transform = `translate(${s.dx * e}px,${y}px) scale(${sc})`; s.a.style.opacity = s.b ? 1 - smooth((e - .25) / .5) : 1;
      if (s.b) { s.b.style.transform = `translate(${s.dx * (e - 1)}px,${y - s.dy}px) scale(${sc})`; s.b.style.opacity = smooth((e - .25) / .5); }
    });
    const gone = smooth(p / .17); A.l.forEach((l, i) => { if (!P.ua.has(i)) { l.style.opacity = 1 - gone; l.style.filter = gone > .02 ? `blur(${gone * 5}px)` : ''; } });
    const come = smooth((p - .42) / .5); B.l.forEach((l, i) => { if (!P.ub.has(i)) { l.style.opacity = come; l.style.filter = come < .98 ? `blur(${(1 - come) * 5}px)` : ''; } });
  }
}

class FlyPhone extends Phone {
  constructor(box, order) { super(box, order); this.back = this.plates.map(p => { p.style.display = 'none'; return p; }); }
  at(d) { return { scale: 1 / (1 + .15 * d), top: -17 * d ** .84, fog: 1 - Math.exp(-.27 * d), blur: .55 * d }; }
  put(k, z, d) { const a = this.at(d), c = this.card(k, z, { scale: a.scale, at: '50% 0%', y: a.top, fog: clamp(a.fog, .001), blur: a.blur, alpha: 1 - smooth((d - 4) / 1) }); return c; }
  pass(k, z, x, press) { const p = clamp(Math.abs(x) / T); return this.card(k, z, { x: x * (1 + .55 * p), scale: 1 + .7 * p ** 1.3, blur: 11 * smooth((p - .1) / .9), alpha: 1 - smooth((p - .62) / .38), press }); }
  scene(d) {
    const p = d.side ? d.drag : d.rise ? d.risen : 0, e = d.side || d.rise ? 1 - (1 - p) ** 1.7 : 0;
    if (d.side) { this.put(d.wrap(d.i - d.side), 10, 1 - e); for (let q = 2; q < 6; q++) this.put(d.wrap(d.i - d.side * q), 10 - q, q - e); this.pass(d.i, 20, d.x, d.press.x); }
    else { const dir = d.rise?.dir ?? -1, r = d.rise ? 1 - e : 0; for (let q = 1; q < 6; q++) this.put(d.wrap(d.i - dir * q), 10 - q, q + r); r ? this.put(d.i, 15, r) : this.card(d.i, 15, { press: d.press.x }); if (r) this.cards[d.i].press.style.transform = `scale(${d.press.x})`; }
    d.fly.forEach((f, j) => this.pass(f.word + this.N, 30 + j, f.s.x, 1));
  }
}

class ActPhone extends Phone {
  constructor(box, order) { super(box, order, true); this.sky = document.createElement('canvas'); this.sky.className = 'over'; this.sky.style.zIndex = 70; this.scr.append(this.sky); this.g = this.sky.getContext('2d'); this.extra = this.sky; this.sized(); }
  sized() { if (!this.sky) return; const s = Math.min(3, Math.max(1.5, (this.k || 1) * DPR)); this.sky.width = 375 * s; this.sky.height = 812 * s; this.s = s; }
  vapour(c, x) {
    const u = Math.abs(x) / 150, n = c.l.length, dir = Math.sign(x);
    c.l.forEach((l, i) => { const r = dir < 0 ? n - 1 - i : i, q = smooth((u - .05 - .065 * r) / .5); l.style.opacity = (1 - q) ** 1.3; l.style.filter = q > .01 ? `blur(${11 * q}px)` : ''; l.style.transform = `translate(${-dir * 16 * q * (.4 + hash(i))}px,${-(26 + 22 * hash(i + 9)) * q}px) scale(${1 + .35 * q})`; });
    const q = smooth((u - .45) / .55); c.def.style.opacity = 1 - q; c.def.style.filter = q > .01 ? `blur(${7 * q}px)` : ''; c.def.style.transform = `translateY(${-14 * q}px)`;
  }
  scene(d) {
    this.basic(d);
    const now = this.cards[d.i]; if (d.is('Ephemeral') && d.x) this.vapour(now, d.x);
    if (d.is('Precarious') && d.ang) this.hang(now, d.x, 0, d.ang, d.grab, 20);
    for (const f of d.fly) { const c = this.cards[f.word + this.N]; if (d.is('Ephemeral', f.word)) this.vapour(c, f.s.x); if (f.fall) { this.hang(c, f.fall.x, f.fall.y, f.fall.a, f.grab, 40); } }
    this.rain(d);
  }
  hang(c, x, y, a, g, z) { const s = c.e.style; s.transformOrigin = `${W / 2 + g.x}px ${H / 2 + g.y}px`; s.transform = `translate(${x}px,${y}px) rotate(${a}rad)`; }
  rain(d) {
    const g = this.g, s = this.s; g.setTransform(s, 0, 0, s, 0, 0); g.clearRect(0, 0, 375, 812); if (d.rain < .01) return;
    const tops = [{ x: 24 + d.x, w: W, y: 174, on: true }, ...d.fly.map(f => ({ x: 24 + f.s.x, w: W, y: 174, on: true })), { x: 24 + 18 * depth(d.drag), w: W - 36 * depth(d.drag), y: 185 + 50 * depth(d.drag), on: d.side }];
    g.lineCap = 'round';
    for (let i = 0; i < 150; i++) {
      if (hash(i + 300) > d.rain) continue; const near = hash(i + 77), life = mix(.62, .4, near), t = d.t / life + hash(i), n = Math.floor(t), u = t - n, x = hash(i * 7.3 + n * 3.1) * 395 - 10, land = tops.filter(a => a.on && x > a.x + 14 && x < a.x + a.w - 14).reduce((m, a) => Math.min(m, a.y), 900);
      const front = near > .8, y = -60 + u * 930, end = front ? 900 : land, len = mix(16, 34, near), a = mix(.16, .42, near) * smooth(d.rain * 1.4);
      if (y - len < end) { const y2 = Math.min(y, end); const grad = g.createLinearGradient(0, y - len, 0, y2); grad.addColorStop(0, 'rgba(255,255,255,0)'); grad.addColorStop(1, `rgba(255,255,255,${a})`); g.strokeStyle = grad; g.lineWidth = mix(.7, 1.4, near); g.beginPath(); g.moveTo(x, y - len); g.lineTo(x, y2); g.stroke(); }
      if (!front && end < 800) { const age = (u * 930 - 60 - end) / 930 * life; if (age > 0 && age < .24) { const k = age / .24; g.fillStyle = `rgba(255,255,255,${.5 * (1 - k) * smooth(d.rain * 1.4)})`; for (let j = 0; j < 3; j++) { const an = -Math.PI * (.14 + .72 * hash(i + j * 13 + n)), sp = 46 + 60 * hash(j + i * 3 + n), px = x + Math.cos(an) * sp * age, py = end + Math.sin(an) * sp * age * 1.7 + 460 * age * age; if (py < end + 1) { g.beginPath(); g.arc(px, py, 1.3 * (1 - .5 * k), 0, 7); g.fill(); } } } }
    }
    const veil = d.rain * .5; g.save(); for (const a of tops.slice(0, 1 + d.fly.length)) { const l = g.createLinearGradient(0, 174, 0, 182); l.addColorStop(0, `rgba(255,255,255,${.3 * veil})`); l.addColorStop(1, 'rgba(255,255,255,0)'); g.fillStyle = l; g.fillRect(a.x + 34, 174, a.w - 68, 1.2); } g.restore();
  }
}

/* ---------- cards drawn as a bendable, light-catching surface ---------- */
const VS = `#version 300 es
in vec2 q; uniform vec2 card, at, size; uniform vec4 bend; uniform float deep, z0, flatten; out vec2 c; out vec3 n, p; 
void main(){ vec2 lo = vec2(-12.), hi = card + 12.; c = mix(lo, hi, q); vec2 m = c - card * .5; float s = 1. - 36. / card.x * deep; m = vec2(m.x * s, (m.y - card.y * .5) * s + card.y * .5 + 11. * deep);
  float a = bend.x, cs = cos(bend.y), sn = sin(bend.y); vec2 d = vec2(cs, sn); float z = 0.; n = vec3(0., 0., 1.);
  float k = a / card.x; if (abs(k) > 1e-6) { float u = dot(m, d) - bend.z, g = bend.w, w = k * u; w = clamp(w, -1.35, 1.35); float su = sin(w) / k; float extra = u - clamp(u, -1.35 / abs(k), 1.35 / abs(k)); su += extra * cos(w); z = (1. - cos(w)) / k; m += d * (su - u + g); n = vec3(-d * sin(w), cos(w)); }
  vec2 xy = at + m; float zz = z; if (flatten > 0.) { xy += vec2(.10, .34) * max(z, 0.); zz = 0.; }
  p = vec3(xy, zz); vec2 eye = vec2(187.5, 403.); float f = 1150. / (1150. - zz); vec2 o = eye + (xy - eye) * f; gl_Position = vec4(o.x / size.x * 2. - 1., 1. - o.y / size.y * 2., 0., 1.); }`;
const FS = `#version 300 es
precision highp float; in vec2 c; in vec3 n, p; out vec4 o; uniform sampler2D face, ink; uniform vec2 card, at; uniform float deep, alpha, shadow, finish, slide, px, bent;
float box(vec2 a, vec2 b, float r){ vec2 d = abs(a) - b + r; return length(max(d, 0.)) + min(max(d.x, d.y), 0.) - r; }
vec2 h2(vec2 a){ vec3 v = fract(vec3(a.xyx) * vec3(.1031, .1030, .0973)); v += dot(v, v.yzx + 33.33); return fract((v.xx + v.yz) * v.zy); }
void main(){
  vec2 uv = (c + 12.) / (card + 24.); float e = box(c - card * .5, card * .5, 29.);
  if (shadow > 0.) { float w = shadow; o = vec4(0., 0., 0., .5 * alpha * (1. - smoothstep(-w, w * .6, e))); return; }
  vec4 f = texture(face, uv), t = textureLod(ink, uv, max(textureQueryLodX(uv), 0.)); 
  vec3 col = f.rgb; float in_ = smoothstep(.72, .98, f.a);
  if (finish > 0.) {
    vec2 q = c / (card / vec2(13., 18.)), id = floor(q), r = fract(q) - .5; vec2 v = h2(id + 3.) * 2. - 1.;
    float cell = 1. - smoothstep(-.02, .03, box(r, vec2(.455), .13)), sw = abs(slide), on = mix(.16, 1., smoothstep(.01, .28, sw));
    float lx = slide * 2.1, a = v.x * .62 + ((id.x + .5) / 13. - .5) * 1.5 + ((id.y + .5) / 18. - .5) * .55, g = exp(-pow((a - lx) / .2, 2.)) * exp(-pow(v.y / .8, 2.));
    float band = exp(-pow(((c.x / card.x - .5) * 1.5 + (c.y / card.y - .5) * .55 - lx) / .34, 2.)), guard = mix(.3, 1., smoothstep(120., 230., c.y));
    vec3 tone = finish > 1.5 ? mix(vec3(1.), .5 + .5 * cos(6.2832 * (v.x * .22 + lx * .33 + c.y / card.y * .35 + vec3(.72, .96, 1.22))), .62) : vec3(.96, .98, 1.);
    float facet = .82 + .18 * (r.x * v.x + r.y * v.y) * 2.;
    vec3 add = tone * (g * facet * cell * (finish > 1.5 ? .78 : .52) + band * .07 * cell) * on * guard; col += add * in_ * (1. - t.a); col += tone * .16 * on * band * (1. - smoothstep(0., 1.6, abs(e + .8)));
  }
  col = t.rgb + col * (1. - t.a); float A = f.a;
  if (bent > 0.) { vec3 N = normalize(n), V = vec3(0., 0., 1.); float r = 0., g = 0.; for (int i = 0; i < 2; i++) { vec3 P = vec3(i == 0 ? -170. : 545., 40., 430.), L = normalize(P - p), F = normalize(P - vec3(p.xy, 0.)); r += dot(N, L) / max(F.z, .2) * .5; g += pow(max(dot(N, normalize(L + V)), 0.), 26.) - pow(max(normalize(F + V).z, 0.), 26.); } col = col * clamp(mix(1., r, 1.5), .5, 1.7) + in_ * max(g, 0.) * .17; }
  float out_ = min(1., (1. - deep) / .01), vv = deep > 0. ? 1. - out_ * (1. - .42 * deep) : 0.; col = mix(col, vec3(33. / 255.) * A, vv * in_);
  o = vec4(col, A) * alpha; }`.replace('max(textureQueryLodX(uv), 0.)', 'max(log2(max(length(dFdx(uv * vec2(textureSize(ink, 0)))), length(dFdy(uv * vec2(textureSize(ink, 0)))))), 0.) + 2.3 * deep');

class GLPhone extends Phone {
  constructor(box, order) {
    super(box, order); const c = document.createElement('canvas'); c.className = 'over'; c.style.zIndex = 40; this.scr.append(c); const gl = this.gl = c.getContext('webgl2', { alpha: true, premultipliedAlpha: true, antialias: true, preserveDrawingBuffer: true });
    const sh = (t, s) => { const o = gl.createShader(t); gl.shaderSource(o, s); gl.compileShader(o); if (!gl.getShaderParameter(o, gl.COMPILE_STATUS)) console.error(gl.getShaderInfoLog(o)); return o; };
    const P = this.P = gl.createProgram(); gl.attachShader(P, sh(gl.VERTEX_SHADER, VS)); gl.attachShader(P, sh(gl.FRAGMENT_SHADER, FS)); gl.linkProgram(P); gl.useProgram(P);
    this.u = new Proxy({}, { get: (o, k) => k in o ? o[k] : o[k] = gl.getUniformLocation(P, k) });
    const M = 48, v = [], ix = []; for (let y = 0; y <= M; y++) for (let x = 0; x <= M; x++) v.push(x / M, y / M); for (let y = 0; y < M; y++) for (let x = 0; x < M; x++) { const a = y * (M + 1) + x; ix.push(a, a + 1, a + M + 1, a + 1, a + M + 2, a + M + 1); } this.count = ix.length;
    gl.bindBuffer(gl.ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ARRAY_BUFFER, new Float32Array(v), gl.STATIC_DRAW); const q = gl.getAttribLocation(P, 'q'); gl.enableVertexAttribArray(q); gl.vertexAttribPointer(q, 2, gl.FLOAT, false, 0, 0);
    gl.bindBuffer(gl.ELEMENT_ARRAY_BUFFER, gl.createBuffer()); gl.bufferData(gl.ELEMENT_ARRAY_BUFFER, new Uint16Array(ix), gl.STATIC_DRAW); gl.enable(gl.BLEND); gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    const an = gl.getExtension('EXT_texture_filter_anisotropic'), K = 3, tex = draw => { const s = document.createElement('canvas'); s.width = 351 * K; s.height = Math.round(481.8 * K); const g = s.getContext('2d'); g.scale(K, K); g.translate(12, 12); g.imageSmoothingQuality = 'high'; draw(g); const t = gl.createTexture(); gl.bindTexture(gl.TEXTURE_2D, t); gl.pixelStorei(gl.UNPACK_PREMULTIPLY_ALPHA_WEBGL, true); gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, s); gl.generateMipmap(gl.TEXTURE_2D); gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR_MIPMAP_LINEAR); for (const w of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, w, gl.CLAMP_TO_EDGE); if (an) gl.texParameterf(gl.TEXTURE_2D, an.TEXTURE_MAX_ANISOTROPY_EXT, 8); return t; };
    this.face = tex(g => { g.drawImage(PIC.base, -12, -12, 351, 481.8); g.save(); g.clip(new Path2D(PATHS.card)); const r = g.createRadialGradient(W / 2 + REST * W, H / 2 + REST * H, 0, W / 2 + REST * W, H / 2 + REST * H, RAD); for (let i = 0; i < 9; i++) { const s = 1 - i / 8; r.addColorStop(i / 8, `rgba(255,255,255,${PEAK * s * s * (3 - 2 * s)})`); } g.fillStyle = r; g.fillRect(0, 0, W, H); g.restore(); g.drawImage(RIMS.big, 0, 0, W, H); });
    this.inks = order.map(w => tex(g => g.drawImage(PIC['text-' + w], 0, 0, W, H))); gl.uniform1i(this.u.face, 0); gl.uniform1i(this.u.ink, 1); this.sized();
  }
  sized() { const gl = this.gl; if (!gl) return; const s = Math.min(3, Math.max(1.6, (this.k || 1) * DPR)); gl.canvas.width = 375 * s; gl.canvas.height = 812 * s; gl.viewport(0, 0, gl.canvas.width, gl.canvas.height); this.last?.(); }
  wipe() { const gl = this.gl; gl.clearColor(0, 0, 0, 0); gl.clear(gl.COLOR_BUFFER_BIT); }
  sheet(k, o) {
    const { x = 0, press = 1, bend = 0, tilt = 0, hold = 0, keep = 0, deep = 0, alpha = 1, shadow = 0, finish = 0, slide = 0 } = o, gl = this.gl, u = this.u;
    gl.uniform2f(u.card, W, H); gl.uniform2f(u.size, 375, 812); gl.uniform2f(u.at, CX + x, CY); gl.uniform4f(u.bend, bend, tilt, hold, keep); gl.uniform1f(u.deep, deep); gl.uniform1f(u.alpha, alpha); gl.uniform1f(u.shadow, shadow); gl.uniform1f(u.flatten, shadow > 0 ? 1 : 0); gl.uniform1f(u.finish, finish); gl.uniform1f(u.slide, slide); gl.uniform1f(u.bent, Math.abs(bend) > .001 ? 1 : 0);
    gl.activeTexture(gl.TEXTURE0); gl.bindTexture(gl.TEXTURE_2D, this.face); gl.activeTexture(gl.TEXTURE1); gl.bindTexture(gl.TEXTURE_2D, this.inks[k]); gl.drawElements(gl.TRIANGLES, this.count, gl.UNSIGNED_SHORT, 0);
  }
  under(d) { const p = d.side ? d.drag : d.rise ? d.risen : 0; this.pile(depth(p), p > 0); }
}

class BendPhone extends GLPhone {
  scene(d) {
    this.under(d); this.wipe(); if (d.side && d.x * d.side > 0) this.card(d.wrap(d.i - d.side), 10, { deep: depth(d.drag) });
    const rising = d.risen < 1; if (rising) this.card(d.i, 20, { deep: depth(d.risen), press: d.press.x }); else this.curl(d.i, d.x, d.bend.x, d.tilt, d.side || -1, d.grab, d.press.x);
    [...d.fly].forEach(f => this.curl(f.word, f.s.x, f.bend.x, f.tilt, f.dir, f.grab, 1));
  }
  curl(k, x, a, tilt, dir, grab, press) {
    const hold = dir * W * .2, u = grab ? grab.x * Math.cos(tilt) + grab.y * Math.sin(tilt) - hold : 0, kk = a / W, keep = Math.abs(kk) > 1e-6 ? u - Math.sin(clamp(kk * u, -1.3, 1.3)) / kk : 0;
    if (a > .02) this.sheet(k, { x, bend: a, tilt, hold, keep, shadow: 7 + 26 * a, alpha: smooth(a * 4) }); this.sheet(k, { x, bend: a, tilt, hold, keep, press });
  }
}

class FoilPhone extends GLPhone {
  rank(k) { const w = this.order[k]; return w === W_.Halcyon ? 1 : w === W_.Pellucid ? 2 : 0; }
  scene(d) {
    this.under(d); this.wipe(); const s = x => -x / W;
    if (d.side && d.x * d.side > 0) { const k = d.wrap(d.i - d.side); this.sheet(k, { deep: depth(d.drag), finish: this.rank(k), slide: 0 }); }
    this.sheet(d.i, { x: d.x, deep: depth(d.risen), finish: this.rank(d.i), slide: s(d.x), press: d.press.x });
    d.fly.forEach(f => this.sheet(f.word, { x: f.s.x, finish: this.rank(f.word), slide: s(f.s.x) }));
  }
}

/* ---------- demos: lists of finger events, so every moment can be rebuilt in both directions ---------- */
const quick = x => x * x;
const drag = (t, x, legs, v, y = 540) => { const out = [{ t, k: 'down', x, y }]; for (const [d, dx, e = smooth, dy = 0] of legs) { for (let u = 1 / 120; u < d; u += 1 / 120) out.push({ t: t + u, k: 'move', x: x + dx * e(u / d), y: y + dy * e(u / d) }); t += d; x += dx; y += dy; out.push({ t, k: 'move', x, y }); } out.push({ t: t + .001, k: 'up', v }); return out; };
const flick = (t, dir) => drag(t, dir < 0 ? 268 : 107, [[.09, dir * 85, quick]], dir * 1500);
const deckOf = (...n) => n.map(w => W_[w]);
const CONCEPTS = [
  { id: 'momentum', name: 'Momentum', line: 'Flick fast and the deck keeps going, then slows onto a word.', Deck: RunDeck, Phone: RunPhone, i: 0,
    order: deckOf('Aplomb', 'Halcyon', 'Limpid', 'Verdant', 'Lambent', 'Zenith', 'Gossamer', 'Laconic', 'Sonorous', 'Nascent', 'Petrichor', 'Reticent', 'Languid', 'Pellucid', 'Taciturn', 'Ineffable', 'Susurrus', 'Sanguine'),
    marks: [[.4, 'Flicks'], [3.1, 'Lands'], [4.1, 'Flicks'], [5.6, 'Catch']], ev: [...flick(.4, -1), ...flick(.72, -1), ...flick(1.04, -1), ...flick(4.1, 1), ...flick(4.42, 1), ...flick(4.74, 1), ...drag(5.6, 200, [[.5, 0]], 0)] },
  { id: 'bend', name: 'Bend', line: 'The card flexes with your speed and snaps flat when you let go.', Deck: BendDeck, Phone: BendPhone, i: 0,
    order: deckOf('Gossamer', 'Petrichor', 'Limpid', 'Laconic', 'Verdant', 'Zenith'),
    marks: [[.4, 'Left'], [2.6, 'Let go early'], [4.8, 'Right']], ev: [...drag(.4, 300, [[1.1, -190], [.25, 0]], -300, 590), ...drag(2.6, 300, [[.8, -108], [.4, 0]], 0, 590), ...drag(4.8, 75, [[1.1, 190], [.25, 0]], 300, 590)] },
  { id: 'letters', name: 'Shared letters', line: 'Letters that both words share stay behind and build the next word.', Deck, Phone: LettersPhone, i: 0,
    order: deckOf('Halcyon', 'Laconic', 'Petrichor', 'Reticent', 'Lambent', 'Pellucid'),
    marks: [[.4, 'Left'], [2.6, 'Left'], [4.7, 'Right']], ev: [...drag(.4, 300, [[1.5, -215]], -400), ...drag(2.6, 300, [[1.4, -215]], -400), ...drag(4.7, 75, [[1.4, 215]], 400)] },
  { id: 'through', name: 'Fly through', line: 'The deck reaches back into the dark, and each swipe moves you forward.', Deck, Phone: FlyPhone, i: 0,
    order: deckOf('Aplomb', 'Verdant', 'Halcyon', 'Limpid', 'Petrichor', 'Zenith', 'Laconic', 'Susurrus'),
    marks: [[.4, 'Left'], [2.5, 'Flicks'], [4.8, 'Right']], ev: [...drag(.4, 300, [[1.4, -205]], -300), ...flick(2.5, -1), ...flick(3.05, -1), ...drag(4.8, 75, [[1.3, 205]], 300)] },
  { id: 'acts', name: 'Acts it out', line: 'A few words leave the way they mean. The rest leave as today.', Deck: ActDeck, Phone: ActPhone, i: 0,
    order: deckOf('Ephemeral', 'Petrichor', 'Precarious', 'Laconic', 'Verdant', 'Zenith'),
    marks: [[.4, 'Fades'], [2.4, 'Rains'], [4.6, 'Slips']], ev: [...drag(.4, 300, [[1.3, -175]], -300), ...drag(2.4, 300, [[.7, -110], [.7, -60]], -400), ...drag(4.6, 268, [[.55, -80, smooth, -8], [.55, -60, smooth, 8], [.2, 0]], -250, 224)] },
  { id: 'finish', name: 'Earned finish', line: 'Words you know well turn to metal, then foil, and catch the light.', Deck, Phone: FoilPhone, i: 0,
    order: deckOf('Aplomb', 'Halcyon', 'Pellucid', 'Laconic', 'Verdant', 'Zenith'),
    marks: [[.4, 'New'], [1.7, 'Known'], [4.3, 'Known well']], ev: [...drag(.4, 300, [[.5, -170]], -500), ...drag(1.6, 230, [[.7, -100], [.7, 170], [.7, -230]], -500), ...drag(4.2, 230, [[.7, -100], [.7, 170], [.7, -230]], -500)] },
];

class Sim {
  constructor(D, phone) { this.D = D; this.phone = phone; }
  load(take) { this.take = take; this.reset(); }
  reset() { this.deck = new this.D(this.take.order, this.take.i); this.at = 0; this.clock = 0; this.finger = null; }
  run(to) {
    if (to < this.clock - 1e-9) this.reset(); const ev = this.take.ev;
    for (let n = Math.round(this.clock / STEP); (n + 1) * STEP <= to + 1e-9; n++) {
      this.clock = (n + 1) * STEP; while (this.at < ev.length && ev[this.at].t <= this.clock) { const e = ev[this.at++]; if (e.k === 'down') { this.deck.touch(e.x, e.y); this.finger = e; } else if (e.k === 'move') { this.deck.move(e.x, e.y); this.finger = e; } else { this.deck.lift(e.v); this.finger = null; } }
      this.deck.step(STEP);
    }
  }
  draw() { this.phone.draw(this.deck, this.finger); }
}

let sims = {}, now, pick = null, own = null, live = null, head = 0, playing = true, idle = 0, last = 0;
const active = () => pick ? [sims.today, sims[pick]] : CONCEPTS.map(c => sims[c.id]);
const lenOf = () => own ? own.len : LEN, demo = c => ({ len: LEN, order: c.order, i: c.i, ev: c.ev, marks: c.marks });
const go = to => { head = to; for (const s of active()) s.run(to); }, show = () => { for (const s of active()) s.draw(); if (!live) $('range').value = clamp(head / lenOf()); $('time').textContent = head.toFixed(2) + ' s'; };

let audio, heard = 0;
const click = () => { if (state.sound !== 'on') return; audio ||= new AudioContext(); const t = audio.currentTime, o = audio.createOscillator(), g = audio.createGain(); o.frequency.setValueAtTime(210, t); o.frequency.exponentialRampToValueAtTime(90, t + .018); g.gain.setValueAtTime(.22, t); g.gain.exponentialRampToValueAtTime(.001, t + .024); o.connect(g).connect(audio.destination); o.start(t); o.stop(t + .03); };
function panel() {
  document.querySelectorAll('[data-k]').forEach(s => s.querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === state[s.dataset.k])));
  document.querySelectorAll('#names button').forEach(b => b.setAttribute('aria-pressed', b.dataset.id === (pick || '')));
  $('glyph').setAttribute('d', playing ? 'M15 14h5v16h-5zM24 14h5v16h-5z' : 'M17 13.5v17l14-8.5z'); $('play').setAttribute('aria-label', playing ? 'Pause' : 'Play'); $('back').hidden = !own;
  const c = CONCEPTS.find(c => c.id === pick); $('marks').innerHTML = c && !own ? c.marks.map(([t, n]) => `<span style="left:${100 * t / LEN}%">${n}</span>`).join('') : '';
}
function open(id, push = true) {
  if (window.clearArea && !id) id = CONCEPTS.find(c => !c.plain).id;
  pick = id || null; own = null; live = null; main.className = pick ? 'one' : 'all'; if (push) history.replaceState(null, '', pick ? '#' + pick : location.pathname + location.search);
  if (pick) { const c = CONCEPTS.find(c => c.id === pick); if (sims.today.for !== pick) { const f = $('fig-today').querySelector('.pw'); sims.today = new Sim(Deck, new Phone(f, c.order)); sims.today.for = pick; } }
  document.querySelectorAll('figure').forEach(f => f.hidden = pick ? f.dataset.id !== pick && f.dataset.id !== 'today' : f.dataset.id === 'today');
  for (const c of CONCEPTS) sims[c.id].load(demo(c)); if (pick) sims.today.load(demo(CONCEPTS.find(c => c.id === pick)));
  for (const s of active()) s.phone.fit(); head = 0; heard = 0; playing = !calm(); panel(); go(0); show();
}
function frame(t) {
  const dt = Math.min(.05, (t - last) / 1000); last = t;
  if (live) { go(head + dt); own.len = Math.max(own.len, head); if (live.up && head > live.up + 1 && !sims[pick].deck.run) { live = null; own.len = head; panel(); } show(); }
  else if (playing) { const to = head + dt * state.speed; if (to >= lenOf()) { if ((idle += dt) > .4) { idle = 0; heard = 0; go(0); } } else go(to); show(); }
  if (pick && (live || playing)) { const n = sims[pick].deck.taps; if (n > heard) click(); heard = n; }
  requestAnimationFrame(frame);
}
function frameUp() {
  $('stage').innerHTML = `<figure data-id="today" id="fig-today" hidden><div class="pw"></div><figcaption><div class="open"><b>Today</b></div></figcaption></figure>` + CONCEPTS.map(c => `<figure data-id="${c.id}"><div class="pw"></div><figcaption><button class="open"><b>${c.name}</b><span>${c.line}</span></button></figcaption></figure>`).join('');
  $('names').innerHTML = [['', 'All six'], ...CONCEPTS.map(c => [c.id, c.name])].map(([id, n]) => `<button class="tg" data-id="${id}">${n}</button>`).join('');
  panel();
}
async function start() {
  try { await load(blobUrl(toBlob(SRC.strip))); for (const k in SRC) IMG[k] = blobUrl(toBlob(SRC[k])); } catch { blobs = false; }
  await Promise.all(Object.entries(IMG).map(async ([k, u]) => { PIC[k] = await load(u); }));
  RIMS = { rest: urlOf(rim(REST, 1)), flare: urlOf(rim(.35, 3.2)), big: rim(REST, 1, 3) };
  [...new Set(CONCEPTS.filter(c => c.Phone === LettersPhone || c.Phone === ActPhone).flatMap(c => c.order))].forEach(findLetters);
  sims.today = {}; for (const c of CONCEPTS) sims[c.id] = new Sim(c.Deck, new c.Phone(document.querySelector(`figure[data-id=${c.id}] .pw`), c.order));
  $('names').onclick = e => { const b = e.target.closest('button'); if (b) open(b.dataset.id); };
  document.querySelectorAll('figure').forEach(f => {
    const box = f.querySelector('.pw'); f.querySelector('button')?.addEventListener('click', () => { if (!pick) open(f.dataset.id); }); let id = null, hist = [];
    const spot = e => { const r = box.getBoundingClientRect(), k = r.width / 375; return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k }; };
    box.addEventListener('click', () => { if (!pick) open(f.dataset.id); });
    box.addEventListener('pointerdown', e => {
      if (!pick || id !== null || e.button) return; id = e.pointerId; box.setPointerCapture(id); const s = spot(e);
      if (!own || head > 30 || (!live && head < own.len - .05)) { const i = sims[pick].deck.i; own = { len: .1, order: sims[pick].take.order, i, ev: [], marks: [] }; active().forEach(s => s.load(own)); head = 0; heard = 0; }
      playing = false; live = { up: 0 }; hist = [{ x: s.x, t: e.timeStamp }]; own.ev.push({ t: head + STEP / 2, k: 'down', ...s }); panel();
    });
    box.addEventListener('pointermove', e => { if (e.pointerId !== id) return; const s = spot(e); hist.push({ x: s.x, t: e.timeStamp }); own.ev.push({ t: head + STEP / 2, k: 'move', ...s }); });
    const up = e => { if (e.pointerId !== id) return; id = null; const h = hist.filter(q => e.timeStamp - q.t < 80), a = h[0], b = h[h.length - 1], v = h.length > 1 && e.type === 'pointerup' ? (b.x - a.x) / Math.max(8, b.t - a.t) * 1000 : 0; own.ev.push({ t: head + STEP / 2, k: 'up', v }); if (live) live.up = head + .001; };
    box.addEventListener('pointerup', up); box.addEventListener('pointercancel', up);
  });
  $('play').onclick = () => { playing = !playing; if (playing && head >= lenOf() - .01) go(0); panel(); };
  $('range').oninput = () => { live = null; playing = false; go($('range').value * lenOf()); heard = pick ? sims[pick].deck.taps : 0; show(); panel(); };
  $('demo').onclick = () => open(pick); $('moreBtn').onclick = e => { const o = $('more').hidden; $('more').hidden = !o; e.currentTarget.setAttribute('aria-expanded', o); };
  document.querySelectorAll('[data-k]').forEach(s => s.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; state[s.dataset.k] = b.dataset.v; if (s.dataset.k === 'sound') click(); go(head); panel(); show(); }));
  addEventListener('keydown', e => { if (e.key === 'Escape' && pick) open(''); });
  open(CONCEPTS.some(c => '#' + c.id === location.hash) ? location.hash.slice(1) : '', false);
  redraw = show; window.__at = (id, t) => { if (pick !== (id || null)) open(id); playing = false; go(t); show(); panel(); return true; }; window.__ready = performance.now(); requestAnimationFrame(t => { last = t; requestAnimationFrame(frame); });
}
frameUp(); start().catch(e => console.error(e));
