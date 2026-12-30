/* ---- sizes, from the open card of the new word page ---- */
const CARD = { x: 24, y: 241, w: 327, h: 470 }, TX = 48, DEF = 269, FOOT = 663, KT = 477, ROW = 417, LOW = 305, TY = 108, SURE = 84, LEAD = 24;
/* a page of the pager is as wide as the card, the dots stand 15 pt under the example, four examples are the most */
const SPAN = CARD.w, DOT = 15, MOST = 4;
/* the free height for text while you write: from the two round keys to the box */
const WIN = ROW - 12 - TY;
const HOLD = .35, FOG = .7, BLUR = 8, WAIT = 1.2, GAPS = [0, .05, .09, .12], PITCH = 38;

/* an example keeps the room of two lines, so an empty one does not jump when its words come */
const room = (k, x) => k === 'e' ? Math.max(44, tall('e', x || 'x')) : tall(k, x || 'x');

/* ---- one page over time ---- */
class Sim {
  constructor(run = 'def') {
    const T = x => new Track(x), F = this.F = { fx: T(200), fy: T(300), top: T(265), low: T(694), px: T(0), n: T(0), dy: T(0) }; 'fo fog kb on go sure push dip front'.split(' ').forEach(n => F[n] = T(0));
    this.run = run; this.n = 0; this.A = {}; this.Y = {}; this.K = {}; this.tried = new Set(); this.marks = [[0, 'Word page']]; this.shots = [];
    const s = { mode: 'rest', kb: 0, held: null, extra: null, aim: null, fresh: 0, sure: false, orig: '', items: this.fill(0), page: 0, ex: 0, sc: 0, es: 0, cur: 0, draft: '', past: [], keyAt: 0 }; this.log = [{ t: -1, s }];
    const y = this.restY(s); for (const id in y) this.Y[id] = T(y[id]); F.n = T(this.exs(s).length); F.dy = T(this.dotsY(s, y));
  }
  fill(p) { const words = p || this.run !== 'long' ? DEFS[p] : [...LONG, ...DEFS[0].slice(2)], list = p || this.run !== 'add' ? words : words.slice(0, 3); return list.map((text, i) => { const id = (i ? 'e' : 'd') + this.n++; if (i) this.act(id).ix = new Track(i - 1); return { id, k: i ? 'e' : 'd', text }; }); }
  act(id) { return this.A[id] ??= { own: new Track(0), hi: new Track(0), show: new Track(1), think: new Track(0), ix: new Track(0), pin: new Track(0) }; }
  s(t) { let s = this.log[0].s; for (const l of this.log) { if (l.t > t) break; s = l.s; } return s; }
  put(t, patch) { const s = { ...this.s(t), ...patch }; this.log = this.log.filter(l => l.t < t); this.log.push({ t, s }); return s; }
  edit(t, id, patch) { this.put(t, { items: this.s(t).items.map(i => i.id === id ? { ...i, ...patch } : i) }); }
  cut(t) { [this.F, ...Object.values(this.A), this.Y].forEach(o => { for (const k in o) o[k].cut(t); }); for (const id in this.K) { const k = this.K[id]; 'x y w h o b a l s'.split(' ').forEach(n => k[n].cut(t)); k.qs = k.qs.filter(q => q.t <= t); } this.log = this.log.filter(l => l.t <= t); this.marks = this.marks.filter(m => m[0] <= t); this.F.fo.set(t, 0); if (this.s(t).hush) this.put(t, { hush: 0 }); }
  mark(t, name) { this.marks.push([t, name]); }
  item(s, id) { return s.items.find(i => i.id === id); }
  exs(s) { return s.items.filter(i => i.k === 'e' && !i.gone); }

