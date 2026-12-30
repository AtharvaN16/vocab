/* ---- sizes, from the open card of the word page (WordCards, CardPose, PileExamples) ---- */
const CARD = { x: 24, y: 240, w: 327, h: 471 }, TX = 48, DEF = 312, FOOT = 680, KT = 477, ROW = 417, LOW = 305, TY = 108, SURE = 84, LEAD = 24;
/* the pager of the app: 110 pt of finger is one example, the text itself goes 56 pt, the dots stand at the right edge */
const STEP = 110, AWAY = 56, DOTX = 321, MOST = 4;
/* all together: 24 pt apart as in edit mode, the handle hangs left of the text, so the text does not go sideways */
const GAP = 24, GRIP = 28, SPACE = 24;
const WIN = ROW - 12 - TY, HOLD = .35, FOG = .7, BLUR = 8, WAIT = 1.2, GAPS = [0, .05, .09, .12], PITCH = 38;
/* a new example has the room of two lines, so the row does not jump when its words come */
const room = i => i.k === 'e' && i.made ? Math.max(44, tall('e', i.text || 'x')) : tall(i.k, i.text || 'x'), dotsH = n => n * 16 - 10;

/* ---- one page over time ---- */
class Sim {
  constructor(run = 'ex') {
    const T = x => new Track(x), F = this.F = { fx: T(200), fy: T(300), top: T(200), low: T(790), px: T(0), n: T(0) }; 'fo fog kb on go sure push dip quiet list out front up'.split(' ').forEach(n => F[n] = T(0));
    this.run = run; this.n = 0; this.A = {}; this.P = {}; this.Y = {}; this.K = {}; this.tried = new Set(); this.marks = [[0, 'Word page']]; this.shots = [];
    const s = { mode: 'rest', kb: 0, def: 0, list: 0, aim: null, lift: null, sure: false, orig: {}, items: this.fill(0), page: 0, ex: 0, es: 0, cur: 0, draft: '', past: [], keyAt: 0 }; this.log = [{ t: -1, s }];
    const y = this.restY(s); for (const id in y) this.Y[id] = T(y[id]); this.exs(s).forEach((i, n) => this.P[i.id] = T(n)); F.n = T(this.exs(s).length);
  }
  fill(p) { const words = p ? DEFS[p] : this.run === 'long' ? [DEFS[0][0], ...LONG.slice(1)] : DEFS[0].slice(0, { add: 3, def: 2 }[this.run] ?? 9); return words.map((text, i) => { const id = (i ? 'e' : 'd') + this.n++; this.act(id); return { id, k: i ? 'e' : 'd', text }; }); }
  act(id) { return this.A[id] ??= { own: new Track(0), hi: new Track(0), show: new Track(1), think: new Track(0) }; }
  s(t) { let s = this.log[0].s; for (const l of this.log) { if (l.t > t) break; s = l.s; } return s; }
  put(t, patch) { const s = { ...this.s(t), ...patch }; this.log = this.log.filter(l => l.t < t); this.log.push({ t, s }); return s; }
  edit(t, id, patch) { this.put(t, { items: this.s(t).items.map(i => i.id === id ? { ...i, ...patch } : i) }); }
  cut(t) { [this.F, ...Object.values(this.A), this.Y, this.P].forEach(o => { for (const k in o) o[k].cut(t); }); for (const id in this.K) { const k = this.K[id]; 'x y w h o b a l s'.split(' ').forEach(n => k[n].cut(t)); k.qs = k.qs.filter(q => q.t <= t); } this.log = this.log.filter(l => l.t <= t); this.marks = this.marks.filter(m => m[0] <= t); this.F.fo.set(t, 0); if (this.s(t).hush) this.put(t, { hush: 0 }); }
  mark(t, name) { this.marks.push([t, name]); }
  item(s, id) { return s.items.find(i => i.id === id); }
  exs(s) { return s.items.filter(i => i.k === 'e' && !i.gone); }
  dn(s) { return s.items.find(i => i.k === 'd' && !i.gone); }
  now(s) { return this.exs(s)[s.ex]; }

  /* ---- the card at rest: the definition under the title, one example at the bottom, in the middle of the room of the tallest one ---- */
  mid(s) { const e = this.exs(s); return FOOT - Math.max(dotsH(e.length), 0, ...e.map(room)) / 2; }
  restY(s) { const out = {}, m = this.mid(s); for (const i of s.items) if (!i.gone) out[i.id] = i.k === 'd' ? DEF : m - tall('e', i.text || 'x') / 2; return out; }
  /* ---- what stands on the page while you write, from the top ---- */
  col(s) { return [...(s.def ? [this.dn(s)] : []), ...(s.list ? this.exs(s) : [])].filter(Boolean); }

