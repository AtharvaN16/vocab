/* The pull, moment by moment. Numbers are the app's own (CardSlide.swift, BottomSheet.swift, Toast.swift, DeckView.settleLift). Nothing here touches the page. */
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), lerp = (a, b, t) => a + (b - a) * t, smooth = u => { u = clamp(u); return u * u * (3 - 2 * u); };
function bezier(x1, y1, x2, y2) {
  const cx = 3 * x1, bx = 3 * (x2 - x1) - cx, ax = 1 - cx - bx, cy = 3 * y1, by = 3 * (y2 - y1) - cy, ay = 1 - cy - by;
  const X = t => ((ax * t + bx) * t + cx) * t, Y = t => ((ay * t + by) * t + cy) * t, dX = t => (3 * ax * t + 2 * bx) * t + cx;
  return x => { if (x <= 0) return 0; if (x >= 1) return 1; let t = x; for (let i = 0; i < 8; i++) { const d = dX(t); if (Math.abs(d) < 1e-6) break; t -= (X(t) - x) / d; } return Y(clamp(t)); };
}
const DRAWER = bezier(.32, .72, 0, 1), OUT = bezier(.23, 1, .32, 1), LIN = x => clamp(x);
class Spring {
  constructor(x = 0, d = .3, b = 0) { this.x = this.t = x; this.v = 0; this.set(d, b); }
  set(d, b) { this.k = (2 * Math.PI / d) ** 2; this.c = 4 * Math.PI * (1 - b) / d; return this; }
  step(dt) { for (let i = 0; i < 3; i++) { const h = dt / 3; this.v += (-this.k * (this.x - this.t) - this.c * this.v) * h; this.x += this.v * h; } }
  snap(x) { this.x = this.t = x; this.v = 0; }
}
class Tween {
  constructor(x = 0) { this.snap(x); }
  go(to, d, ease, now, wait = 0) { this.from = this.x; this.to = to; this.t0 = now + wait; this.d = d; this.ease = ease; }
  step(now) { if (this.d > 0) this.x = lerp(this.from, this.to, this.ease(clamp((now - this.t0) / this.d))); }
  snap(x) { this.x = this.from = this.to = x; this.d = 0; }
}

const ARM = 80, BREAK = 130, UNBREAK = 112, SHRINK = 45, RISE = 100, DWELL = .32, SLOW = 250, CHARGED = .98, LIFTED = .34, HOVER = .28;
const PEEK = 82, MID = 812 * .44, TOP = 20, EDGE = 804, FULL = 536, ROWS = 88, ROW_H = 60, STEP_H = 68, LEAN = 14, DELAY = [0, .04, .07, .09, .1];
const W = 327, H = 458, HX = 24, HY = 174, C0 = { x: HX + W / 2, y: HY + H / 2 }, LIM = H * .6;
const rub = x => Math.sign(x) * (1 - 1 / (Math.abs(x) * .55 / LIM + 1)) * LIM, pulled = dy => dy <= ARM ? rub(dy) : rub(ARM) + (rub(dy) - rub(ARM)) * .5;
const eased = p => p <= 1 ? .9 * Math.max(0, p) : .9 + .1 * (1 - Math.exp(-9 * (p - 1)));
const SHORT = ['fav', 'lit', 'gre', 'poe'], LONG = ['fav', 'lit', 'gre', 'poe', 'law', 'sea', 'let', 'odd'];

/* the finger: seconds, x, y */
const X = 200, Y = 400, START = [[0, X, Y], [.45, X, Y + ARM], [.85, X, Y + 136], [1.25, X, Y + 140]];
const SCENES = {
  drop: { rows: SHORT, today: [...START, [2.2, X, Y + 250], [2.75, X, Y + 250]] },
  list: { rows: LONG, today: [...START, [2.3, X, 776], [4.2, X, 772], [5.1, X, 420], [5.3, X, 420]], scroll: [...START, [2.3, X, 776], [3.75, X, 776], [4.25, X, 692], [4.75, X, 692]] },
};

