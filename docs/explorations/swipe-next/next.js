/* today's swipe, one step better: same finger, same throw, same pile; each version refines one part of it */
const slot = s => s < 0 ? 2 * s : Math.floor(s) + (s - Math.floor(s)) ** 2;
const evo = k => class extends BendDeck {
  constructor(o, i) { super(o, i); this.k = k; this.S = [0, 1, 2, 3].map(n => new Spring(n, n, 0, .3, .3)); this.X = [0, 1, 2, 3].map(() => new Spring(0, 0, 0, .3, .4)); this.hold = new Spring(0, 0, 0, .26, .15); this.sink = new Spring(0, 0, 0, .26, .15); this.low = new Spring(0, 0, 0, .26, .15); }
  goal(x, v) { return (k.flex || 0) * super.goal(x, v); }
  touch(x, y) { super.touch(x, y); if (k.lift) { this.press.to = 1; this.hold.to = 1; this.sink.to = 1; } }
  lift(v) { const dir = super.lift(v); this.sink.to = 0; if (!dir) this.hold.to = 0; return dir; }
  launch(dir, v, d) {
    const f = super.launch(dir, v, d); f.hold = this.hold.x; this.low = new Spring(this.sink.x, 0, this.sink.v, .26, .15); this.sink.to = 0; this.hold = new Spring(0, 0, 0, .26, .15);
    this.S.shift(); this.S.push(new Spring(3, 3, 0)); this.X.shift(); this.X.push(new Spring(0, 0, 0, .3, .4)); this.S[1].v += 5 * clamp(Math.abs(v) / 2200); return f;
  }
  step(h) {
    super.step(h); this.hold.step(h, .0005); this.sink.step(h, .0005); this.low.step(h, .0005); if (!k.loose) return;
    const p = this.side ? this.drag : 0, a = Math.abs(this.x), grip = this.side && !this.home ? this.side * k.loose * smooth(a / 46) * (1 - smooth((a - 62) / 46)) : 0;
    this.S.forEach((s, n) => { s.to = n ? n - p : 0; this.side ? s.tune(.09 + .05 * n, .05) : s.tune(.27 + .06 * n, .36); s.step(h, .0004); });
    this.X.forEach((x, n) => { x.to = n ? grip * [0, 15, 8, 4][n] : 0; const free = !grip; x.tune(free ? .34 + .04 * n : .12, free ? .5 : 0); x.step(h, .004); });
  }
};
class EvoPhone extends GLPhone {
  constructor(box, order) { super(box, order); for (const c of this.cards) { const s = document.createElement('div'); s.className = 'cast'; c.press.prepend(s); c.cast = s; } }
  put(c, { hold = 0, soft = 0, deep = 0, off = 0 }) {
    c.cast.style.opacity = hold; if (hold) c.press.style.transform += ` scale(${1 + .04 * hold})`; const b = 2 * Math.max(0, deep) + soft; if (soft > .05) c.soft.style.filter = `blur(${b}px)`; c.soft.style.opacity = off ? 1 - off : 1; return c;
  }
  layers(d) {
    const k = d.k, sink = d.sink.x * 3, moving = d.side || d.S.some((s, n) => n < 3 && Math.abs(s.x - n) > .004) || d.rise;
    const at = (e, D, x, o) => { this.plate(e, 18 * D, 11 * D + sink, clamp(2 - D), o); this.plates[e].style.transform = `translateX(${x}px) ` + this.plates[e].style.transform; };
    if (!k.loose) { const p = d.side ? d.drag : d.rise ? d.risen : 0, q = depth(p); at(2, 2, 0, 1); at(1, 1 + q, 0, p > 0 ? 1 : 0); at(0, 1, 0, p > 0 ? 0 : 1); return; }
    const n = d.side ? 2 : 1; at(2, 2, d.X[n + 1]?.x || 0, 1); at(1, clamp(slot(d.S[n].x), .9, 2), d.X[n].x, moving ? 1 : 0); at(0, 1, 0, moving ? 0 : 1);
  }
  scene(d) {
    const k = d.k; this.layers(d); this.gl.canvas.style.display = k.flex ? 'block' : 'none'; if (k.flex) this.wipe();
    const soft = D => (k.focus || 0) * Math.max(0, D) ** .9, away = x => { const p = clamp(Math.abs(x) / T); return k.focus ? { soft: .9 * k.focus * smooth((p - .12) / .7), off: .55 * smooth((p - .2) / .7) } : {}; };
    if (d.side && d.x * d.side > 0) { const D = k.loose ? slot(d.S[1].x) : depth(d.drag); this.put(this.card(d.wrap(d.i - d.side), 10, { x: k.loose ? d.X[1].x : 0, y: d.sink.x * 3, deep: Math.min(D, 1) }), { deep: D, soft: soft(D), off: k.focus ? .5 * Math.max(0, D) : 0 }); }
    const D = k.loose ? Math.min(1, slot(d.S[0].x)) : depth(d.risen), x = d.x + (k.loose ? d.X[0].x : 0);
    if (k.flex) { this.curl(d.i, x, d.bend.x, d.tilt, d.side || -1, d.grab, d.press.x, D); d.fly.forEach(f => this.curl(f.word, f.s.x, f.bend.x, f.tilt, f.dir, f.grab, 1, 0)); return; }
    const out = away(d.x); this.put(this.card(d.i, 20, { x, y: d.low.x * 3, deep: D, press: d.press.x }), { hold: d.hold.x, deep: D, soft: soft(D) + (out.soft || 0), off: Math.max(out.off || 0, k.focus ? .5 * Math.max(0, D) : 0) });
    d.fly.forEach((f, j) => this.put(this.card(f.word + this.N, 30 + j, { x: f.s.x * (1 + .04 * f.hold) }), { hold: f.hold, ...away(f.s.x) }));
  }
  curl(k, x, a, tilt, dir, grab, press, deep) {
    const hold = dir * W * .2, u = grab ? grab.x * Math.cos(tilt) + grab.y * Math.sin(tilt) - hold : 0, kk = a / W, keep = Math.abs(kk) > 1e-6 ? u - Math.sin(clamp(kk * u, -1.3, 1.3)) / kk : 0;
    if (a > .02) this.sheet(k, { x, bend: a, tilt, hold, keep, deep, shadow: 7 + 26 * a, alpha: smooth(a * 4) }); this.sheet(k, { x, bend: a, tilt, hold, keep, press, deep });
  }
  basic(d) { super.basic(d); for (const c of this.cards) { c.cast.style.opacity = 0; c.soft.style.opacity = 1; } }
}
const ORDER = deckOf('Halcyon', 'Petrichor', 'Limpid', 'Verdant', 'Lambent', 'Laconic', 'Zenith', 'Gossamer');
const SWIPES = { order: ORDER, i: 0, marks: [[.3, 'Slow'], [2.2, 'Let go'], [3.9, 'Flicks'], [5.3, 'Right']], ev: [...drag(.3, 300, [[1.0, -165], [.2, 0]], -300, 575), ...drag(2.2, 300, [[.65, -106], [.3, 0]], 0, 575), ...flick(3.9, -1), ...flick(4.4, -1), ...drag(5.3, 75, [[.8, 165], [.1, 0]], 350, 575)] };
const CONCEPTS = [
  { id: 'now', plain: true, name: 'Today', line: 'The swipe you have now.', Deck, Phone },
  { id: 'flex', name: 'Flex', line: 'The card gives a little, like a real playing card.', Deck: evo({ flex: .62 }), Phone: EvoPhone },
  { id: 'loose', name: 'Loose pile', line: 'The next card is pulled along, slips free, then lands with weight.', Deck: evo({ loose: 1 }), Phone: EvoPhone },
  { id: 'lift', name: 'Lift', line: 'The card comes off the pile when you touch it.', Deck: evo({ lift: 1 }), Phone: EvoPhone },
  { id: 'focus', name: 'Focus', line: 'One word blurs away while the next comes into focus.', Deck: evo({ focus: 6 }), Phone: EvoPhone },
  { id: 'mix', name: 'My mix', line: 'A gentle Flex on a Loose pile.', Deck: evo({ flex: .42, loose: .85 }), Phone: EvoPhone },
].map(c => ({ ...c, ...SWIPES }));