  /* ---- the card at rest: the definition from the top, one example at the bottom. A longer text makes the content longer than the card, and the card scrolls ---- */
  base(s) { const d = s.items.find(i => i.k === 'd' && !i.gone), e = Math.max(44, ...this.exs(s).map(i => tall('e', i.text || 'x'))); return Math.max(FOOT, d ? DEF + tall('d', d.text || 'x') + 24 + e : 0); }
  far(s) { return this.base(s) - FOOT; }
  restY(s) { const out = {}, b = this.base(s) - s.sc; for (const i of s.items) if (!i.gone) out[i.id] = i.k === 'd' ? DEF - s.sc : b - tall('e', i.text || 'x'); return out; }
  now(s) { return this.exs(s)[s.ex]; }
  dotsY(s, y) { const f = [s.extra, s.held].find(id => id?.[0] === 'e'), e = f ? this.item(s, f) : this.now(s); return e && !e.gone && y[e.id] !== undefined ? y[e.id] + (f && !s.home ? room('e', e.text) : tall('e', e.text || 'x')) + DOT : FOOT + DOT; }

  /* ---- what the screen must show now, from the state alone ---- */
  want(t) {
    const s = this.s(t), m = s.mode, it = s.aim ? this.item(s, s.aim) : null, on = m !== 'rest', line = m === 'line', full = !!it?.text.trim();
    return { s, m, it, on, line, ed: m === 'edit', ask: m === 'ask', wait: m === 'wait', k: it?.k, empty: on && !!it && !it.text && m !== 'wait', typing: line || m === 'ask', H: line ? lineH(s.draft, 222) : 48, more: on && this.exs(s).length < MOST && (it?.k === 'd' || full) };
  }
  /* The text stays where it is. It rises only when its end would go behind the box, and only that far. Text that is higher than the free room fills the room and scrolls in it */
  plan(t) {
    const o = this.want(t), s = o.s, y = this.restY(s), seats = {}, put = (id, q) => seats[id] = { id, ...q }; let top = 265, low = 694;
    if (o.on) {
      const i = this.item(s, s.held), e = s.extra && this.item(s, s.extra), h = room(i.k, i.text), eh = e ? room('e', e.text) : 0, all = h + (e ? 20 + eh : 0), aim = room(o.k, o.it.text), own = y[s.held];
      if (!s.home) { const foot = Math.max(o.k === 'e' ? 28 : 10, 2 * PITCH + 6 - aim / 2, 10 + o.H - 48); y[s.held] = all > WIN ? TY - s.es : Math.max(TY, Math.min(own, ROW - foot - all)); if (e) y[e.id] = y[s.held] + h + 20; top = 104; low = ROW - 12 - (o.H - 48); }
      o.from = Math.max(s.home ? -999 : TY, y[s.aim]); o.tall = Math.min(room(o.k, o.it.text), WIN); o.mid = o.from + o.tall / 2; o.max = Math.max(0, all - WIN);
      if (!s.home || !s.hush) put('bin', { x: 20, y: 52, w: s.sure ? SURE : 44, h: 44 }), put('ok', { x: 311, y: 52, w: 44, h: 44 });
      const row = { y: ROW, h: 48, on: 1 }, line = { ...row, x: 24, w: 327, y: ROW - (o.H - 48), h: o.H, kind: 'line' };
      if (o.wait) { const b = s.busy, was = this.K[b.key]?.qs.filter(q => q.t < t).at(-1)?.q ?? {}, q = { ...(b.key === 'rw' ? line : isName(b.key) ? this.names(o).find(q => q.id === b.key) : was), busy: b.t }; if (q.bare) { q.w = wide('m17', b.t) + LEAD + 14; q.y = cl(q.y, o.from, o.from + o.tall - PITCH); } put(b.key, q); }
      else if (o.line) put('rw', line);
      else if (!s.hush) { if (o.empty) put('gen', { ...row, x: 24, w: 327, t: 'Generate', spark: 1 }); else if (o.ask) { put('rw', line); this.names(o).forEach(q => put(q.id, q)); } else this.pills(o).forEach(q => put(q.id, { ...row, ...q })); }
    }
    return { o, y, seats, top, low, dots: this.dotsY(s, y) };
  }
  /* The four names lie on the sentence, 38 pt apart, around its middle. The one you tap ends on the text itself */
  names(o) { return NAMES[o.k].map(([id, t], n) => ({ id, n, x: TX, y: o.mid + (n - 2) * PITCH, w: wide('m17', t) + LEAD + 14, h: PITCH, cls: 'm17', bare: 1, left: 1, pad: 0, ic: 'turn', t })); }
  /* the row while you write: add an example until there are four, rewrite, and undo after a rewrite */
  pills(o) { const back = o.s.past.length > 0, w = 327 - (back ? 56 : 0), half = (w - 8) / 2, out = []; if (o.more) out.push({ id: 'ex', x: 24, w: half, ic: 'plus', t: o.k === 'e' ? 'Another' : 'Example' }); out.push({ id: 'rw', x: o.more ? 32 + half : 24, w: o.more ? half : w, ic: 'rewrite', t: 'Rewrite' }); if (back) out.push({ id: 'undo', x: 303, w: 48, ic: 'undo', t: '' }); return out; }

