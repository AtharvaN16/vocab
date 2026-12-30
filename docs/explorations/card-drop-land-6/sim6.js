/* Round 6: no magnet and no extra room. The card stays under the finger, as in the app today; what is left is the new base of round 2 and the faults of the review that do not need the magnet. */
const AWAY = 500, STAY = 8;
class Sim6 extends Sim2 {
  constructor(look, scene) { super(look, scene); this.rolled = -1; this.room = this.rows.map(() => new Spring(0, .36, .5)); this.wide = new Spring(0, .34, 0); }
  /* the toggle: look.give points of extra height for the lit row, on a spring. Rows under it never move, those above step up, and the finger is read against the list without the extra room. */
  get springs() { return [...super.springs, ...(this.room ? [this.wide, ...this.room] : [])]; }
  get give() { return this.look.give ?? 0; }
  sheet() { return super.sheet() + (this.flat || !this.wide ? 0 : this.give * this.wide.x * (1 - this.sink.x)); }
  shift(i) { return this.give * (this.wide.x - this.room.slice(i).reduce((a, r) => a + r.x, 0)); }
  scaleOf(i) { return this.on === i ? this.press.x : 1 - .03 * this.room[i].x; }
  setHover(i) { super.setHover(i); this.wide.t = i === null ? 0 : 1; this.room.forEach((r, j) => { r.t = i === j && !this.rolling ? 1 : 0; }); }
  drop() { const z = this.scaleOf(this.hover); super.drop(); this.wide.set(.26, 0).t = 0; this.room.forEach(r => { r.set(.26, 0).t = 0; }); if (this.give) this.press.x = z; }
  get flick() {
    const t = this.trail, b = t.at(-1); let i = t.length - 2; while (i > 0 && b.t - t[i].t < .008) i--; const a = t[i]; if (!a || this.now - b.t > .05) return { x: 0, y: 0 };
    const d = Math.max(.008, b.t - a.t); return { x: (b.x - a.x) / d, y: (b.y - a.y) / d };
  }
  /* a lit row lets go only when the finger is clearly on the next one */
  rowAt(p) { const i = super.rowAt(p), h = this.hover; if (i === null || h === null) return i; const y = this.rowY(h); return p.y > y - 4 - Math.max(STAY, this.give) && p.y < y + ROW_H + 4 + STAY ? h : i; }
  get rolling() { return this.now - this.rolled < .12; }
  tap(power, name) { if (name === 'Row lights up' && this.rolling) { this.ticked = null; return; } super.tap(power, name); }
  track(dt) {
    const was = this.scroll; this.flat = true; super.track(dt); this.flat = false; if (this.phase !== 'drag') return;
    if (this.scroll !== was) { this.rolled = this.now; this.room.forEach(r => { r.t = 0; }); } else if (!this.rolling && this.hover !== null) this.room[this.hover].t = 1;
  }
  lift(v = this.flick) { if (this.phase === 'drag' && this.lifted && this.hover !== null && v.y < -AWAY) { this.events.push({ t: this.now, name: 'Thrown back' }); this.off = this.now; this.goHome(v); return; } super.lift(v); }
  cancel() { if (this.phase !== 'drag') return; this.off = this.now; this.goHome({ x: 0, y: 0 }); }
}
const SCENE = {
  save: { n: 4, keys: [...START, [2.2, X, 648], [2.65, X, 648], [3.1, X, 698], [3.5, X, 698], [3.95, X, 640], [4.45, X, 640]] },
  back: { n: 4, keys: [...START, [2.15, X, 700], [2.7, X, 700], [2.8, X, 610]], cut: .55 },
  scroll: { n: 8, keys: [...START, [2.3, X, 780], [3.7, X, 780], [4.2, X, 698], [4.8, X, 698]] },
};
/* like auto(), but the last stretch may be let go at full speed */
function thumb(scene, rest = .5) {
  const keys = scene.keys, end = keys.at(-1)[0] - (scene.cut ? (keys.at(-1)[0] - keys.at(-2)[0]) * (1 - scene.cut) : 0);
  return s => {
    const t = s.now - rest; if (t < 0 || s.done) return; if (s.phase === 'idle' && !s.began) { s.began = true; s.press1({ x: keys[0][1], y: keys[0][2] }); }
    const c = Math.min(t, end), j = Math.max(0, keys.findIndex((k, i) => !keys[i + 1] || c <= keys[i + 1][0])), b = keys[j + 1] ?? keys[j], u = b === keys[j] ? 0 : smooth((c - keys[j][0]) / (b[0] - keys[j][0])); s.move({ x: lerp(keys[j][1], b[1], u), y: lerp(keys[j][2], b[2], u) }); if (t >= end) { s.done = true; s.lift(); }
  };
}
