/* ---- one text: in place, as in edit-in-place (its code is loaded unchanged). All of them: the sheet ---- */
const SB = 804, DRAWER = bez(.32, .72, 0, 1), FLY = .46, NEW = 'Add a definition', COUNT = { x: 34, y: 258, w: 236, h: 44 };
Track.prototype.sheet = function (t, to, r = .5) { return this.add({ t, k: 'f', to, r }); };
const step0 = step; step = (e, x, v, t) => e && e.k === 'f' ? [mix(x, e.to, DRAWER(cl((t - e.t) / e.r))), 0] : step0(e, x, v, t);
/* f: size of a row's text. head: from the top of the sheet to the first row. pad: over and under a text. first: what the first row has more. add: the last row */
const KIND = {
  stack: { name: 'The pile, straight', cls: 'q', f: 21, head: 0, pad: 22, first: 24, add: 76, foot: 0, say: 'The cards leave the pile and stand straight, one behind the other. There is no box around them: the cards are the sheet.' },
  words: { name: 'Only the words', cls: 'q', f: 21, head: 62, pad: 13, first: 0, add: 53, foot: 15, say: 'The sentences leave their cards and stand in a plain list. The white one is the one on the deck.' },
  deck: { name: 'With the deck card', cls: 'q s', f: 18, head: 28, pad: 12, first: 0, add: 48, foot: 14, say: 'The deck card itself comes up over the sheet. Put another sentence first, and the card changes at once.' },
};
const breaks = (k, x) => memo('b' + k + x, () => { let y = null, out = []; letters(k, x || 'x').forEach((l, i) => { if (l.w && (y === null || Math.abs(l.y - y) > 9)) { y = l.y; out.push(i); } }); return out.join(); });
class Both extends Sim {
  constructor(run, kind) { super('edit'); this.part = run; this.kind = kind; this.R = {}; for (const n of 'sheet fly spull addp cal'.split(' ')) this.F[n] = new Track(0); this.set(-1); }
  get kd() { return KIND[this.kind]; }
  cut(t) { super.cut(t); for (const id in this.R) for (const k in this.R[id]) this.R[id][k].cut(t); }
  tallRow(i) { return tall(this.kd.cls, i.text || 'x') + 2 * this.kd.pad; }
  /* the rows, from the first one down. H: the height of the whole sheet */
  list(s) { let y = 0; const rows = {}; this.defs(s).forEach((i, n) => { const h = this.tallRow(i) + (n ? 0 : this.kd.first); rows[i.id] = { y, h, n }; y += h; }); return { rows, add: y, H: this.kd.head + y + this.kd.add + this.kd.foot }; }
  top(s) { return SB - this.list(s).H; }
  set(t, how) { const s = this.s(t), { rows } = this.list(s); for (const id in rows) { const q = rows[id], r = this.R[id] ??= { y: new Track(q.y), first: new Track(+!q.n), n: new Track(q.n), up: new Track(0), s: new Track(0) }; for (const [k, v] of [['y', q.y], ['first', +!q.n], ['n', q.n]]) if (Math.abs(r[k].goal(9e9) - v) > .001 && !(k === 'y' && s.held === id)) how ? r[k].go(t, v, .34) : r[k].set(t, v); } }
  refresh(t, how) { super.refresh(t, how); if (this.R) this.set(t, this.s(t).sheet); }
  plan(t) { const p = super.plan(t); if (p.o.s.sheet) p.seats.ok = { id: 'ok', x: 311, y: 52, w: 44, h: 44 }; return p; }