  /* bring every moving value to what the state asks for */
  refresh(t, how = {}) {
    const F = this.F, p = this.plan(t), o = p.o, s = o.s, was = F.on.goal(9e9), to = (k, x, up, dn = up, late = 0) => { x = +!!x; if (k.goal(9e9) !== x) k.ease(x ? t + late : t, x, x ? up : dn); }, sp = (k, x, r = .42) => { if (Math.abs(k.goal(9e9) - x) > .01) k.go(t, x, r); };
    to(F.on, o.on, .22, .16, .1); to(F.sure, s.sure, .16); to(F.go, o.typing && !!s.draft.trim(), .18); to(F.dip, o.ask || o.wait && isName(s.busy.key), .2, .2); to(F.front, o.on && (s.held[0] === 'e' || s.extra), .25, .5); sp(F.kb, s.kb); sp(F.top, p.top); sp(F.low, p.low); if (o.on && s.extra) { const k = this.act(s.held).own, v = +(s.aim !== s.extra || o.ed || !this.item(s, s.extra).text); if (k.goal(9e9) !== v) k.ease(t, v, .25); }
    for (const id of new Set([...Object.keys(this.K), ...Object.keys(p.seats)])) {
      const q = p.seats[id], k = this.K[id] ??= { qs: [], x: new Track(0), y: new Track(0), w: new Track(44), h: new Track(44), o: new Track(0), b: new Track(2), a: new Track(0), l: new Track(0), s: new Track(0) }, lit = k.o.goal(9e9) > 0, now = k.o.at(t), here = lit || now > .02, haze = v => now > .98 ? k.b.set(t, v) : k.b.goal(9e9) !== v && k.b.ease(t, v, .2);
      if (!q) { if (!lit) continue; if (isName(id)) { if (s.home && s.mode === 'wait') { const to = this.names(o).find(q => q.id === id); if (to) sp(k.y, to.y); } haze(8); k.o.ease(t, 0, s.mode === 'wait' ? .3 : .18); } else { haze(how.fog ? 8 : 2); k.o.ease(t, 0, how.fog ? .45 : how.quick ?? .22); } continue; }
      const box = +(q.kind === 'line'), turn = k.l.goal(9e9) !== box; k.qs = k.qs.filter(e => e.t < t); k.qs.push({ t, q });
      if (here) { for (const n of 'xywh') if (Math.abs(k[n].goal(9e9) - q[n]) > .01) n === 'y' && isName(id) ? k.y.go(t, q.y, .42) : q.busy ? k[n].out(t, q[n], .3) : k[n].go(t, q[n], turn ? .42 : .34); if (!lit) { k.o.ease(t, 1, .22); haze(2); } if (turn) k.l.ease(t + (box ? .04 : 0), box, .26); }
      else { for (const n of 'xywh') k[n].set(t, q[n]); k.a.set(t, 0); k.l.set(t, box); k.b.set(t, 2); if (q.n !== undefined) k.o.ease(t + .18 + GAPS[q.n], 1, .5); else k.o.ease(t + (was ? how.back ? 0 : .1 : .12), 1, was ? how.back ? .45 : .35 : .22); }
      if (k.a.goal(9e9) !== +!!q.busy) k.a.out(t, +!!q.busy, .3);
    }
    /* a text in front glides. One that just left the front is put back when nobody sees it */
    for (const id in p.y) { const k = this.Y[id], away = s.held && id !== s.held && id !== s.extra; if (!k) this.Y[id] = new Track(p.y[id]); else if (!away) sp(k, p.y[id]); else if (Math.abs(k.goal(9e9) - p.y[id]) > .01) k.set(t + .3, p.y[id]); }
    const list = this.exs(s); list.forEach((i, n) => sp(this.act(i.id).ix, n, .34)); sp(F.px, s.ex, .34); if (F.n.goal(9e9) !== list.length) F.n.ease(t, list.length, .25); sp(F.dy, p.dots);
  }

