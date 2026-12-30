const FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif', grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; };
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
const [, ruler] = leaf(1, 1), measure = (s, font, ls = 0) => { ruler.font = `${font} ${FONT}`; ruler.letterSpacing = ls + 'px'; return ruler.measureText(s).width; };
function text(g, s, x, y, font, color, a = 1, ls = 0, align = 'left') { if (a < .004) return; g.font = `${font} ${FONT}`; g.letterSpacing = ls + 'px'; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = color; const A = g.globalAlpha; g.globalAlpha = A * a; g.fillText(s, x, y); g.globalAlpha = A; }
const round = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); g.fill(); };
const IM = {}; const loadAll = () => Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); IM[k] = i; }));
const pic = (g, n, x, y, w, h, a = 1) => { if (a < .004) return; const A = g.globalAlpha; g.globalAlpha = A * a; g.drawImage(IM[n], x, y, w, h); g.globalAlpha = A; };
const SIGN = { ask: ['s-ask', 42, .9], pencil: ['g-pencil', 36.7, 1] }, sign = (g, n, x, y, k = 1, a = 1) => { const [p, s, o] = SIGN[n]; pic(g, p, x - s * k / 2, y - s * k / 2, s * k, s * k, a * o); };
const faceName = i => 'w-' + i, CELL = [455, 384]; /* the words are in one sheet, 10 in a row */

