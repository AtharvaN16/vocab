/* The cards, the word and the keys are pictures of the real app. A frame only places, masks and blends them. */
const cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, sm = x => x * x * (3 - 2 * x), smooth = (x, a, b) => sm(cl((x - a) / (b - a)));
const SMALL = 244 / 327, OW = 327, OH = 471, N = 6, ROOM = 64, PAGE = 'rgb(26,26,26)', CARD = 'rgb(38,38,38)', CROP = 40, CROPH = 430;
const REST = [[146, 398.7, -3], [229, 546.8, 2.5], [146, 650.8, -2.5], [229, 772.8, 3], [146, 980.6, -3.5], [229, 1116.8, 2.5]].map(([x, y, l]) => ({ x, y, l })), REACH = 558.5, HALF = OH * SMALL / 2, TOP = REST[0].y - HALF, STEPS = REST.map((r, i) => i < N - 1 ? REST[i + 1].y - r.y : 999);
const LINE = 191, CALM = 10;
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
let ART = {};
async function readArt() { ART = Object.fromEntries(await Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); return [k, i]; }))); const [c, g] = leaf(423, 63); [[24, 80.3, 1.19], [104.3, 60, 1.57]].forEach(([x, w, k]) => { g.filter = `brightness(${k})`; g.drawImage(ART.top, x * 3, 516, w * 3, 63, (x - 24) * 3, 0, w * 3, 63); }); ART.lit = c; }
function pictures(S) {
  const W = (OW + 2 * ROOM) * S, H = (OH + 2 * ROOM) * S, body = g => { g.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); g.beginPath(); g.roundRect(0, 0, OW, OH, 28); };
  const [cast, c] = leaf(W, H); c.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); c.shadowOffsetX = 3000 * S; c.shadowOffsetY = 10 * S; c.shadowBlur = 40 * S; c.shadowColor = 'rgba(0,0,0,.35)'; c.beginPath(); c.roundRect(-3000, 0, OW, OH, 28); c.fill();
  const [flat, f] = leaf(W, H); f.drawImage(cast, 0, 0); body(f); f.fillStyle = CARD; f.fill();
  const inner = n => { const [d, q] = leaf(W, H); body(q); q.fillStyle = CARD; q.fill(); q.clip(); q.drawImage(ART[`c${n}0`], 0, 0, OW, OH); return d; };
  const soften = (base, b) => { const [d, q] = leaf(W, H); q.filter = `blur(${b * S / SMALL}px)`; q.drawImage(base, 0, 0); return d; };
  return { flat, cards: REST.map((_, n) => { const text = inner(n), [face, q] = leaf(W, H); q.drawImage(cast, 0, 0); q.drawImage(text, 0, 0); return { text, face, near: soften(face, 2.5), far: soften(face, 7) }; }) };
}
class Easel {
  constructor(host, c, big) { this.big = big; this.c = c; this.cv = document.createElement('canvas'); host.append(this.cv); this.g = this.cv.getContext('2d', { alpha: false }); this.from = big ? 0 : CROP; this.H = big ? 812 : CROPH; this.a = leaf(1, 1); this.b = leaf(1, 1); }
  size(css, S, set) { this.S = S; this.set = set; const w = Math.round(375 * S), h = Math.round(this.H * S); [this.cv, this.a[0], this.b[0]].forEach(c => { c.width = w; c.height = h; }); this.cv.style.width = 375 * css + 'px'; this.cv.style.height = this.H * css + 'px'; [this.g, this.a[1], this.b[1]].forEach(g => g.imageSmoothingQuality = 'high'); }
  base(g) { g.setTransform(this.S, 0, 0, this.S, 0, -this.from * this.S); }
  wipe(g) { g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; g.clearRect(0, 0, this.cv.width, this.cv.height); }
  lay(g, c, a = 1) { g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = a; g.drawImage(c, 0, 0); g.globalAlpha = 1; }
  /* one picture of a card at a place */
  stamp(g, pic, P, a = 1) { if (a < .004 || P.y + 260 * P.k < this.from || P.y - 260 * P.k > this.from + this.H) return; this.base(g); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); g.scale(P.k, P.k); g.globalAlpha = a; g.drawImage(pic, -OW / 2 - ROOM, -OH / 2 - ROOM, OW + 2 * ROOM, OH + 2 * ROOM); g.globalAlpha = 1; }
  /* paint from y0 (full) to y1 (nothing); curve 1 is the app's, 1.6 is the long eased one */
  ramp(g, y0, y1, color, curve = 1, peak = 1) { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 20; j++) { const t = j / 20; m.addColorStop(t, `rgba(${color},${peak * sm(1 - t) ** curve})`); } return m; }
  veil(y0, y1, curve, peak = 1) { const g = this.g, up = y1 > y0; this.base(g); if (up) { g.fillStyle = `rgba(26,26,26,${peak})`; g.fillRect(0, 0, 375, y0 + .5); } g.fillStyle = this.ramp(g, y0, y1, '26,26,26', curve, peak); g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); }
  /* keep only the part above (keep = 1) or below (keep = 0) a soft line */
  cut(g, y0, y1, above) { this.base(g); g.globalCompositeOperation = above ? 'destination-in' : 'destination-out'; const m = this.ramp(g, y0, y1, '0,0,0'); g.fillStyle = m; g.fillRect(-10, -10, 400, 900); g.globalCompositeOperation = 'source-over'; }
  /* a piece of the real header: x, y, w, h in points, moved and scaled about its left middle */
  piece(x, y, w, h, a = 1, tx = x, ty = y + h / 2, k = 1) { if (a < .004) return; const g = this.g; this.base(g); g.globalCompositeOperation = 'lighten'; g.globalAlpha = a; g.drawImage(ART.top, x * 3, y * 3, w * 3, h * 3, tx, ty - h * k / 2, w * k, h * k); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; }
  keys() { this.piece(0, 44, 375, 66); if (this.big) { const g = this.g; this.base(g); g.globalCompositeOperation = 'lighten'; g.drawImage(ART.status, 0, 0, 375, 44); g.globalCompositeOperation = 'source-over'; } }
  /* the app's fog while the voice plays: 70 % toward the page and an 8 pt blur, under the word */
  fog(f, s) { if (f < .004) return; const g = this.g, [c, q] = this.b, w = Math.ceil(c.width / 6), h = Math.ceil(c.height / 6); const key = [this.c, this.S, s].join(); if (key !== this.foggy) { this.foggy = key; q.setTransform(1, 0, 0, 1, 0, 0); q.globalCompositeOperation = 'source-over'; q.globalAlpha = 1; q.filter = `blur(${8 * this.S / 6}px)`; q.drawImage(this.cv, 0, 0, w, h); q.filter = 'none'; } g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = f; g.drawImage(c, 0, 0, w, h, 0, 0, w * 6, h * 6); g.globalAlpha = .7 * f; g.fillStyle = PAGE; g.fillRect(0, 0, c.width, c.height); g.globalAlpha = 1; }
  /* SANGG and -win write in one after the other, then the light runs over them while the voice plays */
  line(say, a = 1, up = 0) {
    if (!say) return; const g = this.g; [[24, 80.3], [104.3, 60]].forEach(([x, w], i) => { const [o, b, dy] = say.part(i); if (o * a < .004) return; if (b > .1 && this.big) g.filter = `blur(${b * this.S}px)`; this.piece(x, 172, w, 21, o * a, x, 182.5 + dy - up); g.filter = 'none'; });
    if (say.lit === null || a < .5) return; const [c, q] = this.a, x = 34 - 60 + 170 * say.lit; this.wipe(q); this.base(q); q.drawImage(ART.lit, 24, 172 - up, 141, 21);
    q.globalCompositeOperation = 'destination-in'; const m = q.createLinearGradient(x, 0, x + 60, 0); for (let j = 0; j <= 16; j++) m.addColorStop(j / 16, `rgba(0,0,0,${.85 * sm(1 - Math.abs(j / 8 - 1))})`); q.fillStyle = m; q.fillRect(-10, -10, 400, 900); g.globalCompositeOperation = 'lighten'; this.lay(g, c); g.globalCompositeOperation = 'source-over';
  }
  word(say, s) { this.fog(say ? say.fog : 0, s); this.piece(24, 118, 250, 51); this.line(say); }
  draw(s, say, finger) {
    const g = this.g; this.base(g); g.globalAlpha = 1; g.fillStyle = PAGE; g.fillRect(0, 0, 375, 812); CON[this.c].draw(this, s, say);
    this.veil(812, 722, 1); if (finger && this.big) { this.base(g); g.fillStyle = `rgba(255,255,255,${.3 * finger[1]})`; g.beginPath(); g.arc(finger[2] ?? 300, finger[0], 23 * mix(1.25, 1, finger[1]), 0, 7); g.fill(); }
  }
}
const homes = s => REST.map((r, n) => ({ n, x: r.x, y: r.y - s, l: r.l, k: SMALL }));
/* cards that stop at the word: how far card n has gone past its stop, in parts of its own step */
const held = s => homes(s).map(P => { const past = Math.max(0, REST[0].y - P.y); return { ...P, past, over: past / STEPS[P.n], y: Math.max(P.y, REST[0].y) }; });
