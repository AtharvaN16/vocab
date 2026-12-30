/* Round 4: the card at the side, as in round 3, and the row under it gives a little, on a spring. give = 0 is round 3 untouched. */
const GIVE_D = .36, GIVE_B = .5;
class Sim4 extends Sim3 {
  constructor(look, scene) { super({ hold: 'side', give: 0, ...look }, scene); this.room = this.rows.map(() => new Spring(0, GIVE_D, GIVE_B)); this.wide = new Spring(0, .34, 0); }
  get springs() { return [...super.springs, ...(this.wide ? [this.wide] : [])]; }
  get given() { return this.wide ? this.room.reduce((a, r) => a + r.x, 0) * this.look.give : 0; }
  /* the panel is a big surface, so it follows without a bounce; only the rows spring */
  sheet() { return super.sheet() + (this.flat || !this.wide ? 0 : this.look.give * this.wide.x * (1 - this.sink.x)); }
  setHover(i) { super.setHover(i); this.wide.t = i === null ? 0 : 1; }
  /* rows under the held one never move; those above step up by the same amount, so the gaps stay 8 pt and only one edge moves when you change rows */
  shift(i) { return this.look.give * (this.room.slice(0, i).reduce((a, r) => a + r.x, 0) + this.wide.x) - this.given; }
  /* the room a row has taken is also yours to move in: it keeps the card until you leave the row as you see it */
  near(p) { const i = super.near(p), h = this.hover; if (i === null || h === null || !this.look.give) return i; const y = this.rowY(h); return p.y > y - 4 - this.look.give && p.y < y + ROW_H + 4 ? h : i; }
  held() { const p = super.held(); if (this.look.give && this.lifted && this.mag.x) p.y -= this.given / 2 * this.mag.x; return p; }
  drop() { super.drop(); this.wide.set(.26, 0).t = 0; }
  pose2() { const p = super.pose2(); if (this.phase === 'drop' && p.held && this.look.give) p.held.y += (this.look.give - this.given) / 2; return p; }
}