/* the app's own pictures at the size of the screen, sharp and soft */
class Faces {
  constructor(S) { this.S = S; this.m = new Map(); }
  /* words fill only the top of a card, so only that part is kept */
  static part(n) { return n.startsWith('w-') ? .6 : 1; }
  get(n, soft) { const key = n + (soft ? '~' : ''); let c = this.m.get(key); if (c) return c; const S = this.S, F = Faces.part(n); if (soft) { const [cv, g] = leaf((W + 24) * S, (H * F + 24) * S); g.filter = `blur(${4 * S}px)`; g.drawImage(this.get(n), 12 * S, 12 * S); c = cv; } else { const [cv, g] = leaf(W * S, H * F * S); if (F < 1) { const i = +n.slice(2); g.drawImage(IM.words, i % 10 * CELL[0], Math.floor(i / 10) * CELL[1], ...CELL, 0, 0, W * S, CELL[1] / CELL[0] * W * S); } else g.drawImage(IM[n], 0, 0, W * S, H * S); c = cv; } this.m.set(key, c); return c; }
  /* get the words ready while nothing else happens */
  warm(names) { const L = names.flatMap(n => [[n], [n, 1]]), idle = window.requestIdleCallback || (f => setTimeout(() => f({ timeRemaining: () => 5 }), 60)), go = d => { while (L.length && d.timeRemaining() > 4) this.get(...L.shift()); if (L.length) idle(go); }; idle(go); }
  shadow() { let c = this.m.get('shadow'); if (c) return c; const S = this.S, m = 40, [cv, g] = leaf((W + 2 * m) * S, (H + 2 * m) * S), far = 3000; g.scale(S, S); g.fillStyle = '#000'; g.shadowOffsetX = far * S; for (const [y, b, a] of [[1, 2, .35], [7, 22, .5]]) { g.shadowColor = `rgba(0,0,0,${a})`; g.shadowBlur = b * S; g.shadowOffsetY = y * S; round(g, m - far, m, W, H, 28 * K); } this.m.set('shadow', cv); return cv; }
}
const SPLIT = 50; /* the name is above this line, the meaning below it */
/* a rune on the back of a card */
function rune(g, x, y, h, c, w = 3) { const k = h / 56; g.save(); g.translate(x - 13 * k, y - h / 2); g.scale(k, k); g.strokeStyle = c; g.lineWidth = w; g.lineCap = g.lineJoin = 'round'; g.beginPath(); g.moveTo(0, 56); g.lineTo(0, 0); g.lineTo(24, 16); g.lineTo(1, 31); g.lineTo(26, 56); g.stroke(); g.restore(); }
/* a word straight from the sheet of words: sharp at any size */
const sheetWord = (g, i, x, y, w) => g.drawImage(IM.words, i % 10 * CELL[0], Math.floor(i / 10) * CELL[1], ...CELL, x, y, w, CELL[1] / CELL[0] * w);
/* a card of the grid. Small (saved in a tile) and large (in the deck) it is the app's own card. P.bare: only its words */
const MEAN = '500 15px', LINES = {}, linesOf = i => LINES[i] ??= POOL[i][1].split(' ').reduce((L, w) => { const s = L.length ? L.at(-1) + ' ' + w : w; if (L.length && measure(s, MEAN, -.1) <= GW - 32) L[L.length - 1] = s; else L.push(w); return L; }, []);
function drawTile(form, g, i, P, faces, t, bars) {
  if (P.a < .004 || P.y + H < 0 || P.y - H > 860) return;
  const GH = form.h, u = cl((K - P.k) / (K - MINI_K)), v = cl((P.k - K) / (1 - K)), q = Math.max(u, v), w = v ? mix(GW, 325, v) : mix(GW, 60, u), h = v ? mix(GH, 457, v) : mix(GH, 84.4, u), own = 1 - sm(win(q, .86, .97)), low = own, key = 1 - sm(win(q, .02, .18)), real = sm(win(q, .86, .97)), T = mix(1, .87, q), c = w / GW, x = P.tx, nt = bars ? sm(win(x, .35, 1)) : P.nt, z = P.sz * (1 - .02 * P.pr);
  const A = a => { g.globalAlpha = P.a * a; return a > .004; }, soft = n => { g.filter = form.soft && n < .985 ? `blur(${((1 - n) * 7 * faces.S).toFixed(2)}px)` : 'none'; };
  g.save(); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); g.scale(z * Math.max(.02, Math.abs(Math.cos(Math.PI * P.fl))), z);
  if (!P.bare) { const k = w / W, put = (c, a, o = 0) => { if (A(a)) g.drawImage(c, -w / 2 - o * k, -h / 2 - o * k, w + 2 * o * k, h + 2 * o * k); }; put(faces.shadow(), 1, 40); put(faces.get('surface'), 1); put(faces.get('shape'), .09 * P.lf); if (bars && P.fl >= .5) put(faces.get('skeleton'), own * (1 - sm(win(x, 0, .4))) * (.7 + .3 * Math.cos(t * 4.4))); }
  if (P.fl < .5) { if (A(own)) rune(g, 0, 0, 40, grey(.27), 3.4); g.restore(); return; }
  if (own > .004) {
    g.save(); g.translate(-w / 2, -h / 2); g.scale(c, c); const L = 16, s = POOL[i][0], fit = Math.min(1, (GW - 32) / measure(s, '700 20px', -.4));
    soft(nt); if (A(own * nt)) text(g, s, L * T, 35 * T, `700 ${20 * fit * T}px`, grey(.88), 1, -.4 * fit * T);
    soft(x); if (A(low * x)) linesOf(i).slice(0, 6).forEach((s, j) => text(g, s, L * T, (59 + 20 * j) * T, `500 ${15 * T}px`, grey(.6), 1, -.1));
    /* the X has no circle; the circle comes under your finger */
    g.filter = 'none'; const X = GW - form.key, B = GH - form.key, xa = key * x * P.xa; if (A(xa)) { if (A(xa * P.xp)) disc(g, X, B, 16, grey(.24)); A(xa); glyph(g, 'x', X, B, grey(mix(.6, .88, P.xp)), .7 * (1 - .1 * P.xp)); } g.restore();
  }
  if (A(real)) sheetWord(g, i, -w / 2, -h / 2, w); g.restore();
}
/* one card that is cut in two or in four, or four that become one. R: all of it, gx and gy: the gaps, ro: the outer corners */
function blocks(g, S, [x, y, w, h], gx, gy, ro, c) {
  const nx = gx > .25 ? 2 : 1, ny = gy > .25 ? 2 : 1, cw = (w - (nx - 1) * gx) / nx, ch = (h - (ny - 1) * gy) / ny, kx = Math.min(1, gx / GG), ky = Math.min(1, gy / GG), r = (inX, inY) => inX && inY ? SMALL.r * Math.min(kx, ky) : inX ? SMALL.r * kx : inY ? SMALL.r * ky : ro;
  g.save(); g.fillStyle = c; g.shadowColor = 'rgba(0,0,0,.45)'; g.shadowBlur = 18 * S; g.shadowOffsetY = 6 * S;
  for (let i = 0; i < nx; i++) for (let j = 0; j < ny; j++) { const l = i > 0, ri = i < nx - 1, t = j > 0, b = j < ny - 1; g.beginPath(); g.roundRect(x + i * (cw + gx), y + j * (ch + gy), cw, ch, [r(l, t), r(ri, t), r(ri, b), r(l, b)]); g.fill(); } g.restore();
}
function drawCard(g, i, P, faces, t, bars) {
  if (P.a < .004 || P.y + H < 0 || P.y - H > 860 || P.x + W < -30 || P.x - W > 405) return; const z = P.k / K * (1 - .03 * P.pr) * (1 + .02 * P.up); g.save(); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); g.scale(z * Math.max(.02, Math.abs(Math.cos(Math.PI * P.fl))), z * P.asp); g.translate(-W / 2, -H / 2);
  const put = (c, a, o = 0, f = 1) => { if (a < .004) return; g.globalAlpha = P.a * a; g.drawImage(c, -o, -o, W + 2 * o, H * f + 2 * o); }; put(faces.shadow(), 1, 40); put(faces.get('surface'), 1); put(faces.get('shape'), .09 * P.lf);
  const x = P.tx;
  if (P.k > K * 1.02 && P.fl >= .5) { g.globalAlpha = P.a; sheetWord(g, i, 0, 0, W); g.restore(); return; }
  if (!bars) { const cut = (c, a, y0, y1, o = 0) => { if (a < .004) return; const S = faces.S; g.globalAlpha = P.a * a; g.drawImage(c, 0, (y0 + o) * S, c.width, (y1 - y0) * S, -o, y0, W + 2 * o, y1 - y0); }; if (P.fl < .5) { g.globalAlpha = P.a; rune(g, W / 2, H / 2, 46, grey(.27), 3.4); } else { if (P.nt > .004) { const n = P.nt, f = faces.get(faceName(i)); cut(f, sm(n), 0, SPLIT); } if (x > .004) { cut(faces.get(faceName(i)), sm(win(x, .35, 1)), SPLIT, H * .6); cut(faces.get(faceName(i), 1), sm(win(x, 0, .5)) * (1 - sm(win(x, .55, 1))), SPLIT, H * .6, 12); } } if (P.ink > .004) { g.globalAlpha = P.a * P.ink; g.fillStyle = grey(.88); round(g, 0, 0, W, H, 28 * K); } g.restore(); return; }
  put(faces.get('skeleton'), (1 - sm(win(x, 0, .4))) * (.7 + .3 * Math.cos(t * 4.4))); if (x > .004) { put(faces.get(faceName(i)), sm(win(x, .35, 1)), 0, .6); put(faces.get(faceName(i), 1), sm(win(x, 0, .5)) * (1 - sm(win(x, .55, 1))), 12, .6); }
  if (i === END) { g.globalAlpha = P.a * x; pic(g, 's-ask', W - 18 - 44, H - 18 - 44, 44, 44, .9); } g.restore();
}
const disc = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
function glyph(g, n, x, y, c, s = 1) { g.save(); g.translate(x, y); g.scale(s, s); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = g.lineJoin = 'round'; g.beginPath(); if (n === 'x') { g.moveTo(-6.5, -6.5); g.lineTo(6.5, 6.5); g.moveTo(6.5, -6.5); g.lineTo(-6.5, 6.5); } if (n === 'up') { g.moveTo(0, 7.5); g.lineTo(0, -7); g.moveTo(-6.3, -1); g.lineTo(0, -7.3); g.lineTo(6.3, -1); } g.stroke(); g.restore(); }
const fade = (g, y0, y1, a = 1, v = 15) => { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(${v},${v},${v},${a * (1 - sm(j / 10))})`); g.fillStyle = m; g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); };
function capsule(g, x, y, w, label, on, a, press = 0, off, k = 1) { if (a < .004) return; g.save(); g.globalAlpha *= a; g.translate(x, y); const z = k * (1 - .03 * press); g.scale(z, z); g.fillStyle = on ? grey(off ? .3 : .88) : grey(.2); round(g, -w / 2, -28, w, 56, 28); text(g, label, 0, 6.5, '600 18px', on ? (off ? grey(.1) : '#0b0b0b') : grey(.88), 1, -.1, 'center'); g.restore(); }

/* one of the two buttons above the key */
function choice(g, x, y, p, a, k) { if (a < .004) return; g.save(); g.globalAlpha *= a; g.translate(x, y); g.scale(k, k); g.fillStyle = grey(.2); round(g, -p.w / 2, -28, p.w, 56, 28); text(g, p.label, 0, 6.5, '600 18px', grey(.88), 1, -.1, 'center'); g.restore(); }
class Easel {
  constructor(host) { this.cv = document.createElement('canvas'); host.append(this.cv); this.g = this.cv.getContext('2d', { alpha: false }); }
  /* top: draw only the lower part of the screen, from this line */
  size(css, faces, top = 0) { this.faces = faces; this.top = top; const S = this.S = faces.S, h = this.h = 812 - top; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(h * S); this.cv.style.width = 375 * css + 'px'; this.cv.style.height = h * css + 'px'; this.g.imageSmoothingQuality = 'high'; }
  clear() { const g = this.g; g.setTransform(this.S, 0, 0, this.S, 0, -this.top * this.S); g.globalAlpha = 1; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); return g; }
  /* the app's fog: the page goes dark and soft */
  fog(a, dark = .7, sig = null) { if (a < .004) return; const g = this.g, A = this.small ??= leaf(1, 1), B = this.tiny ??= leaf(1, 1), w = 375, h = this.h; if (A[0].width !== w) { A[0].width = w; A[0].height = h; B[0].width = 125; B[0].height = Math.round(h / 3); A[1].imageSmoothingQuality = B[1].imageSmoothingQuality = 'high'; } /* a page that stands still needs only one soft picture */ if (sig === null || sig !== this.sig) { A[1].drawImage(this.cv, 0, 0, w, h); B[1].filter = 'blur(2.6px)'; B[1].drawImage(A[0], 0, 0, B[0].width, B[0].height); this.sig = sig; } g.globalAlpha = a; g.drawImage(B[0], 0, this.top, 375, h); g.globalAlpha = dark * a; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; pic(g, 'status', 0, 0, 375, 44); }
  pile(ph, t, hint) {
    const g = this.clear(), w = ph.was(t), L = ph.bar, at = k => ph[k].at(t), sv = at('sv'), al = 1 - sm(win(sv, 0, .45)), ch = at('ch'), name = NAME[w.set] + TAIL;
    const all = ph.p.map((_, i) => [0, i, ph.pose(i, t)]).filter(a => a[2].a > .004); all.forEach(a => { a[0] = ph.z(a[1], w, a[2]); }); all.sort((a, b) => a[0] - b[0]); const cut = w.view === 'pile' ? 4000 : 1e9, low = all.filter(a => a[0] < cut), high = all.filter(a => a[0] >= cut), same = (a, b) => b && a.tx < .01 && b.tx < .01 && a.nt < .01 && b.nt < .01 && Math.abs(a.x - b.x) + Math.abs(a.y - b.y) < .6, cards = L => L.forEach(([, i, P], j) => { if (!same(P, L[j + 1]?.[2])) ph.card(g, i, P, this.faces, t - ph.t0, ph.o.how === 'bars'); });
    if (sv < .02) { if (w.view === 'pile' && !w.cols[0].length && !w.cols[1].length && ph.v !== 'end') text(g, 'No words left', 187.5, 400, '700 22px', grey(.4), 1, -.3, 'center'); ph.under?.(g, t, this.faces); cards(low); }
    if (al > .004) {
      g.globalAlpha = al; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 100); fade(g, 99.5, 124); g.fillStyle = grey(.06); g.fillRect(0, L.solid, 375, 830 - L.solid); fade(g, L.solid + .5, L.clear); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 24, 50, 48, 48);
      const nm = at('nm'), F = '700 20px', wa = measure(NAME.gb + TAIL, F, -.3), wb = measure(NAME.au + TAIL, F, -.3), tw = mix(wa, wb, sm(nm)); let x = 187.5; if (ph.v === 'end') { const cw = tw + 62, l = Math.max(80, 187.5 - cw / 2); g.fillStyle = grey(.18); round(g, l, 50, cw, 48, 24); x = l + 20 + tw / 2; pic(g, 'g-pencil', l + cw - 42, 59, 30, 30); } text(g, NAME.gb + TAIL, x, 81, F, grey(.88), at('tt'), -.3, 'center');
      const fd = at('find'); if (fd > .004) text(g, `Finding ${ph.all(w).length} words`, 187.5, L.key + 7, '600 18px', grey(.62), fd * (.7 + .3 * Math.cos((t - ph.t0) * 4.4)), -.1, 'center'); const fm = at('fm'), tx = ph.grid ? 0 : ch * at('hint'), beat = .7 + .3 * Math.cos((t - ph.t0) * 4.4); text(g, hint, 187.5, L.text, '600 16px', grey(.56), tx * (1 - sm(win(fm, 0, .5))), -.2, 'center'); text(g, 'Finding 10 more', 187.5, L.text, '600 16px', grey(.62), tx * sm(win(fm, .5, 1)) * beat, -.2, 'center'); g.globalAlpha = 1;
    }
    const menu = at('menu'), bar = only => ph.keys(w, t).forEach(k => { if (only && k.id !== 'kp') return; const pr = ph[k.id].at(t), a = al * ch; if (a < .004) return; if (!k.glyph) { g.globalAlpha = 1; capsule(g, k.x, k.y, k.w, k.label, k.on, a, pr, k.off); return; } g.globalAlpha = a; disc(g, k.x, k.y, 28 * (1 - .05 * pr), grey(.2)); const m = k.id === 'kp' ? cl(menu) : 0; if (k.glyph === 'undo') pic(g, 'g-undo', k.x - 18, k.y - 18, 36, 36, mix(.3, 1, at('un'))); else { sign(g, k.glyph, k.x, k.y, 1, 1 - sm(win(m, 0, .5))); g.globalAlpha = a * sm(win(m, .4, 1)); glyph(g, 'x', k.x, k.y, grey(.88)); } g.globalAlpha = 1; });
    bar(); if (sv > .002) { const [c, q] = this.back ??= leaf(1, 1); if (c.width !== this.cv.width) { c.width = this.cv.width; c.height = this.cv.height; } q.setTransform(this.S, 0, 0, this.S, 0, 0); ph.after(q, w, t); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = sm(win(sv, .1, .9)); g.drawImage(c, 0, 0); g.globalAlpha = 1; g.setTransform(this.S, 0, 0, this.S, 0, 0); if (sv >= .02) cards(low); }
    cards(high); if (at('fog') < .004) this.sig = null; const so = at('sheet'); this.fog(at('fog'), so > .01 || w.over === 'sheet' ? .82 : .7, at('fog') > .004 ? low.filter(a => a[2].y > -200 && a[2].y < 1000).map(a => [a[1], Math.round(a[2].x), Math.round(a[2].y), a[2].a.toFixed(1), a[2].tx.toFixed(1)].join()).join('|') + w.set + (menu > .01 ? 1 : 0) + ch.toFixed(1) + at('nm').toFixed(1) : null);
    if (menu > .004) { ph.picks(w).forEach((p, j) => { const d = .12 * j, u = cl((menu - d) / (1 - d), 0, 1.2); g.globalAlpha = 1; choice(g, mix(321, p.x, u), mix(L.key, p.y, u), p, sm(win(u, .1, .7)), mix(.8, 1, u)); }); bar(1); }
    this.finger(at('fx'), at('fy'), cl(at('fo')));
  }
  finger(x, y, a) { if (a < .004) return; const g = this.g; g.globalAlpha = 1; g.fillStyle = `rgba(255,255,255,${.3 * a})`; g.beginPath(); g.arc(x, y, 23 * mix(1.25, 1, a), 0, 7); g.fill(); }
}