  want(t) {
    const s = this.s(t), m = s.mode, it = s.aim ? this.item(s, s.aim) : null, on = m !== 'rest', line = m === 'line', n = this.exs(s).length;
    return { s, m, it, on, line, ed: m === 'edit', ask: m === 'ask', wait: m === 'wait', k: it?.k, empty: on && !!it && !it.text && m !== 'wait', typing: line || m === 'ask', H: line ? lineH(s.draft, 222) : 48, more: on && n < MOST && !!it?.text.trim() };
  }
  plan(t) {
    const o = this.want(t), s = o.s, y = this.restY(s), seats = {}, put = (id, q) => seats[id] = { id, ...q }; let top = 200, low = 790;
    if (o.on) {
      const col = this.col(s), hs = col.map(room), all = hs.reduce((a, h) => a + h + GAP, -GAP);
      if (!s.home) { let v = all > WIN ? TY - s.es : s.def ? Math.max(TY, Math.min(DEF, ROW - (s.list ? SPACE : 10) - all)) : ROW - SPACE - all; col.forEach((i, n) => { y[i.id] = v; v += hs[n] + GAP; }); top = 104; low = ROW - 12 - (o.H - 48); }
      const h = room(o.it); o.max = Math.max(0, all - WIN); o.from = y[s.aim]; o.mid = o.from + h / 2;
      if (!s.home || !s.hush) put('bin', { x: 20, y: 52, w: s.sure ? SURE : 44, h: 44 }), put('ok', { x: 311, y: 52, w: 44, h: 44 });
      const row = { y: ROW, h: 48, on: 1 }, line = { ...row, x: 24, w: 327, y: ROW - (o.H - 48), h: o.H, kind: 'line' };
      if (o.wait) { const b = s.busy, was = this.K[b.key]?.qs.filter(q => q.t < t).at(-1)?.q ?? {}, q = { ...(b.key === 'rw' ? line : isName(b.key) ? this.names(o).find(q => q.id === b.key) : was), busy: b.t }; if (q.bare) { q.w = wide('m17', b.t) + LEAD + 14; q.y = h < PITCH * 2 ? o.mid - PITCH / 2 : cl(q.y, o.from, o.from + h - PITCH); } put(b.key, q); }
      else if (o.line) put('rw', line);
      else if (!s.hush) { if (o.empty) put('gen', { ...row, x: 24, w: 327, t: 'Generate', spark: 1 }); else if (o.ask) { put('rw', line); this.names(o).forEach(q => put(q.id, q)); } else this.pills(o).forEach(q => put(q.id, { ...row, ...q })); }
    }
    return { o, y, seats, top, low };
  }
  /* The four names lie on the sentence, around its middle, and stay between the round keys and the box. The one you tap ends on the text itself */
  names(o) { const y = cl(o.mid - 2 * PITCH, TY, o.s.home ? 999 : ROW - 8 - 4 * PITCH); return NAMES[o.k].map(([id, t], n) => ({ id, n, x: TX, y: y + n * PITCH, w: wide('m17', t) + LEAD + 14, h: PITCH, cls: 'm17', bare: 1, left: 1, pad: 0, ic: 'turn', t })); }
  pills(o) { const back = o.s.past.length > 0, w = 327 - (back ? 56 : 0), half = (w - 8) / 2, out = []; if (o.more) out.push({ id: 'ex', x: 24, w: half, ic: 'plus', t: o.k === 'e' ? 'Another' : 'Example' }); out.push({ id: 'rw', x: o.more ? 32 + half : 24, w: o.more ? half : w, ic: 'rewrite', t: 'Rewrite' }); if (back) out.push({ id: 'undo', x: 303, w: 48, ic: 'undo', t: '' }); return out; }