  /* the sheet comes. id: the card in your hand, its row goes on with the finger */
  gather(t, id, y) {
    const s = this.s(t); this.set(t); this.put(t, { sheet: 1, held: id ?? null, raised_: id ?? s.raised_, came: id ?? null, y0: id ? y : null, hint: 0, hand: null, lead0: null }); this.hush(t); for (const k in this.C) { const c = this.C[k]; if (c.s.goal(9e9)) c.s.go(t, 0, .2); } if (id) { const c = this.C['D' + id]; c.r.go(t, 0, .3); c.top.set(t, 0); this.R[id].up.set(t, 1); }
    this.F.fog.ease(t, 1, .45); this.F.spull.set(t, 0); this.F.sheet.sheet(t, 1); this.F.cal.ease(t, 1, .25); this.F.fly.go(t, 1, FLY); this.refresh(t); if (id) this.trail(t, y); this.put(t, { from_: this.defs(this.s(t))[0].id });
  }
  take(t, id) { this.put(t, { held: id, raised_: id, came: null, y0: null }); this.R[id].up.go(t, 1, .22); this.R[id].s.go(t, 0, .2); }
  /* y: where the middle of the held row is now. The others make way when its edge is over half of them. A card that comes from the pile keeps its place until the finger moved 24 pt */
  trail(t, y) {
    const s = this.s(t), id = s.held; if (!id) return; const d = this.defs(s), rest = d.filter(i => i.id !== id), h = this.list(s).rows[id].h, c = y - this.top(s) - this.kd.head, end = this.list(s).add - h / 2, m = c > end ? end + (c - end) * .35 : c; this.R[id].y.set(t, m - h / 2);
    if (s.y0 != null) { if (Math.abs(y - s.y0) < 24) return; this.put(t, { y0: null }); }
    const L = this.list(s).rows, cur = L[id].n; let to = cur; d.forEach((i, n) => { const c = L[i.id].y + L[i.id].h / 2; if (n < cur && m - h / 2 < c) to = Math.min(to, n); if (n > cur && m + h / 2 > c) to = Math.max(to, n); }); const next = [...rest]; next.splice(to, 0, this.item(s, id)); if (next.map(i => i.id).join() === d.map(i => i.id).join()) return;
    const f = () => { this.put(t, { items: [...next, ...s.items.filter(i => !next.includes(i))], ...(next[0] !== d[0] ? { lead0: d[0].text, leadAt: t } : {}) }); if (s.open) this.F.at.set(t, this.place(this.s(t), s.card)); }; s.open ? this.hop(t, f) : f(); this.refresh(t);
  }
  release(t) { const id = this.s(t).held; if (!id) return; this.put(t, { held: null }); const r = this.R[id]; r.up.go(t, 0, .3); this.set(t, 1); r.y.go(t, this.list(this.s(t)).rows[id].y, .3); }
  tug(t, v, end) { end ? this.F.spull.go(t, 0, .34) : this.F.spull.set(t, v > 0 ? v : -14 * (1 - Math.exp(v / 60))); }
  /* the sheet goes. stay: the fog stays, because a text opens in place */
  down_(t, stay) { this.release(t); this.put(t, { sheet: 0 }); this.F.sheet.sheet(t, 0, .4); this.F.cal.ease(t, 0, .2); this.F.fly.go(t, 0, .42); if (!stay) this.F.fog.ease(t, 0, .7); this.refresh(t); }
  /* a tap on a row: back to its card, and the cursor is in the text there */
  pick(t, id) { const s = this.s(t), key = 'D' + id, was = s.open; this.down_(t, 1); if (was && s.card !== key) this.lift(t, key); this.open(t, { what: 'text', id, key, ids: [id] }, this.item(s, id).text.length); }
  another(t) { const s = this.s(t), y = this.top(s) + this.kd.head + this.list(s).add; this.down_(t, 1); this.open(t, { what: 'new', n: this.defs(s).length, x: MID.x, y: y - 40, ids: [] }); }

