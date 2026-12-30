/* Ways from the deck card to the word page. Every part is a picture of the real app (gen.sh); one number p (0 deck, 1 page) places all of them, so closing is the same way back. */
const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = (v, a, b) => { const t = cl((v - a) / (b - a)); return t * t * (3 - 2 * t); }, win = (v, a, b) => cl((v - a) / (b - a)), out3 = t => 1 - (1 - t) ** 3;
const RAD = Math.PI / 180, BW = 327, BH = 471, DH = 457.8, SM = 0.746177, R = INFO.rests, N = R.length, PAD = 60, GREY = [15, 25];
const T = { tap: .6, close: 2.05, end: 2.9 }, PICK = 'cover';
const LAY = {};
const canvas = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.round(w)); c.height = Math.max(1, Math.round(h)); return c; };

/* light parts on a flat grey become see-through pictures, so they can stand on any grey */
function lift(img, grey, box) {
  const c = canvas(box[2] * 2, box[3] * 2), g = c.getContext('2d', { willReadFrequently: true }); g.drawImage(img, -box[0] * 2, -box[1] * 2);
  const d = g.getImageData(0, 0, c.width, c.height), a = d.data;
  for (let i = 0; i < a.length; i += 4) {
    const m = Math.max(a[i], a[i + 1], a[i + 2]), n = Math.min(a[i], a[i + 1], a[i + 2]);
    if (m - grey > 1) { const q = (m - grey) / (255 - grey); for (let k = 0; k < 3; k++) a[i + k] = cl((a[i + k] - grey * (1 - q)) / q, 0, 255); a[i + 3] = q * 255; }
    else if (grey - n > 1) { a[i] = a[i + 1] = a[i + 2] = 0; a[i + 3] = (grey - n) / grey * 255; } else a[i + 3] = 0;
  }
  g.putImageData(d, 0, 0); return { c, box };
}
function cut(img, x, y, w, h, box) { const c = canvas(w * 2, h * 2); c.getContext('2d').drawImage(img, -x * 2, -y * 2); return { c, box: box || [x, y, w, h] }; }
async function loadIdeas() {
  const I = {}; await Promise.all(Object.entries(PIC).map(async ([n, s]) => { const i = new Image(); i.src = s; await i.decode(); I[n] = i; }));
  LAY.keysDeck = lift(I['deck-bare'], GREY[0], [0, 0, 375, 812]); LAY.peeks = lift(I['deck-pile'], GREY[0], [0, 200, 375, 480]);
  LAY.keysPage = lift(I['page-bare'], GREY[1], [0, 0, 375, 112]); LAY.word = lift(I['page-bare'], GREY[1], [28, 114, 186, 60]); LAY.speaker = lift(I['page-bare'], GREY[1], [216, 114, 50, 60]);
  for (const [n, h] of [['big', DH], ['small', BH]]) { LAY[n] = { c: I[n], box: [-PAD, -PAD, BW + 2 * PAD, h + 2 * PAD] }; const f = cut(I[n], PAD, PAD, BW, h, [0, 0, BW, h]), g = f.c.getContext('2d'); g.globalCompositeOperation = 'destination-in'; g.beginPath(); g.roundRect(0, 0, BW * 2, h * 2, 56); g.fill(); LAY[n + 'Face'] = f; }
  for (let i = 0; i < N; i++) LAY['copy' + i] = { c: I['copy' + i], box: [0, 0, BW, BH] };
  LAY.label = cut(I.copy0, 0, 0, BW, 64);
  for (let i = 0; i < LINES; i++) LAY['line' + i] = cut(I.meaning, 0, 99 + 35 * i - 2, BW, 36, [0, -2, BW, 36]);
  const v = canvas(1, 1624), g = v.getContext('2d', { willReadFrequently: true }); g.drawImage(I['page-white'], -4, 0); const d = g.getImageData(0, 0, 1, 1624);
  for (let i = 0; i < d.data.length; i += 4) { const a = 1 - (d.data[i] - GREY[1]) / (255 - GREY[1]); d.data[i] = d.data[i + 1] = d.data[i + 2] = GREY[1]; d.data[i + 3] = cl(a) * 255; } g.putImageData(d, 0, 0); LAY.veil = { c: v, box: [0, 0, 375, 812] };
}
/* the same pictures at the size of one phone, made once, so nothing shimmers */
const SETS = {};
const sizeSet = S => SETS[S] ??= (async () => {
  const q = S / 2, o = {};
  await Promise.all(Object.entries(LAY).map(async ([n, l]) => { o[n] = { box: l.box, c: n === 'veil' || q > .9 ? l.c : await createImageBitmap(l.c, { resizeWidth: Math.max(1, Math.round((l.c.naturalWidth || l.c.width) * q)), resizeHeight: Math.max(1, Math.round((l.c.naturalHeight || l.c.height) * q)), resizeQuality: 'high' }) }; }));
  return o;
})();
const spring = (t, d, v) => { if (t <= 0) return 1; const w = 2 * Math.PI / d; return (1 + (w - v) * t) * Math.exp(-w * t); };
const LINES = 3, END = { x: 23.85, y: 72.88, step: 35.7 };