  /* bring every moving value to what the state asks for */
  refresh(t, how = {}) {
    const F = this.F, p = this.plan(t), o = p.o, s = o.s, was = F.on.goal(9e9), to = (k, x, up, dn = up, late = 0) => { x = +!!x; if (k.goal(9e9) !== x) k.ease(x ? t + late : t, x, x ? up : dn); }, sp = (k, x, r = .42) => { if (Math.abs(k.goal(9e9) - x) > .01) k.go(t, x, r); };
    to(F.on, o.on, .22, .16, .1); to(F.sure, s.sure, .16); to(F.go, o.typing && !!s.draft.trim(), .18); to(F.dip, o.ask || o.wait && isName(s.busy.key), .2, .2); to(F.quiet, o.typing || o.wait && !!o.it.text, .25, .5); to(F.front, o.on && s.list && !s.def, .14, .5, 0); to(F.out, o.on && s.list, .26, .12, .1); to(F.up, s.lift, .2); sp(F.list, +(o.on && !!s.list)); sp(F.kb, s.kb); sp(F.top, p.top); sp(F.low, p.low);
    for (const id of new Set([...Object.keys(this.K), ...Object.keys(p.seats)])) {
      const q = p.seats[id], k = this.K[id] ??= { qs: [], x: new Track(0), y: new Track(0), w: new Track(44), h: new Track(44), o: new Track(0), b: new Track(2), a: new Track(0), l: new Track(0), s: new Track(0) }, lit = k.o.goal(9e9) > 0, now = k.o.at(t), here = lit || now > .02, haze = v => now > .98 ? k.b.set(t, v) : k.b.goal(9e9) !== v && k.b.ease(t, v, .2);
      if (!q) { if (!lit) continue; if (isName(id)) { if (s.home && s.mode === 'wait') { const to = this.names(o).find(q => q.id === id); if (to) sp(k.y, to.y); } haze(8); k.o.ease(t, 0, s.mode === 'wait' ? .3 : .18); } else { haze(how.fog ? 8 : 2); k.o.ease(t, 0, how.fog ? .45 : how.quick ?? .22); } continue; }
      const box = +(q.kind === 'line'), turn = k.l.goal(9e9) !== box; k.qs = k.qs.filter(e => e.t < t); k.qs.push({ t, q });
      if (here) { for (const n of 'xywh') if (Math.abs(k[n].goal(9e9) - q[n]) > .01) n === 'y' && isName(id) ? k.y.go(t, q.y, .42) : q.busy ? k[n].out(t, q[n], .3) : k[n].go(t, q[n], turn ? .42 : .34); if (!lit) { k.o.ease(t, 1, .22); haze(2); } if (turn) k.l.ease(t + (box ? .04 : 0), box, .26); }
      else { for (const n of 'xywh') k[n].set(t, q[n]); k.a.set(t, 0); k.l.set(t, box); k.b.set(t, 2); if (q.n !== undefined) k.o.ease(t + .18 + GAPS[q.n], 1, .5); else k.o.ease(t + (was ? how.back ? 0 : .1 : .12), 1, was ? how.back ? .45 : .35 : .22); }
      if (k.a.goal(9e9) !== +!!q.busy) k.a.out(t, +!!q.busy, .3);
    }
    /* rows glide to their places. The one under the finger is the finger's. The definition behind the list is put back when nobody sees it */
    for (const id in p.y) { const k = this.Y[id], hid = id[0] === 'd' && o.on && !s.def; if (!k) this.Y[id] = new Track(p.y[id]); else if (id === s.lift) continue; else if (!hid) sp(k, p.y[id], s.lift ? .3 : .42); else if (Math.abs(k.goal(9e9) - p.y[id]) > .01) k.set(t + .25, p.y[id]); }
    const n = this.exs(s).length; if (F.n.goal(9e9) !== n) F.n.ease(t, n, .25); 
    /* the page of each example, and the page that shows: at once when the whole list stands there, a glide when one of them can be seen to go */
    const flat = F.out.at(t) > .98 && F.list.at(t) > .98, leaf = (k, x) => { if (Math.abs(k.goal(9e9) - x) > .01) flat ? k.set(t, x) : k.go(t, x, .32); };
    this.exs(s).forEach((i, n) => leaf(this.P[i.id] ??= new Track(n), n)); leaf(F.px, s.ex);
  }

