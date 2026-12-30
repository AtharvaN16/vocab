/* ==== seven ways to show that you can tap the sentence. All of them run on one clock ==== */
const FIRST = 'Create a collection of', IDEAS = ['wine terms', 'old insults', 'words for rain'], MINE = 'British slang', BIG = '600 28px', LS = -.5, KEYW = 187;
const say = (g, s, x, y, c, a = 1) => text(g, s, x, y, BIG, c, a, LS), wide = s => measure(s, BIG, LS);
const SWAP = [1.7, 3.4], TAP = 5.4, WRITE = TAP + .75, END = 8.4, B = { rest: 0, tap: TAP, end: END };
/* where the sentence is, how it starts, and what each idea adds to it */
const PLAIN = { x: 32, y1: 154, y2: 194, first: FIRST, ink: .88 };
const WAYS = {
  today: { name: 'Today', line: 'Nothing says that you can tap. Bright words look like a title.' },
  cursor: { name: 'Cursor', line: 'Says “write here”. The ideas type themselves. Nothing is added.', ink: .6 },
  key: { name: 'Grey key', line: 'The idea lies in a grey key, like the other keys in the app. The key grows as you write.', x: 48, y2: 202 },
  tile: { name: 'Tile', line: 'The sentence is the first tile. You already tap the tiles below it.', x: 48, y1: 160, y2: 200 },
  plus: { name: 'Plus', line: 'A round key at the end. After the tap it turns into the X, to stop.' },
  pencil: { name: 'Pencil', line: 'Says “change this”. But the pencil at the top already means something else.' },
  words: { name: 'Other words', line: 'Only the first line changes: it tells you what to do.', first: 'Write an idea, like' },
};
/* the letters of the idea that types itself: [idea, how many letters] */
const DEL = .032, ADD = .068, GAP_ = .14;
function typing(t) {
  let i = 0, n = IDEAS[0].length; for (const [k, s] of SWAP.entries()) { if (t < s) break; const old = IDEAS[k].length, d = t - s, out = old * DEL; if (d < out) return [k, old - Math.floor(d / DEL), 1]; i = k + 1; n = Math.min(IDEAS[i].length, Math.max(0, Math.floor((d - out - GAP_) / ADD))); if (n < IDEAS[i].length) return [i, n, 1]; }
  if (t >= TAP) { const d = t - TAP; n = Math.max(0, n - Math.floor(d / .018)); return [i, n, n ? 1 : 0]; } return [i, n, 0];
}
/* when the last idea was complete: the cursor starts to blink from there */
const written = t => { const k = SWAP.findLastIndex(s => s <= t); return k < 0 ? 0 : SWAP[k] + IDEAS[k].length * DEL + GAP_ + IDEAS[k + 1].length * ADD; };
/* what fades: which idea shows, and how much */
function fading(t) { let i = 0; for (const [k, s] of SWAP.entries()) { if (t < s) break; const u = (t - s) / .7; if (u < .5) return [k, 1 - sm(u * 2)]; i = k + 1; if (u < 1) return [i, sm(u * 2 - 1)]; } return [i, 1]; }
/* the width of the idea, on a spring: the key and the pencil follow it */
const ROOM = new Track(0); let ready = false;
function measureAll() { if (ready) return; ready = true; ROOM.x0 = wide(IDEAS[0]); SWAP.forEach((s, k) => ROOM.go(s + .3, wide(IDEAS[k + 1]), .4)); }
const V = Object.fromEntries(Object.entries({ fog: 0, ed: 0, kb: 0, fo: 0, press: 0, turn: 0, line: 0 }).map(([k, x]) => [k, new Track(x)]));
V.fo.tween(TAP - .14, 1, .1); V.fo.tween(TAP + .05, 0, .16); V.press.tween(TAP - .07, 1, .1); V.press.tween(TAP, 0, .2); V.fog.tween(TAP, 1, .3); V.kb.go(TAP, 1, .5, .9); V.ed.tween(TAP, 1, .2, LIN); V.turn.go(TAP, 1, .36, .8); V.line.tween(TAP, 1, .36, LIN);
const typed = t => Math.max(0, Math.min(MINE.length, Math.floor((t - WRITE) / .075)));
/* the phone's own cursor: blue, 3 points wide. It does not blink while letters come */
const blink = t => { const u = t % 1.06; return u < .53 ? 1 : u < .63 ? 1 - (u - .53) / .1 : u < .96 ? 0 : (u - .96) / .1; };
const caret = (g, x, y, a) => { if (a < .01) return; g.save(); g.globalAlpha *= a; g.fillStyle = '#0a84ff'; round(g, x, y - 25, 3, 32, 1.5); g.restore(); };
const grow = (g, x, y, k, f) => { g.save(); g.translate(x, y); g.scale(k, k); g.translate(-x, -y); f(); g.restore(); };