class Phone {
  constructor(host, id) { this.id = id; this.c = host.tagName === 'CANVAS' ? host : host.appendChild(document.createElement('canvas')); this.g = this.c.getContext('2d'); }
  async size(k) { this.S = k * Math.min(3, Math.max(1.5, devicePixelRatio)); this.c.width = Math.round(375 * this.S); this.c.height = Math.round(812 * this.S); this.L = await sizeSet(Math.round(this.S * 100) / 100); this.tmp = canvas(this.c.width, this.c.height); this.old = null; }
  p(t) { const o = CON[this.id], [d, v, e, u] = o.time || [.3, 12, .28, 12]; let p = o.even ? out3(win(t, T.tap, T.tap + o.even[0])) : 1 - spring(t - T.tap, d, v); if (t > T.close) p *= o.even ? 1 - out3(win(t, T.close, T.close + o.even[1])) : spring(t - T.close, e, u); return p < .0006 ? 0 : p > .9994 ? 1 : p; }
  draw(t) { if (!this.L) return; const p = this.p(t), key = p + '|' + (t < 1 || t > 1.8 ? t.toFixed(3) : ''); if (key === this.old) return; this.old = key; this.at(p); this.finger(t); }
  at(p) { this.home(this.g); CON[this.id].draw(this, p); }
  home(g) { this.now = g; g.setTransform(this.S, 0, 0, this.S, 0, 0); g.globalAlpha = 1; g.imageSmoothingQuality = 'high'; }
  img(n, a = 1, dx = 0, dy = 0) { if (a <= .002) return; const l = this.L[n], g = this.now; g.globalAlpha = a; g.drawImage(l.c, l.box[0] + dx, l.box[1] + dy, l.box[2], l.box[3]); g.globalAlpha = 1; }
  /* fn draws in the card's own points, 327 x 471 from its top left corner */
  on(o, fn, h = BH) { const g = this.now; g.save(); g.translate(o.x, o.y); g.rotate(o.l * RAD); g.scale(o.s, o.s); g.translate(-BW / 2, -h / 2); fn(g); g.restore(); }
  group(a, fn, blur = 0) { if (a <= .002) return; if (a >= .998 && blur < .2) return fn(); const was = this.now, g = this.tmp.getContext('2d'); g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, this.tmp.width, this.tmp.height); this.home(g); fn(); this.now = was; was.save(); was.setTransform(1, 0, 0, 1, 0, 0); was.globalAlpha = a; if (blur < .2) was.drawImage(this.tmp, 0, 0); else if ('filter' in was) { was.filter = `blur(${blur * this.S}px)`; was.drawImage(this.tmp, 0, 0); } else this.soft(was, blur * this.S); was.restore(); }
  /* blur for a browser without canvas filters: make it small, then large again */
  soft(was, r) { const f = 1 / (1 + r / 1.5), w = Math.ceil(this.tmp.width * f), h = Math.ceil(this.tmp.height * f), c = canvas(w, h); c.getContext('2d').drawImage(this.tmp, 0, 0, w, h); was.drawImage(c, 0, 0, this.tmp.width, this.tmp.height); }
  back(p) { const v = mix(...GREY, p), g = this.now; g.fillStyle = `rgb(${v},${v},${v})`; g.fillRect(0, 0, 375, 812); }
  /* the deck's keys and its next cards */
  deck(p, next = 1 - sm(p, 0, .35)) { this.img('keysDeck', 1 - sm(p, 0, .42)); this.img('peeks', next, 0, INFO.rise * p); }
  /* the deck card on its way to its place in the pile */
  card0(p) { const h = DH + INFO.growth * p; return { x: 24 + INFO.slide * p + BW / 2, y: 174.1 + INFO.rise * p + h / 2, s: mix(1, SM, p), l: INFO.lean * p, h }; }
  face(o, light = 0, shade = 1) { this.on(o, () => { this.img('small', shade); if (shade < .998) this.img('smallFace'); if (light > .002) { this.img('big', light); } }); }
  first(p) { const o = this.card0(p); this.on(o, () => { this.img('small', p); if (p < .998) this.img('smallFace'); this.img('big', 1 - p); }, o.h); }
  /* the deck card on top of the others: its lower edge goes up while it gets smaller */
  lid(p) { const o = this.card0(p), h = mix(DH, 197, p), shade = 1 - sm(p, .7, 1), f = this; this.on(o, g => {
    if (shade > .01) { g.save(); g.shadowColor = `rgba(0,0,0,${.45 * shade})`; g.shadowBlur = 24 * f.S * o.s; g.shadowOffsetY = 10 * f.S * o.s; g.fillStyle = '#262626'; g.beginPath(); g.roundRect(1, 1, BW - 2, h - 2, 28); g.fill(); g.restore(); }
    const e = 34, m = sm(p, .6, 1);
    for (const [n, a, H] of [['smallFace', 1, BH], ['bigFace', 1 - p, DH]]) { const c = f.L[n].c, u = c.width / BW, part = (y, h0, to, h1) => g.drawImage(c, 0, y * u, c.width, h0 * u, 0, to, BW, h1); g.globalAlpha = a; part(0, e, 0, e + .3); part(e, mix(H - e, h - e, m) - e, e, h - 2 * e + .3); part(H - e, e, h - e, e); if (m > .01) { g.save(); g.beginPath(); g.roundRect(0, 0, BW, h, 28); g.clip(); g.globalAlpha = a * m; part(h - e, e, h - e, e); g.restore(); } }
    g.globalAlpha = 1; }, o.h); }
  /* the definition stays whole: every line goes from its place on the deck card to its place on the small one */
  text(p) { const o = this.card0(p); this.on(o, g => { for (let i = 0; i < LINES; i++) { const s = mix(1, 28 / 30, p); g.save(); g.translate(mix(32, END.x, p), mix(99 + 35 * i, END.y + END.step * i, p)); g.scale(s, s); this.img('line' + i, 1, -32, 0); g.restore(); } }, o.h); }
  label(p, a = sm(p, .42, .92)) { const o = this.card0(p); this.on(o, () => this.img('label', a), o.h); }
  small(i, o = {}, a = 1, shade = 1, light = 0) { const [x, y, l] = R[i], q = { x: x + (o.x || 0), y: y + (o.y || 0), l: l + (o.l || 0), s: SM * (o.s || 1) }; this.face(q, light, shade); this.on(q, () => this.img('copy' + i, a)); }
  rest(fn) { for (let i = 1; i < N; i++) { const o = fn(i); this.small(i, o); } }
  page(p) { this.img('veil', sm(p, .4, .95)); }
  top(p) { const w = 1 - Math.max(0, 1 - p) ** 1.29; this.img('keysPage', sm(p, .42, .95)); this.img('word', 1, 22 * (1 - w), 86.1 * (1 - w)); this.img('speaker', sm(w, .55, 1), 22 * (1 - w), 86.1 * (1 - w)); }
  finger(t) { const g = this.g; for (const [at, x, y] of [[T.tap, 190, 430], [T.close, 42, 74]]) { const d = t - at + .12; if (d < -.1 || d > .34) continue; const a = d < .12 ? sm(d, -.1, .02) : 1 - sm(d, .12, .32); g.globalAlpha = a; g.fillStyle = 'rgba(255,255,255,.3)'; g.strokeStyle = 'rgba(255,255,255,.35)'; g.beginPath(); g.arc(x, y, 22 * (1.25 - .25 * a), 0, 7); g.fill(); g.stroke(); g.globalAlpha = 1; } }
}
/* what most ideas share: only the other cards differ */
const usual = others => (f, p) => { f.back(p); f.deck(p); f.first(p); f.label(p); f.text(p); others(f, p); f.page(p); f.top(p); };