  /* ---- the pager at rest, up and down ---- */
  turn(t, i) { this.put(t, { ex: i }); this.F.px.go(t, i, .32); this.refresh(t); }
  /* ---- a list that is higher than its room ---- */
  slide(t, v, end) { const s = this.s(t), max = this.plan(t).o.max, k = v < 0 ? v * .3 : v > max ? max + (v - max) * .3 : v; this.put(t, { es: end ? cl(v, 0, max) : k }); const p = this.plan(t); this.col(s).forEach(({ id }) => { end ? this.Y[id].go(t, p.y[id], .34) : this.Y[id].set(t, p.y[id]); }); }
  /* the line with the cursor is always in the free room */
  see(t) { const o = this.plan(t).o, s = o.s; if (!o.it || s.home || !o.on) return; const col = this.col(s), n = col.findIndex(i => i.id === s.aim), up = col.slice(0, n).reduce((a, i) => a + room(i) + GAP, 0), c = caretAt(o.k, o.it.text, s.cur), a = up + c.y - 30, b = up + c.y + c.h + (n === col.length - 1 ? 6 : 30) - WIN, es = cl(cl(s.es, b, Math.max(a, b)), 0, o.max); if (Math.abs(es - s.es) > .01) this.put(t, { es }); }

  /* ---- order: the held row goes with the finger, the others make way when it is over half of them ---- */
  grab(t, id) { const s = this.s(t), n = this.exs(s).findIndex(i => i.id === id); if (n < 0) return; this.put(t, { mode: 'edit', kb: 1, lift: id, raised: id, aim: id, ex: n, cur: this.item(s, id).text.length, order: this.exs(s).map(i => i.id), at: this.Y[id].at(t), draft: '', sure: false, past: s.past.filter(p => p.id === id) }); this.focus(t); this.refresh(t); }
  carry(t, dy) {
    const s = this.s(t); if (!s.lift) return; const ids = s.order, a = ids.indexOf(s.lift), h = id => room(this.item(s, id)) + GAP; let to = a, gone = 0, lo = 0, hi = 0;
    if (dy > 0) for (let j = a + 1; j < ids.length && dy > gone + h(ids[j]) / 2; j++) { to = j; gone += h(ids[j]); } else for (let j = a - 1; j >= 0 && -dy > gone + h(ids[j]) / 2; j--) { to = j; gone += h(ids[j]); }
    for (let j = a - 1; j >= 0; j--) lo -= h(ids[j]); for (let j = a + 1; j < ids.length; j++) hi += h(ids[j]); const d = dy < lo ? lo + (dy - lo) * .2 : dy > hi ? hi + (dy - hi) * .2 : dy; this.Y[s.lift].set(t, s.at + d);
    const next = ids.filter(id => id !== s.lift); next.splice(to, 0, s.lift); if (next.join() !== this.exs(s).map(i => i.id).join()) { this.put(t, { items: [...s.items.filter(i => i.k === 'd' || i.gone), ...next.map(id => this.item(s, id))], ex: to }); this.refresh(t); }
  }
  drop(t) { const s = this.s(t); if (!s.lift) return; this.put(t, { lift: null, keyAt: t + .15 }); this.refresh(t); this.Y[s.lift].go(t, this.plan(t).y[s.lift], .3); }

