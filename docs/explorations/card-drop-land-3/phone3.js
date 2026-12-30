class Phone3 extends Phone2 {
  constructor(host, k) { super(host, k); this.el.thumb = document.createElement('div'); this.el.thumb.className = 'thumb'; this.el.scr.insertBefore(this.el.thumb, this.el.hap); }
  draw(s, thumb) {
    super.draw(s); const more = s.open52 ?? 0;
    if (s.look.hold === 'room') this.rows.forEach((r, i) => { const h = ROW_H + GROW * s.room[i].x, y = s.above(i); r.style.height = h + 'px'; r.style.transform = `translateY(${y}px) ` + r.style.transform; for (const c of r.children) c.style.translate = `0 ${(h - ROW_H) / 2}px`; });
    const f = s.finger, t = this.el.thumb.style; this.el.tip.style.visibility = thumb ? 'hidden' : ''; t.opacity = f && thumb ? Math.min(1, s.down * 1.2) : 0; if (f) t.transform = `translate(${f.x - 52}px, ${f.y - 44}px) rotate(-30deg) translateY(${(1 - s.down) * 30}px)`;
  }
}
