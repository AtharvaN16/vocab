const FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif', grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; }, white = a => `rgba(255,255,255,${a})`;
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); return [c, c.getContext('2d')]; };
const [, ruler] = leaf(1, 1), measure = (s, font, ls = 0) => { ruler.font = `${font} ${FONT}`; ruler.letterSpacing = ls + 'px'; return ruler.measureText(s).width; };
function text(g, s, x, y, font, color, a = 1, ls = 0, align = 'left') { if (a < .004) return; g.font = `${font} ${FONT}`; g.letterSpacing = ls + 'px'; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = color; const A = g.globalAlpha; g.globalAlpha = A * a; g.fillText(s, x, y); g.globalAlpha = A; }
const round = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); };
const IM = {}, loadAll = () => Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); IM[k] = i; })).then(() => { const i = IM['d-plus'], [c, g] = leaf(i.width, i.height); g.drawImage(i, 0, 0); g.globalCompositeOperation = 'source-in'; g.fillStyle = grey(.06); g.fillRect(0, 0, c.width, c.height); IM['d-plus'] = c; });
const pic = (g, n, x, y, w, h, a = 1) => { if (a < .004 || !IM[n]) return; const A = g.globalAlpha; g.globalAlpha = A * a; g.drawImage(IM[n], x, y, w, h); g.globalAlpha = A; };

/* the greys of the app */
const INK = grey(.88), INK2 = grey(.74), INK3 = grey(.56), G = { deck: .06, page: .098, card: .13, plate: .149, key: .18, tile: .2 };
const OW = 327, OH = 470, SMALL = 244 / 327, DECK = { x: 24, y: 174, w: 327, h: 457.8, word: [56, 244.2] };

/* the shadow under every card of the page: black .35, 20 soft, 10 down */
let CAST; const cast = () => { if (CAST) return CAST; const m = 64, far = 3000, [c, g] = leaf(OW + 2 * m, OH + 2 * m); g.fillStyle = '#000'; g.shadowOffsetX = far; g.shadowOffsetY = 10; g.shadowBlur = 40; g.shadowColor = 'rgba(0,0,0,.35)'; round(g, m - far, m, OW, OH, 28); g.fill(); return CAST = { c, m }; };

/* the light: one soft grey spot behind the word, white over the page grey, with fine noise so that no rings show */
function lamp(x, y, rx, ry, peak) {
  const w = 375, h = 812, [cv, g] = leaf(w, h), im = g.createImageData(w, h), d = im.data;
  for (let j = 0; j < h; j++) for (let i = 0; i < w; i++) { const u = (i - x) / rx, v = (j - y) / ry, r = Math.min(1, Math.hypot(u, v)), a = peak * (.5 + .5 * Math.cos(Math.PI * r)) ** 1.35, k = (j * w + i) * 4; d[k] = d[k + 1] = d[k + 2] = 255; d[k + 3] = Math.max(0, a * 255 + (a > .002 ? Math.random() - .5 : 0) * 1.6); }
  g.putImageData(im, 0, 0); return cv;
}
