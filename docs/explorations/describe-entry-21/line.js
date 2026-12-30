const PG = grey(.06), INK = grey(.88), INK3 = grey(.56), INK4 = grey(.42), BIG = '600 28px', LS = -.5, KEYW = 187, STILL = matchMedia('(prefers-reduced-motion: reduce)').matches;
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);
/* ---- the Collections page ---- */
const TILE_H = 190.4, STEP = 200.4, TILTS = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2]], DROPS = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1]];
function tile(g, id, y, fan) { g.fillStyle = grey(.105); round(g, 24, y, 327, TILE_H, 28); const nw = SIZE['name-' + id][0], cw = SIZE['count-' + id][0], x0 = 24 + (327 - (38 + nw + cw)) / 2; pic(g, 'icon-' + id, x0, y + 22, 24, 24); pic(g, 'name-' + id, x0 + 32, y + 22, nw, 24); pic(g, 'count-' + id, x0 + 38 + nw, y + 22, cw, 24); for (let k = 3; k >= 0; k--) { g.save(); g.translate(110.1 + k * 51.6, y + 72 + DROPS[fan][k] + 42.2); g.rotate(TILTS[fan][k] * Math.PI / 180); pic(g, `mini-${id}-${k}`, -44, -56.33, 88, 112.67); g.restore(); } }
function collections(g) { g.fillStyle = PG; g.fillRect(0, 0, 375, 812); ['all', 'fav', 'c0'].forEach((id, j) => tile(g, id, 238 + j * STEP, j)); g.fillStyle = PG; g.fillRect(0, 0, 375, 100); fade(g, 99.5, 128); pic(g, 'status', 0, 0, 375, 44); pic(g, 'k-close', 24, 50, 48, 48); disc(g, 327, 74, 24, grey(.18)); pic(g, 'g-pencil', 312, 59, 30, 30); text(g, 'Collections', 187.5, 82.5, '700 24px', INK, 1, -.4, 'center'); }
/* the phone's own cursor: blue, 3 points wide. It does not blink while letters come */
const blink = t => { const u = t % 1.06; return u < .53 ? 1 : u < .63 ? 1 - (u - .53) / .1 : u < .96 ? 0 : (u - .96) / .1; };
const caret = (g, x, y, a) => { if (a < .01) return; g.save(); g.globalAlpha *= a; g.fillStyle = '#0a84ff'; round(g, x, y - 25, 3, 32, 1.5); g.restore(); };
function arrow(g, x, y, k, c) { g.save(); g.translate(x, y); g.scale(k, k); g.strokeStyle = c; g.lineWidth = 3.6; g.lineCap = g.lineJoin = 'round'; g.beginPath(); g.moveTo(-2.7, -6.6); g.lineTo(3.9, 0); g.lineTo(-2.7, 6.6); g.stroke(); g.restore(); }


