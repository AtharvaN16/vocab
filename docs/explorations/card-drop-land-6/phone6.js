/* With look.give a lit row grows: the text only moves, and a taller plate behind it is cut to height. Without it this is Phone3. */
class Phone6 extends Phone3 {
  fill(rows) { if (this.names === rows) return; super.fill(rows); if (this.grow) this.rows.forEach(r => r.insertAdjacentHTML('afterbegin', '<div class="plate"></div>')); }
  draw(s, thumb) {
    this.grow = !!s.look.give; super.draw(s, thumb); if (!this.grow) return;
    this.rows.forEach((r, i) => { const g = s.look.give * s.room[i].x, k = s.show[i].x; r.style.background = 'none'; r.style.transform = `translateY(${s.shift(i) + g / 2 - 12 * (1 - k)}px) scale(${s.scaleOf(i)})`; r.firstChild.style.clipPath = `inset(${20 - g / 2}px 0 round 16px)`; });
  }
}
