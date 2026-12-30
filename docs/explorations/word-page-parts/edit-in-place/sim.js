/* ---- sizes, from the pile and the open card of the word page (PilePlan, PilePose, CardPose, PileExamples) ---- */
const CARD = { x: 24, y: 240, w: 327, h: 471 }, SMALL = 244 / 327, TX = 48, DEF = 312, ORG = 311, FOOT = 680, KT = 477, ROW = 417, LOW = 305, TY = 108, LEAD = 24;
const MID = { x: 187.5, y: 475.5 }, FIRST = 223, LEAST = 104, LEANS = [-3, 2.5, -2.5, 3, -3.5, 2.5, -2.5], HEADS = 73, SIDES = [146, 229];
const STEP = 110, AWAY = 56, DOTX = 321, MOST = 4, GAP = 24, GRIP = 28, SPACE = 24;
const WIN = ROW - 12 - TY, HOLD = .35, FOG = .7, BLUR = 8, WAIT = 1.2, GAPS = [0, .05, .09, .12], PITCH = 38;
const TILE = 40, BETWEEN = 8, WIDE = 279, PLUS = 31, PADX = 12, RFOOT = 435.5;
/* the next and the previous card wait at the edges (ADR 0057) */
const BEHIND = .04, STEPX = 327 * (1 - BEHIND / 2) + 12, RAISE = .05, STAYS = 4, BASE = { d: DEF, o: ORG };
/* the deck card, and the opening of the page (PageOpening, OpeningCurve) */
const DECK = { x: 24, y: 174, w: 327, h: 457.8, cx: 187.5, cy: 402.9 }, smooth = (v, a, b) => sm(cl((v - a) / (b - a))), leaves = o => 1 - smooth(o, 0, .42), arrives = o => smooth(o, .42, .92);
const dotsH = n => n * 16 - 10, rowsH = n => n * (TILE + BETWEEN) - BETWEEN, turned = (x, y, l) => { const a = l * Math.PI / 180; return [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)]; };
const short = x => x.length > 24 ? x.slice(0, 22).trim() + '…' : x;

/* ---- one page over time ---- */
class Sim {
  constructor(run = 'edit') {
    const T = x => new Track(x), F = this.F = { fx: T(200), fy: T(300), top: T(200), low: T(790), deck: T(0), sx: T(0), sy: T(0) }; 'fo fog kb on go push dip quiet list out front up scroll lift at pull hint toast ts tk seed pen'.split(' ').forEach(n => F[n] = T(0));
    this.run = run; this.lang = run === 'lang'; this.n = 0; this.A = {}; this.P = {}; this.Y = {}; this.K = {}; this.C = {}; this.W = {}; this.tried = new Set(); this.marks = [[0, 'Word page']]; this.shots = [];
    const items = [], from = this.lang ? ES.defs : run === 'empty' ? [[DEFS[0][0]]] : DEFS; from.forEach((list, src) => { let of; list.forEach((text, i) => { const id = (i ? 'e' : 'd') + this.n++; if (!i) of = id; items.push({ id, k: i ? 'e' : 'd', text, of, src }); }); }); if (!this.lang) items.push({ id: 'o', k: 'o', text: ORIGIN });
    const words = {}, list = this.lang ? ES.words : WORDS; for (const g in list) words[g] = list[g].map(w => ({ id: 'w' + this.n++, t: w.replace('*', ''), saved: w[0] === '*' }));
    const s = { deck: 0, face: null, mode: 'rest', what: null, kb: 0, card: null, open: 0, via: null, gone: null, hand: null, def: 0, list: 0, aim: null, lift: null, orig: {}, items, words, w0: words, page: {}, es: 0, cur: 0, draft: '', past: [], wpast: [], toast: null, keyAt: 0 }; s.face = this.cards(s)[0]; this.log = [{ t: -1, s }]; this.refresh(-1);
  }
  act(id) { return this.A[id] ??= { own: new Track(0), hi: new Track(0), show: new Track(1), think: new Track(0), fly: new Track(0) }; }
  s(t) { let s = this.log[0].s; for (const l of this.log) { if (l.t > t) break; s = l.s; } return s; }
  put(t, patch) { const s = { ...this.s(t), ...patch }; this.log = this.log.filter(l => l.t < t); this.log.push({ t, s }); return s; }
  edit(t, id, patch) { this.put(t, { items: this.s(t).items.map(i => i.id === id ? { ...i, ...patch } : i) }); }
  cut(t) { [this.F, this.Y, this.P, ...Object.values(this.A), ...Object.values(this.C), ...Object.values(this.W)].forEach(o => { for (const k in o) o[k].cut?.(t); }); for (const id in this.K) { const k = this.K[id]; 'x y w h o b a l s'.split(' ').forEach(n => k[n].cut(t)); k.qs = k.qs.filter(q => q.t <= t); } this.log = this.log.filter(l => l.t <= t); this.marks = this.marks.filter(m => m[0] <= t); this.F.fo.set(t, 0); if (this.s(t).hush) this.put(t, { hush: 0 }); const q = this.s(t).toast; if (q && !q.off && t < q.t + STAYS) { if (!this.F.toast.goal(t)) this.show(Math.max(t, q.t + .14)); this.fade(q.t + STAYS); } }
  mark(t, name) { this.marks.push([t, name]); }
  item(s, id) { return s.items.find(i => i.id === id); }
  defs(s) { return s.items.filter(i => i.k === 'd' && !i.gone); }
  org(s) { return s.items.find(i => i.k === 'o' && !i.gone); }
  /* the definition of the open card, also when it is just deleted */
  dn(s) { return s.card?.[0] === 'D' ? this.item(s, s.card.slice(1)) : null; }
  exs(s, of = s.card?.slice(1)) { return s.items.filter(i => i.k === 'e' && !i.gone && i.of === of); }
  leaf(s, of = s.card?.slice(1)) { return s.page[of] ?? 0; }
  now(s) { return this.exs(s)[this.leaf(s)]; }
  room(s, i) { return i.k === 'e' && i.made ? Math.max(44, tall('e', i.text || 'x')) : tall(i.k, i.text || 'x'); }