/* ==== the line on the Collections page. One value counts the ideas; the word and the chevron read it ==== */
const EVERY = 2.4, TYPE = .09, TRAVEL = 18, CLEAR = 12, SOFT = 3, LX = 32, LY = [154, 194], AT = 11, SWAP = .26, KEY = 744;
const between = (L, x) => { const i = cl(Math.floor(x), 0, L.length - 1), j = Math.min(L.length - 1, i + 1), p = x - i; return mix(L[i], L[j], L[j] > L[i] ? 1 - (1 - p) ** 3 : p ** 3); };
/* the rule. The first word you write decides. While it can still become "a" or "the", nothing changes */
const START = 'Create a collection ', FIRST = { a: 'for', an: 'for', my: 'for', our: 'for', the: 'from' }, SMALLS = ['of', 'for', 'from'], FINDING = { of: 'Finding', for: 'Finding words for', from: 'Finding words from' };
const smallWord = (text, now = 'of') => { const [w, ...more] = text.toLowerCase().split(' '); return more.length ? FIRST[w] ?? 'of' : Object.keys(FIRST).some(k => k.startsWith(w)) ? now : 'of'; };
class Line {
  constructor({ ideas, tap = 1e6, mine = '' }) {
    Object.assign(this, { ideas, tap, mine }); this.w = ideas.map(wide); this.write = tap + .7; this.kinds = ideas.map(i => smallWord(i + ' ')); this.send = mine ? this.write + mine.length * TYPE + .7 : 1e6;
    const v = this.v = Object.fromEntries(Object.entries({ fog: 0, ed: 0, kb: 0, fo: 0, press: 0, idea: 0, arrow: 1, key: 0, sent: 0, y: 0 }).map(([k, x]) => [k, new Track(x)])); ideas.slice(1).forEach((_, k) => v.idea.go(EVERY * (k + 1), k + 1, .6));
    /* when the small word changes while you write */
    let now = this.kinds.at(-1); this.turns = []; for (let n = 1; n <= mine.length; n++) { const k = smallWord(mine.slice(0, n), now); if (k !== now) this.turns.push([this.write + (n - 1) * TYPE, now, k]); now = k; } this.last = now;
    if (tap < 1e6) { v.fo.tween(tap - .14, 1, .1); v.fo.tween(tap + .05, 0, .16); v.press.tween(tap - .07, 1, .1); v.press.tween(tap, 0, .2); v.fog.tween(tap, 1, .3); v.kb.go(tap, 1, .5, .9); v.ed.tween(tap, 1, .2, LIN); v.arrow.tween(tap, 0, .15); }
    /* you tap Find words: the first line says what happens now */
    if (mine) { const t = this.send; v.y.set(t - .2, 1); v.fo.tween(t - .14, 1, .1); v.fo.tween(t + .05, 0, .16); v.key.tween(t - .06, 1, .09); v.key.tween(t + .02, 0, .2); v.kb.go(t + .05, 0, .44); v.sent.tween(t + .09, 1, .4, LIN); }
  }
  /* the small word at time t: [word, how much]. It fades out, then the next one fades in */
  small(t) {
    const pair = (a, b, u) => a === b ? [[a, 1]] : [[a, 1 - sm(win(u, 0, .5))], [b, sm(win(u, .5, 1))]]; if (t < this.write) { const x = this.v.idea.at(t), i = cl(Math.floor(x + 1e-6), 0, this.kinds.length - 1), j = Math.min(this.kinds.length - 1, i + 1); return pair(this.kinds[i], this.kinds[j], x - i); }
    let e = null; for (const q of this.turns) if (q[0] <= t) e = q; return e ? pair(e[1], e[2], (t - e[0]) / SWAP) : [[this.kinds.at(-1), 1]];
  }
  draw(g, t, S) {
    const v = this.v, ed = v.ed.at(t), n = t < this.write ? 0 : Math.min(this.mine.length, 1 + Math.floor((t - this.write) / TYPE)), own = this.mine.slice(0, n), x = v.idea.at(t), w = between(this.w, x), a = v.arrow.at(t), [y1, y2] = LY, mid = y2 - 10, q = v.sent.at(t), stay = 1 - sm(win(q, 0, .42));
    say(g, START, LX, y1, INK4, stay); for (const [s, k] of this.small(t)) say(g, s, LX + wide(START), y1, INK4, k * stay); if (q > .4) say(g, FINDING[this.last], LX, y1, INK4, sm(win(q, .42, 1)));
    g.save(); const z = 1 - .03 * v.press.at(t), cx = LX + w / 2; g.translate(cx, mid); g.scale(z, z); g.translate(-cx, -mid);
    if (own) say(g, own, LX, y2, INK); else { const c = grey(mix(.88, .3, ed)); this.ideas.forEach((s, i) => { const d = (i - x) * TRAVEL, k = Math.abs(d) / CLEAR, al = STILL ? 1 - sm(Math.abs(i - x) * 2) : 1 - sm(k), b = STILL ? 0 : SOFT * sm(k); if (al < .004) return; if (b > .05) g.filter = `blur(${b * S}px)`; say(g, s, LX, y2 + (STILL ? 0 : d), c, al); g.filter = 'none'; }); }
    if (a > .004) { g.save(); g.globalAlpha = a; arrow(g, LX + w + AT + 4.5, mid + .5, 1, grey(.4)); g.restore(); }
    if (t >= this.tap && t < this.send) caret(g, LX + (n ? wide(own) + 2 : -3), y2, n && n < this.mine.length ? 1 : ed * blink(t - this.tap)); g.restore();
  }
}
/* the page, sharp and under the fog. It stands still, so it is drawn once for each size */
const PAGES = {}; function pages(S) { return PAGES[S] ??= (() => { const [a, p] = leaf(375 * S, 812 * S), [b, q] = leaf(375 * S, 812 * S), [m, s] = leaf(125, 271); p.scale(S, S); collections(p); s.filter = 'blur(2.6px)'; s.drawImage(a, 0, 0, 125, 271); q.scale(S, S); q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); return [a, b]; })(); }
class LineView {
  constructor(host, o, y = 0, h = 812) { this.line = new Line(o); this.y = y; this.h = h; this.cv = document.createElement('canvas'); host.append(this.cv); }
  size(k, dpr) { const S = this.S = Math.round(k * dpr * 100) / 100; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(this.h * S); this.cv.style.width = 375 * k + 'px'; this.cv.style.height = this.h * k + 'px'; this.g = this.cv.getContext('2d', { alpha: false }); this.g.imageSmoothingQuality = 'high'; }
  draw(t) {
    const { g, S, y, h, line } = this, v = line.v, f = v.fog.at(t), [a, b] = pages(S), put = p => g.drawImage(p, 0, -Math.round(y * S)); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; if (f < .996) put(a); g.globalAlpha = f; if (f > .004) put(b); g.globalAlpha = 1; g.setTransform(S, 0, 0, S, 0, -Math.round(y * S));
    line.draw(g, t, S); const d = 420 * (1 - v.kb.at(t)); if (h === 812 && t >= line.tap) { if (d < 400) pic(g, 'keyboard', 0, 477 + d, 375, 335); const q = sm(line.v.sent.at(t)), y = t < line.send ? 433 + d : mix(KEY, 433, v.kb.at(t)); if (y < 845) { g.save(); g.translate(187.5, y); const z = 1 - .03 * v.key.at(t); g.scale(z, z); g.fillStyle = grey(mix(.88, .2, q)); round(g, -KEYW / 2, -28, KEYW, 56, 28); text(g, 'Find words', 0, 6.5, '600 18px', '#0b0b0b', 1 - sm(win(q, 0, .4)), -.1, 'center'); text(g, `Found ${Math.min(20, 1 + Math.floor(Math.max(0, t - line.send - .5) / .09))}`, 0, 6.5, '600 18px', grey(.62), sm(win(q, .5, 1)), -.1, 'center'); g.restore(); } }
    const fo = cl(v.fo.at(t)); if (fo > .004) { g.fillStyle = `rgba(255,255,255,${.3 * fo})`; const f2 = v.y.at(t); g.beginPath(); g.arc(f2 ? 187.5 : 100, f2 ? 433 : 184, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
