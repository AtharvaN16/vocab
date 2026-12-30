const FONT = '-apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui, sans-serif', grey = v => { v = Math.round(v * 255); return `rgb(${v},${v},${v})`; };
const leaf = (w, h) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d'); g.imageSmoothingQuality = 'high'; return [c, g]; };
const [, ruler] = leaf(1, 1), measure = (s, font, ls = 0) => { ruler.font = `${font} ${FONT}`; ruler.letterSpacing = ls + 'px'; return ruler.measureText(s).width; };
function text(g, s, x, y, font, color, a = 1, ls = 0, align = 'left') { if (a < .004) return; g.font = `${font} ${FONT}`; g.letterSpacing = ls + 'px'; g.textAlign = align; g.textBaseline = 'alphabetic'; g.fillStyle = color; const A = g.globalAlpha; g.globalAlpha = A * a; g.fillText(s, x, y); g.globalAlpha = A; }
const lines = (g, s, w, font) => { const out = ['']; s.split(' ').forEach(x => { const n = out.at(-1) ? out.at(-1) + ' ' + x : x; if (measure(n, font) > w && out.at(-1)) out.push(x); else out[out.length - 1] = n; }); return out; };
const round = (g, x, y, w, h, r) => { g.beginPath(); g.roundRect(x, y, w, h, Math.min(r, w / 2, h / 2)); g.fill(); };
const IM = {}; const loadAll = () => Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); IM[k] = i; }));
const pic = (g, n, x, y, w, h, a = 1) => { if (a < .004) return; const A = g.globalAlpha; g.globalAlpha = A * a; g.drawImage(IM[n], x, y, w, h); g.globalAlpha = A; };

