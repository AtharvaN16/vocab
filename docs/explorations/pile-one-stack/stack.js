/* One stack: every card is drawn once, always in the same order. p opens the pile around a card, at says which card, pull is the finger on the way back. */
const LAY = 240, PEEK = 744, RISE = PEEK - LAY, FAR = 260, GIVE = .45;
/* a card's place in the open stack. d = 0 is the card you read, 1 waits under it at the bottom edge, -1 lies behind it */
function seat(n, d) {
  const r = REST[n], side = r.x - OX, spot = (top, k) => top + OH * k / 2;
  if (d >= 0) { const u = Math.min(d, 1), k = 1 - .1 * u; return { x: OX + side * .4 * u, y: spot(LAY + RISE * u + 150 * Math.max(0, d - 1), k), l: r.l * u, k, o: 1 - u, sh: 0 }; }
  const u = Math.min(-d, 2), t = 1 - Math.abs(u - 1), k = 1 - .06 * Math.min(u, 1) - .04 * Math.max(0, u - 1); return { x: OX + side * .14 * t, y: spot(LAY - 15 * Math.min(u, 1) + 5 * Math.max(0, u - 1), k), l: r.l * .45 * t, k, o: 1, sh: .14 * Math.min(u, 1) };
}
class Stack extends Phone {
  reset() { super.reset(); this.p = new Track(0); this.gx = new Track(0); this.gy = new Track(0); }
  all() { return [...super.all(), this.p, this.gx, this.gy]; }
  note(t, w) { super.note(t, { ...w, was: this.now(t) }); }
  now(t) { return { p: this.p.at(t), at: this.at.at(t), pull: this.pull.at(t), S: this.s.at(t), gx: this.gx.at(t), gy: this.gy.at(t) }; }
  open(t, n) { this.s.set(t, cl(this.s.at(t), 0, REACH)); const loose = this.p.at(t) > .002; this.note(t, { open: n, from: n }); if (loose) this.at.go(t, n, .34, 4); else this.at.set(t, n); this.pull.go(t, 0, .3); this.p.go(t, 1, .38, 4); }
  close(t, vy = 0) { const w = this.was(t); if (w.open < 0) return; const d = this.pull.at(t); this.note(t, { open: -1, from: w.open }); this.at.go(t, w.open, .34); this.p.go(t, 0, .34, d > 1 ? 0 : 4); this.pull.go(t, 0, .34, d > 1 ? cl(-vy / d, -12, 4) : 0); }
  turn(t, n, v) { n = cl(n, 0, N - 1); this.note(t, { open: n, from: n }); this.at.go(t, n, .34, 5, v); this.s.go(t, follow(n, this.s.at(t)), .5); }
  pose(t) { return this.lie(this.now(t)); }
  lie({ p, at, pull, S, gx, gy }) {
    const e = cl(pull / FAR), q = p * (1 - GIVE * e), slip = (1 - SMALL) * GIVE * e, hand = Math.round(at);
    return { open: q, pile: REST.map((_, n) => {
      const h = this.home(n, S), s = seat(n, n - at), P = { ...h, x: mix(h.x, s.x, q), y: mix(h.y, s.y, q), l: mix(h.l, s.l, q), k: mix(SMALL, s.k, q), o: s.o * q, sh: s.sh * q };
      if (n === hand && pull) { P.y = mix(h.y, s.y, p) + pull + gy * slip; P.x += gx * slip; } return P;
    }), front: [], lids: [], a: 0 };
  }
  calm(t) {
    const E = this.easel, w = this.was(t), live = this.at.ev.concat(this.pull.ev).filter(e => e.t <= t + 1e-9).sort((a, b) => a.t - b.t).at(-1), held = live?.k === 'x' && live.t > w.t, S = this.s.at(t), goal = w.open < 0 ? { p: 0, at: Math.max(0, w.from), pull: 0, S, gx: 0, gy: 0 } : { p: 1, at: w.open, pull: 0, S, gx: 0, gy: 0 };
    const to = held ? this.now(t) : goal, e = win(t - w.t, 0, .2); E.scene(this.lie(to), this.pr.map(() => 0)); if (w.was && e < 1 && !held) E.over(this.lie(w.was), 1 - e); return this.lie(to).open;
  }
  draw(t, calm) { const E = this.easel; E.clean(); let open; if (calm) open = this.calm(t); else { const s = this.pose(t); open = s.open; E.scene(s, this.pr.map(x => x.at(t))); } E.edges(this.fx.at(t), this.fy.at(t), cl(this.fo.at(t)), 1 - open); }
  /* a touch stops what the finger can move */
  hold(t) { const w = this.was(t); if (w.open < 0) return false; const a = this.at.at(t), d = this.pull.at(t); if (Math.abs(a - w.open) < .004 && d < .5) return false; this.at.set(t, a); this.pull.set(t, d); return true; }
  rest(t) { const w = this.was(t), a = this.at.at(t); if (w.open < 0) return; if (Math.abs(a - w.open) > 1e-6) this.at.go(t, w.open, .3); this.pull.go(t, 0, .3); }
  /* the finger: up brings the next card, down puts the card back. One line, no gap in the middle. */
  drag(t, from, d, x, y, home = from) {
    const lo = Math.min(home, Math.floor(from + .001)), hi = Math.min(N - 1, from <= home ? home + 1 : Math.ceil(from)), v = from - d / RISE, over = v - hi; this.at.set(t, over > 0 ? hi + over * .16 : Math.max(lo, v));
    const down = Math.max(0, (lo - v) * RISE); if (down && this.pull.at(t) < .5) { this.gx.set(t, x - OX); this.gy.set(t, y - down - OY); } this.pull.set(t, down); return { lo, hi, down };
  }
  deal(t, n) { const d = .22, m = 16, from = this.was(t).open; this.touch(t, 214, 640, d); for (let i = 1; i <= m; i++) { const u = 230 * (i / m) ** 1.5; this.fy.set(t + d * i / m, 640 - u); this.drag(t + d * i / m, from, -u); } this.turn(t + d + .001, n, 3.2); }
  drop(t) { const d = .24, m = 18, from = this.was(t).open; this.touch(t, 187, 330, d); for (let i = 1; i <= m; i++) { const y = 135 * (i / m) ** 1.4; this.fy.set(t + d * i / m, 330 + y); this.drag(t + d * i / m, from, y, 187, 330 + y); } this.close(t + d + .001, 500); }
  scene() { this.reset(); this.tap(.7, 1); this.deal(2.2, 2); this.drop(3.6); this.tap(5.2, 3); this.touch(6.6, 42, 74); this.close(6.6); this.len = 8; return [[.7, 'Tap a card'], [2.2, 'Push up: the next card'], [3.6, 'Pull down: back in the pile'], [5.2, 'Tap Synonyms'], [6.6, 'Tap ✕']]; }
}
const phoneFor = (host, c, big) => new (CON[c].stack ? Stack : Phone)(host, c, big);