class Sim {
  constructor(look, scene) {
    this.look = look; this.rows = scene.rows; this.now = 0; this.jobs = []; this.trail = []; this.events = []; this.taps = []; this.phase = 'idle'; this.finger = null; this.down = 0;
    this.charge = new Tween(1); this.c = new Spring(0, .3, .1); this.peek = new Spring(0, .35, 0); this.rise = new Spring(0, .35, 0); this.h = new Spring(0, .25, 0); this.lean = new Spring(0, .3, 0);
    this.sink = new Tween(0); this.open = new Tween(0); this.gone = new Tween(0); this.back = new Tween(1); this.bm = new Tween(1); this.chrome = new Tween(0); this.title = new Tween(0); this.toast = new Spring(0, .35, .12); this.toastA = new Tween(0);
    this.orig = new Spring(0, .35, 0); this.mark = new Spring(0, .45, .25); this.dim = new Tween(0); this.seen = 0; this.press = new Spring(1, .2, 0); this.home = { x: new Spring(0, .4), y: new Spring(0, .4), s: new Spring(1, .4) };
    this.show = this.rows.map(() => new Tween(0)); this.shown = false; this.shownAt = 0; this.on = null; this.hover = null; this.lit = null; this.ticked = null; this.scroll = 0;
    this.armed = this.broken = this.lifted = this.touched = false; this.dwell = null; this.catch = 0;
  }
  get springs() { return [this.c, this.peek, this.rise, this.h, this.lean, this.toast, this.orig, this.mark, this.press, ...Object.values(this.home)]; }
  get tweens() { return [this.charge, this.sink, this.open, this.gone, this.back, this.bm, this.chrome, this.title, this.toastA, this.dim, ...this.show]; }
  after(s, run) { this.jobs.push({ at: this.now + s, run }); }
  tap(power, name) { this.taps.push({ t: this.now, power }); if (name) this.events.push({ t: this.now, name }); }
  get dy() { return this.finger.y - this.start.y; }
  get speed() { const r = this.trail.filter(p => this.now - p.t < .06); if (r.length < 2) return 0; const a = r[0], b = r.at(-1); return Math.hypot(b.x - a.x, b.y - a.y) / Math.max(.008, b.t - a.t); }

  press1(p) { Object.assign(this, { phase: 'drag', start: p, finger: p, grab: { x: p.x - C0.x, y: p.y - C0.y }, trail: [{ ...p, t: this.now }] }); }
  move(p) {
    if (this.phase !== 'drag') return;
    this.finger = p; this.trail.push({ ...p, t: this.now }); if (this.trail.length > 30) this.trail.shift();
    const dy = this.dy;
    if (!this.lifted) {
      const armed = dy > (this.armed ? ARM - 15 : ARM);
      if (armed !== this.armed) { this.armed = armed; if (armed) this.tap(2, 'First haptic'); if (this.look.first) this.peek.t = armed ? 1 : 0; }
      if (armed && dy > BREAK) { if (this.dwell === null || this.speed >= SLOW) { this.dwell = this.now; this.charge.snap(1); this.charge.go(CHARGED, DWELL, LIN, this.now); } }
      else if (this.dwell !== null) { this.dwell = null; this.charge.go(1, .2, OUT, this.now); }
      this.chrome.snap(clamp(Math.abs(pulled(dy)) / 40));
      return;
    }
    if (this.broken && dy < UNBREAK) { this.broken = false; this.c.t = 0; this.orig.t = 0; if (!this.look.first) this.peek.t = 0; }
    else if (!this.broken && dy > BREAK) this.free();
  }
  free() {
    if (!this.lifted) { this.lifted = true; this.bm.go(0, .18, OUT, this.now); }
    this.broken = true; this.dwell = null; this.c.t = 1; this.peek.t = 1; this.orig.t = 1; this.catch = this.now + .35; this.tap(2, 'Card comes free');
  }
  visible() { return Math.max(0, this.peek.x) * PEEK + eased(this.rise.x) * (MID - PEEK); }
  sheet() { const v = lerp(this.visible() + this.lean.x, FULL + 8, this.open.x); return v * (1 - this.sink.x); }
  shrink() { const u = clamp((this.dy - BREAK) / SHRINK); return this.c.x * (1 - (1 - u) ** 2); }
  held() {
    const deck = C0.y + pulled(this.dy); if (!this.lifted) return { x: C0.x, y: deck, s: this.charge.x };
    const s = lerp(CHARGED, lerp(LIFTED, HOVER, this.h.x), this.shrink()), c = this.c.x;
    return { x: lerp(C0.x, this.finger.x - this.grab.x * s, c), y: lerp(deck, this.finger.y - this.grab.y * s, c), s };
  }
  rowY(i) { return 812 - this.sheet() + ROWS + i * STEP_H - this.scroll; }
  rowAt(p) { if (p.x < 24 || p.x > 351 || p.y > EDGE + 8 || p.y < 812 - this.sheet() + ROWS - 16) return null; const i = this.rows.findIndex((_, i) => p.y > this.rowY(i) - 4 && p.y < this.rowY(i) + ROW_H + 4); return i < 0 ? null : i; }
  setHover(i) { if (i === this.hover) return; this.hover = this.lit = i; this.h.t = i === null ? 0 : 1; this.press.snap(i === null ? 1 : .97); if (i === null) this.ticked = null; }