const CON = {
  today: { name: 'Today', line: 'The definition fades out and comes back. The other cards fade in.', cost: 'The card is almost empty for a moment.', draw(f, p) {
    const a = sm(p, .42, .92), z = 1 - sm(p, 0, .42); f.back(p); f.deck(p, 1 - sm(p, .7, .85)); f.first(p);
    if (z > .002) f.group(z, () => { const o = f.card0(p); f.on(o, g => { const s = mix(1, 28 / 30, p); for (let i = 0; i < LINES; i++) { g.save(); g.translate(mix(32, 24, p), mix(99, 29, p) + 35 * i * s); g.scale(s, s); f.img('line' + i, 1, -32, 0); g.restore(); } }, o.h); }, 3 * (1 - z));
    f.group(a, () => { const o = f.card0(p); f.on(o, () => f.img('copy0'), o.h); }, p === 1 ? 0 : 3 * (1 - a));
    f.group(a, () => f.rest(i => ({ y: Math.min(108, 24 + 28 * i) * (1 - a) }))); f.page(p); f.top(p); } },
  stay: { name: 'Text stays', line: 'As today, but the definition stays on the card.', cost: 'The other cards still fade in from nothing.', draw: usual((f, p) => { const a = sm(p, .42, .92); f.group(a, () => f.rest(i => ({ y: Math.min(108, 24 + 28 * i) * (1 - a) }))); }) },
  cover: { name: 'Uncovers', time: [.36, 6, .32, 6], line: 'The other cards already lie there. Your card gets smaller and uncovers them. Only one thing moves.', cost: 'Below the deck card, the last cards still fade in.', draw(f, p) {
    f.back(p); f.deck(p); f.group(sm(p, .04, .34), () => { f.face({ x: R[0][0], y: R[0][1], l: R[0][2], s: SM }); f.rest(() => ({})); }); f.page(p); f.lid(p); f.label(p); f.text(p); f.top(p); } },
  camera: { name: 'Steps back', time: [.38, 6, .32, 6], line: 'As if you step back: the whole page is one picture that gets smaller, with your card in it.', cost: 'The other cards show through your card for a moment.', draw: usual((f, p) => { const o = f.card0(p), z = o.s / SM, r = (o.l - R[0][2]) * RAD; f.group(sm(p, .12, .5), () => f.rest(i => { const dx = R[i][0] - R[0][0], dy = R[i][1] - R[0][1]; return { x: o.x + z * (dx * Math.cos(r) - dy * Math.sin(r)) - R[i][0], y: o.y + z * (dx * Math.sin(r) + dy * Math.cos(r)) - R[i][1], l: r / RAD, s: z }; })); }) },
  apart: { name: 'Slides apart', time: [.4, 6, .34, 6], line: 'Your card is a stack. The section cards slide out from under it, one below the other.', cost: 'More cards move at once than in Uncovers.', draw(f, p) {
    const o = f.card0(p), D = R[N - 1][1] - R[0][1]; f.back(p); f.deck(p); f.first(p);
    for (let i = 1; i < N; i++) { const d = R[i][1] - R[0][1], q = (1 - Math.exp(-D * p / d * .9)) / (1 - Math.exp(-D / d * .9)), c = { x: o.x + (R[i][0] - R[0][0]) * q, y: o.y + d * q, l: o.l + (R[i][2] - R[0][2]) * q, s: o.s }; f.face(c, 1 - p, sm(q, 0, .5)); f.on(c, () => f.img('copy' + i, sm(p, .3, .72))); }
    f.page(p); f.lid(p); f.label(p); f.text(p); f.top(p); } },
  up: { name: 'Comes up', time: [.38, 6, .32, 6], line: 'The other cards come up from below as one block, solid, without a fade.', cost: 'A long way for a short moment.', draw: usual((f, p) => f.rest(() => ({ y: 470 * (1 - p) }))) },
  sides: { name: 'From both sides', time: [.38, 6, .32, 6], line: 'Cards that lie left come from the left, cards that lie right come from the right, as when you shuffle.', cost: 'Two directions at once, so it is busier.', draw: usual((f, p) => f.rest(i => { const d = i % 2 ? 1 : -1; return { x: d * 310 * (1 - p), l: d * 6 * (1 - p) }; })) },
  dealt: { name: 'Dealt', even: [.62, .4], line: 'The cards are dealt onto the page, one after the other.', cost: 'The longest one. You may get tired of it.', draw: usual((f, p) => f.rest(i => { const q = win(p, .1 * (i - 1), .7 + .1 * (i - 1)); return { x: 150 * (1 - q), y: 560 * (1 - q), l: 16 * (1 - q) }; })) },
  laid: { name: 'Laid down', even: [.5, .34], line: 'The other cards are put down on the page, one on top of the other.', cost: 'Large cards cross the screen for a moment.', draw: usual((f, p) => { for (let i = 1; i < N; i++) { const q = win(p, .12 * (i - 1), .64 + .12 * (i - 1)), s = mix(1.24, 1, q); f.group(sm(q, 0, .4), () => f.small(i, { s, y: BH * SM * (s - 1) / 2 + 40 * (1 - q), l: -R[i][2] * (1 - q) })); } }) },
  fog: { name: 'Out of the fog', time: [.42, 5, .34, 5], line: 'The other cards lie still and come out of your app\'s fog. Nothing but your card travels.', cost: 'Soft, so it can feel slower.', draw: usual((f, p) => { const a = sm(p, .1, .8); f.group(a, () => f.rest(() => ({})), p === 1 ? 0 : 16 * (1 - sm(p, .1, .98))); }) }
};

