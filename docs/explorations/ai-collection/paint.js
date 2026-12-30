const FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif', grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; }, white = a => `rgba(255,255,255,${a})`;
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
const [, ruler] = leaf(1, 1), measure = (s, font, ls = 0) => { ruler.font = `${font} ${FONT}`; ruler.letterSpacing = ls + 'px'; return ruler.measureText(s).width; };
function text(g, s, x, y, font, color, a = 1, ls = 0, align = 'left') { if (a < .004) return; g.font = `${font} ${FONT}`; g.letterSpacing = ls + 'px'; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = color; const A = g.globalAlpha; g.globalAlpha = A * a; g.fillText(s, x, y); g.globalAlpha = A; }
const round = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); };
const disc = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
const IM = {}, loadAll = () => Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); IM[k] = i; }));
const pic = (g, n, x, y, w, h, a = 1) => { if (a < .004) return; const A = g.globalAlpha; g.globalAlpha = A * a; g.drawImage(IM[n], x, y, w, h); g.globalAlpha = A; };
const glyph = (g, n, x, y, a = 1) => pic(g, n, x - 18, y - 18, 36, 36, a);

/* the app's card pictures at the size they have on the glass */
const CARDS = new Map(), card = (i, px) => { const k = i + ':' + px; let c = CARDS.get(k); if (!c) { const [cv, g] = leaf(px, px * CH / CW); g.drawImage(IM['w-' + i], 0, 0, cv.width, cv.height); CARDS.set(k, c = cv); } return c; };
let SHADOW, GLOW;
/* the shadow of a card 186 wide, and the light that comes out behind it */
function soft(m, layers, s = 1.5) { const w = 186, h = w * CH / CW, far = 4000, [cv, g] = leaf((w + 2 * m) * s, (h + 2 * m) * s); g.scale(s, s); g.fillStyle = '#000'; g.shadowOffsetX = far * s; for (const [y, b, c, grow] of layers) { g.shadowColor = c; g.shadowBlur = b * s; g.shadowOffsetY = y * s; round(g, m - far - grow, m - grow, w + 2 * grow, h + 2 * grow, 16 + grow); g.fill(); } return { cv, m }; }
const shadow = () => SHADOW ??= soft(44, [[1, 2, 'rgba(0,0,0,.35)', 0], [8, 26, 'rgba(0,0,0,.5)', 0]]), glow = () => GLOW ??= soft(120, [[0, 100, 'rgba(134,119,180,.62)', 14], [0, 46, 'rgba(168,154,204,.6)', 4], [0, 12, 'rgba(224,219,240,.42)', 0]], .5);

/* the lilac of the app, spread over a whole page: soft spots of light, each with the falloff of the AI band */
const TONE = { low: [134, 119, 180], mid: [168, 154, 204], hi: [224, 219, 240] }, PAGE = 15.3;
function light(spots) {
  const w = 188, h = 406, [cv, g] = leaf(w, h), im = g.createImageData(w, h), d = im.data;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) { let r = PAGE, G = PAGE, b = PAGE; for (const [cx, cy, rx, ry, a, n] of spots) { const u = (x * 2 - cx) / rx, v = (y * 2 - cy) / ry, i = a * Math.exp(-1.6 * (u * u + v * v)), c = TONE[n]; r += (c[0] - r) * i; G += (c[1] - G) * i; b += (c[2] - b) * i; } const k = (y * w + x) * 4, e = Math.random() - .5; d[k] = r + e; d[k + 1] = G + e; d[k + 2] = b + e; d[k + 3] = 255; }
  g.putImageData(im, 0, 0); return cv;
}
let GRAIN; const grain = () => { if (GRAIN) return GRAIN; const [cv, g] = leaf(256, 256), im = g.createImageData(256, 256); for (let k = 0; k < im.data.length; k += 4) { const v = Math.random() < .5 ? 0 : 255; im.data[k] = im.data[k + 1] = im.data[k + 2] = v; im.data[k + 3] = 9 * Math.random(); } g.putImageData(im, 0, 0); return GRAIN = cv; };

/* the Collections page, from the app's own pictures */
const TILE = { x: 24, y: 330.4, w: 327, h: 190.4 }, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2], [5, -2, 4, -6]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1], [0, 2, -1, 4]];
function stack(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE.h, 28); g.fill(); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(24 + 86.1 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
/* the tile pushes its neighbours away when it grows: R is where its edges are now */
function collections(g, R = TILE) {
  g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); const low = R.y + R.h + 10; stack(g, 'all', R.y - 10 - TILE.h, 0); if (low < 812) stack(g, 'fav', low, 1); if (low + 200.4 < 812) stack(g, 'c0', low + 200.4, 2);
  g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 100); disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); text(g, 'Collections', 187.5, 82.5, '700 24px', grey(.88), 1, -.4, 'center');
}
