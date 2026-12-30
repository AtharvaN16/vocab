/* One phone as numbers. step() moves it 1/240 s; every value goes on from where it is, so any moment can be interrupted and any moment can be built again. */
const PARK = 544, BOTTOM = 632, LINE = 170, COMMIT = PARK * 85 / (85 + PARK), OFF = 6, DT = 1 / 240, PEAK = .62, FLIGHT = .6;
const clamp = (v, a = 0, b = 1) => Math.min(b, Math.max(a, v)), mix = (a, b, p) => a + (b - a) * p, smooth = x => { x = clamp(x); return x * x * (3 - 2 * x); };
const bezier = (x1, y1, x2, y2) => p => { p = clamp(p); if (p === 0 || p === 1) return p; const at = (a, b, u) => 3 * a * u * (1 - u) ** 2 + 3 * b * u * u * (1 - u) + u ** 3; let lo = 0, hi = 1; for (let i = 0; i < 24; i++) { const m = (lo + hi) / 2; at(x1, x2, m) < p ? lo = m : hi = m; } return at(y1, y2, (lo + hi) / 2); };
const out = bezier(.23, 1, .32, 1), easeInOut = bezier(.42, 0, .58, 1), easeOut = bezier(0, 0, .58, 1), fly = bezier(.5, 0, .2, 1), whirl = bezier(.35, .1, .25, 1);
const resisted = x => Math.sign(x) * PARK * (1 - 1 / (Math.abs(x) * .5 / PARK + 1)), slope = x => .5 / (Math.abs(x) * .5 / PARK + 1) ** 2, rubber = (x, l) => (1 - 1 / (x * .55 / l + 1)) * l;

class Tween { constructor(v = 0) { this.v = this.a = this.b = v; this.t = 9; this.d = 1; this.e = out; } to(b, d, e = out, wait = 0) { this.a = this.v; this.b = b; this.d = d; this.e = e; this.t = -wait; } step(dt) { this.t += dt; this.v = this.t >= this.d ? this.b : this.t <= 0 ? this.a : mix(this.a, this.b, this.e(this.t / this.d)); } }
class Spring { constructor(x = 0) { this.x = x; this.v = 0; this.goal = x; this.w = 1; this.z = 1; } to(goal, d, bounce = 0, v = this.v) { this.goal = goal; this.w = 2 * Math.PI / d; this.z = 1 - bounce; this.v = v; } step(dt) { for (let i = 0; i < 2; i++) { const h = dt / 2; this.v += (-this.w * this.w * (this.x - this.goal) - 2 * this.z * this.w * this.v) * h; this.x += this.v * h; } } }

