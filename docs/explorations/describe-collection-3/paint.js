const FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif', grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; };
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
const [, ruler] = leaf(1, 1), measure = (s, font, ls = 0) => { ruler.font = `${font} ${FONT}`; ruler.letterSpacing = ls + 'px'; return ruler.measureText(s).width; };
function text(g, s, x, y, font, color, a = 1, ls = 0, align = 'left') { if (a < .004) return; g.font = `${font} ${FONT}`; g.letterSpacing = ls + 'px'; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = color; const A = g.globalAlpha; g.globalAlpha = A * a; g.fillText(s, x, y); g.globalAlpha = A; }
const round = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); g.fill(); };
const IM = {}; const loadAll = () => Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); IM[k] = i; }));
const pic = (g, n, x, y, w, h, a = 1) => { if (a < .004) return; const A = g.globalAlpha; g.globalAlpha = A * a; g.drawImage(IM[n], x, y, w, h); g.globalAlpha = A; };
const SIGN = { ask: ['s-ask', 42, .9], pencil: ['g-pencil', 34, 1], plus: ['g-plus', 36, 1], cards: ['g-cards', 36, 1], sliders: ['g-sliders', 36, 1], wand: ['g-wand', 36, 1] }, sign = (g, n, x, y, k = 1, a = 1) => { const [p, s, o] = SIGN[n]; pic(g, p, x - s * k / 2, y - s * k / 2, s * k, s * k, a * o); };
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
function drawCard(g, i, P, faces, t) {
  if (P.a < .004 || P.y + H < 0 || P.y - H > 860 || P.x + W < -30 || P.x - W > 405) return; const z = P.k / K * (1 - .03 * P.pr) * (1 + .02 * P.up); g.save(); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); g.scale(z, z); g.translate(-W / 2, -H / 2);
  const put = (c, a, o = 0, f = 1) => { if (a < .004) return; g.globalAlpha = P.a * a; g.drawImage(c, -o, -o, W + 2 * o, H * f + 2 * o); }; put(faces.shadow(), 1, 40); put(faces.get('surface'), 1); put(faces.get('shape'), .09 * P.lf);
  const x = P.tx, bars = 1 - sm(win(x, 0, .4)); put(faces.get('skeleton'), bars * (.7 + .3 * Math.cos(t * 4.4))); if (x > .004) { put(faces.get(faceName(i)), sm(win(x, .35, 1)), 0, .6); put(faces.get(faceName(i), 1), sm(win(x, 0, .5)) * (1 - sm(win(x, .55, 1))), 12, .6); }
  if (i === END) { g.globalAlpha = P.a * x; pic(g, 's-ask', W - 18 - 44, H - 18 - 44, 44, 44, .9); } g.restore();
}
const disc = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
function glyph(g, n, x, y, c, s = 1) { g.save(); g.translate(x, y); g.scale(s, s); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = g.lineJoin = 'round'; g.beginPath(); if (n === 'x') { g.moveTo(-6.5, -6.5); g.lineTo(6.5, 6.5); g.moveTo(6.5, -6.5); g.lineTo(-6.5, 6.5); } if (n === 'up') { g.moveTo(0, 7.5); g.lineTo(0, -7); g.moveTo(-6.3, -1); g.lineTo(0, -7.3); g.lineTo(6.3, -1); } g.stroke(); g.restore(); }
const fade = (g, y0, y1, a = 1, v = 15) => { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(${v},${v},${v},${a * (1 - sm(j / 10))})`); g.fillStyle = m; g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); };
function capsule(g, x, y, w, label, on, a, press = 0, off, k = 1) { if (a < .004) return; g.save(); g.globalAlpha *= a; g.translate(x, y); const z = k * (1 - .03 * press); g.scale(z, z); g.fillStyle = on ? grey(off ? .3 : .88) : grey(.2); round(g, -w / 2, -28, w, 56, 28); text(g, label, 0, 6.5, '600 18px', on ? (off ? grey(.1) : '#0b0b0b') : grey(.88), 1, -.1, 'center'); g.restore(); }

/* one of the two buttons above the key: a sign and a name */
function choice(g, x, y, p, a, k) { if (a < .004) return; g.save(); g.globalAlpha *= a; g.translate(x, y); g.scale(k, k); g.fillStyle = grey(.2); round(g, -p.w / 2, -28, p.w, 56, 28); sign(g, p.icon, -p.w / 2 + 32, 0, .92); text(g, p.label, -p.w / 2 + 52, 6.5, '600 18px', grey(.88), 1, -.1); g.restore(); }
/* the Collections page; own = the new tile */
const TILE_H = 190.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2], [5, -2, 4, -6]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1], [0, 2, -1, 4]];
function tile(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(24 + 56.1 + 30 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
function collections(g, own, count) {
  g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); if (own) { tile(g, 'c0', 130, 1); tile(g, 'c1', 330, 0); g.fillStyle = grey(.105); round(g, 24, SAVED_Y, 327, TILE_H, 28); const nw = measure(own, '600 20px', -.3), cw = measure(String(count), '600 20px'), x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-c4', x0, SAVED_Y + 22, 24, 24); text(g, own, x0 + 32, SAVED_Y + 41, '600 20px', grey(.88), 1, -.3); text(g, String(count), x0 + 38 + nw, SAVED_Y + 41, '600 20px', grey(.4)); } else { tile(g, 'all', 130, 0); tile(g, 'fav', 330.4, 1); tile(g, 'c0', 530.8, 2); tile(g, 'c1', 731.2, 3); }
  g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 20, 50, 48, 48); text(g, 'Collections', 187.5, 81, '700 20px', grey(.88), 1, -.3, 'center'); disc(g, 331, 74, 24, grey(.18)); pic(g, 'g-pencil', 316, 59, 30, 30); disc(g, 275, 74, 24, grey(.18)); pic(g, 's-ask', 256, 55, 38, 38, .9);
}
/* the sheet where you describe the words; it grows from the island */
function sheet(g, o, d, t) {
  if (o < .004) return; pic(g, 'keyboard', 0, 477 + 345 * (1 - cl(o)), 375, 335); const w = mix(126, 359, o), h = mix(37, 396, o), y = mix(11, 44, o), a = sm(win(o, .55, .95)); g.save(); g.fillStyle = '#000'; round(g, 187.5 - w / 2, y, w, h, mix(18, 34, cl(o))); g.clip(); g.globalAlpha = a; if (a < .004) { g.restore(); return; }
  text(g, d.title, 32, 84, '700 20px', grey(.88), 1, -.3); disc(g, 330, 77, 24, grey(.88)); glyph(g, 'x', 330, 77, '#0b0b0b', .92); g.fillStyle = grey(.13); round(g, 16, 111, 343, 320, 28);
  const F = '700 30px', all = d.head + d.tail, blink = d.busy || Math.floor(t * 1.9) % 2 === 0; if (!all) text(g, 'Describe the words', 34, 157, F, grey(.36), 1, -.6); else text(g, all, 34, 157, F, grey(.74), 1, -.6); if (blink) { g.fillStyle = '#3b7bff'; round(g, 34 + (d.head ? measure(d.head, F, -.6) + 1 : 0), 130, 3, 35, 1.5); }
  const seg = (x, y, w, s, on) => { g.fillStyle = grey(on ? .88 : .2); round(g, x, y, w, 44, 22); text(g, s, x + w / 2, y + 28, '700 18px', on ? '#0b0b0b' : grey(.74), 1, 0, 'center'); };
  if (d.modes?.length) { text(g, `The ${d.have} words you have`, 34, 280, '600 15px', grey(.56)); d.modes.forEach(m => seg(m.x, m.y, m.w, m.name, d.mode === m.id)); } text(g, 'How many', 34, 362, '600 15px', grey(.56)); COUNTS.forEach((c, i) => seg(28 + i * 68, 375, 62, String(c), d.n === c)); disc(g, 327, 397, 22 * (1 - .05 * d.key), all ? '#A89ACC' : grey(.2)); glyph(g, 'up', 327, 397, all ? '#000' : grey(.5), .95); g.restore();
}
class Easel {
  constructor(host) { this.cv = document.createElement('canvas'); host.append(this.cv); this.g = this.cv.getContext('2d', { alpha: false }); }
  /* top: draw only the lower part of the screen, from this line */
  size(css, faces, top = 0) { this.faces = faces; this.top = top; const S = this.S = faces.S, h = this.h = 812 - top; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(h * S); this.cv.style.width = 375 * css + 'px'; this.cv.style.height = h * css + 'px'; this.g.imageSmoothingQuality = 'high'; }
  clear() { const g = this.g; g.setTransform(this.S, 0, 0, this.S, 0, -this.top * this.S); g.globalAlpha = 1; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); return g; }
  /* the app's fog: the page goes dark and soft */
  fog(a, dark = .7, sig = null) { if (a < .004) return; const g = this.g, A = this.small ??= leaf(1, 1), B = this.tiny ??= leaf(1, 1), w = 375, h = this.h; if (A[0].width !== w) { A[0].width = w; A[0].height = h; B[0].width = 125; B[0].height = Math.round(h / 3); A[1].imageSmoothingQuality = B[1].imageSmoothingQuality = 'high'; } /* a page that stands still needs only one soft picture */ if (sig === null || sig !== this.sig) { A[1].drawImage(this.cv, 0, 0, w, h); B[1].filter = 'blur(2.6px)'; B[1].drawImage(A[0], 0, 0, B[0].width, B[0].height); this.sig = sig; } g.globalAlpha = a; g.drawImage(B[0], 0, this.top, 375, h); g.globalAlpha = dark * a; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; pic(g, 'status', 0, 0, 375, 44); }
  pile(ph, t, hint) {
    const g = this.clear(), w = ph.was(t), L = PLACE[ph.look.pos], at = k => ph[k].at(t), sv = at('sv'), al = 1 - sm(win(sv, 0, .45)), ch = at('ch'), name = NAME[w.set] + TAIL;
    const all = ph.p.map((_, i) => [0, i, ph.pose(i, t)]).filter(a => a[2].a > .004); all.forEach(a => { a[0] = ph.z(a[1], w, a[2]); }); all.sort((a, b) => a[0] - b[0]); const cut = w.view === 'pile' ? 4000 : 1e9, low = all.filter(a => a[0] < cut), high = all.filter(a => a[0] >= cut), same = (a, b) => b && a.tx < .01 && b.tx < .01 && Math.abs(a.x - b.x) + Math.abs(a.y - b.y) < .6, cards = L => L.forEach(([, i, P], j) => { if (!same(P, L[j + 1]?.[2])) drawCard(g, i, P, this.faces, t - ph.t0); });
    if (sv < .02) { if (w.view === 'pile' && !w.cols[0].length && !w.cols[1].length && ph.v !== 'end') text(g, 'No words left', 187.5, 400, '700 22px', grey(.4), 1, -.3, 'center'); cards(low); }
    if (al > .004) {
      g.globalAlpha = al; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 100); fade(g, 99.5, 124); g.fillStyle = grey(.06); g.fillRect(0, L.solid, 375, 812 - L.solid); fade(g, L.solid + .5, L.clear); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 20, 50, 48, 48);
      const nm = at('nm'), F = '700 20px', wa = measure(NAME.gb + TAIL, F, -.3), wb = measure(NAME.au + TAIL, F, -.3), tw = mix(wa, wb, sm(nm)); let x = 187.5; if (ph.v === 'end') { const cw = tw + 62, l = Math.max(80, 187.5 - cw / 2); g.fillStyle = grey(.18); round(g, l, 50, cw, 48, 24); x = l + 20 + tw / 2; pic(g, 'g-pencil', l + cw - 42, 59, 30, 30); } text(g, NAME.gb + TAIL, x, 81, F, grey(.88), 1 - sm(win(nm, 0, .5)), -.3, 'center'); text(g, NAME.au + TAIL, x, 81, F, grey(.88), sm(win(nm, .5, 1)), -.3, 'center');
      const fd = at('find'); if (fd > .004) text(g, `Finding ${ph.all(w).length} words`, 187.5, L.key + 7, '600 18px', grey(.62), fd * (.7 + .3 * Math.cos((t - ph.t0) * 4.4)), -.1, 'center'); const fm = at('fm'), tx = ch * at('hint'), beat = .7 + .3 * Math.cos((t - ph.t0) * 4.4); text(g, hint, 187.5, L.text, '600 16px', grey(.56), tx * (1 - sm(win(fm, 0, .5))), -.2, 'center'); text(g, 'Finding 10 more', 187.5, L.text, '600 16px', grey(.62), tx * sm(win(fm, .5, 1)) * beat, -.2, 'center'); g.globalAlpha = 1;
    }
    const menu = at('menu'), bar = only => ph.keys(w, t).forEach(k => { if (only && k.id !== 'kp') return; const pr = ph[k.id].at(t), a = al * ch; if (a < .004) return; if (!k.glyph) { g.globalAlpha = 1; capsule(g, k.x, k.y, k.w, k.label, k.on, a, pr, k.off); return; } g.globalAlpha = a; disc(g, k.x, k.y, 28 * (1 - .05 * pr), grey(.2)); const m = k.id === 'kp' && !ph.look.show ? cl(menu) : 0; if (k.glyph === 'undo') pic(g, 'g-undo', k.x - 18, k.y - 18, 36, 36, mix(.3, 1, at('un'))); else { sign(g, k.glyph, k.x, k.y, 1, 1 - sm(win(m, 0, .5))); g.globalAlpha = a * sm(win(m, .4, 1)); glyph(g, 'x', k.x, k.y, grey(.88)); } g.globalAlpha = 1; });
    bar(); if (sv > .002) { const [c, q] = this.back ??= leaf(1, 1); if (c.width !== this.cv.width) { c.width = this.cv.width; c.height = this.cv.height; } q.setTransform(this.S, 0, 0, this.S, 0, 0); collections(q, w.view === 'saved' ? name : null, w.count); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = sm(win(sv, .1, .9)); g.drawImage(c, 0, 0); g.globalAlpha = 1; g.setTransform(this.S, 0, 0, this.S, 0, 0); if (sv >= .02) cards(low); }
    cards(high); if (at('fog') < .004) this.sig = null; const so = at('sheet'); this.fog(at('fog'), so > .01 || w.over === 'sheet' ? .82 : .7, at('fog') > .004 ? low.filter(a => a[2].y > -200 && a[2].y < 1000).map(a => [a[1], Math.round(a[2].x), Math.round(a[2].y), a[2].a.toFixed(1), a[2].tx.toFixed(1)].join()).join('|') + w.set + (menu > .01 ? 1 : 0) + ch.toFixed(1) + at('nm').toFixed(1) : null);
    if (menu > .004) { ph.picks(w).forEach((p, j) => { const d = .12 * j, u = cl((menu - d) / (1 - d), 0, 1.2); g.globalAlpha = 1; choice(g, mix(321, p.x, u), mix(L.key, p.y, u), p, sm(win(u, .1, .7)), mix(.8, 1, u)); }); bar(1); }
    sheet(g, so, { title: ph.look.name, head: typed(w.from, at('ty')), tail: TAIL, busy: at('ty') > .5 && at('ty') < typedLen - .5, n: w.n, modes: SHEET('two').modes, mode: w.mode, have: ph.all(w).length, key: at('kt') }, t);
    this.finger(at('fx'), at('fy'), cl(at('fo')));
  }
  finger(x, y, a) { if (a < .004) return; const g = this.g; g.globalAlpha = 1; g.fillStyle = `rgba(255,255,255,${.3 * a})`; g.beginPath(); g.arc(x, y, 23 * mix(1.25, 1, a), 0, 7); g.fill(); }
  /* before the cards: the Collections page */
  ask(pre, t) { const g = this.clear(); collections(g); this.fog(cl(pre.open.at(t)), .82, 'c'); const n = Math.round(pre.typed.at(t)); sheet(g, pre.open.at(t), { title: 'New collection', head: ASK.slice(0, n), tail: '', busy: n > 0 && n < ASK.length, n: pre.was(t), key: pre.key.at(t) }, t); this.finger(pre.fx.at(t), pre.fy.at(t), cl(pre.fo.at(t))); }
}
const ASK = NAME.gb + TAIL;
/* the steps before the cards */
class Pre {
  constructor() { const T = x => new Track(x); this.open = T(0); this.typed = T(0); this.key = T(0); this.fx = T(0); this.fy = T(0); this.fo = T(0); this.counts = [{ t: -1e6, n: 20 }]; }
  was(t) { let n; for (const c of this.counts) if (c.t <= t) n = c.n; return n; }
  finger(t, x, y) { this.fx.set(t - .12, x); this.fy.set(t - .12, y); this.fo.tween(t - .12, 1, .1); this.fo.tween(t + .05, 0, .16); }
  show(t) { this.open.go(t, 1, .5, .86); this.typed.tween(t + .75, ASK.length, .9, LIN); }
  hide(t) { this.open.go(t, 0, .4); this.typed.set(t + .4, 0); }
  count(t, n) { this.counts = this.counts.filter(c => c.t < t); this.counts.push({ t, n }); }
  scene(n) { this.finger(.8, 275, 74); this.show(.8); const i = COUNTS.indexOf(n); this.finger(3, 59 + i * 68, 397); this.count(3, n); this.finger(3.7, 327, 397); this.key.tween(3.62, 1, .1); this.key.tween(3.74, 0, .2); this.open.go(3.75, 0, .4); return [[.8, 'Tap ✦'], [1.6, 'Describe'], [3, 'How many'], [3.7, 'Send']]; }
}
const PRE = 3.95;