  spots(t) {
    const s = this.s(t); if (!s.sheet) { const out = super.spots(t); if (s.open && s.mode === 'rest' && s.card[0] === 'D' && this.defs(s).length > 1) out.push({ n: 'count', ...COUNT }); return out; }
    const L = this.list(s), top = this.top(s), y0 = top + this.kd.head, out = [{ n: 'ok', x: 311, y: 52, w: 44, h: 44 }]; for (const id in L.rows) { const q = L.rows[id]; out.push({ n: 'grip', x: 8, y: y0 + q.y, w: 36, h: q.h, id }, { n: 'row', x: 44, y: y0 + q.y, w: 323, h: q.h, id }); } out.push({ n: 'add', x: 8, y: y0 + L.add, w: 359, h: this.kd.add }, { n: 'sheet', x: 8, y: top, w: 359, h: L.H }, { n: 'fog', x: 0, y: 0, w: 375, h: 812 }); return out;
  }
  touch(t, sp, x, y) { if (sp.n === 'count') return this.gather(t); if (!this.s(t).sheet) return super.touch(t, sp, x, y); if (sp.n === 'ok' || sp.n === 'fog') return this.down_(t); if (sp.n === 'row' || sp.n === 'grip') return this.pick(t, sp.id); if (sp.n === 'add') return this.another(t); }
  push(t, n, on, id) { const k = n === 'row' ? this.R[id]?.s : n === 'add' && this.s(t).sheet ? this.F.addp : 0; if (!k) return super.push(t, n, on, id); if (k.goal(9e9) !== on) k.go(t, on, on ? .12 : .2); }

  /* ---- the played parts ---- */
  drag(t, y0, y1, r) { for (let u = 0; u <= r + 1e-6; u += 1 / 60) { const v = INOUT(u / r); this.F.fy.set(t + u, mix(y0, y1, v)); this.trail(t + u, mix(y0, y1, v)); } return t + r; }
  mid_(t, n) { const s = this.s(t), L = this.list(s), q = L.rows[this.defs(s)[n].id]; return this.top(s) + this.kd.head + q.y + q.h / 2; }
  act_() {
    const P = this.part, D = n => this.nth(0, n), id = n => this.defs(this.s(0))[n].id; let t;
    if (P === 'place') { this.run = 'edit'; return super.scene(); }
    if (P === 'order') {
      const p = this.spot(1, D(1), 150, 62), h = this.grip(1, p.x, p.y); this.finger(1, p.x, p.y); this.mark(1, 'Hold a card'); this.down(1, h); this.raise(1 + HOLD, D(1)); t = 1.75; this.mark(t, 'Move it: the sheet comes'); this.gather(t, id(1), p.y); t = this.drag(t, p.y, this.mid_(t, 0) + 4, .75); this.mark(t + .45, 'Let go: it is first now'); this.F.fo.ramp(t + .45, 0, .16); this.release(t + .45);
      t += 1.55; const c = this.defs(this.s(t))[2].id, a = this.mid_(t, 2), b = this.mid_(t, 1) - 14; this.finger(t, 150, a); this.mark(t, 'Hold a row'); this.push(t, 'row', 1, c); this.take(t + .3, c); this.mark(t + .5, 'Move it'); t = this.drag(t + .5, a, b, .5); this.F.fo.ramp(t + .3, 0, .16); this.release(t + .3); this.press(t + 1.4, 'ok', 'Done: the pile has the new order'); this.done = t + 1.6;
    }
    if (P === 'go') {
      this.tapCard(.8, D(1)); this.press(2, 'count', 'Tap “2 of 3”: all of them'); this.press(3.5, 'row', 'Tap a sentence: write in place', id(2)); let e = this.wipe(4.9, 6); e = this.write(e + .2, 'rosy.'); this.press(e + .6, 'ok', 'Done'); this.done = e + .9;
    }
    if (P === 'add') {
      this.tapCard(.8, D(1)); this.press(2, 'count', 'Tap “2 of 3”: all of them'); this.press(3.5, 'add', 'Tap “' + NEW + '”'); const e = this.write(5, 'warm and lively'); this.press(e + .6, 'ok', 'Done'); this.done = e + .9;
    }
    this.end = this.done + 1.9; return this;
  }
}