  track(dt) {
    if (this.phase !== 'drag') return;
    if (!this.lifted && this.dwell !== null && this.now - this.dwell >= DWELL) this.free();
    if (!this.lifted) return;
    const rise = this.broken ? Math.max(0, (this.dy - BREAK) / RISE) : 0;
    if (this.now < this.catch) { this.rise.t = rise; this.gap = null; } else { this.gap = (this.gap ?? this.rise.x - rise) * Math.exp(-dt * 16); this.rise.snap(rise + this.gap); }
    const show = rise > .3;
    if (show !== this.shown) { this.shown = show; this.shownAt = this.now; this.show.forEach((k, i) => show ? k.go(1, .22, OUT, this.now, DELAY[Math.min(i, 4)]) : k.go(0, .15, OUT, this.now)); }
    if (this.look.scroll && rise > .5 && this.finger.y > EDGE - 64) { const most = Math.max(0, ROWS + this.rows.length * STEP_H - (EDGE - 812 + this.sheet())); this.scroll = Math.min(most, this.scroll + 330 * smooth((this.finger.y - EDGE + 64) / 40) * dt); }
    this.setHover(rise > .5 && this.now - this.shownAt >= DWELL ? this.rowAt(this.finger) : null);
    if (this.hover !== null && rise >= 1.15 && this.ticked !== this.hover) { this.ticked = this.hover; this.tap(1, 'Row lights up'); }
    const low = this.finger.y - this.grab.y * LIFTED + H * LIFTED / 2, edge = 812 - this.visible() - this.lean.x + TOP, touch = this.broken && low > edge - (this.touched ? 10 : 0);
    if (touch !== this.touched) { this.touched = touch; this.title.go(touch ? 1 : 0, .2, OUT, this.now); this.lean.t = touch ? LEAN : 0; if (touch) this.tap(1, ''); }
  }
  lift(v = { x: 0, y: 0 }) {
    if (this.phase !== 'drag') return; this.events.push({ t: this.now, name: 'Let go' }); this.off = this.now;
    if (this.lifted && this.hover !== null) return this.drop();
    if (!this.lifted && this.armed) { this.open.go(1, .5, DRAWER, this.now); this.show.forEach(k => k.go(1, .22, OUT, this.now, .1)); this.isOpen = true; }
    this.goHome(v);
  }
  leave() { this.sink.go(1, .4, DRAWER, this.now); this.chrome.go(0, .4, DRAWER, this.now); if (this.look.copy) { this.dim.snap(.4 * smooth(this.phase === 'drop' ? this.outRing : this.was ? this.seen : 1)); this.dim.go(1, .4, DRAWER, this.now); } this.events.push({ t: this.now, name: 'Sheet closes' }); }
  drop() {
    this.phase = 'drop'; this.out = this.held(); this.outRing = this.shrink(); this.on = this.hover; this.hover = null; this.gone.go(1, .12, OUT, this.now);
    if (!this.look.end) {
      this.tap(2); this.lit = null; this.press.snap(1);
      this.after(.15, () => { this.leave(); this.phase = 'back'; this.back.snap(0); this.back.go(1, .25, OUT, this.now); this.toast.t = 1; this.toastA.go(1, .18, OUT, this.now); this.after(1.8, () => { this.toast.set(.2, 0).t = 0; this.toastA.go(0, .2, OUT, this.now); }); });
      return;
    }
    /* the row takes the card: it gives a little, comes back, and only then the sheet goes */
    this.tap(3); this.press.set(.16, 0).t = .95;
    this.after(.1, () => { this.press.set(.34, .35).t = 1; });
    this.after(.3, () => { this.leave(); this.phase = 'back'; if (!this.look.copy) { this.back.snap(0); this.back.go(1, .25, OUT, this.now); } });
    if (this.look.mark) this.after(this.look.copy ? .42 : .4, () => { this.mark.t = 1; });
  }
  goHome(v) {
    const p = this.held(); this.phase = 'home'; this.was = this.lifted; for (const k of ['x', 'y', 's']) { this.home[k].set(this.lifted ? .4 : .45, 0).snap(p[k]); } this.home.x.v = v.x * this.c.x; this.home.y.v = v.y * this.c.x; this.home.x.t = C0.x; this.home.y.t = C0.y; this.home.s.t = 1;
    if (this.lifted) { this.leave(); this.setHover(null); } else { if (this.look.first && !this.isOpen) this.peek.t = 0; this.chrome.go(0, .4, DRAWER, this.now); }
  }
  shut() { if (this.isOpen) { this.isOpen = false; this.leave(); } }
  step(dt) {
    this.now += dt; if (this.play) this.play(this);
    const due = this.jobs.filter(j => j.at <= this.now); this.jobs = this.jobs.filter(j => j.at > this.now); due.forEach(j => j.run());
    for (const t of this.tweens) t.step(this.now); for (const s of this.springs) s.step(dt);
    this.track(dt); if (this.lifted && this.phase === 'drag') this.seen = this.shrink(); this.down += ((this.phase === 'drag' ? 1 : 0) - this.down) * Math.min(1, dt * 22);
  }

