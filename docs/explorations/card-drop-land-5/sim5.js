/* Round 5: round 4 after the review. Same design; each block names the fault it takes away. */
const AWAY = 500, CALM = matchMedia('(prefers-reduced-motion: reduce)').matches;
class Sim5 extends Sim4 {
  constructor(look, scene) {
    super(CALM ? { ...look, give: 0 } : look, scene); this.rolled = -1; this.fade = 0;
    if (CALM) { this.mag.set(.28, 0); this.at.set(.26, 0); }
  }
  /* the speed of the last move only; a finger that rests has none */
  get flick() {
    const t = this.trail, b = t.at(-1); let i = t.length - 2; while (i > 0 && b.t - t[i].t < .008) i--; const a = t[i]; if (!a || this.now - b.t > .05) return { x: 0, y: 0 };
    const d = Math.max(.008, b.t - a.t); return { x: (b.x - a.x) / d, y: (b.y - a.y) / d };
  }
  setHover(i) { super.setHover(i); if (this.rolling) this.room.forEach(r => { r.t = 0; }); }
  /* while the list scrolls the rows stay shut and silent; they answer once, when it stops */
  get rolling() { return this.now - this.rolled < .12; }
  tap(power, name) { if (name === 'Row lights up' && this.rolling) { this.ticked = null; return; } super.tap(power, name); }
  track(dt) {
    const was = this.scroll; super.track(dt); if (this.phase !== 'drag') return; if (this.scroll !== was) { this.rolled = this.now; this.room.forEach(r => { r.t = 0; }); } else if (!this.rolling && this.hover !== null) this.room[this.hover].t = 1;
  }
  /* a quick throw back up is a change of mind, even over a row; an interrupted touch never saves */
  lift(v = this.flick) { if (this.phase === 'drag' && this.lifted && this.hover !== null && v.y < -AWAY) { this.events.push({ t: this.now, name: 'Thrown back' }); this.off = this.now; this.goHome(v); return; } super.lift(v); }
  cancel() { if (this.phase !== 'drag') return; this.off = this.now; this.goHome({ x: 0, y: 0 }); }
  scaleOf(i) { return this.on === i ? this.press.x : 1 - .03 * this.room[i].x; }
  /* let go early: the press starts from the size the row has now, and the card finishes its way before it fades */
  drop() {
    const i = this.hover, z = this.scaleOf(i), way = Math.abs(this.at.x - i) * STEP_H + (1 - clamp(this.mag.x)) * 80; super.drop(); this.press.x = z; this.press.v = 0; this.press.t = .95;
    this.fade = clamp(way / 60) * .1; this.gone.snap(0); this.gone.go(1, .12, OUT, this.now, this.fade); if (this.fade) { this.at.set(.18, 0).t = i; this.mag.set(.18, 0).t = 1; }
  }
  pose2() {
    const p = super.pose2(); if (!p.held || !this.fade || this.phase === 'home' || this.on === null) return p; const f = this.gone.x, h = this.held(); p.held = { ...p.held, x: h.x, y: h.y, s: h.s * (1 - .08 * f) }; return p;
  }
}
/* four things a thumb does */
const SCENE = {
  aim: { n: 4, keys: WALK },
  quick: { n: 4, keys: [...START, [2.15, X, 648], [2.6, X, 648], [2.72, X, 706]] },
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