class BothPhone extends Phone {
  constructor(host) {
    super(host); const mk = this.mk; this.box = mk('sheet2', '<div class="a grab"></div>', 48); this.tag = mk('tag2', TAG, 52); this.slabs = {}; this.cp = {}; this.grab = mk('a grab', '', 53);
    this.addRow = mk('add2', `<i class="a pl">${CROSS}</i><b class="a">${NEW}</b>`, 60); this.addBox = mk('slab', '<div class="bg"></div>', 59); this.lift2 = mk('lift2', '', 74);
    this.dc = mk('slab dcard', `<div class="bg"></div><div class="a face"><img src="${IMG.grain}"><img src="${IMG.light}"></div>`, 47); this.dw = mk('dw', 'Sanguine', 47); this.dc.hd = this.top('D'); this.dc.append(this.dc.hd); [this.dc.bg, this.dc.fc] = this.dc.children; this.dc.m0 = el('a dm'); this.dc.m1 = el('a dm'); this.dc.append(this.dc.m0, this.dc.m1);
  }
  slab(id) { if (this.slabs[id]) return this.slabs[id]; const mk = this.mk, one = (c, z) => { const e = mk('slab ' + c, '<div class="bg"></div>', z); e.bg = e.firstChild; e.hd = this.top('D'); e.append(e.hd); return e; }, e = this.slabs[id] = one('', 50); e.up = one('up', 74); return e; }
  copy(id) { return this.cp[id] ??= { a: this.mk('t d', '', 51), b: this.mk('t q', '', 51), g: this.mk('grip', GRIPS, 51), tag: this.mk('tag2', TAG, 51) }; }
  /* the blur goes on the leaves: on the whole box Chrome cuts the scaled title */
  blur(e, r) { [e.bg, e.hd.children[0], e.hd.nm].forEach(x => soft(x, r)); }
  /* a box that goes from a card of the pile to its place in the sheet */
  boxAt(e, P, x, y, w, h, g, k = 1) { const W = mix(327 * P.k, w, g), Hh = mix(471 * P.k, h, g), cx = mix(P.x, x + w / 2, g), cy = mix(P.y, y + h / 2, g); e.style.width = W.toFixed(2) + 'px'; e.style.height = Hh.toFixed(2) + 'px'; e.style.borderRadius = mix(28 * P.k, 32, g).toFixed(2) + 'px'; put3(e, cx - W / 2, cy - Hh / 2, P.l * (1 - g), k); return [cx - W / 2, cy - Hh / 2, W, Hh]; }
  draw(m, t, calm) {
    super.draw(m, t, calm); const F = m.F, s = m.s(t), K = m.kd, at = k => calm ? k.goal(t) : k.at(t), g = cl(at(F.fly)), v = calm ? cl(F.cal.at(t)) : 1, live = calm ? v > .004 : g > .002 || s.sheet, stack = m.kind === 'stack', deck = m.kind === 'deck', G = calm ? 1 : g;
    const L = m.list(s), pull = F.spull.at(t), sh = at(F.sheet), off = calm ? 0 : (L.H + 28) * (1 - sh), top = SB - L.H + pull, y0 = top + K.head, on = live ? v : 0, defs = m.defs(s), seen = new Set();
    show(this.box, !stack && (calm ? v > 0 : sh > .002) ? (calm ? v : 1) : 0); this.box.style.height = L.H + 'px'; move(this.box, 8, top + off); show(this.tag, m.kind === 'words' ? on * (calm ? 1 : cl(sh * 1.4 - .4)) : 0); move(this.tag, TX, top + off + 31); show(this.grab, stack ? on * win(G, .7, 1) : 0); move(this.grab, 169.5, y0 + 9.5);
    const N = defs.length, tone = n => rgb(33 + 6 * n), low = K.add - (stack ? 0 : 0), ay = y0 + L.add + off, press = F.addp.at(t); show(this.addRow, live && (calm ? v : sh > .002) ? on : 0); move(this.addRow, 0, ay + (stack ? 24 : K.pad), 1 - .02 * press); this.addRow.style.color = rgb(mix(143, 224, press)); this.addRow.lastChild.style.fontSize = K.f + 'px'; this.addRow.lastChild.style.lineHeight = (K.f === 21 ? 27 : 24) + 'px';
    show(this.addBox, stack && live ? (calm ? v : sh > .002 ? 1 : 0) : 0); if (stack) { this.addBox.style.width = '359px'; this.addBox.style.height = K.add + 'px'; this.addBox.style.borderRadius = '32px'; this.addBox.firstChild.style.background = tone(N); move(this.addBox, 8, ay); }
    const lead = defs[0], src = s.sheet ? s.from_ ?? lead?.id : lead?.id, head = (e, P, n) => { this.title(e, 0, `${n + 1} of ${N}`, calm); show(e, 1 - win(G, 0, .4)); put3(e, 22 * P.k, 28 * P.k, 0, P.k); }; let any = 0;
    for (const i of s.items) {
      if (i.k !== 'd') continue; const id = i.id, r = m.R[id], c = this.copy(id), b = this.slab(id); seen.add(id); if (!r || i.gone || !live) { [c.a, c.b, c.g, c.tag, b, b.up].forEach(e => show(e, 0)); continue; }
      const key = 'D' + id, P = m.pose(key, t, at), H = m.home(i, t, at), up = cl(at(r.up)), first = cl(at(r.first)), n = at(r.n), h = L.rows[id].h, y = y0 + at(r.y), slot = L.rows[id].n, a = m.act(id), hi = cl(a.hi.at(t)), txt = i.text ? inside('d', i.text) : '', po = mix(cl(P.o), 1, G), dn = 1 - .015 * r.s.at(t);
      if (!calm) { show(this.txt[id] ?? c.a, 0); if (stack || deck && id === src) show(this.plates[key] ?? b, 0); }
      const ty = y + K.pad + (stack ? 24 * first : 0), held = up > .02;
      if (stack) {
        const tuck = 40, z = held ? 76 : 51 + 2 * slot; const fz = (1 - G) * cl(F.fog.at(t)); show(b, on * po * (1 - FOG * fz)); this.boxAt(b, P, 8, y, 359, h + tuck, G, 1); b.style.zIndex = 50 + 2 * slot; b.bg.style.background = rgb(mix(38, 33 + 6 * n, G)); head(b.hd, P, slot); this.blur(b, calm ? 0 : BLUR * fz);
        show(b.up, on * sm(up)); if (held) { this.boxAt(b.up, P, 8, y, 359, h, G, 1 + .02 * up * G); b.up.bg.style.background = rgb(mix(44, 58, G)); head(b.up.hd, P, slot); } [c.a, c.b, c.g, c.tag].forEach(e => e.style.zIndex = z); show(c.tag, on * first * win(G, .82, 1)); move(c.tag, TX, mix(H.y, ty, G) - 2 - 24 * first); soft(c.tag, calm ? 0 : 3 * (1 - first));
      } else {
        /* the words leave the card in your hand, and the card goes into the fog */
        const card = id === s.raised_ && s.came === id && !(deck && id === src) ? up * (1 - win(G, .04, .5)) : 0; show(b, 0); show(b.up, on * card); if (card > .004) { this.boxAt(b.up, P, 0, 0, 0, 0, 0, 1); b.up.bg.style.background = '#2c2c2c'; this.title(b.up.hd, 0, `${slot + 1} of ${N}`, calm); show(b.up.hd, 1); put3(b.up.hd, 22 * P.k, 28 * P.k, 0, P.k); this.blur(b.up, 6 * win(G, .04, .5)); } show(c.tag, 0); [c.a, c.b, c.g].forEach(e => e.style.zIndex = held ? 76 : 55); if (id === (s.held ?? s.raised_)) { any = up * win(G, .82, 1); this.lift2.style.height = h - 6 + 'px'; move(this.lift2, 14, y + 3, 1 + .015 * up); } }
      /* the text: the lines of the card on the way out, the lines of the row in the sheet */
      const k = K.f / 28, x1 = TX, col = mix(Math.max(mix(143, 224, hi), s.came === id ? mix(143, 189, up) : 0), mix(143, 224, Math.max(first, up)), G), same = breaks('d', i.text) === breaks(K.cls, i.text), oa = calm || same ? 0 : 1 - win(G, .16, .46), ob = calm || same ? 1 : win(G, .2, .5), own = cl(a.own.at(t)), hz = (1 - G) * cl(F.fog.at(t)) * (1 - own), clear = 1 - FOG * hz; text(c.a, txt); text(c.b, txt); c.b.className = 't a ' + K.cls;
      put3(c.a, mix(H.x, x1, G), mix(H.y, ty, G), H.l * (1 - G), mix(H.k, k, G)); put3(c.b, mix(H.x, x1, G), mix(H.y, ty, G), H.l * (1 - G), mix(H.k / k, 1, G) * dn * (1 + .02 * up)); show(c.a, on * po * oa * clear); show(c.b, on * po * ob * clear); soft(c.a, 3 * (1 - oa) + BLUR * hz); soft(c.b, calm ? 0 : 3 * (1 - ob) + BLUR * hz); c.a.style.color = c.b.style.color = rgb(col);
      move(c.g, GRIP - 1, mix(H.y, ty, G) + (K.f === 21 ? 7 : 5)); show(c.g, on * win(G, .82, 1)); c.g.style.color = rgb(mix(84, 189, up));
    }
    show(this.lift2, on * (stack ? 0 : any)); for (const id in this.cp) if (!seen.has(id)) { const c = this.cp[id], b = this.slabs[id]; [c.a, c.b, c.g, c.tag, b, b.up].forEach(e => show(e, 0)); }
    /* the deck card over the sheet: the first card of the pile turns into it, as when the page closes */
    if (deck && live && lead) {
      const P = m.pose('D' + src, t, at), kk = mix(P.k, .8, G), D = this.dc; show(D, on * mix(cl(P.o), 1, G)); D.style.width = '327px'; const hh = mix(471, DECK.h, G); D.style.height = hh + 'px'; D.style.borderRadius = '28px'; put3(D, mix(P.x, 187.5, G) - 163.5, mix(P.y, 312, G) - hh / 2, P.l * (1 - G), kk); show(D.fc, G); this.title(D.hd, 0, `1 of ${N}`, calm); show(D.hd, 1 - win(G, 0, .4)); const w = win(G, .45, .95), hz = (1 - G) * cl(F.fog.at(t)); this.blur(D, calm ? 0 : BLUR * hz); D.style.zIndex = s.came === src && G < .5 ? 60 : 47; this.dw.style.zIndex = D.style.zIndex; show(this.dw, on * (1 - FOG * hz)); soft(this.dw, calm ? 0 : BLUR * hz); put3(this.dw, mix(34, 82.3, G), mix(120, 157.8, G), 0, mix(1, .8, G)); show(this.word, 0); show(this.said, (1 - win(G, 0, .3)) * +this.said.style.opacity);
      const d = s.lead0 ? t - s.leadAt : 9; text(D.m0, esc(s.lead0 ?? '')); show(D.m0, w * (1 - win(d, 0, .14))); soft(D.m0, calm ? 0 : 4 * win(d, 0, .14)); this.words(D.m1, 'd', lead.text, t, calm, s.lead0 ? s.leadAt + .08 : undefined); show(D.m1, d < .08 ? 0 : w);
    } else { show(this.dc, 0); show(this.dw, 0); }
  }
}
