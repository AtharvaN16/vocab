class Phone4 extends Phone3 {
  draw(s, thumb) {
    super.draw(s, thumb); if (!s.look.give) return;
    this.rows.forEach((r, i) => { const h = ROW_H + s.look.give * s.room[i].x, k = s.show[i].x, z = s.on === i ? s.press.x : 1 - .03 * s.room[i].x; r.style.height = h + 'px'; r.style.transform = `translateY(${s.shift(i) - 12 * (1 - k)}px) scale(${z})`; for (const c of r.children) c.style.translate = `0 ${(h - ROW_H) / 2}px`; });
  }
}
