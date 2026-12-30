/* The cards are painted once as pictures, sharp and in a few steps of blur. A frame only places and blends these pictures, so nothing can snap when a blur ends. */
const INKCSS = `.ink { --tile: #333; --ink: #e0e0e0; --ink2: #bdbdbd; --ink3: #8f8f8f; color: var(--ink2); font-family: -apple-system, BlinkMacSystemFont, "SF Pro Text", system-ui, sans-serif; -webkit-font-smoothing: antialiased; } .ink * { box-sizing: border-box; } .part { width: 291px; } .part.nm { font-size: 17px; font-weight: 600; letter-spacing: -.2px; line-height: 22px; color: var(--ink); }
.def { width: 256px; font-size: 28px; font-weight: 600; letter-spacing: -.3px; line-height: 36px; text-wrap: pretty; } .org { width: 279px; font-size: 22px; font-weight: 600; letter-spacing: -.3px; line-height: 32px; text-wrap: pretty; }
.say { font-size: 18px; font-weight: 500; letter-spacing: -.3px; line-height: 22px; color: var(--ink3); max-width: 262px; } .say.i { font-style: italic; } .say.i + .say.i { margin-top: 18px; } .say b { font-weight: inherit; color: var(--ink); }
.root { display: inline-flex; align-items: center; gap: 5px; height: 26px; margin: -3px 0; padding: 0 8px 0 3px; border-radius: 13px; background: var(--tile); color: var(--ink); white-space: nowrap; font-size: 19px; vertical-align: baseline; } .root b { font-weight: inherit; line-height: 26px; } .root svg { width: 20px; height: 20px; border-radius: 50%; box-shadow: 0 0 0 1.3px #fff; transform: scale(.9); }
.chips { display: flex; flex-wrap: wrap; gap: 8px; width: 291px; } .chip { position: relative; height: 40px; border-radius: 13px; font-size: 15px; font-weight: 600; line-height: 40px; white-space: nowrap; padding: 0 12px; background: var(--tile); color: var(--ink); } .chip.new { padding-left: 31px; color: var(--ink3); } .chip svg { position: absolute; left: 6px; top: 8px; width: 24px; height: 24px; }`;
const PAD = 6, ROOM = 56, SOFT = [0, 1, 2, 4, 8, 16], FSOFT = [0, 2, 4, 8], PAGE = '#191919', leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
let PARTS = [];
async function readParts() {
  document.head.append(el('', '', INKCSS, 'style')); const box = el('ink', 'position:absolute;left:-9999px;top:0;visibility:hidden'); document.body.append(box);
  const part = async (html, cls = '') => { if (!html) return null; const e = el('part ' + cls, '', html); box.append(e); const h = e.offsetHeight, W = 291 + 2 * PAD, H = h + 2 * PAD, svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${W}" height="${H}"><foreignObject width="${W}" height="${H}"><div xmlns="http://www.w3.org/1999/xhtml" class="ink" style="padding:${PAD}px"><style>${INKCSS}</style>${new XMLSerializer().serializeToString(e)}</div></foreignObject></svg>`, i = new Image(); i.src = 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg); await i.decode(); return { i, W, H, h }; };
  PARTS = await Promise.all(LIST.map(async ([title, top, foot], n) => ({ title, top: await part(top), foot: await part(foot), nm: await part(title, 'nm'), head: title ? 49 : 23, last: n === LIST.length - 1 }))); box.remove();
}
/* one set of pictures for one size on the screen */
function pictures(S) {
  const flat = p => { if (!p) return null; const [c, g] = leaf(p.W * S, p.H * S); g.drawImage(p.i, 0, 0, p.W * S, p.H * S); return { c, W: p.W, H: p.H }; }, blur = (pic, r) => { if (!r) return pic; const m = 3 * r, [c, g] = leaf((pic.W + 2 * m) * S, (pic.H + 2 * m) * S); g.filter = `blur(${r * S}px)`; g.drawImage(pic.c, m * S, m * S); return { c, W: pic.W + 2 * m, H: pic.H + 2 * m, m }; };
  const shadow = (y, r) => { const [c, g] = leaf((OW + 2 * ROOM) * S, (OH + 2 * ROOM) * S); g.scale(S, S); g.fillStyle = '#000'; const far = 2000; g.shadowOffsetX = far * S; for (const [dy, b, a] of [[1, 2, .35], [y, r, .5]]) { g.shadowColor = `rgba(0,0,0,${a})`; g.shadowBlur = b * S; g.shadowOffsetY = dy * S; g.beginPath(); g.roundRect(ROOM - far, ROOM, OW, OH, 28); g.fill(); } return c; };
  const set = { S, low: shadow(8, 27), high: shadow(14, 40), cards: [] };
  set.cards = PARTS.map(p => { const card = { ...p, top: flat(p.top), nm: flat(p.nm), foot: null, feet: null, soft: [null] }; if (p.foot) { const f = flat(p.foot); card.feet = FSOFT.map(r => blur(f, r)); } const [c, g] = leaf((SW + 2 * ROOM) * S, (SH + 2 * ROOM) * S); g.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); sharp(g, set, card, { ...REST, w: SW, h: SH }, 1, 1); SOFT.slice(1).forEach(r => { const [d, q] = leaf(c.width, c.height); q.filter = `blur(${r * S}px)`; q.drawImage(c, 0, 0); card.soft.push(d); }); return card; }); return set;
}
const put = (g, p, x, y, k) => g.drawImage(p.c, x - ((p.m ?? 0) + PAD) * k, y - ((p.m ?? 0) + PAD) * k, p.W * k, p.H * k);
/* a card with sharp edges, drawn from its own top left corner */
function sharp(g, set, c, P, plate, text) {
  const A = g.globalAlpha, o = cl(P.o), pg = cl(P.pg), k0 = P.w / OW, kh = P.h / OH, k = mix(k0, 32 / 28, pg), left = mix(24 * k0, 44, pg), top = mix(mix(c.head, c.title ? 64 : 28, o), c.title ? 262 : 226, pg);
  if (plate > .004) { const cast = (s, a) => { if (a > .004) { g.globalAlpha = A * a; g.drawImage(s, -ROOM * k0, -ROOM * kh, P.w + 2 * ROOM * k0, P.h + 2 * ROOM * kh); } }; cast(set.low, plate * (1 - o)); cast(set.high, plate * o); g.globalAlpha = A * plate; g.fillStyle = grey(mix(38, 25, pg)); g.beginPath(); g.roundRect(0, 0, P.w, P.h, mix(mix(22, 28, o), 0, pg)); g.fill(); }
  if (text > .004) {
    g.globalAlpha = A * text; put(g, c.top, left, top, k); if (c.nm) put(g, c.nm, left, mix(mix(16, 26, o), 222, pg), k);
    const f = c.last ? 1 : sm(win(o, .4, .96)); if (c.feet && f > .004) { const y = P.h - mix(mix(20, 30, o), 84, pg) - (c.feet[0].H - 2 * PAD) * k, b = c.last ? 0 : 8 * (1 - f), i = Math.min(FSOFT.length - 2, FSOFT.findLastIndex(r => r <= b)), u = (b - FSOFT[i]) / (FSOFT[i + 1] - FSOFT[i]); g.globalAlpha = A * text * f * (1 - u); put(g, c.feet[i], left, y, k); if (u > .004) { g.globalAlpha = A * text * f * u; put(g, c.feet[i + 1], left, y, k); } }
  } g.globalAlpha = A;
}
class Easel {
  constructor(host, big) { this.big = big; this.cv = el('a', '', '', 'canvas'); host.append(this.cv); this.g = this.cv.getContext('2d', { alpha: false }); this.from = big ? 0 : 196; this.H = big ? 812 : 610; [this.sc, this.q] = leaf(1, 1); }
  size(css, set) { this.set = set; const S = this.S = set.S, w = Math.round(375 * S), h = Math.round(this.H * S); [this.cv, this.sc].forEach(c => { c.width = w; c.height = h; }); this.cv.style.width = 375 * css + 'px'; this.cv.style.height = this.H * css + 'px'; this.g.imageSmoothingQuality = this.q.imageSmoothingQuality = 'high'; }
  base(g) { g.setTransform(this.S, 0, 0, this.S, 0, -this.from * this.S); }
  clean() { const g = this.g; this.base(g); g.globalAlpha = 1; g.fillStyle = PAGE; g.fillRect(0, 0, 375, 812); }
  card(n, P, { line, plate = 1, text = P.tx, alpha = P.a }) {
    if (alpha < .004 || P.y - P.h / 2 > 870 || P.y + P.h / 2 < 60 || P.x + P.w / 2 < -40 || P.x - P.w / 2 > 415) return; const c = this.set.cards[n], apart = alpha < .996 || line !== undefined || P.sh > .004, g = apart ? this.q : this.g;
    if (apart) { g.setTransform(1, 0, 0, 1, 0, 0); g.clearRect(0, 0, this.sc.width, this.sc.height); } this.base(g); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); const z = 1 - .025 * P.pr; g.scale(z, z); g.translate(-P.w / 2, -P.h / 2);
    const b = Math.min(P.bl, 16), i = Math.min(SOFT.length - 2, SOFT.findLastIndex(r => r <= Math.max(0, b))), u = b > .01 ? (b - SOFT[i]) / (SOFT[i + 1] - SOFT[i]) : 0, k = P.w / SW, veil = (j, a) => { g.globalAlpha = a; g.drawImage(c.soft[j], -ROOM * k, -ROOM * k, (SW + 2 * ROOM) * k, (SH + 2 * ROOM) * k); g.globalAlpha = 1; };
    if (i) veil(i, 1); else sharp(g, this.set, c, P, plate, text); if (u > .004) veil(i + 1, u);
    if (line !== undefined) { const m = g.createLinearGradient(0, line - 26, 0, line); m.addColorStop(0, '#000'); m.addColorStop(1, 'transparent'); g.globalCompositeOperation = 'destination-in'; g.fillStyle = m; g.fillRect(-200, -200, P.w + 400, P.h + 400); g.globalCompositeOperation = 'source-over'; }
    if (P.sh > .004) { this.base(g); g.globalCompositeOperation = 'source-atop'; g.globalAlpha = P.sh; g.fillStyle = PAGE; g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; }
    if (apart) { const G = this.g; G.setTransform(1, 0, 0, 1, 0, 0); G.globalAlpha = alpha; G.drawImage(this.sc, 0, 0); G.globalAlpha = 1; }
  }
  /* the soft edges under the word and at the foot, and the finger */
  edges(foot, fx, fy, fo) {
    const g = this.g; this.base(g); const fade = (y0, y1, solid) => { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(25,25,25,${1 - sm(j / 10)})`); g.fillStyle = m; g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); }; g.fillStyle = PAGE; g.fillRect(0, 0, 375, 163.5); fade(163, 214); if (foot > .004) { g.globalAlpha = foot; fade(812, 722); g.globalAlpha = 1; }
    if (fo > .004) { g.fillStyle = `rgba(255,255,255,${.3 * fo})`; g.beginPath(); g.arc(fx, fy, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