  /* ---- hold, write, add, delete ---- */
  focus(t) { const s = this.s(t), col = this.col(s).map(i => i.id); for (const id in this.Y) { this.act(id).hi.ease(t, +(id === s.aim), .3); this.act(id).own.ease(t, +col.includes(id), .25); } }
  down(t, id) { const all = id[0] === 'e' ? this.exs(this.s(t)).map(i => i.id) : [id]; for (const k in this.Y) this.act(k).own.ease(t, +all.includes(k), .1); this.F.fog.ramp(t + .08, .18, 1.5); }
  cancel(t) { this.F.fog.ease(t, 0, .2); }
  open(t, id, cur) { const s = this.s(t), i = this.item(s, id), e = +(i.k === 'e'); this.put(t, { mode: 'edit', kb: 1, def: 1 - e, list: e, aim: id, lift: null, home: 0, ex: e ? this.exs(s).indexOf(i) : s.ex, cur: snap(i.text, cur ?? i.text.length), es: 0, orig: Object.fromEntries(s.items.map(i => [i.id, i.text])), sure: false, draft: '', past: (s.kept ?? []).filter(p => p.id === id), hush: 0, keyAt: t }); this.focus(t); this.F.fog.ease(t, 1, .45); this.see(t); this.refresh(t); }
  /* another row: the cursor goes there */
  to(t, id, cur) { const s = this.s(t), i = this.item(s, id), other = id !== s.aim; this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', aim: id, ex: i.k === 'e' ? this.exs(s).indexOf(i) : s.ex, cur, past: other ? (s.kept ?? []).filter(p => p.id === id) : s.past, kept: other ? [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past] : s.kept, keyAt: t }); if (other) this.tidy(t, s.aim); this.focus(t); this.see(t); this.refresh(t); }
  /* an empty new row goes, an emptied old one gets its words back */
  tidy(t, id) { const s = this.s(t), i = this.item(s, id); if (!i || i.gone || i.text.trim()) return; if (s.orig[id]) this.edit(t, id, { text: s.orig[id] }); else this.away(t, id); }
  type(t, c) {
    const s = this.s(t), o = this.want(t), back = c === 'back'; if (o.line) { this.put(t, { draft: back ? s.draft.slice(0, -1) : s.draft.length < 120 ? s.draft + c : s.draft, keyAt: t }); return this.refresh(t); }
    if (o.typing && !back) { this.put(t, { mode: 'line', draft: c, keyAt: t }); return this.refresh(t); } if (!o.ed || !s.kb || s.lift) return; const x = o.it.text, i = s.cur; if (back && !i) return; this.edit(t, s.aim, { text: back ? x.slice(0, i - 1) + x.slice(i) : x.slice(0, i) + (x ? c : c.toUpperCase()) + x.slice(i), wrote: undefined }); this.put(t, { cur: back ? i - 1 : i + c.length, sure: false, keyAt: t }); this.see(t); this.refresh(t);
  }
  caret(t, i) { this.put(t, { cur: i, keyAt: t }); this.see(t); this.refresh(t); }
  /* a new example is a new last row. From the definition, the list comes under it */
  add(t) {
    const s = this.s(t), id = 'e' + this.n++, n = this.exs(s).length, a = this.act(id); this.put(t, { mode: 'edit', kb: 1, list: 1, items: [...s.items, { id, k: 'e', text: '', made: 1 }], aim: id, ex: n, cur: 0, es: 0, sure: false, kept: [...(s.kept ?? []), ...s.past], past: [], keyAt: t }); a.show = new Track(0).ease(t + .1, 1, .3); a.own.set(t, 1);
    if (!s.list) this.exs(s).forEach(i => this.Y[i.id].set(t, this.plan(t).y[i.id] + 40)); this.see(t); this.Y[id] = new Track(this.plan(t).y[id] + 14); this.focus(t); this.refresh(t);
  }
  undo(t) { const s = this.s(t), p = s.past.at(-1); if (!p) return; this.edit(t, p.id, { text: p.text, wrote: undefined }); this.act(p.id).think.set(t, 1).ramp(t + .001, 0, .25); this.put(t, { mode: 'edit', kb: 1, home: 0, aim: p.id, cur: p.cur, past: s.past.slice(0, -1), sure: false, keyAt: t }); this.focus(t); this.see(t); this.refresh(t); }
  /* one row less: the others close up and the cursor goes to the one that takes its place */
  bin(t) {
    if (this.s(t).mode === 'wait') this.stop(t); let s = this.s(t); const i = this.item(s, s.aim), n = this.exs(s).indexOf(i); if (!s.sure && i.text.trim()) { this.put(t, { sure: true }); return this.refresh(t); }
    if (i.k === 'e') { this.away(t, i.id); s = this.s(t); const next = this.exs(s)[Math.min(n, this.exs(s).length - 1)] ?? (s.def ? this.dn(s) : null); if (!next) return this.close(t); this.put(t, { mode: 'edit', aim: next.id, ex: Math.max(0, this.exs(s).indexOf(next)), cur: next.text.length, sure: false, draft: '', past: [], keyAt: t }); this.focus(t); this.see(t); return this.refresh(t); }
    s.items.forEach(i => this.act(i.id).show.ease(t, 0, .24)); const page = (s.page + 1) % 3, next = this.fill(page); next.forEach(i => { this.act(i.id).show = new Track(0).ease(t + .28, 1, .4); }); this.put(t, { items: [...s.items.map(i => ({ ...i, gone: 1 })), ...next], page, ex: 0 }); this.close(t);
  }
  away(t, id) { this.act(id).show.ease(t, 0, .2); this.edit(t, id, { gone: 1 }); const s = this.s(t); this.put(t, { ex: cl(s.ex, 0, Math.max(0, this.exs(s).length - 1)) }); }
  rest(t) { if (this.s(t).mode === 'wait') this.stop(t); if (this.s(t).lift) this.drop(t); this.tidy(t, this.s(t).aim); this.close(t); }
  close(t, how = { quick: .16 }) { const s = this.s(t); this.F.fog.ease(t, 0, .7); for (const id in this.Y) this.act(id).hi.ease(t, 0, .7); this.put(t, { mode: 'rest', kb: 0, def: 0, list: 0, aim: null, lift: null, last: s.aim, home: 0, es: 0, draft: '', kept: [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past], past: [], sure: false, hush: 0 }); this.refresh(t, how); }

  /* ---- AI ---- */
  ask(t) { this.put(t, { mode: 'ask', kb: 1, sure: false }); this.refresh(t); }
  back(t) { this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', sure: false, keyAt: t }); this.refresh(t); }
  own_(t) { this.put(t, { mode: 'line', kb: 1, sure: false, draft: '', keyAt: t }); this.refresh(t, { quick: .25 }); }
  /* A definition alone: as before, the page closes itself around the new words. In the list nothing moves: the words land in their row, the others come back into focus, the keyboard stays */
  send(t, style, key, busy) {
    const s = this.s(t), aim = s.aim, l = t + WAIT, i = this.item(s, aim), said = SAY[s.page][i.k], home = +!s.list, from = { mode: 'edit', past: s.past, kb: 1, home: 0 }; this.put(t, { mode: 'wait', kb: home ? 0 : s.kb, home, busy: { key, t: busy, a: t }, from, sure: false }); if (i.text) this.act(aim).think.ramp(t, 1, .6); this.refresh(t, { fog: 1 });
    const used = s.items.filter(i => !i.gone).map(i => i.text).concat([...this.tried], s.past.map(p => p.text)), text = [...(said[style] ?? []), ...said.other, ...Object.values(said).flat()].find(x => !used.includes(x)) ?? said.other.find(x => x !== i.text) ?? said.other[0]; this.tried.add(text);
    if (i.text) this.act(aim).think.ramp(l, 0, .25); this.edit(l, aim, { text, wrote: l }); const c = l + (text.split(' ').length - 1) * .02 + .9; this.put(l, { mode: 'edit', hush: 1, keyAt: c, draft: '', cur: text.length, past: i.text ? [...s.past, { id: aim, text: i.text, cur: s.cur }] : s.past }); this.mark(l, 'New words'); this.see(l); this.refresh(l, { fog: 1 }); this.done = c; if (home) { this.mark(c, 'The page comes back'); return this.close(c); } this.put(l + .45, { hush: 0, keyAt: c }); this.see(l + .45); this.refresh(l + .45, { back: 1 });
  }
  stop(t) { const s = this.s(t); this.act(s.aim).think.ramp(t, 0, .25); this.put(t, { ...s.from, draft: '', hush: 0, keyAt: t }); this.refresh(t); }

  /* ---- what can be touched now ---- */
  spots(t) {
    const p = this.plan(t), o = p.o, s = o.s, out = [], add = (n, x, y, w, h, id) => out.push({ n, x, y, w, h, id }), low = q => q.on && !s.kb ? LOW : 0;
    if (!o.on) { const e = this.now(s), d = this.dn(s); [e, d].forEach(i => { if (i) add('hold', 36, p.y[i.id] - 8, 280, tall(i.k, i.text) + 16, i.id); }); return out; }
    const l = p.seats.rw; if (o.typing && s.draft.trim()) add('send', l.x + l.w - 52, l.y + low(l) + l.h - 48, 52, 48); for (const id of Object.keys(p.seats).reverse()) { const q = p.seats[id]; if (q.busy) continue; const pad = Math.max(0, (44 - q.h) / 2); add(q.kind === 'line' ? 'line' : id, q.x, q.y + low(q) - pad, q.w, q.h + 2 * pad); }
    if (!o.wait) this.col(s).forEach(i => { const y = p.y[i.id], h = room(i); if (y > ROW || y + h < TY) return; if (i.k === 'e' && o.ed && this.exs(s).length > 1) add('grip', 6, y - 10, 38, h + 20, i.id); add('text', 28, y - 10, 320, h + 20, i.id); }); if (s.kb) { add('return', 282, KT + 212, 88, 46); add('kb', 0, KT, 375, 335); } return out;
  }
  hit(t, x, y) { return this.spots(t).find(s => x >= s.x && x <= s.x + s.w && y >= s.y && y <= s.y + s.h); }
  touch(t, sp, x, y) {
    const o = this.want(t), s = o.s, n = sp.n; if (n !== 'bin' && s.sure) { this.put(t, { sure: false }); this.refresh(t); }
    if (n === 'send' || n === 'return' && o.typing) return s.draft.trim() ? this.send(t, 'other', 'rw', 'Writing your change…') : 0; if (n === 'return' || n === 'ok') return this.rest(t); if (n === 'bin') return this.bin(t); if (n === 'undo') return this.undo(t); if (n === 'ex') return this.add(t); if (n === 'rw') return this.ask(t); if (n === 'gen') return this.send(t, 'fresh', 'gen', 'Generating…'); if (n === 'line') return o.ask ? this.own_(t) : 0;
    if (isName(n)) { const q = NAMES[o.k].find(q => q[0] === n); return this.send(t, q[3], n, q[2]); }
    if (n === 'text' || n === 'grip') { const i = this.item(s, sp.id); this.to(t, i.id, snap(i.text, near(i.k, i.text, x - TX, y - this.Y[i.id].goal(t)))); }
  }
  aside(t) { const s = this.s(t); if (s.sure) { this.put(t, { sure: false }); return this.refresh(t); } if (s.mode === 'wait') this.stop(t); else if (s.home) this.close(t); else if (s.mode === 'line' || s.mode === 'ask') this.back(t); }
  push(t, n, on) { const k = n === 'send' ? this.F.push : this.K[n === 'line' ? 'rw' : n]?.s; if (k && k.goal(9e9) !== on) k.go(t, on, on ? .12 : .2); }

  /* ---- the played scenes ---- */
  finger(t, x, y) { const F = this.F; F.fx.set(t - .16, x); F.fy.set(t - .16, y); F.fo.ramp(t - .16, 1, .12); }
  press(t, n, say, k) { const sp = this.spots(t).find(s => s.n === n && (k === undefined || s.id === k)); if (!sp) throw Error(`${this.run}: no ${n} at ${t.toFixed(2)}`); const x = Math.min(sp.x + sp.w * (n === 'text' ? .6 : .5), 330), y = sp.y + sp.h * (n === 'text' ? .35 : .5); this.finger(t, x, y); this.F.fo.ramp(t + .05, 0, .16); this.mark(t, say); this.push(t - .12, n, 1); this.push(t, n, 0); this.touch(t, sp, x, y); }
  hold(t, k, w) { const s = this.s(t), i = k === 'd' ? this.dn(s) : this.now(s), y = this.restY(s)[i.id], a = i.text.indexOf(w), L = letters(i.k, i.text), p = L[a], e = L[a + w.length - 1]; this.finger(t, TX + (p.x + e.x + e.w) / 2, y + p.y + p.h / 2); this.mark(t, 'Hold'); this.down(t, i.id); this.open(t + HOLD, i.id, a + w.length); this.F.fo.ramp(t + HOLD + .2, 0, .16); }
  swipe(t, to) { const a = this.s(t).ex, y = 652, r = .22, d = 84 * (to - a); this.finger(t, 200, y); this.F.fy.ramp(t, y - d, r); this.mark(t, 'Swipe up'); for (let u = 0; u <= r + 1e-6; u += 1 / 60) this.F.px.set(t + u, a + d * u / r / STEP); this.F.fo.ramp(t + r, 0, .16); this.turn(t + r + .01, to); }
  /* the finger takes a handle and brings the row to another place */
  move(t, from, dy, r) { const id = this.exs(this.s(t))[from].id, y = this.plan(t).y[id] + 11; this.finger(t, GRIP + 4, y); this.mark(t, 'Take a handle'); this.grab(t + .08, id); for (let u = 0; u <= r + 1e-6; u += 1 / 60) { const v = dy * INOUT(u / r); this.F.fy.set(t + .16 + u, y + v); this.carry(t + .16 + u, v); } this.mark(t + r + .3, 'Let go'); this.F.fo.ramp(t + r + .3, 0, .16); this.drop(t + r + .3); return t + r + .3; }
  shot(t, say) { this.shots.push([t, say]); }
  scene() {
    const R = this.run, ids = t => this.exs(this.s(t)).map(i => i.id);
    if (R === 'ex') {
      this.shot(0, 'One example, dots at the side'); this.swipe(1, 1); this.shot(1.14, 'Swipe up for the next one'); this.shot(1.9, 'The second dot'); this.hold(2.3, 'e', 'sanguine'); this.shot(2.8, 'Hold it: the others come out'); this.shot(3.8, 'All examples, the cursor in yours');
      this.press(4.4, 'text', 'Tap another one', ids(4.4)[2]); this.shot(5, 'Tap another one to write there'); this.press(5.7, 'ok', 'Done'); this.shot(5.82, 'They go back to one'); this.shot(7.1, 'It shows the last one you touched'); this.done = 6;
    }
    if (R === 'order') {
      this.shot(0, 'The card'); this.hold(.8, 'e', 'sanguine'); this.shot(2, 'A handle at each example'); const y = this.plan(2.4).y, k = ids(2.4), t = this.move(2.4, 2, y[k[0]] - y[k[2]], 1); this.shot(2.85, 'Take the third one'); this.shot(3.15, 'The others make room'); this.shot(3.62, 'Up to the first place'); this.shot(t + .6, 'Let go: the new order'); this.press(t + 1.1, 'ok', 'Done'); this.shot(t + 1.22, 'Back to one'); this.shot(t + 2.5, 'Now it has the first dot'); this.done = t + 1.4;
    }
    if (R === 'add') {
      this.shot(0, 'Two examples'); this.hold(.8, 'e', 'sanguine'); this.shot(1.8, 'Hold: both of them'); this.press(2.2, 'ex', 'Tap Another'); this.shot(3, 'A new row: write it, or Generate'); this.press(3.4, 'gen', 'Generate'); this.shot(4.2, 'The keyboard stays'); this.shot(this.done + .3, 'Three. Another?');
      let t = this.done + .7; this.press(t, 'ex', 'Tap Another'); this.press(t + .9, 'gen', 'Generate'); t = this.done; this.shot(t + .4, 'Four is the most: no plus'); this.press(t + .9, 'ok', 'Done'); this.shot(t + 2.1, 'Four dots'); this.done = t + 1.3;
    }
    if (R === 'rw') {
      this.shot(0, 'The card'); this.hold(.8, 'e', 'sanguine'); this.shot(1.9, 'Hold: all examples'); this.press(2.3, 'rw', 'Tap Rewrite'); this.shot(3.5, 'The names lie on yours, the others go soft'); this.press(3.8, 'literary', 'Tap a name'); this.shot(4.7, 'Nothing moves, the keyboard stays'); this.shot(5.2, 'The new words land in the same place'); this.shot(6.4, 'All examples are back, with Undo'); this.press(6.9, 'ok', 'Done'); this.shot(8.1, 'The card'); this.done = 7.2;
    }
    if (R === 'def') {
      this.shot(0, 'The card'); this.hold(.8, 'd', 'Cheerfully'); this.shot(1.8, 'Hold the definition'); this.press(2.2, 'ex', 'Tap Example'); this.shot(3.1, 'The examples come under it'); this.press(3.5, 'gen', 'Generate'); this.shot(this.done + .3, 'You still read the meaning'); const t = this.done; this.press(t + .8, 'ok', 'Done'); this.shot(t + 2, 'The new one shows'); this.done = t + 1.1;
    }
    if (R === 'del') { this.shot(0, 'The card'); this.hold(.8, 'e', 'sanguine'); this.shot(1.9, 'Hold'); this.press(2.3, 'bin', 'Tap the bin'); this.shot(3, 'It asks once'); this.press(3.4, 'bin', 'Delete'); this.shot(3.52, 'The others close up'); this.shot(4.4, 'You can go on'); this.press(4.9, 'ok', 'Done'); this.shot(6.1, 'Two dots'); this.done = 5.2; }
    if (R === 'long') {
      this.shot(0, 'Four long examples'); this.hold(.8, 'e', 'sanguine'); this.shot(1.9, 'More than fits: it fades'); const far = this.plan(2.3).o.max; this.finger(2.3, 220, 330); this.F.fy.ramp(2.3, 330 - far, .35); this.mark(2.3, 'Scroll'); for (let u = 0; u <= .35; u += 1 / 60) this.slide(2.3 + u, far * u / .35); this.slide(2.66, far, 1); this.F.fo.ramp(2.66, 0, .16); this.shot(3.2, 'Scroll to the last one'); this.press(3.7, 'text', 'Tap the last one', ids(3.7)[3]); this.shot(4.4, 'Write in it'); this.press(4.9, 'ok', 'Done'); this.shot(6.1, 'The card'); this.done = 5.2;
    }
    this.end = this.done + 1.9; return this;
  }
}