/* a clock with the same handles as a video, so the page has one player */
class Clip {
  constructor() { this.now = 0; this.duration = T.end; this.playbackRate = 1; this.paused = true; this.seeking = false; this.readyState = 4; }
  get currentTime() { this.tick(); return this.now; } set currentTime(t) { this.now = t; this.last = performance.now(); this.onseeked?.(); }
  get ended() { return this.now >= this.duration; }
  tick() { const n = performance.now(); if (!this.paused) this.now = Math.min(this.duration, this.now + (n - this.last) / 1000 * this.playbackRate); this.last = n; }
  play() { this.tick(); this.paused = false; return Promise.resolve(); } pause() { this.tick(); this.paused = true; }
}
/* the tab: all ideas small and one large */
let PHONES = [], SHOWN = PICK;
async function showIdeas(view) {
  const fresh = [], put = (host, id, k) => { const f = new Phone(host, id); f.c.style.cssText = `width:100%;height:100%;border-radius:${44 * k}px`; fresh.push([f, k]); return f; };
  const words = id => { const w = document.createElement('div'); w.innerHTML = `<p>${CON[id].line}</p><p class="cost">${CON[id].cost}</p>${id === PICK ? '<p class="mine">My pick</p>' : ''}`; return w; };
  const o = { ids: Object.keys(CON), pick: SHOWN, name: id => CON[id].name, line: id => CON[id].line, words, put, choose: id => { SHOWN = id; showIdeas(view); } };
  const box = document.createElement('div'); box.className = 'ideas';
  await (loadIdeas.once ??= loadIdeas());
  if (window.clearArea) { view.replaceChildren(box); clearArea.show(box, o); }
  else {
    const big = document.createElement('div'), all = document.createElement('div'), say = document.createElement('div'), h = document.createElement('h2'); big.className = 'one ph'; all.className = 'all'; say.className = 'say'; h.textContent = o.name(SHOWN); say.append(h, words(SHOWN));
    box.append(say, big, all); view.replaceChildren(box);
    for (const id of o.ids) { const b = document.createElement('button'), p = document.createElement('span'), n = document.createElement('span'); p.className = 'ph'; n.textContent = o.name(id); b.setAttribute('aria-pressed', id === SHOWN); b.append(p, n); b.onclick = () => o.choose(id); all.append(b); put(p, id, p.clientWidth / 375 || .2); }
    put(big, SHOWN, big.clientWidth / 375 || .5);
  }
  await Promise.all(fresh.map(([f, k]) => f.size(k))); PHONES = fresh.map(x => x[0]);
  return PHONES;
}