  /* everything the page needs to draw this moment */
  pose() {
    const lifted = this.lifted, copy = this.look.copy && lifted; let deck = { y: 0, s: 1, a: 1, b: 0 }, held = null, pull = 0;
    if (this.phase === 'drag') { const p = this.held(); pull = lifted ? pulled(this.dy) : p.y - C0.y; if (lifted) held = { ...p, a: 1, b: 0, ring: this.shrink() }; else deck = { y: pull, s: p.s, a: 1, b: 0 }; }
    else if (this.phase === 'home') { const h = this.home; if (this.was) held = Math.abs(h.y.x - C0.y) + Math.abs(h.x.x - C0.x) > .3 || h.s.x < .995 ? { x: h.x.x, y: h.y.x, s: h.s.x, a: 1, b: 0, ring: clamp((1 - h.s.x) / (1 - LIFTED)) } : null; else { pull = h.y.x - C0.y; deck = { y: pull, s: h.s.x, a: 1, b: 0 }; } }
    else if (this.phase === 'drop' || (this.phase === 'back' && this.gone.x < 1)) { const f = this.gone.x; held = { ...this.out, s: this.out.s * (1 - .08 * f), a: 1 - f, b: 4 * f, ring: this.outRing }; }
    if (lifted) {
      if (copy) { const k = this.orig.x, from = this.phase === 'drag' ? pulled(this.dy) : 0; pull = from * (1 - k); deck = { y: pull, s: lerp(CHARGED, 1, k), a: this.dim.d ? this.dim.x : .4 * smooth(this.phase === 'drag' ? this.seen : this.phase === 'drop' ? this.outRing : 1), b: 0 }; }
      else if (this.phase === 'back') { const k = this.back.x; deck = { y: 0, s: lerp(.97, 1, k), a: k, b: 4 * (1 - k) }; pull = 0; }
      else { deck = { y: 0, s: 1, a: this.phase === 'home' && !held ? 1 : 0, b: 0 }; if (this.phase === 'home') pull = this.home.y.x - C0.y; }
    }
    const pile = copy ? smooth((deck.a - .4) / .6) : lifted && !(this.phase === 'back' || this.phase === 'home') ? 0 : (1 - smooth(Math.abs(pull) / 30)) * (this.phase === 'back' && !copy ? this.back.x : 1);
    const v = this.sheet(), fog = clamp((v - PEEK) / (MID - PEEK)), q = clamp((this.phase === 'drag' || this.phase === 'drop' ? pulled(this.finger ? this.dy : 0) : pull) / rub(ARM));
    return { deck, held, pull, pile, v, fog, q: this.lifted && this.phase !== 'drag' ? 0 : q, copy };
  }
}
/* a finger that follows the keys on its own */
function auto(keys, rest = .5) {
  return s => {
    const t = s.now - rest; if (t < 0 || s.done) return; if (s.phase === 'idle' && !s.began) { s.began = true; s.press1({ x: keys[0][1], y: keys[0][2] }); }
    if (t >= keys.at(-1)[0]) { s.done = true; s.move({ x: keys.at(-1)[1], y: keys.at(-1)[2] }); s.lift(); return; }
    const j = keys.findIndex((k, i) => t < keys[i + 1][0]), u = smooth((t - keys[j][0]) / (keys[j + 1][0] - keys[j][0])); s.move({ x: lerp(keys[j][1], keys[j + 1][1], u), y: lerp(keys[j][2], keys[j + 1][2], u) });
  };
}
