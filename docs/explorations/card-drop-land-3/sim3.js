/* Round 3: the new base with the magnet (../card-drop-land-2/sim2.js). The only question is where the card sits while a row holds it. */
const GROW = 52, SMALL = .2, SW = W * SMALL, SH = H * SMALL;
class Sim3 extends Sim2 {
  constructor(look, scene) { super({ magnet: 1, ...look }, scene); this.room = this.rows.map(() => new Spring(0, .3, 0)); }
  get springs() { return [...super.springs, ...(this.room ?? [])]; }
  get open52() { return this.look.hold === 'room' && this.room ? this.room.reduce((a, r) => a + r.x, 0) * GROW : 0; }
  /* the finger is always read against the list as it is without the extra room, so the rows never run away from it */
  sheet() { return super.sheet() + (this.flat ? 0 : this.open52 * (1 - this.sink.x)); }
  track(dt) { this.flat = true; super.track(dt); this.flat = false; }
  setHover(i) { super.setHover(i); this.room.forEach((r, j) => { r.t = i === j ? 1 : 0; }); }
  above(i) { return this.look.hold === 'room' ? this.room.slice(0, i).reduce((a, r) => a + r.x, 0) * GROW : 0; }
  held() {
    const free = Sim.prototype.held.call(this), m = this.mag?.x; if (!m || !this.lifted) return free;
    this.flat = true; const top = this.rowY(this.at.x), mid = top + ROW_H / 2; this.flat = false;
    const f = this.finger, pull = clamp((f.y - mid) * .12, -6, 6), side = (f.x - 200) * .08, d = { side: { x: 306 + side, y: mid + pull, s: SMALL }, thumb: { x: clamp(f.x, 24 + SW / 2 + 8, 351 - SW / 2 - 8), y: top + 8 - SH / 2 + pull, s: SMALL }, dot: { x: 52, y: mid + pull * .5, s: .1 }, room: { x: 351 - 10 - SW / 2, y: mid - this.open52 / 2 + pull * .5, s: SMALL } }[this.look.hold];
    return { x: lerp(free.x, d.x, m), y: lerp(free.y, d.y, m), s: lerp(free.s, d.s, m) };
  }
  drop() { super.drop(); this.room.forEach(r => { r.set(.26, 0).t = 0; }); }
  /* the landing: seen first, faded after. Above the thumb the card falls into the row; with the open row, the row closes on it */
  pose2() {
    const p = super.pose2(), hold = this.look.hold; if (this.phase !== 'drop' || (hold !== 'thumb' && hold !== 'room')) return p;
    const t = this.now - this.off, a = 1 - smooth((t - .07) / .13), u = OUT(clamp(t / .24)), shut = 1 - this.open52 / GROW; if (a <= 0) { p.held = null; return p; }
    const y = hold === 'thumb' ? this.out.y + (SH / 2 + 22) * u : this.out.y + GROW / 2 * shut; p.held = { ...this.out, y, s: this.out.s * (1 - .4 * (hold === 'thumb' ? u : shut)), a, b: 3 * (1 - a), ring: this.outRing }; return p;
  }
}
const WALK = [...START, [2.15, X, 648], [2.55, X, 648], [3.0, X, 698], [3.4, X, 698], [4.0, X, 562], [4.45, X, 562], [4.9, X, 630], [5.4, X, 630]];
const walk = n => n === 4 ? WALK : path({}, n, false);