  /* ---- the pager and the scroll of the card ---- */
  turn(t, i) { this.put(t, { ex: i }); this.F.px.go(t, i, .34); this.refresh(t); }
  scroll(t, v, end) { const s = this.s(t), max = this.far(s), k = v < 0 ? v * .3 : v > max ? max + (v - max) * .3 : v, sc = end ? cl(v, 0, max) : k, p = this.put(t, { sc }), y = this.restY(p); for (const id in y) end ? this.Y[id].go(t, y[id], .34) : this.Y[id].set(t, y[id]); const d = this.dotsY(p, y); end ? this.F.dy.go(t, d, .34) : this.F.dy.set(t, d); }
  /* the same for a long text while you write */
  slide(t, v, end) { const s = this.s(t), max = this.plan(t).o.max, k = v < 0 ? v * .3 : v > max ? max + (v - max) * .3 : v; this.put(t, { es: end ? cl(v, 0, max) : k }); const p = this.plan(t); [s.held, s.extra].forEach(id => { if (id) end ? this.Y[id].go(t, p.y[id], .34) : this.Y[id].set(t, p.y[id]); }); end ? this.F.dy.go(t, p.dots, .34) : this.F.dy.set(t, p.dots); }
  /* the line with the cursor is always in the free room */
  see(t) { const o = this.plan(t).o, s = o.s; if (!o.it || s.home) return; const c = caretAt(o.k, o.it.text, s.cur), up = s.aim === s.extra ? tall('d', this.item(s, s.held).text) + 20 : 0, a = up + c.y - 30, b = up + c.y + c.h + 30 - WIN, es = cl(cl(s.es, b, Math.max(a, b)), 0, o.max); if (Math.abs(es - s.es) > .01) this.put(t, { es }); }