class Sim {
  constructor(look) {
    this.look = look; this.card = new Spring(); this.mode = 'rest'; this.crossed = this.open = this.parked = false; this.t = 0; this.taps = []; this.crossAt = this.openAt = this.closeAt = -99; this.closeFrom = 0;
    this.lit = 0; this.dark = 0; this.shine = 0; this.pop = new Spring(1); this.spin = new Spring(); this.lamp = new Tween(); this.shade = new Tween(); this.words = new Tween(1); this.peek = new Tween(); this.leave = new Tween(); this.hint = new Tween(1); this.flight = -1; this.flightOut = new Tween(1); this.rimClose = 1; this.gate = new Spring(1); this.closeEdge = 0; this.hid = false;
  }
  get y() { return this.card.x; } get p() { return clamp(this.y / PARK); }
  tap() { this.taps.push(this.t); }
  grab(raw) { this.base = this.y; this.start = raw; this.opened = this.open; this.mode = 'drag'; this.card.v = 0; this.moved = 0; }
  drag(raw) {
    const up = raw - this.start; this.moved = Math.max(this.moved, Math.abs(up)); this.raw = up;
    this.card.x = this.opened ? (up <= 0 ? Math.max(0, this.base + up) : this.base + rubber(up, 60)) : Math.max(-40, this.base + resisted(up)); this.card.goal = this.card.x;
  }
  drop(speed) { /* points per second, up is positive */
    this.mode = 'spring';
    if (this.opened) { const home = this.moved < 8 || speed < -700 || (-this.raw > 110 && speed < 300); if (home) { this.tap(); this.close(); this.card.to(0, .45, 0, speed); } else this.card.to(PARK, .45, 0, speed); return; }
    const go = speed > -700 && (this.raw > LINE || speed > 1200 || (this.look.back && this.crossed)), v = speed * slope(this.raw);
    if (go) { if (this.raw <= LINE && !this.crossed) this.tap(); this.enter(); this.card.to(PARK, .45, 0, v); } else this.card.to(0, .4, .2, v);
  }
  enter() {
    this.from = this.hinted();
    this.open = true; this.parked = false; this.openAt = this.t; this.leave.to(0, .01); this.lamp.to(0, .2); this.pop.to(1, .3, .3); this.spin.to(180 * Math.round((this.spin.x + 360) / 180), FLIGHT);
    this.level0 = this.look.back ? this.lit : 0; this.shade.to(1, .65, easeInOut); const flies = this.y >= COMMIT * .9; this.hint.to(0, flies ? .01 : .2); this.flight = flies ? this.t : -1; this.flightOut = new Tween(1); this.peek.to(1, .2, out, this.look.back ? .55 : .75);
  }
  close() {
    this.closeFrom = this.band(); this.rimClose = this.rimShown(); this.closeEdge = this.look.back ? this.dark : this.gate.x; this.open = this.crossed = false; this.closeAt = this.t; this.leave.to(1, .2);
    this.shade.to(0, .45); this.peek.to(0, .12); this.lamp.to(0, .2); if (this.flight >= 0) this.flightOut.to(0, .12);
  }
  cross() {
    const on = this.y >= COMMIT - 1e-6; if (!on && this.y < 1) this.hint.v < 1 && this.hint.to(1, .01);
    if (this.open) return;
    if (!this.crossed && on && this.wasOn === false) { this.crossed = true; this.crossAt = this.t; this.tap(); this.pop.to(this.look.star ? 1.4 : 1.1, .3, .3); this.spin.to(this.spin.goal + 360, .75); this.lamp.to(1, .35, easeOut); }
    else if (this.crossed && this.y < COMMIT - (this.look.back ? OFF : 0)) { this.crossed = false; this.pop.to(1, .3, .3); this.spin.to(180 * Math.round(this.spin.x / 180), .35); this.lamp.to(0, .2, easeOut); }
    if (!this.crossed) this.wasOn = on && this.wasOn !== false; else this.wasOn = true;
    if (!on && !this.crossed) this.wasOn = false;
  }
  rimShown() { return this.open ? 1 - smooth((this.t - this.openAt - (this.look.back ? .49 : .74)) / (this.look.back ? .35 : .5)) : 1; }
  /* the light behind the card, 0 to 1 */
  band() {
    const t = this.t, o = t - this.openAt, reach = smooth((this.p * PARK - COMMIT) / (PARK - COMMIT) * 1.25);
    if (!this.open) { const c = (t - this.closeAt) / .45; return Math.max(c < 1 ? this.closeFrom * (1 - out(c)) : 0, this.look.back && this.closeAt < this.crossAt ? .42 * this.lit : 0); }
    const settle = smooth(o / .79) * (1 - .45 * smooth((o - .89) / .8)), back = 1 - smooth((o - .3) / .3) * smooth((PARK - this.y) / 100);
    if (!this.look.back) return settle * reach * back;
    const from = .42 * this.level0; return Math.max(from * (o < .89 ? 1 : 0), mix(from, settle, reach)) * back;
  }
  step(dt) {
    this.t += dt; const L = this.look; if (this.mode === 'spring') this.card.step(dt); this.cross();
    if (this.open && PARK - this.y < 1.5) this.parked = true;
    const on = this.crossed || this.open; this.lit += ((on ? 1 : 0) - this.lit) * (1 - Math.exp(-dt / (on ? .35 / 3 : .08)));
    this.shine += ((L.star && on ? 1 : 0) - this.shine) * (1 - Math.exp(-dt / (on ? .07 : .08))); this.spin.step(dt); if (this.mode === 'spring' && !this.open && Math.abs(this.y) < .5) this.spin = new Spring();
    for (const k of [this.pop, this.lamp, this.shade, this.words, this.peek, this.leave, this.hint, this.flightOut]) k.step(dt);
    const lift = PARK - this.y;
    const hide = this.open && !(this.mode === 'drag' && lift >= 100); if (hide !== this.hid) { this.hid = hide; hide ? this.words.to(0, .3, easeInOut) : this.words.to(1, .2); }
    if (this.mode === 'drag' && this.open) { this.gate.x = 1 - clamp(lift / 100); this.gate.v = 0; this.gate.to(1, .45); } else this.gate.step(dt);
    if (!L.back) this.dark = this.open ? this.shade.v * this.gate.x : this.closeEdge * this.shade.v;
    else if (this.open) { /* on the way up it follows the card. Pulled back, it gets light as in the app, but never lighter than the light behind it allows */
      const stay = .45 * smooth(this.lit) * (1 - smooth((this.t - this.openAt - .3) / .3) * smooth(lift / 100)), goal = this.mode === 'drag' || this.parked ? Math.max(stay, 1 - clamp((lift - 1.5) / 100)) : mix(.45 * smooth(this.lit), 1, smooth((this.y - COMMIT) / (PARK - COMMIT)));
      this.dark += (goal - this.dark) * (1 - Math.exp(-dt / .03));
    }
    else this.dark = this.closeAt > this.crossAt ? this.closeEdge * (1 - out((this.t - this.closeAt) / .3)) : .45 * smooth(this.lit);
  }
  /* degrees turn clockwise, as rotationEffect in the app */
  hinted() { const q = clamp(this.y / COMMIT); return { y: 598 - 18 * (1 - q), size: 50 * this.pop.x * (.5 + .5 * q), tilt: 45 * (1 - q) }; }
  view() {
    const t = this.t, o = t - this.openAt, L = this.look, q = clamp(this.y / COMMIT), f = this.flight >= 0 ? (t - this.flight) / (L.star ? FLIGHT : .5) : 9, c = 1 - Math.pow(1 - clamp((t - this.crossAt) / .6), 3);
    const rim = this.closeAt > this.crossAt ? this.lit * this.rimClose : this.lit, drop = this.open && !L.back ? 170 + 119 * smooth(o / .69) : 170, side = this.closeAt > this.crossAt ? 1 : this.rimShown(), top = this.open ? 1 - smooth((o - .49) / .35) : 1;
    const view = { y: this.y, away: clamp(Math.abs(this.y) / 40), dark: this.dark, words: this.words.v, lamp: this.lamp.v, peek: this.peek.v * (this.open ? 1 - clamp((PARK - this.y) / 40) : 1), panel: clamp((this.p - .1) / .6) * (1 - this.leave.v), leave: this.leave.v, asks: [.16, .23, .29, .33].map(d => { const s = (o - d) * 2 * Math.PI / .55; return this.openAt < 0 || s <= 0 ? 0 : 1 - (1 + s) * Math.exp(-s); }) };
    view.light = { edge: BOTTOM - this.y, halo: PEAK * this.band(), rim, top, side, drop, ring: 70 + 490 * c, haloRing: 640 + 760 * c, spread: this.open && !L.back ? smooth((o - .05) / .74) : 1 };
    if (this.flight >= 0 && f < 1.1) {
      const h = this.from, last = this.flightOut.v * (1 - easeOut((f - .84) / .16));
      if (L.star) { const p = fly(f); view.star = { x: 187.5, y: mix(h.y, 15, p), size: mix(h.size, 14, smooth((f - .12) / .75)), tilt: h.tilt * (1 - p), turn: this.spin.x, body: 1, shine: this.shine, soft: 0, grey: 0, alpha: last }; }
      else { const p = out(f); view.star = { x: 187.5, y: mix(h.y, 15, p), size: mix(50, 14, p), tilt: 90 * p, turn: 0, body: 0, shine: 0, soft: 0, grey: 0, alpha: last }; }
    } else view.star = { x: 187.5, ...this.hinted(), turn: L.star ? this.spin.x : 0, body: L.star ? 1 : 0, shine: this.shine, soft: 4 * (1 - q), grey: 1 - q, alpha: this.hint.v * q };
    return view;
  }
}

