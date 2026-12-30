/* ---- the one change: a card that you move is only as high as its text, so you see the others. All the rest is edit-in-place, loaded unchanged ---- */
class One extends Sim {
  constructor() { super('move'); this.fold = {}; }
  cut(t) { super.cut(t); for (const id in this.fold) this.fold[id].cut(t); }
  haul(t, dx, dy) { const s = this.s(t), key = s.hand; if (key && !s.hauled) (this.fold[key] ??= new Track(0)).go(t, 1, .3); super.haul(t, dx, dy); }
  land(t, opens) { const key = this.s(t).hand; super.land(t, opens); if (this.fold[key]?.goal(9e9)) this.fold[key].go(t, 0, .38); }
  /* up to the text and the same space under it as over the title */
  lowEdge(s, key) { const i = this.item(s, key.slice(1)); return DEF - CARD.y + tall('d', i?.text || 'x') + 30; }
  played() {
    const D = n => this.nth(0, n), y = n => this.lay(this.s(0))[D(n)].y; let t = this.haulTo(1, D(1), y(0) - 8, .8);
    t = this.haulTo(t + 1.5, D(0), y(2) + 4, 1); this.end = t + 1.8; return this;
  }
}
class OnePhone extends Phone {
  draw(m, t, calm) {
    super.draw(m, t, calm); const s = m.s(t);
    for (const key in m.fold) {
      const k = m.fold[key], v = calm ? k.goal(t) : k.at(t), e = this.plates[key], on = v > .001, t0 = k.ev.filter(e => e.t <= t).at(-1)?.t ?? -9, d = calm ? t - t0 : 9, seen = d < .12 ? 1 - sm(d / .12) : sm(win(d, .12, .32)); if (!e) continue;
      /* it lands: the card grows again behind its neighbours, its front copy stays small and fades */
      const H = v => mix(471, m.lowEdge(s, key), v), h = H(v), all = cl(m.C[key].top.at(t)) > .004 ? [[e, h], [this.hand, k.goal(t) || calm ? h : H(k.at(t0))]] : [[e, h]];
      for (const [p, h] of all) { p.style.transformOrigin = on ? '163.5px 235.5px' : ''; p.style.height = on ? h.toFixed(2) + 'px' : '471px'; p.style.opacity *= seen; } e.tall = on ? h : 471;
    }
  }
}
