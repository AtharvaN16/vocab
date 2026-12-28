/* ---- six ways to draw the picture on a coloured card. Same section, same colours, same slow clock ---- */
const STYLES = { mosaic: 'Mosaic', paper: 'Cut paper', mark: 'Big mark', tiles: 'Tiles', letters: 'Letters', soft: 'Soft light' }, CENTRED = { mosaic: 1, paper: 1, soft: 1 };
const SHAPES = { def: new Path2D(burst), ant: [new Path2D('M22.5 9A15 15 0 0 0 22.5 39Z'), new Path2D('M25.5 9A15 15 0 0 1 25.5 39Z')], ori: new Path2D('M0 7.875l9.5-15.75h-19z'), zig: new Path2D('M-200 0' + Array.from({ length: 50 }, (_, i) => `l8 ${i % 2 ? 8 : -8}`).join('')) };
const value = (kind, seed, x, y, half, t) => FIELD[kind](x, y, t, half, seed) * (1 - .8 * sm(win((y + half) / (2 * half), .6, 1.04)));
const spare = document.createElement('canvas'), noise = (() => { const n = document.createElement('canvas'); n.width = n.height = 128; const c = n.getContext('2d'), d = c.createImageData(128, 128); for (let i = 0; i < d.data.length; i += 4) { const v = hash(i, i * .37) * 255; d.data[i] = d.data[i + 1] = d.data[i + 2] = v; d.data[i + 3] = 255; } c.putImageData(d, 0, 0); return n; })();
/* a flower of stacked sheets: the mosaic's star has rings, which cut paper cannot show cleanly */
const SHEET = { def: (x, y, t, half) => { const r = Math.hypot(x, y) / half, a = 8 * (Math.atan2(y, x) + t * .07) + 1.6 * r * Math.sin(t * .35); return 1.1 - r / (1 + .17 * Math.cos(a)); } };
const DRAW = {
  /* the same movements as the mosaic, as smooth layers. Each sheet throws a soft shadow on the one below */
  paper(c, o) {
    const { W, H, pal, t, kind, seed, quiet } = o, w = W > 200 ? 330 : 170, h = Math.max(2, Math.round(w * H / W)), g = W > 200 ? 82 : 56, gh = Math.ceil(g * H / W) + 1, half = 10 * H / W, V = new Float32Array((g + 1) * (gh + 1)), F = SHEET[kind] ?? FIELD[kind];
    for (let j = 0; j <= gh; j++) for (let i = 0; i <= g; i++) { const x = (i / g - .5) * 20, y = j / g * 20 - half, r = Math.hypot(x, y); let v = 5 * F(x, y, t, half, seed) * (1 - .8 * sm(win((y + half) / (2 * half), .6, 1.04))); if (kind === 'def') v = Math.min(v, 3.9); else if (quiet) v = Math.min(v, 2.5 + 3 * sm(win(r, quiet * .85, quiet * 1.6))); V[j * (g + 1) + i] = v; }
    const L = new Float32Array(w * h), q = g / w, soft = w / g * .5; for (let y = 0; y < h; y++) { const v = y * q, j = Math.min(gh - 1, v | 0), b = v - j; for (let x = 0; x < w; x++) { const u = x * q, i = Math.min(g - 1, u | 0), a = u - i, k = j * (g + 1) + i; L[y * w + x] = (V[k] * (1 - a) + V[k + 1] * a) * (1 - b) + (V[k + g + 1] * (1 - a) + V[k + g + 2] * a) * b; } }
    spare.width = w; spare.height = h; const S = spare.getContext('2d'), d = S.createImageData(w, h); c.imageSmoothingQuality = 'high'; c.shadowColor = 'rgba(0,0,0,.34)'; const u = c.canvas.width / W; c.shadowBlur = W / 60 * u; c.shadowOffsetY = W / 130 * u;
    [1, 2, 3, 4].forEach(l => { const T = rgb(pal.tones[l - 1]); for (let p = 0, n = w * h; p < n; p++) { const x = p % w, dx = x < w - 1 ? L[p + 1] - L[p] : 0, dy = p + w < n ? L[p + w] - L[p] : 0, k = Math.max(.02, Math.abs(dx) + Math.abs(dy)), a = cl((L[p] - l) / k + .5); d.data[p * 4] = T[0]; d.data[p * 4 + 1] = T[1]; d.data[p * 4 + 2] = T[2]; d.data[p * 4 + 3] = a * 255; } S.putImageData(d, 0, 0); c.drawImage(spare, 0, 0, w, h, 0, 0, W, H); });
  },
  /* the section's own mark, large: at most three identical pieces, moved by one number */
  mark(c, o) {
    const { W, H, pal, t, sec, seed } = o, T = pal.tones, R = Math.min(W, H * 1.15) / 48, turn = seed * 6.283; c.save(); c.translate(W / 2, H / 2);
    if (sec === 'def') [[1.42, T[0], 1], [.92, T[1], -1], [.5, T[3], 1]].forEach(([s, f, w]) => { c.save(); c.rotate(w * t * .1 + turn); c.scale(R * s, R * s); c.translate(-24, -24); c.fillStyle = f; c.fill(SHAPES.def); c.restore(); });
    if (sec === 'syn') { c.rotate(seed ? (seed - .5) * 1.1 : 0); c.lineCap = 'round'; c.lineJoin = 'round'; [T[1], T[3], T[1]].forEach((f, i) => { c.save(); c.scale(R * 1.15, R * 1.15); c.translate((i % 2 ? 1 : -1) * ((t * 1.6) % 16) + (i % 2 ? 8 : 0), (i - 1) * 13.5 + 4); c.strokeStyle = f; c.lineWidth = 6.6; c.stroke(SHAPES.zig); c.restore(); }); }
    if (sec === 'ant') { const y = 7 * Math.sin(t * .7 + turn); c.rotate(seed ? (seed - .5) * 1.4 : 0); SHAPES.ant.forEach((p, i) => { c.save(); c.scale(R * 1.32, R * 1.32); c.translate(-24, -24 + (i ? -y : y)); c.fillStyle = T[i ? 3 : 1]; c.fill(p); c.restore(); }); }
    if (sec === 'ori') { const u = t * .24; for (let i = 0; i < 3; i++) { const k = mod(i + u, 3), a = Math.floor(k), f = sm(win(k - a, .3, 1)), P = [[0, -11.6], [13.4, 11.6], [-13.4, 11.6], [0, -11.6]], x = mix(P[a][0], P[a + 1][0], f), y = mix(P[a][1], P[a + 1][1], f); c.save(); c.scale(R * 1.12, R * 1.12); c.translate(x, y); c.scale(1.28, 1.28); c.fillStyle = T[[3, 1, 2][i]]; c.fill(SHAPES.ori); c.restore(); } }
    c.restore();
  },
  /* a wall of one simple tile per section; every few seconds a tile turns by a quarter */
  tiles(c, o) {
    const { W, H, pal, t, sec, seed } = o, T = pal.tones, n = 5, w = W / n, h = w, rows = Math.ceil(H / w / 2 + .5), mid = rows;
    for (let j = 0; j <= 2 * rows; j++) for (let i = 0; i < n; i++) {
      const y = H / 2 + (j - mid) * w; if (y + w / 2 < 0 || y - w / 2 > H) continue; const r = hash(i + 3 + seed * 40, j - mid + 7), u = t * .14 + r, a = Math.floor(u) + sm(win(u % 1, 0, .12)), odd = mod(i + j - mid, 2), base = sec === 'ori' ? 0 : sec === 'ant' ? odd : [0, 1, 3, 2][(i % 2) + 2 * mod(j - mid, 2)];
      c.save(); c.beginPath(); c.rect(i * w, y - w / 2, w + .4, w + .4); c.clip(); c.translate((i + .5) * w, y); c.scale(w, h); if (odd) { c.fillStyle = blend(pal.bg, T[0], .6); c.fillRect(-.6, -.6, 1.2, 1.2); }
      c.rotate((base + a * (sec === 'ori' || sec === 'ant' ? 2 : 1)) * Math.PI / 2); const f = T[1 + Math.floor(r * 2.99)]; c.fillStyle = f; c.strokeStyle = f; c.beginPath();
      if (sec === 'def') { c.moveTo(-.5, -.5); c.lineTo(.5, -.5); c.lineTo(-.5, .5); c.fill(); }
      if (sec === 'syn') { c.lineWidth = .3; c.arc(-.5, -.5, .5, 0, Math.PI / 2); c.stroke(); c.beginPath(); c.arc(.5, .5, .5, Math.PI, Math.PI * 1.5); c.stroke(); }
      if (sec === 'ant') { c.arc(0, 0, .46, Math.PI / 2, Math.PI * 1.5); c.fill(); }
      if (sec === 'ori') { c.moveTo(-.46, -.4); c.lineTo(.46, -.4); c.lineTo(0, .42); c.fill(); }
      c.restore();
    }
  },
  /* the word itself in capitals, two lines that slide past each other */
  letters(c, o) {
    const { W, H, pal, t, text, seed } = o, T = pal.tones, U = Math.min(H, W * .92), line = (y, f, way, off) => { const size = U * .6; c.font = `800 ${size}px -apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif`; c.fillStyle = f; c.letterSpacing = -size * .035 + 'px'; const word = text.toUpperCase(), w = c.measureText(word).width + size * .3; for (let x = -mod(way * t * size * .07 + off * w, w); x < W; x += w) c.fillText(word, x, y); };
    line(H / 2 - U * .035, T[1], 1, .02 + seed); line(H / 2 + U * .465, T[3], -1, .1 + seed);
  },
  /* the same movements as light, with the grain of the cards. Only the light carries grain, so the picture has no edge */
  soft(c, o) {
    const { W, H, pal, t, kind, seed, quiet } = o, w = 40, h = Math.max(2, Math.round(w * H / W)), half = 10 * H / W, T = [pal.bg, ...pal.tones].map(rgb), d = (spare.width = w, spare.height = h, spare.getContext('2d')).createImageData(w, h);
    for (let y = 0, p = 0; y < h; y++) for (let x = 0; x < w; x++, p += 4) { const X = ((x + .5) / w - .5) * 20, Y = (y + .5) / w * 20 - half; let v = cl(4 * value(kind, seed, X, Y, half, t), 0, 3.999); if (quiet) v = Math.min(v, 1.7 + 2.3 * sm(win(Math.hypot(X, Y), quiet * .8, quiet * 1.8))); const l = v | 0; for (let n = 0; n < 3; n++) d.data[p + n] = T[l][n] + (T[l + 1][n] - T[l][n]) * (v - l); d.data[p + 3] = 255 * sm(cl(v * .9)); }
    spare.getContext('2d').putImageData(d, 0, 0); c.save(); c.filter = `blur(${W / 30 * c.canvas.width / W}px)`; c.imageSmoothingQuality = 'high'; c.drawImage(spare, 0, 0, w, h, 0, 0, W, H); c.restore();
    c.save(); c.globalCompositeOperation = 'source-atop'; c.globalAlpha = .13; c.scale(.5, .5); c.fillStyle = c.createPattern(noise, 'repeat'); c.fillRect(0, 0, W * 2, H * 2); c.restore();
  },
};
/* k: { cv, c } a canvas; o: W H of the picture in points, pal, t, sec, kind, seed, text, mess, quiet */
function paint(k, style, o) {
  if (style === 'mosaic') { if (k.cv.width !== COLS * PX) { k.cv.width = COLS * PX; k.cv.height = ROWS * PX; } k.cv.style.width = o.W + 'px'; k.cv.style.height = o.W / COLS * ROWS + 'px'; picture(k.c, o.kind, o.seed, o.H / (o.W / COLS), o.pal.tones, o.t, o.mess, o.quiet); return; }
  const w = o.W > 200 ? 660 : 320, h = Math.round(w * 1.3); if (k.cv.width !== w || k.cv.height !== h) { k.cv.width = w; k.cv.height = h; } k.cv.style.width = o.W + 'px'; k.cv.style.height = o.W * 1.3 + 'px'; const c = k.c; c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, w, h); if (o.H < 4) return; c.setTransform(w / o.W, 0, 0, w / o.W, 0, 0); c.save(); c.beginPath(); c.rect(0, 0, o.W, o.H); c.clip(); DRAW[style](c, o); c.restore();
}