/* the finger: [time, points up from where it touched, down?] 120 times a second */
const path = (...keys) => { const list = []; for (let t = 0, i = 0; t <= keys.at(-1)[0] + 1e-6; t += 1 / 120) { while (i < keys.length - 2 && t >= keys[i + 1][0]) i++; const [a, y, how] = keys[i], [b, z] = keys[i + 1], s = clamp((t - a) / (b - a)); list.push([t, how === 'shake' ? y + (z - y) * s + 5 * Math.sin((t - a) * 34) : mix(y, z, how === 'line' ? s : smooth(s)), keys[i][3] !== 0]); } return list; };
const SCENES = {
  go: { name: 'Pull and let go', len: 4.2, start: .4, finger: path([0, 0], [.85, 185, 'line'], [1.35, 205]), marks: [1.11, 1.75] },
  shake: { name: 'A trembling thumb', len: 3.6, start: .4, finger: path([0, 0], [.75, 168, 'shake'], [2.05, 168], [2.6, 20]), marks: [1.17] },
  mind: { name: 'Change your mind', len: 3.7, start: .4, finger: path([0, 0], [.6, 205], [.85, 205], [1.15, 95], [1.5, 215], [1.75, 215], [2.3, 30]), marks: [.85, 1.76] },
  catch: { name: 'Catch it in flight', len: 3.6, start: .4, finger: path([0, 0], [.7, 205], [.85, 210]), more: [[1.4, path([0, 0], [.12, 0], [.6, -210], [.75, -225])]], marks: [.92, 1.25, 1.4] },
};
const inputs = s => [[s.start, s.finger], ...(s.more ?? [])];

/* runs both phones through a scene up to time t */
class Run {
  constructor(looks) { this.looks = looks; this.reset(); }
  reset() { this.sims = this.looks.map(l => new Sim(l)); this.n = 0; this.parts = null; }
  to(t, parts) {
    const goal = Math.round(t / DT); if (goal < this.n || parts !== this.parts) { this.reset(); this.parts = parts; }
    while (this.n < goal) { this.n++; const now = this.n * DT, was = now - DT; for (const [at, f] of parts) { const end = f.held ? Infinity : at + f.at(-1)[0], i = Math.min(f.length - 1, Math.floor((now - at) * 120 + 1e-6)); for (const s of this.sims) { if (now >= at && was < at) s.grab(f[0][1]); if (now >= at && was < end && s.mode === 'drag') s.drag(f[Math.max(0, i)][1]); if (now >= end && was < end && s.mode === 'drag') { const a = f.at(-1), b = f[Math.max(0, f.length - 8)]; s.drop(a[0] - b[0] > .01 && !f.held ? (a[1] - b[1]) / (a[0] - b[0]) : 0); } } } this.sims.forEach(s => s.step(DT)); }
  }
}
