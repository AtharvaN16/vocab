/* The row never changes its size on the page: its text only moves, and a taller plate behind it is cut to height. */
class Phone5 extends Phone4 {
  fill(rows) { if (this.names === rows) return; super.fill(rows); this.rows.forEach(r => { r.style.background = 'none'; r.insertAdjacentHTML('afterbegin', '<div class="plate"></div>'); }); }
  draw(s, thumb) {
    super.draw(s, thumb); this.rows.forEach((r, i) => {
      const g = s.look.give * s.room[i].x, k = s.show[i].x, z = s.scaleOf(i); r.style.background = 'none'; r.style.height = ROW_H + 'px'; r.style.transform = `translateY(${s.shift(i) + g / 2 - 12 * (1 - k)}px) scale(${z})`;
      for (const c of r.children) c.style.translate = ''; r.firstChild.style.clipPath = `inset(${20 - g / 2}px 0 round 16px)`;
    });
  }
}