  /* ---- hold, write, add, delete ---- */
  focus(t) { const s = this.s(t); [s.held, s.extra].forEach(id => { if (id) this.act(id).hi.ease(t, +(id === s.aim), .3); }); for (const id in this.Y) this.act(id).own.ease(t, +(id === s.held || id === s.extra), .25); }
  down(t, id) { for (const k in this.Y) this.act(k).own.ease(t, +(k === id), .1); this.F.fog.ramp(t + .08, .18, 1.5); }
  cancel(t) { this.F.fog.ease(t, 0, .2); }
  open(t, id, cur) { const s = this.s(t), i = this.item(s, id); this.put(t, { mode: 'edit', kb: 1, held: id, aim: id, extra: null, last: null, home: 0, fresh: 0, cur: snap(i.text, cur ?? i.text.length), es: Math.max(0, TY - this.restY(s)[id]), orig: i.text, sure: false, draft: '', past: (s.kept ?? []).filter(p => p.id === id), hush: 0, keyAt: t }); this.focus(t); this.F.fog.ease(t, 1, .45); this.see(t); this.refresh(t); }
  type(t, c) {
    const s = this.s(t), o = this.want(t), back = c === 'back'; if (o.line) { this.put(t, { draft: back ? s.draft.slice(0, -1) : s.draft.length < 120 ? s.draft + c : s.draft, keyAt: t }); return this.refresh(t); }
    if (o.typing && !back) { this.put(t, { mode: 'line', draft: c, keyAt: t }); return this.refresh(t); } if (!o.ed || !s.kb) return; const x = o.it.text, i = s.cur; if (back && !i) return; this.edit(t, s.aim, { text: back ? x.slice(0, i - 1) + x.slice(i) : x.slice(0, i) + (x ? c : c.toUpperCase()) + x.slice(i), wrote: undefined }); this.put(t, { cur: back ? i - 1 : i + c.length, sure: false, keyAt: t }); this.see(t); this.refresh(t);
  }
  caret(t, i) { this.put(t, { cur: i, keyAt: t }); this.see(t); this.refresh(t); }
  /* From a definition the new example comes under it. From an example it is the next page: the old one goes out to the left, the new one comes in from the right */
  add(t) {
    const s = this.s(t), id = 'e' + this.n++, old = s.aim[0] === 'e' ? s.aim : null, under = s.held[0] === 'd', n = this.exs(s).length, a = this.act(id); this.act(s.aim).hi.ease(t, 0, .3); a.ix = new Track(n); a.hi.set(t, 1); a.own.set(t, 1); if (!old) { a.pin.set(t, 1); a.show = new Track(0).ease(t + .06, 1, .2); } else { this.act(old).pin.set(t, 0); this.act(old).own.ease(t + .3, 0, .1); }
    this.put(t, { mode: 'edit', kb: 1, items: [...s.items, { id, k: 'e', text: '', made: 1 }], ...(under ? { extra: id } : { held: id, fresh: 1, orig: '' }), aim: id, ex: n, cur: 0, es: 0, sure: false, past: [], keyAt: t }); this.refresh(t);
  }
  undo(t) { const s = this.s(t), p = s.past.at(-1); if (!p) return; this.edit(t, p.id, { text: p.text, wrote: undefined }); this.act(p.id).think.set(t, 1).ramp(t + .001, 0, .25); this.put(t, { mode: 'edit', kb: 1, home: 0, aim: p.id, cur: p.cur, past: s.past.slice(0, -1), sure: false, keyAt: t }); this.focus(t); this.see(t); this.refresh(t); }
  bin(t) { if (this.s(t).mode === 'wait') this.stop(t); const s = this.s(t), i = this.item(s, s.aim); if (!s.sure && i.text.trim()) { this.put(t, { sure: true }); return this.refresh(t); } if (s.aim === s.extra) { this.away(t, s.extra); this.put(t, { mode: 'edit', extra: null, aim: s.held, sure: false, cur: this.item(s, s.held).text.length, past: [], draft: '', keyAt: t }); this.focus(t); return this.refresh(t); } this.remove(t); }
  /* one example less: the next one takes its page */
  away(t, id) { this.act(id).show.ease(t, 0, .2); this.edit(t, id, { gone: 1 }); const s = this.s(t); this.put(t, { ex: cl(s.ex, 0, Math.max(0, this.exs(s).length - 1)) }); }
  remove(t) {
    const s = this.s(t), id = s.held; if (id[0] === 'e') this.away(t, id); else { s.items.forEach(i => this.act(i.id).show.ease(t, 0, .24)); const page = (s.page + 1) % 3, next = this.fill(page); next.forEach(i => { this.act(i.id).show = new Track(0).ease(t + .28, 1, .4); if (i.k === 'e') this.act(i.id).pin.set(t, i.id === next[1].id ? 1 : 0); }); this.put(t, { items: [...s.items.map(i => ({ ...i, gone: 1 })), ...next], page, ex: 0, sc: 0 }); } this.close(t);
  }
  rest(t) { if (this.s(t).mode === 'wait') this.stop(t); const s = this.s(t), x = s.extra && this.item(s, s.extra), h = this.item(s, s.held); if (x && !x.text.trim()) this.away(t, x.id); if (!h.text.trim()) h.made ? this.away(t, h.id) : this.edit(t, h.id, { text: s.orig }); this.close(t); }
  close(t, how = { quick: .16 }) { const s = this.s(t); this.F.fog.ease(t, 0, .7); [s.held, s.extra].forEach(k => { if (k) this.act(k).hi.ease(t, 0, .7); }); this.put(t, { mode: 'rest', kb: 0, held: null, extra: null, aim: null, last: s.aim, home: 0, fresh: 0, es: 0, draft: '', kept: [...(s.kept ?? []).filter(p => p.id !== s.held), ...s.past], past: [], sure: false, hush: 0 }); const n = this.s(t); this.put(t, { sc: cl(n.sc, 0, this.far(n)) }); this.refresh(t, how); }