function sentence(g, id, t) {
  const C = { ...PLAIN, ...WAYS[id] }, at = n => V[n].at(t), ed = at('ed'), n = typed(t), after = t >= TAP, press = 1 - .03 * at('press'), room = ROOM.at(t); let [i, a] = fading(t); const [ti, tn, busy] = typing(t);
  const words = n ? wide(MINE.slice(0, n)) : 0, own = n ? MINE.slice(0, n) : '', y = C.y2;
  const draw = () => {
    if (id === 'words') { const l = at('line'); say(g, C.first, C.x, C.y1, INK4, 1 - sm(l * 2)); say(g, FIRST, C.x, C.y1, INK4, sm(l * 2 - 1)); } else say(g, FIRST, C.x, C.y1, INK4);
    if (id === 'cursor') { /* the cursor is always there: it writes the ideas, and then it is yours */
      if (own) say(g, own, C.x, y, INK); else if (tn) say(g, IDEAS[ti].slice(0, tn), C.x, y, grey(C.ink)); const x = own ? words : tn ? wide(IDEAS[ti].slice(0, tn)) : 0; caret(g, C.x + x + (x ? 2 : -3), y, busy || (own && n < MINE.length) ? 1 : blink(after ? t - TAP : t - written(t))); return;
    }
    if (id === 'key') { const W = (t < WRITE ? room : KEYROOM.at(t)) + 32; g.fillStyle = grey(.18); round(g, 32, y - 32, W, 44, 22); }
    if (own) say(g, own, C.x, y, INK); else say(g, IDEAS[i], C.x, y, grey(mix(C.ink, id === 'key' || id === 'tile' ? .42 : .3, ed)), a);
    if (after) caret(g, C.x + (own ? words + 2 : -3), y, own && n < MINE.length ? 1 : ed * blink(t - TAP));
    if (id === 'pencil') pic(g, 'g-pencil', C.x + room + 7, y - 25, 32, 32, 1 - sm(ed * 1.6));
  };
  if (id === 'tile') grow(g, 187.5, 172, press, () => { g.fillStyle = grey(.105); round(g, 24, 116, 327, 112, 28); draw(); }); else if (id === 'key') grow(g, 32 + room / 2, y - 10, press, draw); else draw();
  if (id === 'plus') grow(g, 327, 174, press, () => { disc(g, 327, 174, 24, grey(.18)); g.save(); g.translate(327, 174); g.rotate((at('turn') + 1) * Math.PI / 4); glyph(g, 'x', 0, 0, INK, .92); g.restore(); });
}
/* the grey key follows your letters */
const KEYROOM = new Track(0); function room2() { KEYROOM.x0 = wide(IDEAS[2]); const w = n => wide(MINE.slice(0, n)) + 7; KEYROOM.go(WRITE, w(4), .24); for (let n = 5; n <= MINE.length; n++) KEYROOM.tween(WRITE + (n - 1) * .075, w(n), .075, LIN); }

/* the page, sharp and under the fog. It stands still, so it is drawn once for each size */
const PAGES = {}; function pages(S) { return PAGES[S] ??= (() => { const [a, p] = leaf(375 * S, 812 * S), [b, q] = leaf(375 * S, 812 * S), [m, s] = leaf(125, 271); p.scale(S, S); collections(p); s.filter = 'blur(2.6px)'; s.drawImage(a, 0, 0, 125, 271); q.scale(S, S); q.drawImage(m, 0, 0, 375, 812); q.globalAlpha = .82; q.fillStyle = PG; q.fillRect(0, 0, 375, 812); q.globalAlpha = 1; pic(q, 'status', 0, 0, 375, 44); return [a, b]; })(); }
/* one picture of the screen, or a part of it: from line y, h high */
class View {
  constructor(host, y = 0, h = 812) { this.y = y; this.h = h; this.cv = document.createElement('canvas'); host.append(this.cv); }
  size(k, dpr) { const S = this.S = Math.round(k * dpr * 100) / 100; this.cv.width = Math.round(375 * S); this.cv.height = Math.round(this.h * S); this.cv.style.width = 375 * k + 'px'; this.cv.style.height = this.h * k + 'px'; this.g = this.cv.getContext('2d', { alpha: false }); this.g.imageSmoothingQuality = 'high'; }
  draw(id, t) {
    measureAll(); const { g, S, y, h } = this, f = V.fog.at(t), [a, b] = pages(S), put = p => g.drawImage(p, 0, -Math.round(y * S)); g.setTransform(1, 0, 0, 1, 0, 0); g.globalAlpha = 1; if (f < .996) put(a); g.globalAlpha = f; if (f > .004) put(b); g.globalAlpha = 1; g.setTransform(S, 0, 0, S, 0, -Math.round(y * S));
    sentence(g, id, t); const d = 420 * (1 - V.kb.at(t)); if (h === 812 && d < 400) { pic(g, 'keyboard', 0, 477 + d, 375, 335); capsule(g, 187.5, 433 + d, KEYW, 'Find words', 1, 1); }
    const fo = cl(V.fo.at(t)); if (fo > .004) { const x = id === 'plus' ? 327 : 100, q = id === 'plus' ? 174 : id === 'key' || id === 'tile' ? 190 : 184; g.fillStyle = `rgba(255,255,255,${.3 * fo})`; g.beginPath(); g.arc(x, q, 23 * mix(1.25, 1, fo), 0, 7); g.fill(); }
  }
}