  /* ---- the pile. The order of the cards is the order of the definitions, and the first one is on the deck ---- */
  cards(s) { const d = this.defs(s); return [...(d.length ? d.map(i => 'D' + i.id) : ['D-']), 'S', 'A', ...(this.lang ? [] : ['O'])]; }
  way(s, key) { const h = key === 'D-' ? tall('vd', VOID.vd[0]) - 4 : key[0] === 'D' ? tall('d', this.item(s, key.slice(1)).text || 'x') - 4 : key === 'O' ? 0 : rowsH(this.flow(s, key).rows || 1); return Math.max(LEAST, (HEADS + h) * SMALL + 22); }
  lay(s) { let y = FIRST; const out = {}; this.cards(s).forEach((key, n) => { out[key] = { x: SIDES[n % 2], y: y + CARD.h * SMALL / 2, l: LEANS[n % 7], n }; y += this.way(s, key); }); return out; }
  reach(s) { const l = this.lay(s); return Math.max(0, l[this.cards(s).at(-1)].y + CARD.h * SMALL / 2 - 768); }
  /* the place of a card in the row of open cards. A deleted card keeps its place until it is gone */
  place(s, key) { const n = this.cards(s).indexOf(key); return s.gone === null ? n : key === s.card ? s.gone : n + (n >= s.gone ? 1 : 0); }
  /* where a card stands: in the pile, in your hand, open, at the edge beside the open one, or out of its way */
  pose(key, t, at = k => k.at(t)) {
    const c = this.C[key], s = this.s(t), p = at(this.F.lift), y = at(c.y) - this.F.scroll.at(t), D = cl(at(this.F.deck)), up = c.r.at(t); let P = { x: at(c.x), y, k: SMALL * (1 - .02 * c.s.at(t)) * (1 + RAISE * up) * c.g.at(t), l: at(c.l), o: c.o.at(t), b: 0 };
    if (D > .0005) { const back = arrives(1 - D), keys = this.cards(s), i = keys.indexOf(key) - keys.indexOf(s.face); P.o = cl(P.o); if (key === s.face) return { ...P, x: mix(P.x, DECK.cx, D), y: mix(P.y, DECK.cy, D), k: mix(P.k, 1 - .02 * c.s.at(t), D), l: P.l * (1 - D), tx: back, deck: D }; return { ...P, y: P.y + Math.min(108, 24 + 28 * Math.abs(i)) * (1 - back), n: 1 }; }
    if (s.card && p > .0005) {
      const n = this.place(s, key), me = this.place(s, s.card), far = n - at(this.F.at), on = key === s.card;
      if (on || Math.abs(n - me) < 2 || p > .82 && Math.abs(far) < 1.5) { const q = on ? p : 1 - (1 - p) ** 2, h = on ? p : p * p, d = Math.min(1, Math.abs(far)); P = { ...P, x: mix(P.x, MID.x + far * STEPX, q), y: mix(y, MID.y, h) + (on ? this.F.pull.at(t) : 0), k: mix(P.k, 1 - BEHIND * d, p), l: P.l * (1 - p), open: p, far, side: +!on }; }
      else { const up = n < me ? -1 : 1; P = { ...P, y: y + up * 460 * p, l: P.l * (1 + .6 * p), o: P.o * (1 - win(p, .2, .8)), b: 7 * cl(p) }; }
    }
    P.x += c.rx.at(t); P.y += c.ry.at(t); P.l += c.rl.at(t); P.k += c.rk.at(t); P.o = cl(P.o + c.ro.at(t)); P.b = Math.max(0, P.b + c.rb.at(t)); return P;
  }
  /* a change that gives cards another place: each one goes on from where it is */
  hop(t, f) { const was = {}; for (const k in this.C) was[k] = this.pose(k, t); f(); for (const k in was) { const c = this.C[k], P = this.pose(k, t), W = was[k]; [['rx', 'x', .5], ['ry', 'y', .5], ['rl', 'l', .1], ['rk', 'k', .002], ['ro', 'o', .01], ['rb', 'b', .05]].forEach(([r, n, e]) => { const d = W[n] - P[n]; if (Math.abs(d) > e) c[r].set(t, c[r].at(t) + d).go(t + .0005, 0, .34); }); } }
  on(P, x, y) { const [a, b] = turned((x - CARD.w / 2) * P.k, (y - CARD.h / 2) * P.k, P.l); return { x: P.x + a, y: P.y + b, k: P.k, l: P.l, o: P.o * (P.tx ?? 1), n: P.n ?? 0, b: P.b + (P.tx > 0 && P.tx < .99 ? 3 * (1 - P.tx) : 0), far: P.far, side: P.side, open: P.open ?? 0 }; }
  lead(s) { return this.defs(s)[0]; }
  leave(t) { const s = this.s(t), at = this.F.scroll.at(t), l = this.lay(s), face = this.cards(s).find(k => l[k].y - at > 250) ?? this.cards(s).at(-1); this.put(t, { deck: 1, face: this.F.deck.at(t) > .02 ? s.face : face, hint: 0 }); this.F.deck.go(t, 1, .32); this.refresh(t); }
  enter_(t) { const far = this.F.deck.at(t) > .999; if (far) this.F.scroll.set(t, 0); this.put(t, { deck: 0, ...(far ? { face: this.cards(this.s(t))[0] } : {}) }); this.F.deck.go(t, 0, .34); this.refresh(t); }
  cardAt(t, x, y) { const s = this.s(t); return this.cards(s).reverse().find(key => { const P = this.pose(key, t), [a, b] = turned(x - P.x, y - P.y, -P.l); return P.o > .5 && Math.abs(a) < CARD.w * P.k / 2 && Math.abs(b) < CARD.h * P.k / 2; }); }
  /* the place of a text on its own card */
  home(i, t, at = k => k.at(t)) { const key = i.k === 'o' ? 'O' : 'D' + i.of; if (!this.C[key]) return null; return this.on(this.pose(key, t, at), 24, (i.k === 'e' ? this.mid(this.s(t), i.of) - tall('e', i.text || 'x') / 2 : BASE[i.k]) - CARD.y); }
  mid(s, of) { const e = this.exs(s, of); return FOOT - Math.max(dotsH(e.length), 0, ...e.map(i => this.room(s, i))) / 2; }
  /* the empty places of the open card, and the words in them that you can tap */
  voids(s) { if (!s.open || !s.card) return []; const c = s.card, k = c === 'D-' ? 'vd' : c === 'O' ? this.org(s) ? null : 'vo' : c[0] === 'D' && !this.exs(s).length ? 've' : null; if (!k) return []; const x = VOID[k][0], y = this.voidY(k), L = letters(k, x); return VOID[k].slice(1).map(([w, n]) => { const i = x.indexOf(w), r = L.slice(i, i + w.length).filter(l => l.w), x0 = Math.min(...r.map(l => l.x)), y0 = Math.min(...r.map(l => l.y)); return { n: 'v' + n, k, x: TX + x0 - 10, y: y + y0 - 10, w: Math.max(...r.map(l => l.x + l.w)) - x0 + 20, h: Math.max(...r.map(l => l.y + l.h)) - y0 + 20 }; }); }
  voidY(k) { return k === 've' ? FOOT - tall('ve', VOID.ve[0]) + 4 : BASE[k[1]]; }

  /* ---- words in tiles ---- */
  flow(s, g, edit) { const pos = {}; let x = 0, y = 0, rows = 0; const add = (id, w) => { if (x && x + w > WIDE) { x = 0; y += TILE + BETWEEN; } if (!x) rows++; pos[id] = { x, y, w }; x += w + BETWEEN; }; for (const w of s.words[g]) add(w.id, wide('tl', w.t) + PADX + (edit || !w.saved ? PLUS : PADX)); if (edit) add('f' + g, wide('tl', s.draft || FIELD[g]) + PADX + PLUS); return { pos, rows }; }
  groupY(s, g) { return CARD.y + (g === 'R' ? RFOOT - rowsH(this.flow(s, 'R').rows || 1) : HEADS); }

  /* ---- what stands on the page while you write ---- */
  col(s) { return s.what !== 'text' ? [] : [...(s.def ? [this.item(s, s.def === 1 ? s.card.slice(1) : s.def)] : []), ...(s.list ? this.exs(s) : [])].filter(i => i && !i.gone); }
  want(t) {
    const s = this.s(t), m = s.mode, it = s.aim ? this.item(s, s.aim) : null, on = m !== 'rest', line = m === 'line', words = on && s.what === 'words';
    return { s, m, it, on, line, words, ed: m === 'edit' && !words, ask: m === 'ask', wait: m === 'wait', k: it?.k, empty: on && !!it && !it.text && m !== 'wait', typing: line || m === 'ask', H: line ? lineH(s.draft, 222) : 48, more: on && !!it?.text.trim() && it.k !== 'o' && this.exs(s).length < MOST };
  }
  plan(t) {
    const o = this.want(t), s = o.s, seats = {}, y = {}, put = (id, q) => seats[id] = { id, ...q }; let top = 200, low = 790;
    if (o.on) {
      const row = { y: ROW, h: 48, on: 1 }, line = { ...row, x: 24, w: 327, y: ROW - (o.H - 48), h: o.H, kind: 'line' }; if (!s.home || !s.hush) put('ok', { x: 311, y: 52, w: 44, h: 44 });
      /* the words stay where they are. They only go up when they would lie under the row or the keyboard */
      if (o.words) { o.flow = this.flow(s, s.group, 1); y[s.group] = Math.min(this.groupY(s, s.group), ROW + (s.kb ? 0 : LOW) - SPACE - rowsH(o.flow.rows)); const back = s.wpast.length, w = 327 - (back ? 56 : 0); put('more', { ...row, x: 24, w, t: 'Generate more', spark: 1, busy: o.wait ? 'Finding more words…' : undefined }); if (back) put('undo', { ...row, x: 303, w: 48, ic: 'undo', t: '' }); return { o, y, seats, top, low }; }
      const col = this.col(s), hs = col.map(i => this.room(s, i)), all = hs.reduce((a, h) => a + h + GAP, -GAP), at = s.list ? 0 : BASE[o.k];
      { let v = all > WIN ? TY - s.es : at ? Math.max(TY, Math.min(at, ROW - 10 - all)) : s.def ? Math.max(TY, Math.min(DEF, ROW - SPACE - all)) : ROW - SPACE - all; col.forEach((i, n) => { y[i.id] = v; v += hs[n] + GAP; }); top = 104; low = ROW - 12 - (o.H - 48); }
      const h = o.it ? this.room(s, o.it) : 0; o.max = Math.max(0, all - WIN); o.from = s.home ? BASE[o.k] ?? y[s.aim] : y[s.aim]; o.mid = o.from + h / 2;
      if ((!s.home || !s.hush) && !(o.empty && o.it.made)) put('bin', { x: 20, y: 52, w: 44, h: 44 });
      if (o.wait) { const b = s.busy, was = this.K[b.key]?.qs.filter(q => q.t < t).at(-1)?.q ?? { ...row, x: 24, w: 327, spark: 1 }, q = { ...(b.key === 'rw' ? line : isName(b.key) ? this.names(o).find(q => q.id === b.key) : { ...was, x: 24, w: 327 }), busy: b.t }; if (q.bare) { q.w = wide('m17', b.t) + LEAD + 14; q.y = h < PITCH * 2 ? o.mid - PITCH / 2 : cl(q.y, o.from, o.from + h - PITCH); } put(b.key, q); }
      else if (o.line) put('rw', line);
      else if (!s.hush) { if (o.empty) { if (!(this.lang && o.k === 'd')) put('gen', { ...row, x: 24, w: 327, t: 'Generate', spark: 1 }); } else if (o.ask) { put('rw', line); this.names(o).forEach(q => put(q.id, q)); } else this.pills(o).forEach(q => put(q.id, { ...row, ...q })); }
    }
    return { o, y, seats, top, low };
  }
  /* The four names lie on the sentence, around its middle, and stay between the round keys and the box. The one you tap ends on the text itself */
  names(o) { const y = cl(o.mid - 2 * PITCH, TY, o.s.home ? 999 : ROW - 8 - 4 * PITCH); return NAMES[o.k].map(([id, t], n) => ({ id, n, x: TX, y: y + n * PITCH, w: wide('m17', t) + LEAD + 14, h: PITCH, cls: 'm17', bare: 1, left: 1, pad: 0, ic: 'turn', t })); }
  pills(o) {
    const back = o.s.past.length > 0, w = 327 - (back ? 56 : 0), list = []; if (o.k === 'o') list.push({ id: 'look', ic: 'look', t: 'Look up again' }); else if (o.more) list.push({ id: 'ex', ic: 'plus', t: o.k === 'd' ? 'Example' : 'Another' }); if (!this.lang) list.push({ id: 'rw', ic: 'rewrite', t: 'Rewrite' });
    const n = list.length, each = (w - 8 * (n - 1)) / n; return [...list.map((q, i) => ({ ...q, x: 24 + i * (each + 8), w: each })), ...(back ? [{ id: 'undo', x: 303, w: 48, ic: 'undo', t: '' }] : [])];
  }