  /* ---- AI ---- */
  ask(t) { this.put(t, { mode: 'ask', kb: 1, sure: false }); this.refresh(t); }
  back(t) { this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', sure: false, keyAt: t }); this.refresh(t); }
  own_(t) { this.put(t, { mode: 'line', kb: 1, sure: false, draft: '', keyAt: t }); this.refresh(t, { quick: .25 }); }
  /* The app's rewrite: the text goes out of focus, the tapped name says what it does, the new words come in at the same place and the page closes. After a new example the page stays, so you can add one more */
  send(t, style, key, busy) {
    const s = this.s(t), aim = s.aim, l = t + WAIT, i = this.item(s, aim), said = SAY[s.page][i.k], home = +(!!i.text && !s.extra && !s.fresh), from = { mode: 'edit', past: s.past, kb: 1, home: 0 }; this.put(t, { mode: 'wait', kb: home ? 0 : s.kb, home, sc: home && i.k === 'd' ? 0 : s.sc, busy: { key, t: busy, a: t }, from, sure: false }); if (i.text) this.act(aim).think.ramp(t, 1, .6); this.refresh(t, { fog: 1 });
    const used = s.items.filter(i => !i.gone).map(i => i.text).concat([...this.tried], s.past.map(p => p.text)), text = [...(said[style] ?? []), ...said.other, ...Object.values(said).flat()].find(x => !used.includes(x)) ?? said.other.find(x => x !== i.text) ?? said.other[0]; this.tried.add(text);
    if (i.text) this.act(aim).think.ramp(l, 0, .25); this.edit(l, aim, { text, wrote: l }); const c = l + (text.split(' ').length - 1) * .02 + .9; this.put(l, { mode: 'edit', hush: 1, es: 0, keyAt: c, draft: '', cur: text.length, past: i.text ? [...s.past, { id: aim, text: i.text, cur: s.cur }] : s.past }); this.mark(l, 'New words'); this.refresh(l, { fog: 1 }); this.done = c; if (home) { this.mark(c, 'The page comes back'); return this.close(c); } this.put(l + .45, { hush: 0, keyAt: c }); this.see(l + .45); this.refresh(l + .45, { back: 1 });
  }
  stop(t) { const s = this.s(t); this.act(s.aim).think.ramp(t, 0, .25); this.put(t, { ...s.from, draft: '', hush: 0, keyAt: t }); this.refresh(t); }

  /* ---- what can be touched now ---- */
  spots(t) {
    const p = this.plan(t), o = p.o, s = o.s, out = [], add = (n, x, y, w, h, id) => out.push({ n, x, y, w, h, id }), low = q => q.on && !s.kb ? LOW : 0;
    if (!o.on) { const e = this.now(s), d = s.items.find(i => i.k === 'd' && !i.gone); [e, d].forEach(i => { if (!i) return; const y = Math.max(CARD.y, p.y[i.id] - 8), b = Math.min(CARD.y + CARD.h, p.y[i.id] + tall(i.k, i.text) + 8); if (b > y) add('hold', 36, y, 290, b - y, i.id); }); return out; }
    const l = p.seats.rw; if (o.typing && s.draft.trim()) add('send', l.x + l.w - 52, l.y + low(l) + l.h - 48, 52, 48); for (const id of Object.keys(p.seats).reverse()) { const q = p.seats[id]; if (q.busy) continue; const pad = Math.max(0, (44 - q.h) / 2); add(q.kind === 'line' ? 'line' : id, q.x, q.y + low(q) - pad, q.w, q.h + 2 * pad); }
    if (!o.wait) [s.extra, s.held].forEach(id => { if (id) add('text', 28, p.y[id] - 8, 310, tall(id[0], this.item(s, id).text || 'x') + 16, id); }); if (s.kb) { add('return', 282, KT + 212, 88, 46); add('kb', 0, KT, 375, 335); } return out;
  }
  hit(t, x, y) { return this.spots(t).find(s => x >= s.x && x <= s.x + s.w && y >= s.y && y <= s.y + s.h); }
  touch(t, sp, x, y) {
    const o = this.want(t), s = o.s, n = sp.n; if (n !== 'bin' && s.sure) { this.put(t, { sure: false }); this.refresh(t); }
    if (n === 'send' || n === 'return' && o.typing) return s.draft.trim() ? this.send(t, 'other', 'rw', 'Writing your change…') : 0; if (n === 'return' || n === 'ok') return this.rest(t); if (n === 'bin') return this.bin(t); if (n === 'undo') return this.undo(t); if (n === 'ex') return this.add(t); if (n === 'rw') return this.ask(t); if (n === 'gen') return this.send(t, 'fresh', 'gen', 'Generating…'); if (n === 'line') return o.ask ? this.own_(t) : 0;
    if (isName(n)) { const q = NAMES[o.k].find(q => q[0] === n); return this.send(t, q[3], n, q[2]); }
    if (n === 'text') { const i = this.item(s, sp.id); this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', aim: i.id, cur: snap(i.text, near(i.k, i.text, x - TX, y - this.Y[i.id].goal(t))), keyAt: t }); this.focus(t); this.see(t); this.refresh(t); }
  }
  aside(t) { const s = this.s(t); if (s.sure) { this.put(t, { sure: false }); return this.refresh(t); } if (s.mode === 'wait') this.stop(t); else if (s.home) this.close(t); else if (s.mode === 'line' || s.mode === 'ask') this.back(t); }
  /* the press of the app: 0.12 s in, 0.2 s out */
  push(t, n, on) { const k = n === 'send' ? this.F.push : this.K[n === 'line' ? 'rw' : n]?.s; if (k && k.goal(9e9) !== on) k.go(t, on, on ? .12 : .2); }

  /* ---- the played scenes ---- */
  finger(t, x, y) { const F = this.F; F.fx.set(t - .16, x); F.fy.set(t - .16, y); F.fo.ramp(t - .16, 1, .12); }
  press(t, n, say) { const sp = this.spots(t).find(s => s.n === n); if (!sp) throw Error(`${this.run}: no ${n} at ${t.toFixed(2)}`); this.finger(t, Math.min(sp.x + sp.w / 2, 330), sp.y + sp.h / 2); this.F.fo.ramp(t + .05, 0, .16); this.mark(t, say); this.push(t - .12, n, 1); this.push(t, n, 0); this.touch(t, sp, sp.x + sp.w / 2, sp.y + sp.h / 2); return t; }
  /* the finger stays on a word */
  hold(t, k, w) { const s = this.s(t), i = k === 'd' ? s.items.find(i => i.k === 'd' && !i.gone) : this.now(s), y = this.restY(s)[i.id], a = i.text.indexOf(w), L = letters(i.k, i.text), p = L[a], e = L[a + w.length - 1]; this.finger(t, TX + (p.x + e.x + e.w) / 2, y + p.y + p.h / 2); this.mark(t, 'Hold'); this.down(t, i.id); this.open(t + HOLD, i.id, a + w.length); this.F.fo.ramp(t + HOLD + .3, 0, .16); }
  /* a played finger moves in a straight line and the page goes with it */
  drag(t, r, say, x0, y0, x1, y1, f) { this.finger(t, x0, y0); this.F.fx.ramp(t, x1, r); this.F.fy.ramp(t, y1, r); this.mark(t, say); for (let u = 0; u <= r + 1e-6; u += 1 / 60) f(t + u, u / r); this.F.fo.ramp(t + r, 0, .16); }
  swipe(t, to) { const a = this.s(t).ex, y = this.restY(this.s(t))[this.now(this.s(t)).id] + 22; this.drag(t, .2, 'Swipe', 260, y, 130, y, (u, v) => this.F.px.set(u, a + (to - a) * v * 130 / SPAN)); this.turn(t + .21, to); }
  shot(t, say) { this.shots.push([t, say]); }
  scene() {
    const R = this.run; this.shot(0, { def: 'One example and its dots', ex: 'One example at a time', add: 'Two examples, two dots', long: 'Too long: the card scrolls' }[R] ?? 'The card');
    if (R === 'def' || R === 'say') {
      this.hold(.9, 'd', 'Cheerfully'); this.shot(1.73, 'Hold it, write in it'); this.press(2.4, 'rw', 'Tap Rewrite'); this.shot(3.6, 'The names lie on it');
      if (R === 'say') { let t = 3.6; this.mark(t, 'Type'); for (const c of 'Less cheerful, more calm') this.type(t += .055, c); this.shot(t + .1, 'Or your own words'); this.press(t + .4, 'send', 'Send'); } else this.press(3.9, 'simpler', 'Tap a name');
      this.shot(this.done - 1.3, R === 'say' ? 'The box says what it does' : 'The name says what it does'); this.shot(this.done - .75, 'New words, same place'); this.shot(this.done + 1, 'The page is back');
    }
    if (R === 'ex') {
      this.swipe(1, 1); this.shot(1.27, 'Swipe to the next one'); this.shot(2, 'Second dot'); this.hold(2.5, 'e', 'sanguine'); this.shot(3.33, 'Hold it: it rises above the keyboard'); this.press(4, 'rw', 'Tap Rewrite'); this.shot(5.2, 'The same four places'); this.press(5.5, 'literary', 'Tap a name');
      this.shot(this.done - 1.4, 'Back in its place'); this.shot(this.done - .75, 'New words'); this.shot(this.done + 1, 'Still the second dot');
    }
    if (R === 'add') {
      this.hold(.9, 'e', 'sanguine'); this.shot(1.73, 'Hold the example'); this.press(2.4, 'ex', 'Tap Another'); this.shot(2.57, 'The next page slides in'); this.shot(3.2, 'Write it, or Generate'); this.press(3.6, 'gen', 'Generate'); this.shot(this.done + .4, 'Three. Another?');
      let t = this.done + .8; this.press(t, 'ex', 'Tap Another'); this.press(t + 1.1, 'gen', 'Generate'); t = this.done; this.shot(t + .5, 'Four is the most: no plus'); this.press(t + 1, 'ok', 'Done'); this.shot(t + 2.1, 'The fourth dot'); this.done = t + 1.4;
    }
    if (R === 'long') {
      const far = this.far(this.s(0)); this.drag(.9, .35, 'Scroll', 200, 560, 200, 560 - far, (u, v) => this.scroll(u, far * v)); this.scroll(1.26, far, 1); this.shot(1.7, 'The example is at the end'); this.hold(2.2, 'd', 'news'); this.shot(3.03, 'The line you touch stays in view'); this.press(3.8, 'rw', 'Tap Rewrite'); this.shot(5, 'The names lie in the middle'); this.press(5.3, 'shorter', 'Tap a name');
      this.shot(this.done - 1.3, 'Back at the start of the text'); this.shot(this.done - .7, 'The new words start on top'); this.shot(this.done + 1, 'It fits, no scroll');
    }
    if (R === 'del') { this.hold(.9, 'e', 'sanguine'); this.shot(1.73, 'Hold the example'); this.press(2.4, 'bin', 'Tap the bin'); this.shot(3.2, 'It asks once'); this.press(3.6, 'bin', 'Delete'); this.shot(3.75, 'The next one takes its page'); this.shot(4.8, 'Two dots'); this.done = 4.2; }
    this.end = this.done + 1.9; return this;
  }
}
