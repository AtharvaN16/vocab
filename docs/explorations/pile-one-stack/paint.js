/* The cards are pictures of the real app, sharp and in a few steps of blur. A frame only places and blends them. */
const ROOM = 64, SOFT = [0, 1, 2, 4, 8], PAGE = 'rgb(26,26,26)', leaf = (w, h, o) => { const c = document.createElement('canvas'); c.width = Math.max(1, Math.ceil(w)); c.height = Math.max(1, Math.ceil(h)); const g = c.getContext('2d', o); g.imageSmoothingQuality = 'high'; return [c, g]; };
const el = (cls, style = '', html = '', tag = 'div') => { const e = document.createElement(tag); e.className = cls; e.style.cssText = style; e.innerHTML = html; return e; };
let ART = {};
async function readArt() { ART = Object.fromEntries(await Promise.all(Object.entries(IMG).map(async ([k, src]) => { const i = new Image(); i.src = src; await i.decode(); return [k, i]; }))); }
function pictures(S) {
  const W = (OW + 2 * ROOM) * S, H = (OH + 2 * ROOM) * S, body = g => { g.beginPath(); g.roundRect(0, 0, OW, OH, 28); };
  const [cast, c] = leaf(W, H); c.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); c.shadowOffsetX = 3000 * S; c.shadowOffsetY = 10 * S; c.shadowBlur = 40 * S; c.shadowColor = 'rgba(0,0,0,.35)'; c.beginPath(); c.roundRect(-3000, 0, OW, OH, 28); c.fill(); c.shadowColor = 'transparent'; const [ring, r] = leaf(W, H); r.drawImage(cast, 0, 0); r.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); r.globalCompositeOperation = 'destination-out'; body(r); r.fill();
  const soften = base => SOFT.map(b => { if (!b) return base; const [d, q] = leaf(W, H); q.filter = `blur(${b * S}px)`; q.drawImage(base, 0, 0); return d; }), face = (n, o) => { const [d, q] = leaf(W, H); q.drawImage(cast, 0, 0); q.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); body(q); q.fillStyle = 'rgb(38,38,38)'; q.fill(); q.save(); q.clip(); q.drawImage(ART[`c${n}${o}`], 0, 0, OW, OH); q.restore(); return d; };
  const [lid, l] = leaf(W, H); l.setTransform(S, 0, 0, S, ROOM * S, ROOM * S); l.fillStyle = '#000'; body(l); l.fill();
  return { S, ring, lid: soften(lid), cards: REST.map((_, n) => [soften(face(n, 0)), face(n, 1)]) };
}
class Easel {
  constructor(host, big) { this.big = big; this.cv = el('a', '', '', 'canvas'); host.append(this.cv); this.g = this.cv.getContext('2d', { alpha: false }); this.from = big ? 0 : 196; this.H = big ? 812 : 616; this.f = leaf(1, 1); this.m = leaf(1, 1); this.u = leaf(1, 1); }
  size(css, set) { this.set = set; const S = this.S = set.S, w = Math.round(375 * S), h = Math.round(this.H * S); [this.cv, this.f[0], this.m[0], this.u[0]].forEach(c => { c.width = w; c.height = h; }); this.cv.style.width = 375 * css + 'px'; this.cv.style.height = this.H * css + 'px'; [this.g, this.f[1], this.m[1], this.u[1]].forEach(g => g.imageSmoothingQuality = 'high'); }
  base(g) { g.setTransform(this.S, 0, 0, this.S, 0, -this.from * this.S); }
  wipe(g) { g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; g.globalCompositeOperation = 'source-over'; g.clearRect(0, 0, this.cv.width, this.cv.height); }
  clean() { const g = this.g; this.base(g); g.globalAlpha = 1; g.fillStyle = PAGE; g.fillRect(0, 0, 375, 812); }
  away(P) { return P.y - 260 * P.k > 850 || P.y + 260 * P.k < 100 || P.x + 190 * P.k < -30 || P.x - 190 * P.k > 405 || P.a < .004; }
  stamp(g, pic, P, pr = 0) { this.base(g); g.translate(P.x, P.y); g.rotate(P.l * Math.PI / 180); const k = P.k * (1 - .025 * pr); g.scale(k, k); g.drawImage(pic, -OW / 2 - ROOM, -OH / 2 - ROOM, OW + 2 * ROOM, OH + 2 * ROOM); }
  level(b) { b = cl(b, 0, 8); const i = Math.min(SOFT.length - 2, SOFT.findLastIndex(r => r <= b)); return [i, b > .01 ? (b - SOFT[i]) / (SOFT[i + 1] - SOFT[i]) : 0]; }
  card(g, P, pr = 0) {
    if (this.away(P)) return; const [soft, open] = this.set.cards[P.n], [i, u] = this.level(P.bl), foot = P.n === N - 1 ? 1 : smooth(P.o, .4, .96), apart = P.a < .996 || P.dim > .004, G = apart ? this.u[1] : g; if (apart) this.wipe(G);
    this.stamp(G, P.bl < .01 && foot > .996 ? open : soft[i], P, pr); if (u > .004) { G.globalAlpha = u; this.stamp(G, soft[i + 1], P, pr); G.globalAlpha = 1; } if (foot > .004 && foot <= .996 || foot > .996 && P.bl >= .01) { G.globalAlpha = foot * (1 - cl(P.bl / 6)); this.stamp(G, open, P, pr); G.globalAlpha = 1; }
    if (P.sh > .004) { G.globalAlpha = P.sh; this.stamp(G, this.set.lid[0], P, pr); G.globalAlpha = 1; }
    if (apart) { g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = P.a * (1 - P.dim); g.drawImage(this.u[0], 0, 0); g.globalAlpha = 1; }
  }
  scene(s, pr) {
    const g = this.g, solo = s.pile.length && s.pile[0].dim > .004;
    if (solo) { const [c, m] = this.m; this.wipe(m); s.pile.forEach(P => this.card(m, { ...P, dim: 0 })); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1 - s.pile[0].dim; g.drawImage(c, 0, 0); g.globalAlpha = 1; } else s.pile.forEach(P => this.card(g, P, pr[P.n]));
    if (!s.front.length) return; if (!s.lids.length) { s.front.forEach(P => this.card(g, P, pr[P.n])); return; }
    const [c, f] = this.f, [mc, m] = this.m; this.wipe(f); s.front.forEach(P => this.card(f, P, pr[P.n]));
    if (s.shade) { f.globalCompositeOperation = 'source-atop'; f.globalAlpha = s.a; s.lids.forEach(P => this.stamp(f, this.set.ring, P)); f.globalAlpha = 1; }
    this.wipe(m); m.globalCompositeOperation = 'lighter'; const [i, u] = this.level(s.blur); s.lids.forEach(P => { m.globalAlpha = 1 - u; this.stamp(m, this.set.lid[i], P); if (u > .004) { m.globalAlpha = u; this.stamp(m, this.set.lid[i + 1], P); } }); m.globalAlpha = 1; m.globalCompositeOperation = 'source-over';
    f.setTransform(1, 0, 0, 1, 0, 0); f.globalCompositeOperation = 'destination-out'; f.globalAlpha = s.a; f.drawImage(mc, 0, 0); f.globalAlpha = 1; f.globalCompositeOperation = 'source-over'; g.setTransform(1, 0, 0, 1, 0, 0); g.drawImage(c, 0, 0);
  }
  /* the last picture, on top, fading out: only for reduced motion */
  over(s, a) { const g = this.g, [c, f] = this.f; this.base(f); f.globalAlpha = 1; f.fillStyle = PAGE; f.fillRect(0, 0, 375, 812); s.pile.forEach(P => this.card(f, P)); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = a; g.drawImage(c, 0, 0); g.globalAlpha = 1; }
  edges(fx, fy, fo, foot = 1) {
    const g = this.g; this.base(g); const fade = (y0, y1) => { const m = g.createLinearGradient(0, y0, 0, y1); for (let j = 0; j <= 10; j++) m.addColorStop(j / 10, `rgba(26,26,26,${1 - sm(j / 10)})`); g.fillStyle = m; g.fillRect(0, Math.min(y0, y1), 375, Math.abs(y1 - y0)); }; g.fillStyle = PAGE; g.fillRect(0, 0, 375, 162.5); fade(162, 213); fade(812, 812 - mix(26, 90, cl(foot))); if (this.big) { g.globalCompositeOperation = 'lighten'; g.drawImage(ART.top, 0, 0, 375, 220); g.drawImage(ART.status, 0, 0, 375, 44); g.globalCompositeOperation = 'source-over'; }
    if (fo > .004) { g.fillStyle = `rgba(255,255,255,${.3 * fo})`; g.beginPath(); g.arc(fx, fy, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
