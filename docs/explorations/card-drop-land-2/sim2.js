/* Round 2 on top of ../card-drop-land/sim.js: the new base and five directions, each one thing added to the same pull. Today is the first Sim, untouched. */
const KEYS_H = 291, NAME = 'Light', SAVE = { x: 316 }, DOCK = { x: 306, s: .2 };
const SETS = { 1: ['fav'], 4: SHORT, 8: LONG };
const rowsFor = (look, n) => { let r = SETS[n]; if (look.last && r.includes('lit')) r = ['lit', ...r.filter(x => x !== 'lit')]; return look.create ? [...r, 'new'] : r; };

class Sim2 extends Sim {
  constructor(look, scene) {
    super({ end: 1, scroll: 1, ...look }, scene);
    const n = this.rows.length; this.mid = Math.max(MID, 85 + STEP_H * Math.min(n, 5.5)); this.low = look.last ? 85 + STEP_H : PEEK; this.span = RISE * (this.mid - PEEK) / (MID - PEEK);
    this.mag = new Spring(0, .28, .12); this.at = new Spring(0, .26, .12); this.fans = this.rows.map(() => new Spring(0, .32, .15)); this.kb = new Spring(0, .4, 0); this.small = new Spring(0, .3, 0); this.field = new Tween(0); this.typed = 0; this.homed = false; this.made = false; this.poke = null;
  }
  get springs() { return [...super.springs, ...(this.fans ? [this.mag, this.at, this.kb, this.small, ...this.fans] : [])]; }
  get tweens() { return [...super.tweens, ...(this.field ? [this.field] : [])]; }
  /* a card held near its lower edge has little screen left below it: the panel then comes up faster */
  press1(p) { super.press1(p); this.span = Math.min(this.span, Math.max(24, 764 - p.y - BREAK)); }
  /* once the list is up it stands still while you aim; it goes only when the finger leaves it upward */
  move(p) { if (this.phase === 'drag' && this.up) { this.finger = p; this.trail.push({ ...p, t: this.now }); if (this.trail.length > 30) this.trail.shift(); return; } super.move(p); }
  visible() { return Math.max(0, this.peek.x) * this.low + eased(this.rise.x) * (this.mid - this.low); }
  shrink() { return this.small ? lerp(super.shrink(), this.c.x, clamp(this.small.x)) : super.shrink(); }
  sheet() { const v = lerp(this.visible() + this.lean.x, FULL + 8, this.open.x) + KEYS_H * Math.max(0, this.kb.x); return v * (1 - this.sink.x); }
  held() {
    const p = super.held(); if (!this.look.magnet || !this.mag.x) return p;
    const m = this.mag.x, y = this.rowY(this.at.x) + ROW_H / 2; return { x: lerp(p.x, DOCK.x + (this.finger.x - 200) * .08, m), y: lerp(p.y, y + clamp((this.finger.y - y) * .12, -8, 8), m), s: lerp(p.s, DOCK.s, m) };
  }
  near(p) { const top = 812 - this.sheet(); if (p.x < 8 || p.x > 367 || p.y < top + ROWS - 44) return null; let i = Math.round((p.y - this.rowY(0) - ROW_H / 2) / STEP_H); return clamp(i, 0, this.rows.length - 1); }
  setHover(i) {
    if (i === this.hover) return; const was = this.hover; super.setHover(i);
    this.mag.t = i === null ? 0 : 1; if (i !== null) { if (was === null) this.at.snap(i); else this.at.t = i; } this.fans.forEach((f, j) => { f.t = i === j ? 1 : 0; });
  }
  track(dt) {
    if (this.phase !== 'drag') return;
    if (!this.lifted && this.dwell !== null && this.now - this.dwell >= DWELL) this.free();
    if (!this.lifted) return;
    const L = this.look; let rise = this.broken ? Math.max(0, (this.dy - BREAK) / this.span) : 0;
    if (rise >= 1 && !this.up) { this.up = true; this.catch = 0; this.gap = this.rise.x - 2.2; } else if (this.up && this.finger.y < 812 - this.sheet() - 8) { this.up = false; this.gap = this.rise.x - rise; this.move(this.finger); if (!this.broken) rise = 0; } if (this.up) rise = 2.2; this.small.t = this.up ? 1 : 0;
    if (this.now < this.catch) { this.rise.t = rise; this.gap = null; } else { this.gap = (this.gap ?? this.rise.x - rise) * Math.exp(-dt * 16); this.rise.snap(rise + this.gap); }
    if (L.last && this.broken !== this.first) { this.first = this.broken; this.show[0].go(this.broken ? 1 : 0, .22, OUT, this.now, this.broken ? .08 : 0); }
    const show = rise > .3;
    if (show !== this.shown) { this.shown = show; this.shownAt = this.now; this.show.forEach((k, i) => { if (L.last && !i) return; show ? k.go(1, .22, OUT, this.now, DELAY[Math.min(i, 4)]) : k.go(0, .15, OUT, this.now); }); }
    if (rise > .5) {
      const most = Math.max(0, ROWS + this.rows.length * STEP_H - (EDGE - 812 + this.sheet())), y = this.finger.y, top = 812 - this.sheet() + ROWS;
      if (y > EDGE - 64) this.scroll = Math.min(most, this.scroll + 330 * smooth((y - EDGE + 64) / 40) * dt); else if (this.scroll > 0 && y > top - 50 && y < top + 36) this.scroll = Math.max(0, this.scroll - 330 * smooth((top + 36 - y) / 40) * dt);
    }
    const bottom = this.finger.y - this.grab.y * LIFTED + H * LIFTED / 2, edge = 812 - this.visible() - this.lean.x + TOP, touch = this.broken && bottom > edge - (this.touched ? 10 : 0);
    if (touch !== this.touched) { this.touched = touch; this.title.go(touch ? 1 : 0, .2, OUT, this.now); this.lean.t = touch ? LEAN : 0; if (touch) this.tap(1, L.last ? 'Last one lights up' : ''); }
    const ready = rise > .5 && this.now - this.shownAt >= DWELL, pick = ready ? (L.magnet || L.last ? this.near(this.finger) : this.rowAt(this.finger)) : null;
    this.setHover(L.last && this.touched ? pick ?? 0 : pick); if (L.last && this.ticked === null && this.hover === 0) this.ticked = 0;
    if (this.hover !== null && rise >= 1.15 && this.ticked !== this.hover) { this.ticked = this.hover; this.tap(1, 'Row lights up'); }
  }
  drop() {
    this.phase = 'drop'; this.out = this.held(); this.outRing = this.shrink(); this.on = this.hover; this.hover = null; this.gone.go(1, .12, OUT, this.now); this.tap(3); this.press.set(.16, 0).t = .95;
    /* the card goes home while the fog still covers it, so at the end only the fog has to clear */
    this.after(.06, () => { this.homed = true; this.back.snap(0); this.back.go(1, .24, OUT, this.now); this.chrome.go(0, .24, OUT, this.now); });
    this.after(.1, () => { this.press.set(.34, .35).t = 1; });
    if (this.rows[this.on] === 'new') { this.after(.26, () => this.name()); return; }
    this.after(.3, () => { this.leave(); this.phase = 'back'; });
  }
  name() {
    this.naming = true; this.field.go(1, .2, OUT, this.now); this.kb.t = 1; this.events.push({ t: this.now, name: 'Name it' });
    this.show.forEach((k, i) => { if (i !== this.on) k.go(.35, .2, OUT, this.now); });
    const from = .75; [...NAME].forEach((_, i) => this.after(from + i * .13, () => { this.typed = i + 1; }));
    const done = from + NAME.length * .13 + .5;
    this.after(done - .15, () => { this.poke = { x: SAVE.x, y: 812 - this.sheet() + 48 }; });
    this.after(done, () => { this.poke = null; this.made = true; this.lit = this.on; this.tap(0, ''); this.events.push({ t: this.now, name: 'Saved' }); this.show.forEach(k => k.go(1, .2, OUT, this.now)); this.field.go(0, .2, OUT, this.now); });
    this.after(done + .3, () => { this.kb.t = 0; this.leave(); this.phase = 'back'; });
  }
  step(dt) { super.step(dt); if (this.poke) this.finger = this.poke; this.down += ((this.poke || this.phase === 'drag' ? 1 : 0) - this.down) * Math.min(1, dt * 22); }
  pose() {
    if (this.poke || this.naming) { const f = this.finger; this.finger = this.last ?? f; const p = this.pose2(); this.finger = f; return p; } this.last = this.finger; return this.pose2();
  }
  pose2() {
    const p = super.pose(); p.fog = clamp((p.v - this.low) / Math.max(1, this.mid - this.low));
    if (this.homed && this.lifted) { const k = this.back.x; p.deck = { y: 0, s: lerp(.97, 1, k), a: k, b: 4 * (1 - k) }; p.pull = 0; p.pile = k; p.q = 0; if (this.phase === 'back') p.fog *= 1; }
    if (this.naming) p.fog = this.phase === 'back' ? 1 - this.sink.x : 1;
    return p;
  }
}

/* the finger for each version and number of collections */
const DOWN = [...START, [2.2, X, 650], [2.6, X, 650]], HOPS = [...START, [2.15, X, 648], [2.5, X, 648], [2.95, X, 698], [3.3, X, 698], [3.75, X, 632], [4.2, X, 632]];
function path(look, n, today, hops, alone) {
  if (look.last) return [...START, [1.6, X, 594], [1.95, X, 594]];
  if (alone) return DOWN;
  if (look.create) return n === 4 ? [...START, [2.3, X, 763], [2.75, X, 763]] : [...START, [2.3, X, 776], [4.1, X, 776]];
  if (n === 1) return [...START, [2.1, X, 616], [2.6, X, 616]];
  if (n === 8) return today ? SCENES.list.today : [...START, [2.3, X, 780], [3.6, X, 780], [4.1, X, 698], [4.5, X, 698]];
  return hops ? HOPS : DOWN;
}