  /* bring every moving value to what the state asks for */
  refresh(t, how = {}) {
    const F = this.F, p = this.plan(t), o = p.o, s = o.s, was = F.on.goal(9e9), to = (k, x, up, dn = up, late = 0) => { x = +!!x; if (k.goal(9e9) !== x) k.ease(x ? t + late : t, x, x ? up : dn); }, sp = (k, x, r = .42) => { if (Math.abs(k.goal(9e9) - x) > .01) k.go(t, x, r); }, col = this.col(s), alone = s.list && !s.def;
    to(F.on, o.on, .22, .16, .1); to(F.go, o.typing && !!s.draft.trim(), .18); to(F.dip, o.ask || o.wait && isName(s.busy.key), .2, .2); to(F.quiet, o.typing || o.wait && !!o.it?.text, .25, .5); to(F.front, o.on && alone && !s.home, .14, .5, 0); to(F.out, o.on && s.list && !s.home, .26, .12, .1); to(F.up, s.lift, .2); sp(F.list, +(o.on && !!s.list && !s.home)); sp(F.kb, s.kb); sp(F.top, p.top); sp(F.low, p.low); to(F.hint, s.hint && s.open && !o.on, .5, .16, .7);
    for (const id of new Set([...Object.keys(this.K), ...Object.keys(p.seats)])) {
      const q = p.seats[id], k = this.K[id] ??= { qs: [], x: new Track(0), y: new Track(0), w: new Track(44), h: new Track(44), o: new Track(0), b: new Track(2), a: new Track(0), l: new Track(0), s: new Track(0) }, lit = k.o.goal(9e9) > 0, now = k.o.at(t), here = lit || now > .02, haze = v => now > .98 ? k.b.set(t, v) : k.b.goal(9e9) !== v && k.b.ease(t, v, .2);
      if (!q) { if (!lit) continue; if (isName(id)) { if (s.home && s.mode === 'wait') { const to = this.names(o).find(q => q.id === id); if (to) sp(k.y, to.y); } haze(8); k.o.ease(t, 0, s.mode === 'wait' ? .3 : .18); } else { haze(how.fog ? 8 : 2); k.o.ease(t, 0, how.fog ? .45 : how.quick ?? .22); } continue; }
      const box = +(q.kind === 'line'), turn = k.l.goal(9e9) !== box; k.qs = k.qs.filter(e => e.t < t); k.qs.push({ t, q });
      if (here) { for (const n of 'xywh') if (Math.abs(k[n].goal(9e9) - q[n]) > .01) n === 'y' && isName(id) ? k.y.go(t, q.y, .42) : q.busy ? k[n].out(t, q[n], .3) : k[n].go(t, q[n], turn ? .42 : .34); if (!lit) { k.o.ease(t, 1, .22); haze(2); } if (turn) k.l.ease(t + (box ? .04 : 0), box, .26); }
      else { for (const n of 'xywh') k[n].set(t, q[n]); k.a.set(t, 0); k.l.set(t, box); k.b.set(t, 2); if (q.n !== undefined) k.o.ease(t + .18 + GAPS[q.n], 1, .5); else k.o.ease(t + (was ? how.back ? 0 : .1 : .12), 1, was ? how.back ? .45 : .35 : .22); }
      if (k.a.goal(9e9) !== +!!q.busy) k.a.out(t, +!!q.busy, .3);
    }
    /* cards: they make way for the one in your hand, make room for a new one and close up after a deleted one */
    const lay = this.lay(s), first = this.cards(s)[0]; for (const key of new Set([...Object.keys(this.C), ...Object.keys(lay)])) {
      const q = lay[key], k = this.C[key]; if (!q) { to(k.o, 0, .3, .25); continue; } if (!k) { const c = this.C[key] = this.card(q, this.log.length > 1 ? 0 : 1); to(c.o, 1, .3); continue; }
      if (key !== s.hand) { if (k.o.at(t) < .01) for (const n of 'xyl') k[n].set(t, q[n]); else for (const n of 'xyl') sp(k[n], q[n], .38); } to(k.o, 1, .3); const says = key === first && !!s.hand && s.hauled && !this.lang; if (says) to(k.lead, 1, .2); else if (k.lead.goal(9e9)) k.lead.ease(key === first ? t + 1 : t, 0, key === first ? .4 : .2);
      if (key[0] === 'D') { const id = key.slice(1), n = this.exs(s, id).length, still = !(s.open && key === s.card) || F.lift.at(t) < .02 || F.out.at(t) > .98 && F.list.at(t) > .98, leaf = (k, x) => { if (Math.abs(k.goal(9e9) - x) > .01) still ? k.set(t, x) : k.go(t, x, .32); }; if (k.n.goal(9e9) !== n) still && !s.list ? k.n.set(t, n) : k.n.ease(t, n, .25); this.exs(s, id).forEach((i, n) => leaf(this.P[i.id] ??= new Track(n), n)); leaf(k.px, this.leaf(s, id)); }
    }
    const far = this.reach(s); if (F.scroll.goal(9e9) > far) sp(F.scroll, far);
    /* a text on its card goes with the card. Only a list of examples flies out, and a long text goes up over the keyboard */
    for (const i of [...s.items, { id: 'S' }, { id: 'A' }, { id: 'R' }]) { const a = this.act(i.id), out = o.on && !s.home && (col.includes(i) || o.words && i.id === s.group), v = p.y[i.id]; if (v !== undefined && i.id !== s.lift) { const k = this.Y[i.id] ??= new Track(v); if (a.fly.at(t) < .01) k.set(t, v); else sp(k, v, s.lift ? .3 : .42); } if (!i.gone) sp(a.fly, +out); }
    /* the tiles of a group flow like words in a line */
    for (const g in s.words) { const f = this.flow(s, g, o.words && s.group === g), all = [...s.words[g].map(w => w.id), 'f' + g]; for (const id of all) { const q = f.pos[id], k = this.W[id]; if (!k) { const c = this.W[id] = { x: new Track(q?.x ?? 0), y: new Track(q?.y ?? 0), w: new Track(q?.w ?? 60), o: new Track(this.log.length > 1 || id[0] === 'f' ? 0 : 1), turn: new Track(this.log.length > 1 ? 0 : 1), s: new Track(0), g }; if (this.log.length > 1) c.turn.ease(t, 1, .24); if (q) c.o.ease(t + (how.late ?? 0), 1, .24); continue; } if (!q) { if (k.o.at(t) < .02) k.o.set(t, 0); else to(k.o, 0, .16); continue; } if (k.o.at(t) < .02) { for (const n of 'xyw') k[n].set(t, q[n]); if (k.o.goal(9e9) < 1) k.o.set(t, 0).ease(t + .0005, 1, .24); continue; } 
        /* a word that changes its row does not slide over the others: it fades out and is there again in its new row */
        else if (Math.abs(k.y.goal(9e9) - q.y) > 1 && id[0] !== 'f') { const v = k.o.at(t); k.o.set(t, v).ease(t + .0005, 0, .1); for (const n of 'xyw') k[n].set(t + .11, q[n]); k.o.ease(t + .14, 1, .2); continue; }
        else for (const n of 'xyw') sp(k[n], q[n], id[0] === 'f' ? .24 : .42); to(k.o, 1, .24); } for (const id in this.W) if (this.W[id].g === g && !all.includes(id)) to(this.W[id].o, 0, .18); }
  }
  card(q, o) { const c = { o: new Track(o), g: new Track(1) }; for (const n of 'xyl') c[n] = new Track(q[n]); 's r top lead px n rx ry rl rk ro rb'.split(' ').forEach(n => c[n] = new Track(0)); return c; }

