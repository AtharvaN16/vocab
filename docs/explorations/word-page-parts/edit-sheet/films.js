/* ---- sizes from the app: the pile (PilePlan), the open card, the bottom sheet (8 pt in, 32 pt corners) ---- */
const SMALL = 244 / 327, SIDE = [146, 229], LEAN = [-3, 2.5, -2.5, 3, -3.5], DOWN = 335, KEYS = 477, SB = 804, MINI = 92 / 327, DRAWER = bez(.32, .72, 0, 1), TILE = 40, GAP = 8, PLUS = 31;
const VOID = {}, WORDS = { S: 'Hopeful, buoyant, optimistic, ruddy, rosy, confident', A: 'Despondent, gloomy, pallid, wan' }, SYN = ['Hopeful', 'Buoyant', 'Optimistic', 'Ruddy', 'Rosy', 'Confident'];
const TEXT = { D1: 'Cheerfully hopeful, even when things look bad.', D2: 'Of a deep blood red.', D3: 'Flushed with health; ruddy.' }, EXAMPLE = 'A sanguine light filled the hall at dusk.', IDS = ['D1', 'D2', 'D3', 'S', 'A'];
const NAMES = ['Rewrite in another way', 'Make it simpler', 'Make it shorter', 'Add more detail'], BUSY = 'Making it simpler…', ASK = 'What should change?';
/* the app's sheet curve */
Track.prototype.sheet = function (t, to, r = .5) { return this.add({ t, k: 'f', f: DRAWER, to, r }); };
const step0 = step; step = (e, x, v, t) => e && e.k === 'f' ? [mix(x, e.to, e.f(cl((t - e.t) / e.r))), 0] : step0(e, x, v, t);
const turned = (x, y, l) => { const a = l * Math.PI / 180; return [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)]; };
const way = id => Math.max(104, (73 + (TEXT[id] ? tall('d', TEXT[id]) - 4 : tall('o', WORDS[id]) - 4)) * SMALL + 22);
const slot = (order, id) => { let y = 223; for (const o of order) { if (o === id) break; y += way(o); } const n = order.indexOf(id); return { x: SIDE[n % 2], y: y + 471 * SMALL / 2, k: SMALL, H: 471, l: LEAN[n], open: 0, mini: 0, hi: 0 }; };
const OPEN = { x: 187.5, y: 475.5, k: 1, H: 471, l: 0, open: 1, hi: 1 };

/* ---- one idea over time. Every value is a track, so any moment can be drawn again ---- */
class Film {
  constructor(id) {
    const T = x => new Track(x); this.id = id; this.beats = [[0, 'The word page']]; this.taps = []; this.order = [[-1, IDS]]; this.txt = [[-1, TEXT.D2, 0]]; this.busy = []; this.c = {}; this.f = { D2: T(0), S: T(0) }; this.z = [];
    for (const n of 'fog on kb sh fo car think mode grow tag hover swap gone load'.split(' ')) this[n] = T(0); this.fx = T(200); this.fy = T(700); this.H = T(FILM[id].h);
    for (const i of IDS) { const p = slot(IDS, i), c = this.c[i] = {}; for (const n in p) c[n] = T(p[n]); c.s = T(0); } this.end = 11.6; FILM[id].play(this);
  }
  go(t, id, to, r = .42) { for (const n in to) n === 'hi' ? this.c[id].hi.ease(t, to.hi, .3) : this.c[id][n].go(t, to[n], r); }
  beat(t, say) { this.beats.push([t, say]); }
  finger(t, x, y) { this.fx.set(t - .16, x); this.fy.set(t - .16, y); this.fo.ramp(t - .16, 1, .12); }
  off(t) { this.fo.ramp(t, 0, .16); }
  /* a place on a card, in points of the open card */
  at(t, id, x, y) { const c = this.c[id], k = c.k.at(t), [a, b] = turned((x - 163.5) * k, (y - c.H.at(t) / 2) * k, c.l.at(t)); return [c.x.at(t) + a, c.y.at(t) + b]; }
  hold(t, id, x, y, say, keep) { this.finger(t, ...this.at(t, id, x, y)); this.c[id].s.go(t, 1, .14); this.c[id].s.go(t + .35, 0, .26); this.beat(t, say); if (!keep) this.off(t + .6); return t + .35; }
  tap(t, id, x, y, say) { this.finger(t, x, y); this.off(t + .06); this.taps.push([t, id]); this.beat(t, say); }
  /* the held card comes to the front, and the page behind goes into the fog */
  up(t, pose, id = 'D2') { this.f[id].ease(t, 1, .09); this.fog.ease(t, 1, .45); this.on.ease(t + .1, 1, .22); this.go(t, id, pose); }
  close(t, id = 'D2') { this.sh.sheet(t, 0, .4); this.kb.sheet(t, 0, .4); this.car.ease(t, 0, .12); this.fog.ease(t, 0, .7); this.on.ease(t, 0, .16); this.go(t, id, slot(this.now(t), id)); this.f[id].ease(t + .34, 0, .16); }
  now(t) { return this.order.findLast(o => o[0] <= t)[1]; }
  text(t) { return this.txt.findLast(o => o[0] <= t); }
  keys(t, on) { this.kb.sheet(t, on, on ? .42 : .36); this.car.ease(on ? t + .22 : t, on, .12); }
  /* write in place: some letters go, others come */
  edit(t, cur, back, more) { let x = this.text(t)[1], i = cur; this.txt.push([t, x, i]); let u = t + .75; for (let n = 0; n < back; n++, u += .075) { x = x.slice(0, i - 1) + x.slice(i); i--; this.txt.push([u, x, i]); } u += .12; for (const c of more) { x = x.slice(0, i) + c + x.slice(i); i++; this.txt.push([u, x, i]); u += .095; } return u; }
  /* the app's own rewrite: the text goes quiet, then the new words come at the same place */
  ai(t, to, d = 1.05) { this.busy.push([t, t + d]); this.think.ramp(t, 1, .5).ramp(t + d, 0, .2); this.txt.push([t + d, to, to.length, t + d]); return t + d; }
}
const WORD2 = 'Of a deep'.length;