/* the words of a card as a picture, sharp and soft; one set for each size on the screen */
const MINI = { w: 60, h: 84.4, pad: 5.2, ws: 8.1, ms: 5.5, ml: 6.6, mw: 48 };
class Faces {
  constructor(S) { this.S = S; this.m = new Map(); this.sh = new Map(); }
  get(kind, F, i, soft) {
    const key = kind + i + (soft ? 's' : ''); let c = this.m.get(key); if (c) return c; const S = this.S, W = F.pill ? measure(WORDS[i][0], `600 ${F.ws}px`) + 8 : F.w, H = F.h;
    if (soft) { const b = this.get(kind, F, i), [cv, g] = leaf((W + 24) * S, (H + 24) * S); g.filter = `blur(${5 * S}px)`; g.drawImage(b.c, 12 * S, 12 * S); c = { c: cv, W: W + 24, H: H + 24, o: 12 }; this.m.set(key, c); return c; }
    const [cv, g] = leaf(W * S, H * S), [word, mean] = WORDS[i]; g.scale(S, S);
    if (F.pill) text(g, word, 4, H / 2 + F.ws * .355, `600 ${F.ws}px`, grey(.88));
    else if (F.only) text(g, word, F.pad, F.pad + F.ws * .86, `700 ${F.ws}px`, grey(.88), 1, -.1);
    else if (F.row) { text(g, word, F.pad, 27, `700 ${F.ws}px`, grey(.88), 1, -.2); text(g, mean, F.pad, 47, `500 ${F.ms}px`, grey(.62)); }
    else { const y = F.pad + F.ws * .8; text(g, word, F.pad, y, `800 ${F.ws}px`, grey(.88), 1, -F.ws * .02); lines(g, mean, F.mw, `600 ${F.ms}px`).forEach((l, j) => text(g, l, F.pad, y + F.ms * .55 + F.ml * (j + 1), `600 ${F.ms}px`, grey(.65), 1, -F.ms * .008)); }
    c = { c: cv, W, H, o: 0 }; this.m.set(key, c); return c;
  }
  /* a soft dark shadow, the size of the card */
  shadow(F) { const k = F.w + '|' + F.h; let c = this.sh.get(k); if (c) return c; const S = this.S, m = 40, [cv, g] = leaf((F.w + 2 * m) * S, (F.h + 2 * m) * S), far = 3000; g.scale(S, S); g.fillStyle = '#000'; g.shadowOffsetX = far * S; for (const [y, b, a] of [[1, 2, .35], [7, 22, .5]]) { g.shadowColor = `rgba(0,0,0,${a})`; g.shadowBlur = b * S; g.shadowOffsetY = y * S; round(g, m - far, m, F.w, F.h, F.r); } this.sh.set(k, cv); return cv; }
}
function drawCard(g, ph, i, P, w, faces) {
  if (P.a < .004 || P.y + P.h < 0 || P.y - P.h > 860 || P.x + P.w < -30 || P.x - P.w > 405) return; const C = ph.C, F = C.face; g.save(); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); const z = P.k * (1 - .03 * P.pr) * (1 + .02 * P.up); g.scale(z, z); g.translate(-P.w / 2, -P.h / 2); g.globalAlpha = P.a;
  if (F.sh || P.mt > .01) { const s = 1 - .8 * P.dm; if (s > .01) { g.globalAlpha = P.a * s; const c = faces.shadow(F.sh ? F : { ...MINI, r: 5 }), W = F.sh ? F.w : 60, H = F.sh ? F.h : 84.4; g.drawImage(c, -40 * P.w / W, -40 * P.h / H, P.w * (1 + 80 / W), P.h * (1 + 80 / H)); g.globalAlpha = P.a; } }
  g.fillStyle = grey(P.g); round(g, 0, 0, P.w, P.h, P.r);
  const put = (c, k, x, y, a) => { if (a < .004) return; g.globalAlpha = P.a * a; g.drawImage(c.c, x - c.o * k, y - c.o * k, c.W * k, c.H * k); g.globalAlpha = P.a; }, base = (1 - .66 * P.dm), sharp = sm(win(P.tx, .35, 1)), soft = sm(win(P.tx, 0, .5)) * (1 - sm(win(P.tx, .55, 1))), main = base * (1 - sm(win(P.op, 0, .5))) * (1 - sm(win(P.mt, 0, .45)));
  if (P.tx > .004 && main > .004) { if (F.pill) { const c = faces.get('f', F, i), k = P.h / F.h; put(c, k, (P.w - c.W * k) / 2, 0, sharp * main); if (soft > .004) put(faces.get('f', F, i, 1), k, (P.w - c.W * k) / 2, 0, soft * main); } else { const k = P.op > .001 ? 1 : P.w / F.w; put(faces.get('f', F, i), k, 0, 0, sharp * main); if (soft > .004) put(faces.get('f', F, i, 1), k, 0, 0, soft * main); } }
  if ((P.mt > .01 && P.mt < .999) || (P.op > .01 && P.op < .999)) { g.beginPath(); g.roundRect(0, 0, P.w, P.h, Math.min(P.r, P.h / 2)); g.clip(); }
  if (P.op > .3) put(faces.get('o', C.open, i), P.w / C.open.w, 0, 0, sm(win(P.op, .4, 1)) * sharp);
  if (P.mt > .01) put(faces.get('m', MINI, i), P.w / 60, 0, 0, sm(win(P.mt, .4, 1))); if (C.deco) { g.globalAlpha = P.a * (1 - sm(win(P.mt, 0, .4))) * sm(P.tx || 0); C.deco(g, i, P, w); }
  g.restore();
}
const disc = (g, x, y, r, c) => { g.fillStyle = c; g.beginPath(); g.arc(x, y, r, 0, 7); g.fill(); };
function glyph(g, n, x, y, c, s = 1) { g.save(); g.translate(x, y); g.scale(s, s); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = g.lineJoin = 'round'; g.beginPath(); if (n === 'x') { g.moveTo(-6.5, -6.5); g.lineTo(6.5, 6.5); g.moveTo(6.5, -6.5); g.lineTo(-6.5, 6.5); } if (n === 'check') { g.moveTo(-7.5, .8); g.lineTo(-2.4, 6); g.lineTo(7.8, -5.8); } if (n === 'up') { g.moveTo(0, 7.5); g.lineTo(0, -7); g.moveTo(-6.3, -1); g.lineTo(0, -7.3); g.lineTo(6.3, -1); } if (n === 'undo') { g.lineWidth = 3.2; g.moveTo(-3.2, -8.6); g.lineTo(-7.8, -4); g.lineTo(-3.2, .6); g.moveTo(-7.2, -4); g.lineTo(2.4, -4); g.arc(2.4, 1.2, 5.2, -Math.PI / 2, Math.PI / 2); g.lineTo(-2.6, 6.4); } g.stroke(); g.restore(); }
const fade = (g, y0, y1, a = 1, v = 15) => { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(${v},${v},${v},${a * (1 - sm(j / 10))})`); g.fillStyle = m; g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); };
function capsule(g, x, y, w, label, on, a, press = 0, off) { if (a < .004) return; g.save(); g.globalAlpha *= a; g.translate(x, y); const k = 1 - .03 * press; g.scale(k, k); g.fillStyle = on ? grey(.88) : grey(.2); round(g, -w / 2, -28, w, 56, 28); text(g, label, 0, 6.5, '600 18px', on ? '#0b0b0b' : grey(off ? .4 : .88), 1, -.1, 'center'); g.restore(); }
/* the Collections page; own = the new tile */
const TILE_H = 190.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2], [5, -2, 4, -6]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1], [0, 2, -1, 4]];
function tile(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(24 + 56.1 + 30 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
function collections(g, own, count) {
  g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); if (own) { tile(g, 'c0', 130, 1); tile(g, 'c1', 330, 0); g.fillStyle = grey(.105); round(g, 24, SAVED_Y, 327, TILE_H, 28); const nw = measure('British slang', '600 20px', -.3), cw = measure(String(count), '600 20px'), x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-c4', x0, SAVED_Y + 22, 24, 24); text(g, 'British slang', x0 + 32, SAVED_Y + 41, '600 20px', grey(.88), 1, -.3); text(g, String(count), x0 + 38 + nw, SAVED_Y + 41, '600 20px', grey(.4)); } else { tile(g, 'all', 130, 0); tile(g, 'fav', 330.4, 1); tile(g, 'c0', 530.8, 2); tile(g, 'c1', 731.2, 3); }
  g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 20, 50, 48, 48); text(g, 'Collections', 187.5, 81, '700 20px', grey(.88), 1, -.3, 'center'); disc(g, 331, 74, 24, grey(.18)); pic(g, 'g-pencil', 316, 59, 30, 30); disc(g, 275, 74, 24, grey(.18)); pic(g, 's-ask', 256, 55, 38, 38, .9);
}
class Easel {
  constructor(host) { this.cv = document.createElement('canvas'); host.append(this.cv); this.g = this.cv.getContext('2d', { alpha: false }); }
  size(css, faces) { this.faces = faces; const S = this.S = faces.S; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(812 * S); this.cv.style.width = 375 * css + 'px'; this.cv.style.height = 812 * css + 'px'; this.g.imageSmoothingQuality = 'high'; }
  choose(ph, t) {
    const g = this.g, w = ph.was(t), C = ph.C, sv = ph.sv.at(t), al = 1 - sm(win(sv, 0, .45)), ch = ph.ch.at(t), key = ph.key.at(t); ph.sv.last = sv; g.setTransform(this.S, 0, 0, this.S, 0, 0); g.globalAlpha = 1; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812);
    const all = ph.ids.map(i => { const P = ph.pose(i, t); return [ph.z(i, w, P), i, P]; }).sort((a, b) => a[0] - b[0]), veil = ph.veil.at(t), low = w.view === 'choose' ? all.filter(a => a[0] < 1000) : all, high = w.view === 'choose' ? all.filter(a => a[0] >= 1000) : [];
    C.under?.(ph, g, t, w, al); if (sv < .02) low.forEach(([, i, P]) => drawCard(g, ph, i, P, w, this.faces));
    if (veil > .004) { g.globalAlpha = .74 * veil; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; }
    if (al > .004) { g.globalAlpha = al; g.fillStyle = grey(.06); g.fillRect(0, 0, 375, 100); fade(g, 99.5, 124); fade(g, 812, 640, .97); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 20, 50, 48, 48); text(g, 'British slang', 187.5, 81, '700 20px', grey(.88), 1, -.3, 'center'); const un = ph.un.at(t); if (un > .004) { g.globalAlpha = al * un; disc(g, 331, 74, 24, grey(.18)); glyph(g, 'undo', 331, 75, grey(.88)); } g.globalAlpha = al;
      const wait = t - ph.t0; if (ch < .99 && w.view === 'choose' && wait > 0) { const pulse = .62 + .38 * Math.cos((wait - .7) * 4.2); text(g, `Finding ${ph.N} words`, 187.5, 751, '600 18px', grey(.62), (1 - ch) * pulse * win(wait, .15, .5), -.1, 'center'); }
      this.keys(ph, w, t).forEach(k => { const hot = ph.hot === k.x ? key : ph.hot === undefined && k.on ? key : 0; if (k.glyph) { g.globalAlpha = al * ch; disc(g, k.x, 744, 28 * (1 + .06 * k.lit - .04 * hot), grey(mix(.2, .88, k.lit))); glyph(g, k.glyph, k.x, 744, grey(mix(.88, .05, k.lit)), 1.1); g.globalAlpha = al; } else capsule(g, k.x, 744, k.w, k.label, k.on, ch, hot, k.off); }); g.globalAlpha = 1; }
    if (sv > .002) { const [c, q] = this.back ??= leaf(1, 1); if (c.width !== this.cv.width) { c.width = this.cv.width; c.height = this.cv.height; } q.setTransform(this.S, 0, 0, this.S, 0, 0); collections(q, w.view === 'saved', ph.kept(w).length); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = sm(win(sv, .1, .9)); g.drawImage(c, 0, 0); g.globalAlpha = 1; g.setTransform(this.S, 0, 0, this.S, 0, 0); if (sv >= .02) low.forEach(([, i, P]) => drawCard(g, ph, i, P, w, this.faces)); }
    high.forEach(([, i, P]) => drawCard(g, ph, i, P, w, this.faces)); this.finger(ph.fx.at(t), ph.fy.at(t), cl(ph.fo.at(t)));
  }
  keys(ph, w, t) { return ph.C.keys ? ph.C.keys(ph, w, t) : [{ x: 187.5, w: 190, label: `Save ${ph.kept(w).length}`, on: 1, off: !ph.kept(w).length, do: t => ph.save(t) }]; }
  finger(x, y, a) { if (a < .004) return; const g = this.g; g.globalAlpha = 1; g.fillStyle = `rgba(255,255,255,${.3 * a})`; g.beginPath(); g.arc(x, y, 23 * mix(1.25, 1, a), 0, 7); g.fill(); }
  /* before the cards: the Collections page and the sheet to describe a collection */
  ask(pre, t) {
    const g = this.g, o = pre.open.at(t); g.setTransform(this.S, 0, 0, this.S, 0, 0); g.globalAlpha = 1; collections(g); if (o > .004) {
      g.globalAlpha = .78 * cl(o); g.fillStyle = grey(.04); g.fillRect(0, 0, 375, 812); g.globalAlpha = 1; pic(g, 'keyboard', 0, 477 + 345 * (1 - cl(o)), 375, 335);
      const w = mix(126, 359, o), h = mix(37, 396, o), y = mix(11, 44, o), a = sm(win(o, .55, .95)); g.save(); g.fillStyle = '#000'; round(g, 187.5 - w / 2, y, w, h, mix(18, 34, cl(o))); g.clip(); g.globalAlpha = a;
      if (a > .004) { text(g, 'New collection', 32, 84, '700 20px', grey(.88), 1, -.3); disc(g, 330, 77, 24, grey(.88)); glyph(g, 'x', 330, 77, '#0b0b0b', .92); g.fillStyle = grey(.13); round(g, 16, 111, 343, 320, 28);
        const n = Math.round(pre.typed.at(t)), s = ASK.slice(0, n), blink = Math.floor(t * 1.9) % 2 === 0; if (!n) text(g, 'Describe the words', 34, 157, '700 30px', grey(.36), 1, -.6); else text(g, s, 34, 157, '700 30px', grey(.74), 1, -.6); if (blink || (n && n < ASK.length)) { g.fillStyle = '#3b7bff'; round(g, 34 + (n ? measure(s, '700 30px', -.6) + 1 : 0), 130, 3, 35, 1.5); }
        text(g, 'How many', 34, 362, '600 15px', grey(.56)); COUNTS.forEach((c, i) => { const on = pre.was(t) === c, x = 28 + i * 68; g.fillStyle = grey(on ? .88 : .2); round(g, x, 375, 62, 44, 22); text(g, String(c), x + 31, 403, '700 18px', on ? '#0b0b0b' : grey(.74), 1, 0, 'center'); });
        const r = n > 0; disc(g, 327, 397, 22 * (1 - .05 * pre.key.at(t)), r ? '#A89ACC' : grey(.2)); glyph(g, 'up', 327, 397, r ? '#000' : grey(.5), .95); } g.restore(); }
    g.globalAlpha = 1; this.finger(pre.fx.at(t), pre.fy.at(t), cl(pre.fo.at(t)));
  }
}
const ASK = 'British slang', COUNTS = [10, 20, 30];
/* the steps before the cards */
class Pre {
  constructor() { const T = x => new Track(x); this.open = T(0); this.typed = T(0); this.key = T(0); this.fx = T(0); this.fy = T(0); this.fo = T(0); this.counts = [{ t: -1e6, n: 20 }]; this.sent = Infinity; }
  was(t) { let n; for (const c of this.counts) if (c.t <= t) n = c.n; return n; }
  finger(t, x, y) { this.fx.set(t - .12, x); this.fy.set(t - .12, y); this.fo.tween(t - .12, 1, .1); this.fo.tween(t + .05, 0, .16); }
  show(t, own) { this.open.go(t, 1, .5, .86); this.typed.tween(t + .75, ASK.length, .9, LIN); }
  hide(t) { this.open.go(t, 0, .4); this.typed.set(t + .4, 0); }
  count(t, n) { this.counts = this.counts.filter(c => c.t < t); this.counts.push({ t, n }); }
  scene(n) { this.finger(.8, 275, 74); this.show(.8); const i = COUNTS.indexOf(n); this.finger(3, 59 + i * 68, 397); this.count(3, n); this.finger(3.7, 327, 397); this.key.tween(3.62, 1, .1); this.key.tween(3.74, 0, .2); this.open.go(3.75, 0, .4); this.sent = 3.95; return [[.8, 'Tap ✦'], [1.6, 'Describe'], [3, 'How many'], [3.7, 'Send']]; }
}
const PRE = 3.95;