  /* ---- at rest: scroll the pile, open a card, turn its examples, go to the card beside it ---- */
  roll(t, v, end) { const max = this.reach(this.s(t)); if (end) this.F.scroll.go(t, cl(v, 0, max), .5); else this.F.scroll.set(t, v < 0 ? v * .35 : v > max ? max + (v - max) * .35 : v); }
  lift(t, key) { const F = this.F, go = () => { const s = this.put(t, { card: key, open: 1, gone: null, via: null }); F.at.set(t, this.place(s, key)); }; if (F.lift.at(t) > .002 && this.s(t).card !== key) this.hop(t, () => { go(); F.lift.set(t, 0); F.pull.set(t, 0); }); else { go(); if (F.pull.at(t)) F.pull.go(t, 0, .3); } F.lift.go(t + .0005, 1, .38); this.refresh(t); }
  lower(t) { const s = this.s(t); if (!s.open) return; this.put(t, { open: 0, hint: 0 }); this.F.lift.go(t, 0, .34); this.F.pull.go(t, 0, .34); this.refresh(t); }
  turn(t, i) { const s = this.s(t); this.put(t, { page: { ...s.page, [s.card.slice(1)]: i } }); this.C[s.card].px.go(t, i, .32); this.refresh(t); }
  /* the pile behind the open card follows, so the card goes back to a place that you see */
  follow(t) { const s = this.s(t), F = this.F, q = this.lay(s)[s.card]; if (!q) return; const y = cl(F.scroll.goal(9e9), q.y + CARD.h * SMALL / 2 - 768, q.y - CARD.h * SMALL / 2 - FIRST), v = cl(y, 0, this.reach(s)); if (Math.abs(v - F.scroll.goal(9e9)) > .5) F.lift.at(t) > .98 ? F.scroll.set(t, v) : F.scroll.go(t, v, .5); }
  /* the card beside the open one. While you write, the writing goes along */
  can(s, dir) { const n = this.place(s, s.card) + dir; return n >= 0 && n < this.cards(s).length && !(s.mode !== 'rest' && this.item(s, s.aim)?.made && !this.item(s, s.aim).text.trim()); }
  pass(t, dir) {
    let s = this.s(t); if (dir && this.can(s, dir)) {
      if (s.mode === 'edit') { if (s.draft.trim()) this.enter(t); else if (s.aim) this.tidy(t, s.aim); s = this.s(t); } const key = this.cards(s)[this.place(s, s.card) + dir]; this.F.at.go(t, this.place(s, key), .36); this.put(t, { card: key, hint: 0 }); this.follow(t);
      if (s.mode === 'edit') { const i = key[0] === 'D' ? this.item(s, key.slice(1)) : key === 'O' ? this.org(s) : null; if (key === 'D-' || key === 'O' && !i) return this.close(t); if (i) this.begin(t, { kb: 1, what: 'text', group: null, def: i.id, list: 0, aim: i.id, cur: i.text.length }); else this.begin(t, { kb: 0, what: 'words', group: key, def: 0, list: 0, aim: null }); } else this.refresh(t);
    } else this.F.at.go(t, this.place(s, s.card), .32);
  }
  slide(t, v, end) { const s = this.s(t), max = this.plan(t).o.max, k = v < 0 ? v * .3 : v > max ? max + (v - max) * .3 : v; this.put(t, { es: end ? cl(v, 0, max) : k }); const p = this.plan(t); this.col(s).forEach(({ id }) => { end ? this.Y[id].go(t, p.y[id], .34) : this.Y[id].set(t, p.y[id]); }); }
  /* the line with the cursor is always in the free room */
  see(t) { const o = this.plan(t).o, s = o.s; if (!o.it || s.home || !o.on || o.words) return; const col = this.col(s), n = col.findIndex(i => i.id === s.aim), up = col.slice(0, n).reduce((a, i) => a + this.room(s, i) + GAP, 0), c = caretAt(o.k, o.it.text, s.cur), a = up + c.y - 30, b = up + c.y + c.h + (n === col.length - 1 ? 6 : 30) - WIN, es = cl(cl(s.es, b, Math.max(a, b)), 0, o.max); if (Math.abs(es - s.es) > .01) this.put(t, { es }); }

  /* ---- a card in your hand: it goes with the finger, the others make way when it is over half of them ---- */
  raise(t, key) { const c = this.C[key], s = this.s(t); this.put(t, { hand: key, hauled: 0, from: { x: c.x.at(t), y: c.y.at(t) } }); this.hush(t); c.s.go(t, 0, .16); c.r.go(t, 1, .26); c.top.ease(t, 1, .16); c.l.go(t, this.lay(s)[key].l * .35, .26); c.x.set(t, c.x.at(t)); c.y.set(t, c.y.at(t)); this.refresh(t); }
  haul(t, dx, dy) {
    if (this.s(t).hand && !this.s(t).hauled) { this.put(t, { hauled: 1 }); this.refresh(t); } const s = this.s(t), key = s.hand; if (!key) return; const c = this.C[key], d = this.defs(s), rest = d.filter(i => 'D' + i.id !== key), half = CARD.h * SMALL / 2, y = s.from.y + dy; let top = FIRST + half, to = 0; rest.forEach((i, n) => { const h = this.way(s, 'D' + i.id); if (y > top + h / 2) to = n + 1; top += h; });
    const lo = FIRST + half - 26, v = y < lo ? lo + (y - lo) * .35 : y > top + 26 ? top + 26 + (y - top - 26) * .35 : y; c.x.set(t, s.from.x + dx); c.y.set(t, v);
    const next = [...rest]; next.splice(to, 0, this.item(s, key.slice(1))); if (next.map(i => i.id).join() !== d.map(i => i.id).join()) { this.put(t, { items: [...next, ...s.items.filter(i => !next.includes(i))] }); this.refresh(t); }
  }
  /* it opens in front of the others, or goes back between them */
  land(t, opens) { const s = this.s(t), c = this.C[s.hand]; if (!c) return; this.put(t, { hand: null }); c.r.go(t, 0, .3); const v = c.top.at(t); if (opens) c.top.set(t, v).ease(t + .14, 0, .26); else c.top.ease(t, 0, .24); this.refresh(t); }

  /* ---- order of the examples: the held row goes with the finger ---- */
  rows(s) { return s.list ? this.exs(s) : []; }
  grab(t, id) { const s = this.s(t), list = this.rows(s), n = list.findIndex(i => i.id === id); if (n < 0) return; this.put(t, { mode: 'edit', kb: 1, lift: id, raised: id, aim: id, page: { ...s.page, [list[n].of]: n }, cur: this.item(s, id).text.length, order: list.map(i => i.id), at: this.Y[id].at(t), draft: '', past: s.past.filter(p => p.id === id) }); this.focus(t); this.refresh(t); }
  carry(t, dy) {
    const s = this.s(t); if (!s.lift) return; const ids = s.order, a = ids.indexOf(s.lift), h = id => this.room(s, this.item(s, id)) + GAP; let to = a, gone = 0, lo = 0, hi = 0;
    if (dy > 0) for (let j = a + 1; j < ids.length && dy > gone + h(ids[j]) / 2; j++) { to = j; gone += h(ids[j]); } else for (let j = a - 1; j >= 0 && -dy > gone + h(ids[j]) / 2; j--) { to = j; gone += h(ids[j]); }
    for (let j = a - 1; j >= 0; j--) lo -= h(ids[j]); for (let j = a + 1; j < ids.length; j++) hi += h(ids[j]); const d = dy < lo ? lo + (dy - lo) * .2 : dy > hi ? hi + (dy - hi) * .2 : dy; this.Y[s.lift].set(t, s.at + d);
    const next = ids.filter(id => id !== s.lift); next.splice(to, 0, s.lift); if (next.join() !== this.rows(s).map(i => i.id).join()) { this.put(t, { items: [...s.items.filter(i => !next.includes(i.id)), ...next.map(id => this.item(s, id))], page: { ...s.page, [s.card.slice(1)]: to } }); this.refresh(t); }
  }
  drop(t) { const s = this.s(t); if (!s.lift) return; this.put(t, { lift: null, keyAt: t + .15 }); this.refresh(t); this.Y[s.lift].go(t, this.plan(t).y[s.lift], .3); }

