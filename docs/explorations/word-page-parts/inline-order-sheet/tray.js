/* ---- the one change. An example is written as a definition is: alone, in the same place, with the same keys.
   All of them, for the order, lie on a sheet in the place of the keyboard. The rest is edit-in-place, loaded unchanged ---- */
const DRAWER = bez(.32, .72, 0, 1), BASE0 = 804, HEAD = 34, TAIL = 26;
Track.prototype.sheet = function (t, to, r = .5) { return this.add({ t, k: 'f', to, r }); };
const step0 = step; step = (e, x, v, t) => e && e.k === 'f' ? [mix(x, e.to, DRAWER(cl((t - e.t) / e.r))), 0] : step0(e, x, v, t);
class Tray extends Sim {
  constructor() { super('ex'); for (const n of 'tray toff tfade solo grip'.split(' ')) this.F[n] = new Track(0); this.mine_ = 1; }
  /* one example is not a list: it stands alone. Only the sheet shows all of them */
  put(t, patch) { const s = this.s(t), p = { ...patch }, sort = p.sort ?? s.sort; if (p.list && !sort) p.list = 0; if (sort && p.kb) p.kb = 0; return super.put(t, p); }
  one(s) { const i = s.aim && this.item(s, s.aim); return i?.k === 'e' && s.what === 'text' ? i : null; }
  col(s) { const i = this.one(s); return i && !s.sort ? (i.gone ? [] : [i]) : super.col(s); }
  sheetTop(s) { const e = this.exs(s); return BASE0 - TAIL - HEAD - e.reduce((a, i) => a + this.room(s, i) + GAP, -GAP); }
  plan(t) {
    const s = this.s(t), i = this.one(s); if (!i) { delete BASE.e; return super.plan(t); } BASE.e = s.home ? this.mid(s, i.of) - this.room(s, i) / 2 : DEF; const p = super.plan(t); if (!s.sort) return p;
    p.seats = p.seats.ok ? { ok: p.seats.ok } : {}; let v = this.sheetTop(s) + HEAD; for (const i of this.exs(s)) { p.y[i.id] = v; v += this.room(s, i) + GAP; } p.top = 104; p.low = 900; p.o.max = 1; return p;
  }
  /* the key that takes the keyboard away */
  pills(o) { const l = super.pills(o); if (o.k !== 'e' || this.exs(o.s).length < 2) return l; const wide = l.filter(q => q.id !== 'undo'), w = 327 - 56 * (1 + l.length - wide.length), each = (w - 8 * (wide.length - 1)) / wide.length; return [...wide.map((q, i) => ({ ...q, x: 24 + i * (each + 8), w: each })), ...l.filter(q => q.id === 'undo').map(q => ({ ...q, x: 247 })), { id: 'all', x: 303, w: 48, ic: 'order', t: '' }]; }
  refresh(t, how) {
    super.refresh(t, how); if (!this.mine_) return; const s = this.s(t), i = this.one(s), F = this.F, solo = +!!(i && !s.sort && !s.home && s.mode !== 'rest'); if (F.solo.goal(9e9) !== solo) F.solo.ease(solo ? t : t + .08, solo, solo ? .12 : .3); if (s.sort && F.front.goal(9e9)) F.front.ease(t, 0, .2);
  }
  begin(t, p) { super.begin(t, p); if (this.one(this.s(t))) super.put(t, { both: 1 }); }
  /* the sheet lies where the keyboard is. The keyboard goes and it is there. Your sentence goes down into its row */
  sort(t) {
    const s = this.s(t), i = this.one(s); if (!i || s.sort) return; if (!i.text.trim()) return; this.F.tray.set(t, 1); this.F.tfade.set(t, 1); this.F.toff.set(t, 0); this.F.grip.set(t, 0).ease(t + .1, 1, .25); this.put(t, { sort: 1, list: 1, kb: 0, mode: 'edit', draft: '', es: 0, both: 1 }); const y = this.plan(t).y; this.F.list.set(t, 1); this.F.out.set(t, 1);
    for (const e of this.exs(s)) if (e.id !== i.id) { const a = this.act(e.id); a.fly.set(t, 1); a.own.set(t, 1); (this.Y[e.id] ??= new Track(0)).set(t, y[e.id]); if (y[e.id] < y[i.id]) a.show.set(t, 0).ease(t + .2, 1, .2); } this.focus(t); this.refresh(t); for (const k of ['ex', 'rw', 'undo', 'all']) this.K[k]?.o.ease(t, 0, .08);
  }
  away_(t, up) { const F = this.F; if (!F.tray.goal(9e9)) return; if (up) { F.tray.set(t + .42, 0); F.toff.sheet(t, 0, .1); } else { F.toff.sheet(t, 300, .4); F.tray.set(t + .4, 0); } F.tfade.ease(t, 0, .2); }
  /* back to the keyboard: the other sentences stay on the sheet until the keyboard lies over them */
  to(t, id, cur) {
    const s = this.s(t), F = this.F; if (!s.sort) return super.to(t, id, cur); const y = this.plan(t).y; this.away_(t, 1); F.grip.ease(t, 0, .12); super.put(t, { sort: 0, list: 0 }); super.to(t, id, cur); F.out.set(t, 1).set(t + .42, 0);
    for (const e of this.exs(s)) if (e.id !== id) { const a = this.act(e.id); a.fly.set(t, 1).set(t + .42, 0); a.own.set(t, 1).set(t + .42, 0); this.Y[e.id].set(t, y[e.id]); if (y[e.id] < y[id]) a.show.ease(t, 0, .07).set(t + .42, 1); }
  }
  close(t, how) {
    const F = this.F, s = this.s(t); if (s.sort) { this.away_(t); super.put(t, { sort: 0 }); } else if (F.tray.goal(t)) { F.toff.sheet(t, 300, .4); F.tray.set(t + .4, 0); F.out.ease(t, 0, .12); for (const e of this.exs(s)) if (e.id !== s.aim) { this.act(e.id).fly.set(t, 0); this.act(e.id).own.set(t, 0); } }
    super.close(t, how);
  }
  aside(t) { const s = this.s(t); s.sort ? this.to(t, s.aim, this.item(s, s.aim).text.length) : super.aside(t); }
  touch(t, sp, x, y) { if (sp.n === 'all') return this.sort(t); if (sp.n === 'tray') return; return super.touch(t, sp, x, y); }
  spots(t) {
    const s = this.s(t); if (!s.sort) return super.spots(t); const y = this.plan(t).y, out = [{ n: 'ok', x: 311, y: 52, w: 44, h: 44 }]; for (const i of this.exs(s)) { const q = { y: y[i.id] - 12, h: this.room(s, i) + 24, id: i.id }; if (this.exs(s).length > 1) out.push({ n: 'grip', x: 8, w: 38, ...q }); out.push({ n: 'text', x: 46, w: 321, ...q }); } return [...out, { n: 'tray', x: 8, y: this.sheetTop(s), w: 359, h: BASE0 - this.sheetTop(s) }];
  }
  /* pull the sheet down: the keyboard is back */
  slide(t, v, end) { const s = this.s(t); if (!s.sort) return super.slide(t, v, end); if (s.lift) return; const d = -v > 0 ? -v : -10 * (1 - Math.exp(v / -60)); if (end && d > 56) return this.aside(t); const y = this.plan(t).y; end ? this.F.toff.go(t, 0, .34) : this.F.toff.set(t, d); for (const i of this.exs(s)) end ? this.Y[i.id].go(t, y[i.id], .34) : this.Y[i.id].set(t, y[i.id] + d); }
}
class TrayPhone extends Phone {
  constructor(host) { super(host); this.tray = this.mk('tray', '<i class="a"></i>', 47); }
  draw(m, t, calm) {
    super.draw(m, t, calm); const F = m.F, s = m.s(t), on = F.tray.at(t) > .5, d = s.card?.[0] === 'D' && this.txt[s.card.slice(1)], solo = cl(F.solo.at(t)); if (d && solo > 0) show(d, d.style.opacity * (1 - solo)); if (d && m.one(s)) d.style.color = rgb(143);
    if (F.tray.at(t) > .5 && s.mode !== 'rest') for (const i of m.exs(s)) { const g = this.grips[i.id]; if (!g || i.gone) continue; if (i.id === s.aim) s.sort ? show(g, g.style.opacity * cl(F.grip.at(t))) : show(g, cl(F.grip.at(t))); else if (!s.sort) show(g, cl(m.act(i.id).show.at(t))); }
    const top = on ? m.sheetTop(s) : 900, off = calm ? F.toff.goal(t) > 200 ? 0 : F.toff.at(t) : F.toff.at(t); show(this.tray, on ? calm ? cl(F.tfade.at(t)) : 1 : 0); show(this.tray.firstChild, cl(F.grip.at(t))); this.tray.style.height = Math.max(0, BASE0 - top) + 'px'; move(this.tray, 8, top + off);
  }
}
/* ---- the played scene: the same things at the same moments on both phones ---- */
const drag = (m, t, a, b, r) => { const s = m.s(t), e = m.exs(s), i = e[a], y = m.plan(t).y, up = b < a, d = y[e[b].id] - y[i.id] + (up ? -6 : 6), y0 = y[i.id] + 11; m.finger(t, GRIP + 4, y0); m.mark(t, 'Drag a sentence'); m.grab(t, i.id); for (let u = 0; u <= r + 1e-6; u += 1 / 60) { const v = INOUT(u / r); m.F.fy.set(t + .1 + u, y0 + d * v); m.carry(t + .1 + u, d * v); } m.F.fo.ramp(t + r + .3, 0, .16); m.drop(t + r + .3); return t + r + .3; };
const play = m => {
  const c = m.nth(0, 0), more = !!m.sort; m.tapCard(.7, c); m.hold(1.7, c, 90, 420, 18); m.marks.at(-1)[1] = 'Hold the example'; if (more) m.press(3.3, 'all', 'The new key: the keyboard goes, the sheet is there'); const e = drag(m, 4.5, 2, 0, .6); m.press(e + 1, 'text', 'Tap a sentence: write again', m.exs(m.s(e + 1))[1].id); m.press(e + 2.6, 'ok', 'Done'); m.done = e + 2.6; m.end = m.done + 1.8; return m;
};