const FILM = {
  tools: {
    name: 'Like your picture', h: 362, say: ['The card comes up and keeps its lean. All tools are in the sheet.', 'Hold the text: the card gets straight and you write on it. The keyboard covers the sheet.', 'You see everything at once.', 'The most to read of the six.'],
    play(m) {
      const pose = { x: 187.5, y: 264, k: 1, H: 296, l: 2.5, open: 1, hi: 1 }; let t = m.hold(1, 'D2', 150, 92, 'Hold a card'); m.up(t, pose); m.sh.sheet(t, 1);
      t = m.hold(3.3, 'D2', 128, 92, 'Hold its text: write there'); m.go(t, 'D2', { l: 0 }, .34); m.keys(t, 1); const e = m.edit(t, WORD2, 4, 'dark'); m.tap(e + .45, 'ret', 325, 712, 'Close the keyboard'); m.keys(e + .45, 0); m.go(e + .45, 'D2', { l: 2.5 }, .42);
      const r = e + 1.75; m.tap(r, 'n1', 292, 600, 'Tap a tool'); m.ai(r, 'Dark red.'); m.tap(9.6, 'ok', 333, 74, 'Done'); m.close(9.6);
    },
  },
  behind: {
    name: 'Behind the keyboard', h: 327, say: ['The sheet stands behind the keyboard and has the same height. Two words above it change between them.', 'You write at once, as in the long-press version.', 'The text never moves.', 'The tools are one tap away, not on screen at once.'],
    play(m) {
      const t = m.hold(1, 'D2', 128, 92, 'Hold a card: write there'); m.up(t, OPEN); m.keys(t, 1); m.sh.set(t + .6, 1); const e = m.edit(t + .1, WORD2, 4, 'dark');
      m.tap(4, 'm1', 239, 443, 'Tap “Change”: the keyboard goes down'); m.keys(4, 0); m.mode.go(4, 1, .3); m.tap(5.8, 'n1', 130, 577, 'Tap a tool'); m.ai(5.8, 'Dark red.');
      m.tap(8, 'm0', 136, 443, 'Tap “Write”: it comes back'); m.keys(8, 1); m.mode.go(8, 0, .3); m.txt.push([8, 'Dark red.', 8]); m.sh.set(9.59, 0); m.tap(9.6, 'ok', 333, 74, 'Done'); m.close(9.6);
    },
  },
  grows: {
    name: 'Small, then it grows', h: 64, say: ['The sheet is one line of words. Tap a word and the same shape grows into that job.', 'Hold the text: you write in place and the line sits on the keyboard.', 'The quietest page. One job at a time.', 'Each job is one tap more.'],
    play(m) {
      let t = m.hold(1, 'D2', 150, 92, 'Hold a card'); m.up(t, OPEN); m.sh.sheet(t, 1); t = m.hold(2.9, 'D2', 128, 92, 'Hold its text: write there'); m.keys(t, 1); m.edit(t, WORD2, 4, 'dark');
      m.tap(5.7, 'w0', 59, 437, 'Tap “Rewrite”: the line grows'); m.keys(5.7, 0); m.H.go(5.7, 304, .5); m.grow.go(5.7, 1, .5); m.tap(7.2, 'n1', 130, 602, 'Tap a tool'); const l = m.ai(7.2, 'Dark red.'); m.H.go(l + .1, 64, .5); m.grow.go(l + .1, 0, .5); m.tap(9.6, 'ok', 333, 74, 'Done'); m.close(9.6);
    },
  },
  pile: {
    name: 'The pile moves in', h: 236, say: ['The other cards go into the sheet. Tap one and it changes places with the big card. Drag them to change the order.', 'Hold the text of the big card: you write in place.', 'Many changes in one go, and you see the order.', 'The text on the small cards is tiny.'],
    play(m) {
      const big = { x: 187.5, y: 332, k: 1, H: 448, l: 0, open: 1, mini: 0, hi: 1 }, small = n => ({ x: 70 + 100 * n, y: 650, k: MINI, H: 116 / MINI, l: 0, open: 0, mini: 1, hi: 0 }); let t = m.hold(1, 'D2', 150, 92, 'Hold a card: the others move into the sheet'); m.up(t, big); m.sh.sheet(t, 1);
      [['D1', 0], ['D3', 2], ['S', 3], ['A', 4]].forEach(([i, n], d) => m.go(t + .02 + d * .03, i, small(n), .5)); t = m.hold(3.1, 'D2', 128, 92, 'Hold its text: write there'); m.keys(t, 1); const e = m.edit(t, WORD2, 4, 'dark'); m.tap(e + .4, 'ret', 325, 712, 'Close the keyboard'); m.keys(e + .4, 0);
      const s = 6.6; m.tap(s, 'S', 346, 650, 'Tap Synonyms: they change places'); m.f.S.ease(s, 1, .16); m.f.D2.ease(s, 0, .1); m.go(s, 'S', big, .5); m.go(s, 'D2', small(1), .5); m.swap.ease(s, 1, .3); const [x, y] = m.at(8, 'S', 65, 189); m.tap(8.1, 'Rosy', x, y, 'Tap a word: it goes'); m.gone.go(8.1, 1, .42);
      const d = 9.7; m.tap(d, 'ok', 333, 74, 'Done: the pile is back'); m.close(d, 'S'); ['D1', 'D2', 'D3', 'A'].forEach((i, n) => m.go(d + n * .02, i, slot(IDS, i), .46));
    },
  },
  drop: {
    name: 'Drop it in', h: 280, say: ['Hold and move: the sheet has four places. Drop the card on one and it is done.', 'Hold and let go: the card opens and you write in place.', 'One movement for a whole job.', 'A drag is harder with one hand. VoiceOver still needs the pencil.'],
    play(m) {
      const [x, y] = m.at(1, 'D2', 150, 92); let t = m.hold(1, 'D2', 150, 92, 'Hold a card, and keep holding', 1); m.f.D2.ease(t, 1, .09); m.fog.ease(t, 1, .45); m.sh.sheet(t, 1); m.go(t, 'D2', { x: x + 13.5 * .6, y: y + 143.5 * .6, k: .6, l: 0, hi: 1 }, .3);
      const a = 2.2, r = .8, X = 150, Y = 604, k = .22, dx = (150 - 163.5), dy = (92 - 235.5); m.beat(a, 'Move it to a place'); m.fx.ease(a, X, r); m.fy.ease(a, Y, r); const c = m.c.D2; c.x.ease(a, X - dx * k, r); c.y.ease(a, Y - dy * k, r); c.k.ease(a, k, r); c.l.ease(a, 0, r); m.hover.ease(a + .52, 1, .12);
      const d = 3.5, order = ['D2', 'D1', 'D3', 'S', 'A']; m.beat(d, 'Let go: it is first in the deck'); m.off(d); m.order.push([d, order]); m.hover.ease(d, 0, .3); m.sh.sheet(d, 0, .4); m.fog.ease(d, 0, .7); m.go(d, 'D2', slot(order, 'D2'), .46); m.go(d, 'D1', slot(order, 'D1'), .46); m.f.D2.ease(d + .38, 0, .16); m.tag.ease(d + .3, 1, .2).ease(d + 1.6, 0, .3);
      const [x2, y2] = m.at(5.6, 'D2', 128, 92); t = m.hold(5.6, 'D2', 128, 92, 'Hold again'); m.f.D2.ease(t, 1, .09); m.fog.ease(t, 1, .45); m.sh.sheet(t, 1); m.go(t, 'D2', { x: x2 + 35.5 * .6, y: y2 + 143.5 * .6, k: .6, l: 0, hi: 1 }, .3); const o = t + .3; m.off(o); m.beat(o, 'Let go at once: write there'); m.sh.sheet(o, 0, .3); m.on.ease(o, 1, .22); m.go(o, 'D2', OPEN); m.keys(o, 1); m.edit(o + .1, WORD2, 4, 'dark'); m.tap(9.6, 'ok', 333, 74, 'Done'); m.close(9.6);
    },
  },
  answers: {
    name: 'Ready answers', h: 330, say: ['The sheet has finished texts, not tools. Tap one and it changes places with yours.', 'Hold the text: you write in place.', 'The old text stays in the list, so nothing is lost.', 'One AI request for each card you hold. Without AI there is little to show.'],
    play(m) {
      let t = m.hold(1, 'D2', 150, 92, 'Hold a card'); m.up(t, OPEN); m.sh.sheet(t, 1); m.load.set(2.6, 1); m.beat(2.6, 'Three other texts'); m.tap(4.2, 'r1', 150, 618, 'Tap one: they change places'); m.swap.set(4.2, 1); m.txt.push([4.2, 'Red like blood.', 15, 4.2]);
      t = m.hold(5.9, 'D2', 138, 92, 'Hold the text: write there'); m.keys(t, 1); const e = m.edit(t, 'Red like '.length, 0, 'fresh '); m.tap(e + .45, 'ret', 325, 712, 'Close the keyboard'); m.keys(e + .45, 0); m.tap(9.6, 'ok', 333, 74, 'Done'); m.close(9.6);
    },
  },
};