  /* ---- hold ---- */
  focus(t) { const s = this.s(t), col = this.col(s).map(i => i.id); if (s.what === 'words') col.push(s.group); for (const id in this.A) { const a = this.act(id), hi = +(id === s.aim || id === s.group && s.what === 'words'), own = +col.includes(id); if (a.hi.goal(9e9) !== hi) a.hi.ease(t, hi, .3); if (a.own.goal(9e9) !== own) a.own.ease(t, own, .25); } }
  /* what a hold takes. In the pile: the card, or an empty place. On the open card: the thing under the finger */
  grip(t, x, y) {
    const s = this.s(t), text = (i, key, more) => ({ what: 'text', id: i.id, key, ids: [i.id], ...more }), words = (group, key) => ({ what: 'words', group, key, ids: [group] });
    if (!s.open) { const key = this.cardAt(t, x, y); if (!key) { const l = this.lay(s), at = y + this.F.scroll.at(t); return y > 205 && y < 780 ? { what: 'new', n: this.defs(s).filter(i => l['D' + i.id].y - CARD.h * SMALL / 2 < at).length, x: cl(x, SIDES[0], SIDES[1]), y: y + 90, ids: [] } : null; } if (key === 'D-') return { what: 'void', k: 'vd', key, ids: [] }; if (key[0] === 'D') return text(this.item(s, key.slice(1)), key, { hand: this.defs(s).length > 1 }); if (key === 'O') return this.org(s) ? text(this.org(s), key) : null; return words(key, key); }
    if (x < CARD.x || x > CARD.x + CARD.w || y < CARD.y || y > CARD.y + CARD.h) return null; const key = s.card, n = this.now(s); if (key === 'D-') return { what: 'void', k: 'vd', key, ids: [] };
    if (key[0] === 'D') return n && y > this.mid(s) - 46 ? { ...text(n, key), ids: this.exs(s).map(i => i.id) } : !n && y > FOOT - 90 ? { what: 'void', k: 've', key, ids: [] } : text(this.dn(s), key);
    if (key === 'O') return y > this.groupY(s, 'R') - 44 ? words('R', key) : this.org(s) ? text(this.org(s), key) : null; return words(key, key);
  }
  /* a new word on the open card: a hold there still saves it, as today */
  tileAt(t, x, y) { const s = this.s(t); if (!s.open || s.mode !== 'rest') return null; for (const g of s.card === 'O' ? ['R'] : [s.card]) { if (!s.words[g]) continue; const f = this.flow(s, g), y0 = this.groupY(s, g), w = s.words[g].find(w => { const q = f.pos[w.id]; return x > TX + q.x - 4 && x < TX + q.x + q.w + 4 && y > y0 + q.y - 4 && y < y0 + q.y + TILE + 4; }); if (w) return { g, w }; } return null; }
  keep(t, { g, w }) { const s = this.s(t); this.put(t, { words: { ...s.words, [g]: s.words[g].map(o => o.id === w.id ? { ...o, saved: true } : o) } }); this.refresh(t); }
  down(t, h) { for (const id of h.ids) this.act(id).own.ease(t, 1, .1); if (h.what === 'new') { this.F.sx.set(t, h.x); this.F.sy.set(t, h.y); this.F.seed.ramp(t + .06, 1, HOLD - .06); } else if (!this.s(t).open) this.C[h.key].s.go(t, 1, .14); if (!h.hand) this.F.fog.ramp(t + .08, .18, 1.5); }
  cancel(t) { this.F.fog.ease(t, 0, .2); this.F.seed.ease(t, 0, .16); for (const k in this.C) this.C[k].s.go(t, 0, .2); for (const id in this.A) if (this.A[id].own.goal(9e9)) this.A[id].own.ease(t, 0, .2); }
  /* The card comes to its open place and the cursor is in its text. On the open card nothing moves at all */
  open(t, h, cur) {
    const was = this.s(t), via = was.open ? null : 'pile'; for (const k in this.C) if (this.C[k].s.goal(9e9)) this.C[k].s.go(t, 0, .2); this.F.fog.ease(t, 1, .45); if (h.what === 'new' || h.what === 'void') return this.fresh(t, h, via); if (!was.open) this.lift(t, h.key);
    const s = this.s(t), i = h.id && this.item(s, h.id), e = +(i?.k === 'e'); this.begin(t, { kb: +(h.what === 'text'), what: h.what, group: h.group, def: h.what === 'text' && !e ? h.id : 0, list: e, aim: h.id ?? null, via, page: e ? { ...s.page, [i.of]: this.exs(s).indexOf(i) } : s.page, cur: i ? snap(i.text, cur ?? i.text.length) : 0 });
  }
  begin(t, patch) { const s = this.s(t); this.hush(t); this.put(t, { mode: 'edit', lift: null, home: 0, both: 0, es: 0, orig: Object.fromEntries(s.items.map(i => [i.id, i.text])), w0: s.words, draft: '', wpast: [], hush: 0, keyAt: t, hint: 0, last: null, kept: [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past], ...patch }); { const s = this.s(t); this.put(t, { past: s.kept.filter(p => p.id === s.aim) }); } this.focus(t); this.see(t); this.refresh(t); }
  /* a new text: a new card grows from your finger, or the empty place itself takes the cursor */
  fresh(t, h, via, ai) {
    let s = this.s(t); const k = h.what === 'new' ? 'd' : h.k[1], id = k === 'o' ? 'o' : k + this.n++, a = this.act(id); a.show = new Track(k === 'e' ? 0 : 1); if (k === 'e') a.show.ease(t, 1, .3); a.own.set(t, 1); this.F.seed.goal(9e9) && this.F.seed.set(t, 0);
    if (k === 'o') this.put(t, { items: s.items.map(i => i.id === 'o' ? { ...i, gone: 0, text: '', wrote: undefined } : i) });
    else { const of = k === 'e' ? h.key.slice(1) : id, made = { id, k, text: '', made: 1, of, src: k === 'e' ? this.item(s, of).src : 3 }, d = this.defs(s), next = h.what === 'new' ? d[h.n] : null, at = next ? s.items.indexOf(next) : k === 'd' ? s.items.findLastIndex(i => i.k === 'd') + 1 : s.items.length; const put = () => { this.put(t, { items: [...s.items.slice(0, at), made, ...s.items.slice(at)] });
      if (k === 'd') { const key = 'D' + id, old = h.what === 'void' ? this.C['D-'] : null, c = this.C[key] = this.card(old ? { x: old.x.at(t), y: old.y.at(t), l: old.l.at(t) } : { x: h.x, y: h.y + this.F.scroll.at(t), l: 0 }, 0); c.o.set(t, 1); if (old) old.o.set(t, 0); else { c.g.set(t, .9).go(t + .0005, 1, .3); c.top.set(t, 1).ease(t + .14, 0, .26); } if (s.open) this.put(t, { card: key }); else this.lift(t, key); } else if (!s.open) this.lift(t, h.key); }; this.hop(t, put); }
    s = this.s(t); this.begin(t, { kb: +!ai, home: +!!ai, what: 'text', group: null, def: k === 'e' ? 0 : id, list: +(k === 'e'), aim: id, via, cur: 0 }); if (ai) this.send(t + .0005, ai === 'look' ? 'look' : 'fresh', 'gen', ai === 'look' ? 'Looking it up…' : 'Generating…');
  }
  /* another row: the cursor goes there */
  to(t, id, cur) { const s = this.s(t), i = this.item(s, id), other = id !== s.aim; this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', aim: id, page: i.k === 'e' ? { ...s.page, [i.of]: this.exs(s).indexOf(i) } : s.page, cur, past: other ? (s.kept ?? []).filter(p => p.id === id) : s.past, kept: other ? [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past] : s.kept, keyAt: t }); if (other) this.tidy(t, s.aim); this.focus(t); this.see(t); this.refresh(t); }
  /* an empty new text goes, an emptied old one gets its words back */
  tidy(t, id) { const s = this.s(t), i = this.item(s, id); if (!i || i.gone || i.text.trim()) return; if (s.orig[id]) this.edit(t, id, { text: s.orig[id] }); else this.away(t, id); }
  type(t, c) {
    const s = this.s(t), o = this.want(t), back = c === 'back';
    if (o.words) { if (o.wait) return; if (back && !s.draft) { const w = s.words[s.group].at(-1); if (w?.typed) this.drop_(t, w.id); return; } this.put(t, { kb: 1, draft: back ? s.draft.slice(0, -1) : s.draft.length < 22 ? s.draft + (s.draft ? c : c.toUpperCase()) : s.draft, keyAt: t }); return this.refresh(t); }
    if (o.line) { this.put(t, { draft: back ? s.draft.slice(0, -1) : s.draft.length < 120 ? s.draft + c : s.draft, keyAt: t }); return this.refresh(t); }
    if (o.typing && !back) { this.put(t, { mode: 'line', draft: c, keyAt: t }); return this.refresh(t); } if (!o.ed || !s.kb || s.lift) return; const x = o.it.text, i = s.cur; if (back && !i) return; this.edit(t, s.aim, { text: back ? x.slice(0, i - 1) + x.slice(i) : x.slice(0, i) + (x ? c : c.toUpperCase()) + x.slice(i), wrote: undefined }); this.put(t, { cur: back ? i - 1 : i + c.length, keyAt: t }); this.see(t); this.refresh(t);
  }
  caret(t, i) { this.put(t, { cur: i, keyAt: t }); this.see(t); this.refresh(t); }

  /* ---- words: a typed one takes the place of the field, a tapped one goes ---- */
  field(t) { this.put(t, { kb: 1, keyAt: t }); this.refresh(t); }
  enter(t) { const s = this.s(t), w = s.draft.trim(); if (!w) return this.rest(t); const id = 'w' + this.n++, f = this.flow(s, s.group, 1).pos['f' + s.group], was = this.W['f' + s.group], from = n => { const v = was[n].at(t), k = new Track(v); return Math.abs(v - f[n]) > .5 ? k.go(t, f[n], .24) : k; }; this.W[id] = { x: from('x'), y: from('y'), w: from('w'), o: new Track(1), turn: new Track(0).ease(t, 1, .24), s: new Track(0), g: s.group }; this.W['f' + s.group].o.set(t, 0); this.put(t, { words: { ...s.words, [s.group]: [...s.words[s.group], { id, t: w, typed: 1 }] }, wpast: [...s.wpast, s.words[s.group]], draft: '', keyAt: t }); this.refresh(t); }
  drop_(t, id) { const s = this.s(t), g = s.group; this.put(t, { words: { ...s.words, [g]: s.words[g].filter(w => w.id !== id) }, wpast: [...s.wpast, s.words[g]], keyAt: t }); this.refresh(t); }
  find(t) { const s = this.s(t), g = s.group, l = t + WAIT, have = s.words[g].map(w => w.t), more = FOUND[g].filter(w => !have.includes(w)).slice(0, 2); if (!more.length) return; this.put(t, { mode: 'wait', kb: 0, busy: { key: 'more', a: t }, draft: '' }); this.refresh(t); more.forEach((w, n) => { const u = l + n * .08, s = this.s(u); this.put(u, { mode: 'edit', words: { ...s.words, [g]: [...s.words[g], { id: 'w' + this.n++, t: w }] }, wpast: n ? s.wpast : [...s.wpast, s.words[g]], keyAt: u }); this.refresh(u); }); this.mark(l, 'New words'); this.done = l + .5; }

  /* another example, under the ones that are there */
  add(t) {
    const s = this.s(t), id = 'e' + this.n++, d = this.dn(s), list = this.exs(s), a = this.act(id); a.show = new Track(0).ease(t + .1, 1, .3); a.own.set(t, 1); a.fly.set(t, 1);
    this.put(t, { mode: 'edit', kb: 1, list: 1, items: [...s.items, { id, k: 'e', text: '', made: 1, of: d.id, src: d.src }], aim: id, page: { ...s.page, [d.id]: list.length }, cur: 0, es: 0, kept: [...(s.kept ?? []), ...s.past], past: [], keyAt: t }); this.see(t); this.Y[id] = new Track(this.plan(t).y[id] + 14); this.focus(t); this.refresh(t);
  }
  undo(t) {
    const s = this.s(t); if (s.what === 'words') { const w = s.wpast.at(-1); if (!w) return; this.put(t, { words: { ...s.words, [s.group]: w }, wpast: s.wpast.slice(0, -1), keyAt: t }); return this.refresh(t); }
    const p = s.past.at(-1); if (!p) return; this.edit(t, p.id, { text: p.text, wrote: undefined }); this.act(p.id).think.set(t, 1).ramp(t + .001, 0, .25); this.put(t, { mode: 'edit', kb: 1, home: 0, aim: p.id, cur: p.cur, past: s.past.slice(0, -1), keyAt: t }); this.focus(t); this.see(t); this.refresh(t);
  }

  /* ---- delete: it is gone at once, and the app's message takes it back ---- */
  bin(t) {
    if (this.s(t).mode === 'wait') this.stop(t); const s = this.s(t), i = this.item(s, s.aim), x = short(i.text.trim() || s.orig[i.id] || ''), back = { id: i.id, text: i.text.trim() ? i.text : s.orig[i.id], leaf: this.leaf(s, i.of) }; if (i.k === 'd') { const n = this.place(s, s.card); this.hop(t, () => { this.away(t, i.id); this.put(t, { gone: n }); }); } else this.away(t, i.id); this.close(t); if (i.k === 'd') this.lower(t); if (x) this.say(t, x, back);
  }
  away(t, id) { this.act(id).show.ease(t, 0, .2); this.edit(t, id, { gone: 1 }); const s = this.s(t), i = this.item(s, id); if (i.k === 'e') this.put(t, { page: { ...s.page, [i.of]: cl(this.leaf(s, i.of), 0, Math.max(0, this.exs(s, i.of).length - 1)) } }); }
  say(t, text, back) { this.put(t, { toast: { text, back, t } }); this.F.tk.set(t, this.s(t).kb); this.show(t + .14); this.fade(t + STAYS); }
  show(t) { this.F.toast.ease(t, 1, .18); this.F.ts.go(t, 1, .35); }
  fade(t) { this.F.toast.ease(t, 0, .2); this.F.ts.go(t, 0, .2); }
  hush(t) { const q = this.s(t).toast; if (q && !q.off && t < q.t + STAYS) { this.put(t, { toast: { ...q, off: 1 } }); this.fade(t); } }
  takeBack(t) {
    const s = this.s(t), b = s.toast?.back; if (!b) return; this.fade(t); const off = { ...s.toast, off: 1 }; if (b.g) { const now = s.words[b.g], was = b.was.map(w => now.find(n => n.id === w.id) ?? w); this.put(t, { toast: off, words: { ...s.words, [b.g]: [...was, ...now.filter(w => !was.includes(w))] } }); return this.refresh(t); }
    const f = () => { const i = this.item(s, b.id); this.act(b.id).show.ease(t, 1, .25); this.put(t, { toast: off, gone: null, items: s.items.map(i => i.id === b.id ? { ...i, gone: 0, text: b.text } : i), page: { ...s.page, [i.of]: b.leaf } }); }; this.hop(t, f); this.refresh(t);
  }
  rest(t) { let s = this.s(t); if (s.mode === 'wait') this.stop(t); if (s.lift) this.drop(t); if (s.what === 'words' && s.draft.trim() && s.mode !== 'wait') this.enter(t); else if (s.aim) { const i = this.item(s, s.aim), n = this.place(s, s.card), none = i.made && !i.text.trim() && !s.orig[i.id]; if (none && i.k === 'd') { this.hop(t, () => { this.tidy(t, s.aim); this.put(t, { gone: n }); }); this.close(t); return this.lower(t); } this.tidy(t, s.aim); } this.close(t); }
  close(t, how = { quick: .16 }) {
    const s = this.s(t), g = s.group, gone = s.what === 'words' ? s.w0[g].filter(w => !s.words[g].some(n => n.id === w.id)) : []; this.F.fog.ease(t, 0, .7); for (const id in this.A) if (this.A[id].hi.goal(9e9)) this.act(id).hi.ease(t, 0, .7); this.put(t, { mode: 'rest', kb: 0, what: null, both: s.def, def: 0, list: 0, aim: null, lift: null, last: s.aim, home: 0, es: 0, draft: '', kept: [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past], past: [], hush: 0 }); this.refresh(t, how); if (s.via) this.lower(t); if (gone.length) this.say(t, gone.length > 1 ? gone.length + ' words' : gone[0].t, { g, was: s.w0[g] });
  }

  /* ---- AI ---- */
  ask(t) { this.put(t, { mode: 'ask', kb: 1 }); this.refresh(t); }
  back(t) { this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', keyAt: t }); this.refresh(t); }
  own_(t) { this.put(t, { mode: 'line', kb: 1, draft: '', keyAt: t }); this.refresh(t, { quick: .25 }); }
  /* A text on its card stays where it is and the page closes itself around the new words. In a list the keyboard stays */
  send(t, style, key, busy) {
    const s = this.s(t), aim = s.aim, l = t + WAIT, i = this.item(s, aim), said = i.k === 'o' ? O : SAY[i.src][i.k], home = +(!s.list || !!s.home), from = { mode: 'edit', past: s.past, kb: 1, home: 0 }; this.put(t, { mode: 'wait', kb: home ? 0 : s.kb, home, busy: { key, t: busy, a: t }, from }); if (i.text) this.act(aim).think.ramp(t, 1, .6); this.refresh(t, { fog: 1 });
    const used = s.items.filter(i => !i.gone).map(i => i.text).concat([...this.tried], s.past.map(p => p.text)), text = [...(said[style] ?? []), ...said.other, ...Object.values(said).flat()].find(x => !used.includes(x)) ?? said.other.find(x => x !== i.text) ?? said.other[0]; this.tried.add(text);
    if (i.text) this.act(aim).think.ramp(l, 0, .25); this.edit(l, aim, { text, wrote: l }); const c = l + (text.split(' ').length - 1) * .02 + .9; this.put(l, { mode: 'edit', hush: 1, keyAt: c, draft: '', cur: text.length, past: i.text ? [...s.past, { id: aim, text: i.text, cur: s.cur }] : s.past }); this.mark(l, 'New words'); this.see(l); this.refresh(l, { fog: 1 }); this.done = c; if (home) { this.mark(c, 'The page comes back'); return this.close(c); } this.put(l + .45, { hush: 0, keyAt: c }); this.see(l + .45); this.refresh(l + .45, { back: 1 });
  }
  stop(t) { const s = this.s(t); if (s.what === 'words') { this.put(t, { mode: 'edit', keyAt: t }); return this.refresh(t); } this.act(s.aim).think.ramp(t, 0, .25); this.put(t, { ...s.from, draft: '', hush: 0, keyAt: t }); this.refresh(t); }

  /* ---- what can be touched now ---- */
  spots(t) {
    const p = this.plan(t), o = p.o, s = o.s, out = [], add = (n, x, y, w, h, id) => out.push({ n, x, y, w, h, id }), low = q => q.on && !s.kb ? LOW : 0; if (s.toast && this.F.toast.at(t) > .5 && this.F.toast.goal(t)) add('toast', 103.5, 322, 168, 168);
    if (!o.on) { if (s.deck) { add('deck', DECK.x, DECK.y, DECK.w, DECK.h); return out; } add('x', 20, 52, 44, 44); add('pen', 311, 52, 44, 44); if (s.open) { this.voids(s).forEach(v => out.push(v)); if (this.can(s, -1)) add('prev', 0, CARD.y, 24, CARD.h); if (this.can(s, 1)) add('next', 351, CARD.y, 24, CARD.h); } return out; }
    const l = p.seats.rw; if (o.typing && s.draft.trim()) add('send', l.x + l.w - 52, l.y + low(l) + l.h - 48, 52, 48); for (const id of Object.keys(p.seats).reverse()) { const q = p.seats[id]; if (q.busy) continue; const pad = Math.max(0, (44 - q.h) / 2); add(q.kind === 'line' ? 'line' : id, q.x, q.y + low(q) - pad, q.w, q.h + 2 * pad); }
    if (o.words && !o.wait) { const y = p.y[s.group]; for (const w of s.words[s.group]) { const q = o.flow.pos[w.id]; add('word', TX + q.x - 4, y + q.y - 4, q.w + 8, TILE + 8, w.id); } const q = o.flow.pos['f' + s.group]; add('field', TX + q.x - 4, y + q.y - 4, q.w + 8, TILE + 8); }
    if (!o.wait) this.col(s).forEach(i => { const y = p.y[i.id], h = this.room(s, i); if (y > ROW || y + h < TY) return; if (o.ed && this.rows(s).length > 1 && this.rows(s).includes(i)) add('grip', 6, y - 10, 38, h + 20, i.id); add('text', 28, y - 10, 320, h + 20, i.id); }); if (s.kb) { add('return', 282, KT + 212, 88, 46); add('kb', 0, KT, 375, 335); } return out;
  }
  hit(t, x, y) { return this.spots(t).find(s => x >= s.x && x <= s.x + s.w && y >= s.y && y <= s.y + s.h); }
  near(t, i, x, y) { return near(i.k, i.text, x - TX, y - this.Y[i.id].goal(t)); }
  touch(t, sp, x, y) {
    const o = this.want(t), s = o.s, n = sp.n; if (n === 'toast') return this.takeBack(t); if (n === 'deck') return this.enter_(t); if (n === 'x') return s.open ? this.lower(t) : this.leave(t); if (n === 'prev') return this.pass(t, -1); if (n === 'next') return this.pass(t, 1); if (n === 'pen') return this.mark(t, 'Today’s edit page opens (not drawn)');
    if (n === 'vadd' || n === 'vgen' || n === 'vlook') { this.F.fog.ease(t, 1, .45); return this.fresh(t, { what: 'void', k: sp.k, key: s.card }, null, n === 'vadd' ? 0 : n.slice(1)); }
    if (o.words) { if (n === 'ok') return this.rest(t); if (n === 'return') return this.enter(t); if (n === 'word') return this.drop_(t, sp.id); if (n === 'field') return this.field(t); if (n === 'more') return this.find(t); if (n === 'undo') return this.undo(t); return; }
    if (n === 'send' || n === 'return' && o.typing) return s.draft.trim() ? this.send(t, 'other', 'rw', 'Writing your change…') : 0; if (n === 'return' || n === 'ok') return this.rest(t); if (n === 'bin') return this.bin(t); if (n === 'undo') return this.undo(t); if (n === 'ex') return this.add(t); if (n === 'rw') return this.ask(t); if (n === 'gen') return this.send(t, 'fresh', 'gen', 'Generating…'); if (n === 'look') return this.send(t, 'look', 'look', 'Looking it up…'); if (n === 'line') return o.ask ? this.own_(t) : 0;
    if (isName(n)) { const q = NAMES[o.k].find(q => q[0] === n); return this.send(t, q[3], n, q[2]); }
    if (n === 'text' || n === 'grip') { const i = this.item(s, sp.id); this.to(t, i.id, snap(i.text, this.near(t, i, x, y))); }
  }
  aside(t) { const s = this.s(t); if (s.mode === 'rest') return this.lower(t); if (s.mode === 'wait') this.stop(t); else if (s.mode === 'line' || s.mode === 'ask') this.back(t); else if (s.what === 'words' && s.kb) { this.put(t, { kb: 0 }); this.refresh(t); } }
  push(t, n, on, id) { const k = n === 'send' ? this.F.push : n === 'pen' ? this.F.pen : n === 'word' ? this.W[id]?.s : n === 'field' ? this.W['f' + this.s(t).group]?.s : this.K[n === 'line' ? 'rw' : n]?.s; if (k && k.goal(9e9) !== on) k.go(t, on, on ? .12 : .2); }

  /* ---- the played scenes ---- */
  finger(t, x, y) { const F = this.F; F.fx.set(t - .16, x); F.fy.set(t - .16, y); F.fo.ramp(t - .16, 1, .12); }
  press(t, n, say, k) { const sp = this.spots(t).find(s => s.n === n && (k === undefined || s.id === k)); if (!sp) throw Error(`${this.run}: no ${n} at ${t.toFixed(2)}`); const x = Math.min(sp.x + sp.w * (n === 'text' ? .6 : .5), 330), y = sp.y + sp.h * (n === 'text' ? .35 : n === 'toast' ? .84 : .5); this.finger(t, x, y); this.F.fo.ramp(t + .05, 0, .16); this.mark(t, say); this.push(t - .12, n, 1, sp.id); this.push(t, n, 0, sp.id); this.touch(t, sp, x, y); }
  /* a finger on a place of a card, in points of the open card */
  spot(t, key, x, y) { return this.on(this.pose(key, t), x, y); }
  nth(t, n) { return this.cards(this.s(t))[n]; }
  tapCard(t, key) { const p = this.spot(t, key, 150, 60); this.finger(t, p.x, p.y); this.F.fo.ramp(t + .05, 0, .16); this.C[key].s.go(t - .1, 1, .12); this.C[key].s.go(t, 0, .2); this.mark(t, 'Tap the card'); this.lift(t, key); }
  /* hold and let go. A card that can move lifts first, and opens when you let go */
  hold(t, key, x, y, cur) { const p = this.spot(t, key, x, y), h = this.grip(t, p.x, p.y); if (!h) throw Error(this.run + ': nothing to hold'); this.finger(t, p.x, p.y); this.mark(t, 'Hold'); this.down(t, h); let u = t + HOLD; if (h.hand) { this.raise(u, key); u += .25; this.mark(u, 'Let go'); this.land(u, 1); } this.open(u, h, cur); this.F.fo.ramp(u + (h.hand ? .02 : .2), 0, .16); return u; }
  holdAt(t, x, y) { const h = this.grip(t, x, y); this.finger(t, x, y); this.mark(t, 'Hold an empty place'); this.down(t, h); this.open(t + HOLD, h); this.F.fo.ramp(t + HOLD + .2, 0, .16); return t + HOLD; }
  haulTo(t, key, y, r) { const p = this.spot(t, key, 150, 62), a = this.C[key].y.at(t), h = this.grip(t, p.x, p.y); this.finger(t, p.x, p.y); this.mark(t, 'Hold'); this.down(t, h); const u0 = t + HOLD; this.raise(u0, key); this.mark(u0 + .25, 'Drag'); for (let u = 0; u <= r + 1e-6; u += 1 / 60) { const v = INOUT(u / r); this.F.fx.set(u0 + .25 + u, p.x + 14 * Math.sin(v * Math.PI)); this.F.fy.set(u0 + .25 + u, p.y + (y - a) * v); this.haul(u0 + .25 + u, 14 * Math.sin(v * Math.PI), (y - a) * v); } const e = u0 + .25 + r + .35; this.mark(e, 'Let go'); this.F.fo.ramp(e, 0, .16); this.land(e); return e; }
  swipe(t, to) { const s = this.s(t), a = this.leaf(s), y = 652, r = .22, d = 84 * (to - a), px = this.C[s.card].px; this.finger(t, 200, y); this.F.fy.ramp(t, y - d, r); this.mark(t, 'Swipe up'); for (let u = 0; u <= r + 1e-6; u += 1 / 60) px.set(t + u, a + d * u / r / STEP); this.F.fo.ramp(t + r, 0, .16); this.turn(t + r + .01, to); }
  sweep(t, dir, say) { const a = this.F.at.at(t), r = .2, d = 150; this.finger(t, 190 + 70 * dir, 262); this.F.fx.ramp(t, 190 - 80 * dir, r); this.mark(t, say); for (let u = 0; u <= r + 1e-6; u += 1 / 60) this.F.at.set(t + u, a + dir * d * u / r / STEPX); this.F.fo.ramp(t + r, 0, .16); this.pass(t + r + .01, dir); return t + r; }
  write(t, x) { [...x].forEach((c, n) => this.type(t + n * .09, c)); return t + x.length * .09; }
  wipe(t, n) { for (let i = 0; i < n; i++) this.type(t + i * .05, 'back'); return t + n * .05; }
  shot(t, say) { this.shots.push([t, say]); }
  scene() {
    const R = this.run, id = (t, g, w) => this.s(t).words[g].find(o => o.t === w).id, D = n => this.nth(0, n); let t;
    if (R === 'edit') {
      this.shot(0, 'The pile'); t = this.hold(1, D(1), 150, 95, 16); this.shot(1.5, 'Hold a card: it lifts'); this.shot(t + .12, 'Let go: the card opens'); this.shot(t + 1.2, 'The cursor is in its text'); this.press(t + 1.5, 'rw', 'Tap Rewrite'); this.shot(t + 2.7, 'The names lie on the text'); this.press(t + 3, 'longer', 'Tap a name'); const l = t + 3 + WAIT; this.shot(l + .16, 'The new words fade in, same place'); this.shot(this.done + .1, 'Then it goes back'); this.shot(this.done + 1.2, 'The pile'); this.done += .2;
    }
    if (R === 'move') {
      const y = this.lay(this.s(0))[D(0)].y; this.shot(0, 'The pile'); t = this.haulTo(1, D(1), y - 8, .8); this.shot(1.56, 'Hold: it lifts'); this.shot(1.95, 'Drag: card 1 says what first means'); this.shot(t - .1, 'Now this one says it'); this.shot(t + .25, 'Let go'); this.shot(t + 1.9, 'It is card 1'); this.press(t + 2.2, 'x', 'Close the page'); this.shot(t + 2.34, 'It becomes the deck card'); this.shot(t + 3.4, 'The deck'); this.done = t + 2.6;
    }
    if (R === 'new') {
      this.shot(0, 'The pile'); t = this.holdAt(1, 322, 300); this.shot(1.28, 'Hold beside the cards'); this.shot(t + .1, 'A card grows from there'); this.shot(t + 1.2, 'Write, or Generate'); const e = this.write(t + 1.5, 'full of warmth'); this.shot(e + .3, 'Write your own'); this.press(e + .7, 'ok', 'Done'); this.shot(e + .84, 'It goes into the pile'); this.shot(e + 1.9, 'Where you held'); this.done = e + .9;
    }
    if (R === 'del') {
      this.shot(0, 'The pile'); t = this.hold(.8, D(1), 150, 95); this.shot(t + .9, 'Hold, let go'); this.press(t + 1.2, 'bin', 'Tap the bin'); this.shot(t + 1.3, 'It is gone at once'); this.shot(t + 2.1, 'The message from the app'); this.press(t + 2.7, 'toast', 'Tap Undo'); this.shot(t + 2.82, 'Undo'); this.shot(t + 3.9, 'It is back in its place'); this.done = t + 2.9;
    }
    if (R === 'words') {
      this.shot(0, 'The pile'); t = this.hold(1, 'S', 150, 44); this.shot(t + .16, 'Hold Synonyms'); this.shot(t + .9, 'Each word gets a cross'); this.press(t + 1.3, 'word', 'Tap a word', id(t, 'S', 'Rosy')); this.shot(t + 2, 'Tap one: it is gone'); this.press(t + 2.4, 'field', 'Tap the empty one'); const e = this.write(t + 3, 'upbeat'); this.shot(e + .2, 'Add one: now the keyboard comes'); this.press(e + .6, 'ok', 'Done'); this.shot(e + 1.3, 'Undo for the removed one'); this.shot(e + 5.4, 'The pile'); this.done = e + 4;
    }
    if (R === 'next') {
      this.shot(0, 'The pile'); t = this.hold(1, D(0), 150, 95); this.shot(t + 1.15, 'Hold card 1'); let e = this.wipe(t + 1.2, 4); e = this.write(e + .2, 'dark.'); this.shot(e + .2, 'Change it'); let u = this.sweep(e + .7, 1, 'Swipe to the next card'); this.shot(e + .84, 'Swipe'); this.shot(u + .8, 'Card 2, with the cursor'); u = this.sweep(u + 1.3, 1, 'Swipe again'); u = this.sweep(u + 1.1, 1, 'Swipe again'); this.shot(u + .8, 'The words too'); this.press(u + 1.3, 'ok', 'Done'); this.shot(u + 2.3, 'One Done for all'); this.done = u + 1.6;
    }
    if (R === 'origin') {
      const far = this.reach(this.s(.6)); this.shot(0, 'The pile'); this.finger(.7, 300, 640); this.F.fy.ramp(.7, 300, .3); this.mark(.7, 'Scroll'); for (let u = 0; u <= .3; u += 1 / 60) this.roll(.7 + u, 340 * u / .3); this.roll(1.01, far, 1); this.F.fo.ramp(1, 0, .16); t = this.hold(2, 'O', 120, 90, 21); this.shot(1.9, 'The last card'); this.shot(t + .9, 'Hold it'); this.press(t + 1.3, 'look', 'Look up again'); this.shot(t + 2, 'The old one stays until then'); const l = t + 1.3 + WAIT; this.shot(l + .16, 'The new one fades in'); this.shot(this.done + 1.2, 'The pile'); this.done += .2;
    }
    if (R === 'empty') {
      this.shot(0, 'One definition'); t = this.hold(.8, D(0), 150, 95); this.press(t + 1, 'bin', 'Tap the bin'); this.shot(t + 1.8, 'The last one can go too'); this.hush(t + 2.4); const c = t + 3; this.tapCard(c, 'D-'); this.shot(c + 1, 'The card says what it says today'); this.press(c + 1.4, 'vadd', 'Tap add'); this.shot(c + 2.3, 'The cursor is there, no edit page'); const e = this.write(c + 2.5, 'cheerful'); this.shot(e + .2, 'Write it'); this.press(e + .5, 'ok', 'Done'); this.shot(e + 1.6, 'The card has a text again'); this.done = e + .8;
    }
    if (R === 'ex') {
      this.shot(0, 'The pile'); this.tapCard(.8, D(0)); this.shot(1.7, 'The open card'); this.swipe(2, 1); this.shot(2.8, 'Swipe up for the next example'); this.hold(3.2, D(0), 90, 420, 18); this.shot(4.4, 'Hold it: all examples'); this.press(4.8, 'ok', 'Done'); this.hold(6, D(0), 100, 90, 10); this.shot(7.1, 'Hold the definition: only this one'); this.press(7.5, 'ok', 'Done'); this.shot(8.8, 'The open card'); this.done = 7.9;
    }
    if (R === 'lang') {
      this.shot(0, 'A Spanish word'); t = this.hold(1, D(0), 60, 90); this.shot(t + .9, 'Hold the translation'); const e = this.write(this.wipe(t + 1.2, 6) + .1, 'light wind'); this.shot(e + .2, 'Write in it. No Rewrite here'); this.press(e + .6, 'ok', 'Done'); this.shot(e + 1.7, 'The pile'); const h = this.holdAt(e + 2.2, 322, 330); this.shot(h + .9, 'A second translation'); const f = this.write(h + 1.1, 'sea air'); this.press(f + .5, 'ok', 'Done'); this.shot(f + 1.6, 'Two translations'); this.done = f + .8;
    }
    if (R === 'hint') { this.put(0, { hint: 1 }); this.shot(0, 'The first word page'); this.tapCard(1, D(0)); this.shot(1.25, 'Tap a card'); this.shot(2.8, 'One line under it says how'); this.hold(3.4, D(0), 120, 90, 10); this.shot(4.5, 'It goes with your first hold'); this.press(5, 'ok', 'Done'); this.shot(6.4, 'It does not come back'); this.done = 5.4; }
    this.end = this.done + 1.9; return this;
  }
}
