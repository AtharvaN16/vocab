/* ---- sizes, from the pile and the open card of the word page (PilePlan, PilePose, CardPose, PileExamples) ---- */
const CARD = { x: 24, y: 240, w: 327, h: 471 }, SMALL = 244 / 327, TX = 48, DEF = 312, ORG = 311, FOOT = 680, KT = 477, ROW = 417, LOW = 305, TY = 108, SURE = 84, LEAD = 24;
const MID = { x: 187.5, y: 475.5 }, FIRST = 223, LEAST = 104, LEANS = [-3, 2.5, -2.5, 3, -3.5, 2.5, -2.5], HEADS = 73, SIDES = [146, 229];
const STEP = 110, AWAY = 56, DOTX = 321, MOST = 4, GAP = 24, GRIP = 28, SPACE = 24;
const WIN = ROW - 12 - TY, HOLD = .35, FOG = .7, BLUR = 8, WAIT = 1.2, GAPS = [0, .05, .09, .12], PITCH = 38;
const TILE = 40, BETWEEN = 8, WIDE = 279, PLUS = 31, PADX = 12, RFOOT = 435.5;
/* the deck card, and the opening of the page (PageOpening, OpeningCurve) */
const DECK = { x: 24, y: 174, w: 327, h: 457.8, cx: 187.5, cy: 402.9 }, ABOVE = 32, smooth = (v, a, b) => sm(cl((v - a) / (b - a))), leaves = o => 1 - smooth(o, 0, .42), arrives = o => smooth(o, .42, .92);
const dotsH = n => n * 16 - 10, rowsH = n => n * (TILE + BETWEEN) - BETWEEN, turned = (x, y, l) => { const a = l * Math.PI / 180; return [x * Math.cos(a) - y * Math.sin(a), x * Math.sin(a) + y * Math.cos(a)]; };

/* ---- one page over time ---- */
class Sim {
  constructor(run = 'card') {
    const T = x => new Track(x), F = this.F = { fx: T(200), fy: T(300), top: T(200), low: T(790), px: T(0), n: T(0), deck: T(+(run === 'card')), tagy: T(200) }; 'tag lit fo fog kb on go sure push dip quiet list out front hide up scroll lift pull hint'.split(' ').forEach(n => F[n] = T(0));
    this.run = run; this.n = 0; this.A = {}; this.P = {}; this.Y = {}; this.K = {}; this.C = {}; this.W = {}; this.tried = new Set(); this.marks = [[0, run === 'card' ? 'Deck' : 'Word page']]; this.shots = [];
    const items = []; DEFS.forEach((list, src) => { let of; list.forEach((text, i) => { const id = (i ? 'e' : 'd') + this.n++; if (!i) of = id; items.push({ id, k: i ? 'e' : 'd', text, of, src }); }); }); items.push({ id: 'o', k: 'o', text: ORIGIN });
    const words = {}; for (const g in WORDS) words[g] = WORDS[g].map(w => ({ id: 'w' + this.n++, t: w.replace('*', ''), saved: w[0] === '*' }));
    const s = { deck: +(run === 'card'), face: 'D0', mode: 'rest', what: null, kb: 0, card: null, open: 0, def: 0, list: 0, aim: null, lift: null, sure: false, orig: {}, items, words, ex: 0, es: 0, cur: 0, draft: '', past: [], keyAt: 0 }; this.log = [{ t: -1, s }]; this.refresh(-1);
  }
  act(id) { return this.A[id] ??= { own: new Track(0), hi: new Track(0), show: new Track(1), think: new Track(0), fly: new Track(0), slot: new Track(0) }; }
  s(t) { let s = this.log[0].s; for (const l of this.log) { if (l.t > t) break; s = l.s; } return s; }
  put(t, patch) { const s = { ...this.s(t), ...patch }; this.log = this.log.filter(l => l.t < t); this.log.push({ t, s }); return s; }
  edit(t, id, patch) { this.put(t, { items: this.s(t).items.map(i => i.id === id ? { ...i, ...patch } : i) }); }
  cut(t) { [this.F, this.Y, this.P, ...Object.values(this.A), ...Object.values(this.C), ...Object.values(this.W)].forEach(o => { for (const k in o) o[k].cut?.(t); }); for (const id in this.K) { const k = this.K[id]; 'x y w h o b a l s'.split(' ').forEach(n => k[n].cut(t)); k.qs = k.qs.filter(q => q.t <= t); } this.log = this.log.filter(l => l.t <= t); this.marks = this.marks.filter(m => m[0] <= t); this.F.fo.set(t, 0); if (this.s(t).hush) this.put(t, { hush: 0 }); }
  mark(t, name) { this.marks.push([t, name]); }
  item(s, id) { return s.items.find(i => i.id === id); }
  defs(s) { return s.items.filter(i => i.k === 'd' && !i.gone); }
  org(s) { return s.items.find(i => i.k === 'o' && !i.gone); }
  dn(s) { return s.card?.[0] === 'D' ? this.defs(s)[+s.card.slice(1)] : null; }
  /* a deleted definition keeps its examples until its card is closed */
  own(s) { return s.pin ?? this.dn(s)?.id; }
  exs(s) { const d = this.own(s); return d ? s.items.filter(i => i.k === 'e' && !i.gone && i.of === d) : []; }
  now(s) { return this.exs(s)[s.ex]; }
  /* the list of definitions keeps the size of the pile, so no text grows or shrinks on its way */
  size(s, i) { return i.k === 'd' && s.what === 'defs' ? SMALL : 1; }
  room(s, i) { return i.k === 'e' && i.made ? Math.max(44, tall('e', i.text || 'x')) : tall(i.k, i.text || 'x') * this.size(s, i); }

  /* ---- the pile ---- */
  cards(s) { return [...this.defs(s).map((_, n) => 'D' + n), 'S', 'A', 'O']; }
  lay(s) { let y = FIRST; const out = {}; this.cards(s).forEach((key, n) => { out[key] = { x: SIDES[n % 2], y: y + CARD.h * SMALL / 2, l: LEANS[n % 7], n }; const h = key[0] === 'D' ? tall('d', this.defs(s)[n].text || 'x') - 4 : key === 'O' ? 0 : rowsH(this.flow(s, key).rows || 2); y += Math.max(LEAST, (HEADS + h) * SMALL + 22); }); return out; }
  reach(s) { const l = this.lay(s); return Math.max(0, l.O.y + CARD.h * SMALL / 2 - 768); }
  /* where a card stands: in the pile, open, or out of the way of the open one */
  pose(key, t, at = k => k.at(t)) {
    const c = this.C[key], s = this.s(t), p = at(this.F.lift), y = at(c.y) - this.F.scroll.at(t), P = { x: at(c.x), y, k: SMALL * (1 - .02 * c.s.at(t)), l: at(c.l), o: cl(c.o.at(t)), b: 0 }, D = cl(at(this.F.deck));
    if (D > .0005) { const back = arrives(1 - D), keys = this.cards(s), i = keys.indexOf(key) - keys.indexOf(s.face); if (key === s.face) return { ...P, x: mix(P.x, DECK.cx, D), y: mix(P.y, DECK.cy, D), k: mix(P.k, 1 - .02 * c.s.at(t), D), l: P.l * (1 - D), tx: back, deck: D }; return { ...P, y: P.y + Math.min(108, 24 + 28 * Math.abs(i)) * (1 - back), n: 1 }; }
    if (!s.card || p < .0005) return P;
    if (key === s.card) return { ...P, x: mix(P.x, MID.x, p), y: mix(y, MID.y, p) + this.F.pull.at(t), k: mix(P.k, 1, p), l: P.l * (1 - p), open: p };
    const keys = this.cards(s), here = keys.indexOf(s.card), up = keys.indexOf(key) < (here < 0 ? +s.card.slice(1) : here) ? -1 : 1; return { ...P, y: y + up * 460 * p, l: P.l * (1 + .6 * p), o: P.o * (1 - win(p, .2, .8)), b: 7 * cl(p) };
  }
  on(P, x, y) { const [a, b] = turned((x - CARD.w / 2) * P.k, (y - CARD.h / 2) * P.k, P.l); return { x: P.x + a, y: P.y + b, k: P.k, l: P.l, o: P.o * (P.tx ?? 1), n: P.n ?? 0, b: P.b + (P.tx > 0 && P.tx < .99 ? 3 * (1 - P.tx) : 0) }; }
  /* the deck shows the first definition */
  lead(s) { return this.defs(s)[0]; }
  leave(t) { const s = this.s(t), at = this.F.scroll.at(t), l = this.lay(s), face = this.cards(s).find(k => l[k].y - at > 250) ?? 'O'; this.put(t, { deck: 1, face: this.F.deck.at(t) > .02 ? s.face : face, hint: 0 }); this.F.deck.go(t, 1, .32); this.refresh(t); }
  enter_(t) { const far = this.F.deck.at(t) > .999; if (far) this.F.scroll.set(t, 0); this.put(t, { deck: 0, ...(far ? { face: 'D0' } : {}) }); this.F.deck.go(t, 0, .34); this.refresh(t); }
  cardAt(t, x, y) { const s = this.s(t); return this.cards(s).reverse().find(key => { const P = this.pose(key, t), [a, b] = turned(x - P.x, y - P.y, -P.l); return P.o > .5 && Math.abs(a) < CARD.w * P.k / 2 && Math.abs(b) < CARD.h * P.k / 2; }); }
  /* the place of a text on its own card */
  home(i, t, at = k => k.at(t)) {
    const s = this.s(t); if (i.k === 'o') return this.on(this.pose('O', t, at), 24, ORG - CARD.y); if (i.k === 'e') return this.on(this.pose(s.card, t, at), 24, this.mid(s) - tall('e', i.text || 'x') / 2 - CARD.y);
    const v = at(this.act(i.id).slot), last = this.defs(s).length - 1, a = cl(Math.floor(v), 0, 9), b = Math.ceil(v), f = v - a, p = n => this.C['D' + n] ? this.on(this.pose('D' + n, t, at), 24, DEF - CARD.y) : null, A = p(a), B = p(b) ?? A; if (!A || !f) return A ?? p(0); return Object.fromEntries(Object.keys(A).map(k => [k, mix(A[k], B[k], f)]));
  }
  mid(s) { const e = this.exs(s); return FOOT - Math.max(dotsH(e.length), 0, ...e.map(i => this.room(s, i))) / 2; }

  /* ---- words in tiles ---- */
  flow(s, g, edit) { const pos = {}; let x = 0, y = 0, rows = 0; const add = (id, w) => { if (x && x + w > WIDE) { x = 0; y += TILE + BETWEEN; } if (!x) rows++; pos[id] = { x, y, w }; x += w + BETWEEN; }; for (const w of s.words[g]) add(w.id, wide('tl', w.t) + PADX + (edit || !w.saved ? PLUS : PADX)); if (edit) add('f' + g, wide('tl', s.draft || FIELD[g]) + PADX + PLUS); return { pos, rows }; }

  /* ---- what stands on the page while you write, from the top ---- */
  col(s) { return s.what === 'defs' ? this.defs(s) : s.what === 'origin' ? [this.org(s)].filter(Boolean) : s.what === 'words' ? [] : [...(s.def ? [this.dn(s)] : []), ...(s.list ? this.exs(s) : [])].filter(Boolean); }
  above(s) { return s.what === 'defs' && this.defs(s).length > 1 ? ABOVE : 0; }
  want(t) {
    const s = this.s(t), m = s.mode, it = s.aim ? this.item(s, s.aim) : null, on = m !== 'rest', line = m === 'line', words = on && s.what === 'words';
    return { s, m, it, on, line, words, ed: m === 'edit' && !words, ask: m === 'ask', wait: m === 'wait', k: it?.k, empty: on && !!it && !it.text && m !== 'wait', typing: line || m === 'ask', H: line ? lineH(s.draft, 222) : 48, more: on && !!it?.text.trim() && (s.what === 'defs' ? this.defs(s).length < 6 : s.what === 'text' && this.exs(s).length < MOST), alone: on && it?.k === 'd' && this.defs(s).length < 2 };
  }
  plan(t) {
    const o = this.want(t), s = o.s, seats = {}, y = {}, put = (id, q) => seats[id] = { id, ...q }; let top = 200, low = 790;
    if (o.on) {
      const row = { y: ROW, h: 48, on: 1 }, line = { ...row, x: 24, w: 327, y: ROW - (o.H - 48), h: o.H, kind: 'line' }; if (!s.home || !s.hush) put('ok', { x: 311, y: 52, w: 44, h: 44 });
      if (o.words) { o.flow = this.flow(s, s.group, 1); y[s.group] = ROW - SPACE - rowsH(o.flow.rows); top = 104; low = ROW - 12; const back = (s.wpast ?? []).length, w = 327 - (back ? 56 : 0); put('more', { ...row, x: 24, w, t: 'Generate more', spark: 1, busy: o.wait ? 'Finding more words…' : undefined }); if (back) put('undo', { ...row, x: 303, w: 48, ic: 'undo', t: '' }); return { o, y, seats, top, low }; }
      const col = this.col(s), hs = col.map(i => this.room(s, i)), all = hs.reduce((a, h) => a + h + GAP, -GAP), alone = col.length === 1 && s.open, at = alone ? { d: DEF, o: ORG }[col[0].k] : 0;
      const sky = this.above(s); { let v = all + sky > WIN ? TY + sky - s.es : at ? Math.max(TY, Math.min(at, ROW - 10 - all)) : s.def ? Math.max(TY, Math.min(DEF, ROW - SPACE - all)) : ROW - SPACE - all; col.forEach((i, n) => { y[i.id] = v; v += hs[n] + GAP; }); if (sky && col.length) o.tag = y[col[0].id] - 32; top = 104; low = ROW - 12 - (o.H - 48); }
      const h = o.it ? this.room(s, o.it) : 0; o.max = Math.max(0, all + sky - WIN); o.from = s.home ? { d: DEF, o: ORG }[o.k] : y[s.aim]; o.mid = o.from + h / 2;
      if ((!s.home || !s.hush) && !o.alone) put('bin', { x: 20, y: 52, w: s.sure ? SURE : 44, h: 44 });
      if (o.wait) { const b = s.busy, was = this.K[b.key]?.qs.filter(q => q.t < t).at(-1)?.q ?? {}, q = { ...(b.key === 'rw' ? line : isName(b.key) ? this.names(o).find(q => q.id === b.key) : was), busy: b.t }; if (q.bare) { q.w = wide('m17', b.t) + LEAD + 14; q.y = h < PITCH * 2 ? o.mid - PITCH / 2 : cl(q.y, o.from, o.from + h - PITCH); } put(b.key, q); }
      else if (o.line) put('rw', line);
      else if (!s.hush) { if (o.empty) put('gen', { ...row, x: 24, w: 327, t: 'Generate', spark: 1 }); else if (o.ask) { put('rw', line); this.names(o).forEach(q => put(q.id, q)); } else this.pills(o).forEach(q => put(q.id, { ...row, ...q })); }
    }
    return { o, y, seats, top, low };
  }
  /* The four names lie on the sentence, around its middle, and stay between the round keys and the box. The one you tap ends on the text itself */
  names(o) { const y = cl(o.mid - 2 * PITCH, TY, o.s.home ? 999 : ROW - 8 - 4 * PITCH); return NAMES[o.k].map(([id, t], n) => ({ id, n, x: TX, y: y + n * PITCH, w: wide('m17', t) + LEAD + 14, h: PITCH, cls: 'm17', bare: 1, left: 1, pad: 0, ic: 'turn', t })); }
  pills(o) { const back = o.s.past.length > 0, w = 327 - (back ? 56 : 0), half = (w - 8) / 2, out = []; if (o.more) out.push({ id: 'ex', x: 24, w: half, ic: 'plus', t: o.k === 'd' && o.s.what === 'text' ? 'Example' : 'Another' }); out.push({ id: 'rw', x: o.more ? 32 + half : 24, w: o.more ? half : w, ic: 'rewrite', t: 'Rewrite' }); if (back) out.push({ id: 'undo', x: 303, w: 48, ic: 'undo', t: '' }); return out; }

  /* bring every moving value to what the state asks for */
  refresh(t, how = {}) {
    const F = this.F, p = this.plan(t), o = p.o, s = o.s, was = F.on.goal(9e9), to = (k, x, up, dn = up, late = 0) => { x = +!!x; if (k.goal(9e9) !== x) k.ease(x ? t + late : t, x, x ? up : dn); }, sp = (k, x, r = .42) => { if (Math.abs(k.goal(9e9) - x) > .01) k.go(t, x, r); }, col = this.col(s), alone = s.what === 'text' && s.list && !s.def;
    to(F.on, o.on, .22, .16, .1); to(F.sure, s.sure, .16); to(F.go, o.typing && !!s.draft.trim(), .18); to(F.dip, o.ask || o.wait && isName(s.busy.key), .2, .2); to(F.quiet, o.typing || o.wait && !!o.it?.text, .25, .5); to(F.front, o.on && (s.what !== 'text' || alone), .14, .5, 0); to(F.hide, o.on && alone, .14, .5, 0); to(F.out, o.on && s.list, .26, .12, .1); to(F.up, s.lift, .2); sp(F.list, +(o.on && !!s.list)); sp(F.kb, s.kb); sp(F.top, p.top); sp(F.low, p.low); to(F.hint, s.hint && s.open && !o.on, .5, .16, .7);
    for (const id of new Set([...Object.keys(this.K), ...Object.keys(p.seats)])) {
      const q = p.seats[id], k = this.K[id] ??= { qs: [], x: new Track(0), y: new Track(0), w: new Track(44), h: new Track(44), o: new Track(0), b: new Track(2), a: new Track(0), l: new Track(0), s: new Track(0) }, lit = k.o.goal(9e9) > 0, now = k.o.at(t), here = lit || now > .02, haze = v => now > .98 ? k.b.set(t, v) : k.b.goal(9e9) !== v && k.b.ease(t, v, .2);
      if (!q) { if (!lit) continue; if (isName(id)) { if (s.home && s.mode === 'wait') { const to = this.names(o).find(q => q.id === id); if (to) sp(k.y, to.y); } haze(8); k.o.ease(t, 0, s.mode === 'wait' ? .3 : .18); } else { haze(how.fog ? 8 : 2); k.o.ease(t, 0, how.fog ? .45 : how.quick ?? .22); } continue; }
      const box = +(q.kind === 'line'), turn = k.l.goal(9e9) !== box; k.qs = k.qs.filter(e => e.t < t); k.qs.push({ t, q });
      if (here) { for (const n of 'xywh') if (Math.abs(k[n].goal(9e9) - q[n]) > .01) n === 'y' && isName(id) ? k.y.go(t, q.y, .42) : q.busy ? k[n].out(t, q[n], .3) : k[n].go(t, q[n], turn ? .42 : .34); if (!lit) { k.o.ease(t, 1, .22); haze(2); } if (turn) k.l.ease(t + (box ? .04 : 0), box, .26); }
      else { for (const n of 'xywh') k[n].set(t, q[n]); k.a.set(t, 0); k.l.set(t, box); k.b.set(t, 2); if (q.n !== undefined) k.o.ease(t + .18 + GAPS[q.n], 1, .5); else k.o.ease(t + (was ? how.back ? 0 : .1 : .12), 1, was ? how.back ? .45 : .35 : .22); }
      if (k.a.goal(9e9) !== +!!q.busy) k.a.out(t, +!!q.busy, .3);
    }
    /* cards: they make room for a new one and close up after a deleted one */
    const lay = this.lay(s); for (const key of new Set([...Object.keys(this.C), ...Object.keys(lay)])) { const q = lay[key], k = this.C[key]; if (!q) { to(k.o, 0, .3, .3); continue; } if (!k) { const c = this.C[key] = { s: new Track(0), o: new Track(this.log.length > 1 ? 0 : 1) }; for (const n of 'xyl') c[n] = new Track(q[n]); to(c.o, 1, .3); continue; } if (k.o.at(t) < .01) for (const n of 'xyl') k[n].set(t, q[n]); else for (const n of 'xyl') sp(k[n], q[n]); to(k.o, 1, .3); }
    const far = this.reach(s); if (F.scroll.goal(9e9) > far) sp(F.scroll, far);
    /* a text flies from its card to its line and back. Its line only counts while it is out */
    const flat = (k, id, x) => { if (Math.abs(k.goal(9e9) - x) > .01) this.act(id).fly.at(t) > .98 ? k.set(t, x) : k.go(t, x, .42); };
    this.defs(s).forEach((i, n) => { const a = this.A[i.id] ??= Object.assign(this.act(i.id), { slot: new Track(n) }); flat(a.slot, i.id, n); });
    for (const i of [...s.items, { id: 'S' }, { id: 'A' }, { id: 'R' }]) { const a = this.act(i.id), out = o.on && !s.home && (col.includes(i) || o.words && i.id === s.group), v = p.y[i.id]; if (v !== undefined && i.id !== s.lift) { const k = this.Y[i.id] ??= new Track(v); if (a.fly.at(t) < .01) k.set(t, v); else sp(k, v, s.lift ? .3 : .42); } if (!i.gone) sp(a.fly, +out); }
    /* the tiles of a group flow like words in a line */
    for (const g in s.words) { const f = this.flow(s, g, o.words && s.group === g), all = [...s.words[g].map(w => w.id), 'f' + g]; for (const id of all) { const q = f.pos[id], k = this.W[id]; if (!k) { const c = this.W[id] = { x: new Track(q?.x ?? 0), y: new Track(q?.y ?? 0), w: new Track(q?.w ?? 60), o: new Track(this.log.length > 1 || id[0] === 'f' ? 0 : 1), turn: new Track(this.log.length > 1 ? 0 : 1), s: new Track(0), g }; if (this.log.length > 1) c.turn.ease(t, 1, .24); if (q) c.o.ease(t + (how.late ?? 0), 1, .24); continue; } if (!q) { if (k.o.at(t) < .02) k.o.set(t, 0); else to(k.o, 0, .16); continue; } if (k.o.at(t) < .02) { for (const n of 'xyw') k[n].set(t, q[n]); if (k.o.goal(9e9) < 1) k.o.set(t, 0).ease(t + .0005, 1, .24); continue; } 
        /* a word that changes its row does not slide over the others: it fades out and is there again in its new row */
        else if (Math.abs(k.y.goal(9e9) - q.y) > 1 && id[0] !== 'f') { const v = k.o.at(t); k.o.set(t, v).ease(t + .0005, 0, .1); for (const n of 'xyw') k[n].set(t + .11, q[n]); k.o.ease(t + .14, 1, .2); continue; }
        else for (const n of 'xyw') sp(k[n], q[n], id[0] === 'f' ? .24 : .42); to(k.o, 1, .24); } for (const id in this.W) if (this.W[id].g === g && !all.includes(id)) to(this.W[id].o, 0, .18); }
    /* the line over the first place stays there. It lights up when another definition takes the place */
    if (o.tag !== undefined) { if (F.tag.at(t) < .02) F.tagy.set(t, o.tag); else sp(F.tagy, o.tag); } to(F.tag, o.tag !== undefined, .3, .14, .12); { const i = o.tag !== undefined && this.lead(s).id; if (i && this.top && i !== this.top) F.lit.ease(t, 1, .16).ease(t + .5, 0, .9); this.top = i; }
    const n = this.exs(s).length; if (F.n.goal(9e9) !== n) F.lift.at(t) < .02 ? F.n.set(t, n) : F.n.ease(t, n, .25);
    const still = F.lift.at(t) < .02 || F.out.at(t) > .98 && F.list.at(t) > .98, leaf = (k, x) => { if (Math.abs(k.goal(9e9) - x) > .01) still ? k.set(t, x) : k.go(t, x, .32); };
    this.exs(s).forEach((i, n) => leaf(this.P[i.id] ??= new Track(n), n)); leaf(F.px, s.ex);
  }

  /* ---- at rest: scroll the pile, open a card, turn its examples ---- */
  roll(t, v, end) { const max = this.reach(this.s(t)); if (end) this.F.scroll.go(t, cl(v, 0, max), .5); else this.F.scroll.set(t, v < 0 ? v * .35 : v > max ? max + (v - max) * .35 : v); }
  lift(t, key) { this.put(t, { card: key, open: 1, ex: 0, pin: null }); this.F.lift.go(t, 1, .38); this.F.pull.set(t, 0); this.refresh(t); }
  lower(t) { const s = this.s(t); if (!s.open) return; this.put(t, { open: 0, hint: 0 }); this.F.lift.go(t, 0, .34); this.F.pull.go(t, 0, .34); this.refresh(t); }
  turn(t, i) { this.put(t, { ex: i }); this.F.px.go(t, i, .32); this.refresh(t); }
  slide(t, v, end) { const s = this.s(t), max = this.plan(t).o.max, k = v < 0 ? v * .3 : v > max ? max + (v - max) * .3 : v; this.put(t, { es: end ? cl(v, 0, max) : k }); const p = this.plan(t); this.col(s).forEach(({ id }) => { end ? this.Y[id].go(t, p.y[id], .34) : this.Y[id].set(t, p.y[id]); }); if (p.o.tag !== undefined) end ? this.F.tagy.go(t, p.o.tag, .34) : this.F.tagy.set(t, p.o.tag); }
  /* the line with the cursor is always in the free room */
  see(t) { const o = this.plan(t).o, s = o.s; if (!o.it || s.home || !o.on || o.words) return; const col = this.col(s), n = col.findIndex(i => i.id === s.aim), z = this.size(s, o.it), up = this.above(s) + col.slice(0, n).reduce((a, i) => a + this.room(s, i) + GAP, 0), c = caretAt(o.k, o.it.text, s.cur), a = up + c.y * z - 30, b = up + (c.y + c.h) * z + (n === col.length - 1 ? 6 : 30) - WIN, es = cl(cl(s.es, b, Math.max(a, b)), 0, o.max); if (Math.abs(es - s.es) > .01) this.put(t, { es }); }

  /* ---- order: the held row goes with the finger, the others make way when it is over half of them ---- */
  rows(s) { return s.what === 'defs' ? this.defs(s) : this.exs(s); }
  grab(t, id) { const s = this.s(t), list = this.rows(s), n = list.findIndex(i => i.id === id); if (n < 0) return; this.put(t, { mode: 'edit', kb: 1, lift: id, raised: id, aim: id, ex: s.what === 'defs' ? s.ex : n, cur: this.item(s, id).text.length, order: list.map(i => i.id), at: this.Y[id].at(t), draft: '', sure: false, past: s.past.filter(p => p.id === id) }); this.focus(t); this.refresh(t); }
  carry(t, dy) {
    const s = this.s(t); if (!s.lift) return; const ids = s.order, a = ids.indexOf(s.lift), h = id => this.room(s, this.item(s, id)) + GAP; let to = a, gone = 0, lo = 0, hi = 0;
    if (dy > 0) for (let j = a + 1; j < ids.length && dy > gone + h(ids[j]) / 2; j++) { to = j; gone += h(ids[j]); } else for (let j = a - 1; j >= 0 && -dy > gone + h(ids[j]) / 2; j--) { to = j; gone += h(ids[j]); }
    for (let j = a - 1; j >= 0; j--) lo -= h(ids[j]); for (let j = a + 1; j < ids.length; j++) hi += h(ids[j]); const d = dy < lo ? lo + (dy - lo) * .2 : dy > hi ? hi + (dy - hi) * .2 : dy; this.Y[s.lift].set(t, s.at + d);
    const next = ids.filter(id => id !== s.lift); next.splice(to, 0, s.lift); if (next.join() !== this.rows(s).map(i => i.id).join()) { this.put(t, { items: [...next.map(id => this.item(s, id)), ...s.items.filter(i => !next.includes(i.id))], ex: s.what === 'defs' ? s.ex : to }); this.refresh(t); }
  }
  drop(t) { const s = this.s(t); if (!s.lift) return; this.put(t, { lift: null, keyAt: t + .15 }); this.refresh(t); this.Y[s.lift].go(t, this.plan(t).y[s.lift], .3); }

  /* ---- hold: what is on the card comes out ---- */
  focus(t) { const s = this.s(t), col = this.col(s).map(i => i.id); if (s.what === 'words') col.push(s.group); for (const id in this.A) { this.act(id).hi.ease(t, +(id === s.aim || id === s.group && s.what === 'words'), .3); this.act(id).own.ease(t, +col.includes(id), .25); } }
  /* what a hold takes: from the pile the whole card, on the open card the thing under the finger */
  grip(t, x, y) {
    const s = this.s(t); if (!s.open) { const key = this.cardAt(t, x, y); if (!key) return null; if (key[0] === 'D') { const i = this.defs(s)[+key.slice(1)]; return { what: 'defs', id: i.id, key, ids: this.defs(s).map(i => i.id) }; } return key === 'O' ? this.org(s) && { what: 'origin', id: 'o', key, ids: ['o'] } : { what: 'words', group: key, key, ids: [key] }; }
    if (x < CARD.x || x > CARD.x + CARD.w || y < CARD.y || y > CARD.y + CARD.h) return null; const key = s.card, n = this.now(s); if (key[0] === 'D') { const low = n && y > this.mid(s) - 46; return low ? { what: 'text', id: n.id, key, ids: this.exs(s).map(i => i.id) } : { what: 'text', id: this.dn(s).id, key, ids: [this.dn(s).id] }; }
    if (key === 'O') { const low = y > CARD.y + RFOOT - rowsH(this.flow(s, 'R').rows) - 44; return low ? { what: 'words', group: 'R', key, ids: ['R'] } : this.org(s) && { what: 'origin', id: 'o', key, ids: ['o'] }; } return { what: 'words', group: key, key, ids: [key] };
  }
  /* a new word on the open card: a hold there still saves it, as today */
  tileAt(t, x, y) { const s = this.s(t); if (!s.open || s.mode !== 'rest') return null; for (const g of s.card === 'O' ? ['R'] : [s.card]) { if (!s.words[g]) continue; const f = this.flow(s, g), y0 = CARD.y + (g === 'R' ? RFOOT - rowsH(f.rows) : HEADS), w = s.words[g].find(w => { const q = f.pos[w.id]; return x > TX + q.x - 4 && x < TX + q.x + q.w + 4 && y > y0 + q.y - 4 && y < y0 + q.y + TILE + 4; }); if (w) return { g, w }; } return null; }
  keep(t, { g, w }) { const s = this.s(t); this.put(t, { words: { ...s.words, [g]: s.words[g].map(o => o.id === w.id ? { ...o, saved: true } : o) } }); this.refresh(t); }
  down(t, h) { for (const id of h.ids) this.act(id).own.ease(t, 1, .1); if (!this.s(t).open) this.C[h.key].s.go(t, 1, .14); this.F.fog.ramp(t + .08, .18, 1.5); }
  cancel(t) { this.F.fog.ease(t, 0, .2); for (const k in this.C) this.C[k].s.go(t, 0, .2); for (const id in this.A) if (this.A[id].own.goal(9e9)) this.A[id].own.ease(t, 0, .2); }
  open(t, h, cur) {
    const s = this.s(t), i = h.id && this.item(s, h.id), e = +(i?.k === 'e'); for (const k in this.C) this.C[k].s.go(t, 0, .2);
    this.put(t, { mode: 'edit', kb: 1, what: h.what, group: h.group, def: +(h.what === 'text' && !e), list: e, aim: h.id ?? null, lift: null, home: 0, ex: e ? this.exs(s).indexOf(i) : s.ex, cur: i ? snap(i.text, cur ?? i.text.length) : 0, es: 0, orig: Object.fromEntries(s.items.map(i => [i.id, i.text])), sure: false, draft: '', past: (s.kept ?? []).filter(p => p.id === h.id), wpast: [], hush: 0, keyAt: t, hint: 0, last: null });
    this.focus(t); this.F.fog.ease(t, 1, .45); this.see(t); this.refresh(t);
  }
  /* another row: the cursor goes there */
  to(t, id, cur) { const s = this.s(t), i = this.item(s, id), other = id !== s.aim; this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', aim: id, ex: i.k === 'e' ? this.exs(s).indexOf(i) : s.ex, cur, past: other ? (s.kept ?? []).filter(p => p.id === id) : s.past, kept: other ? [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past] : s.kept, keyAt: t }); if (other) this.tidy(t, s.aim); this.focus(t); this.see(t); this.refresh(t); }
  /* an empty new row goes, an emptied old one gets its words back */
  tidy(t, id) { const s = this.s(t), i = this.item(s, id); if (!i || i.gone || i.text.trim()) return; if (s.orig[id]) this.edit(t, id, { text: s.orig[id] }); else this.away(t, id); }
  type(t, c) {
    const s = this.s(t), o = this.want(t), back = c === 'back';
    if (o.words) { if (o.wait) return; if (back && !s.draft) { const w = s.words[s.group].at(-1); if (w?.typed) this.drop_(t, w.id); return; } this.put(t, { draft: back ? s.draft.slice(0, -1) : s.draft.length < 22 ? s.draft + (s.draft ? c : c.toUpperCase()) : s.draft, keyAt: t }); return this.refresh(t); }
    if (o.line) { this.put(t, { draft: back ? s.draft.slice(0, -1) : s.draft.length < 120 ? s.draft + c : s.draft, keyAt: t }); return this.refresh(t); }
    if (o.typing && !back) { this.put(t, { mode: 'line', draft: c, keyAt: t }); return this.refresh(t); } if (!o.ed || !s.kb || s.lift) return; const x = o.it.text, i = s.cur; if (back && !i) return; this.edit(t, s.aim, { text: back ? x.slice(0, i - 1) + x.slice(i) : x.slice(0, i) + (x ? c : c.toUpperCase()) + x.slice(i), wrote: undefined }); this.put(t, { cur: back ? i - 1 : i + c.length, sure: false, keyAt: t }); this.see(t); this.refresh(t);
  }
  caret(t, i) { this.put(t, { cur: i, keyAt: t }); this.see(t); this.refresh(t); }

  /* ---- words: a typed one takes the place of the field, a tapped one goes ---- */
  enter(t) { const s = this.s(t), w = s.draft.trim(); if (!w) return this.rest(t); const id = 'w' + this.n++, f = this.flow(s, s.group, 1).pos['f' + s.group], was = this.W['f' + s.group], from = n => { const v = was[n].at(t), k = new Track(v); return Math.abs(v - f[n]) > .5 ? k.go(t, f[n], .24) : k; }; this.W[id] = { x: from('x'), y: from('y'), w: from('w'), o: new Track(1), turn: new Track(0).ease(t, 1, .24), s: new Track(0), g: s.group }; this.W['f' + s.group].o.set(t, 0); this.put(t, { words: { ...s.words, [s.group]: [...s.words[s.group], { id, t: w, typed: 1 }] }, wpast: [...s.wpast, s.words[s.group]], draft: '', keyAt: t }); this.refresh(t); }
  drop_(t, id) { const s = this.s(t), g = s.group; this.put(t, { words: { ...s.words, [g]: s.words[g].filter(w => w.id !== id) }, wpast: [...s.wpast, s.words[g]], keyAt: t }); this.refresh(t); }
  find(t) { const s = this.s(t), g = s.group, l = t + WAIT, have = s.words[g].map(w => w.t), more = FOUND[g].filter(w => !have.includes(w)).slice(0, 2); if (!more.length) return; this.put(t, { mode: 'wait', busy: { key: 'more', a: t }, draft: '' }); this.refresh(t); more.forEach((w, n) => { const u = l + n * .08, s = this.s(u); this.put(u, { mode: 'edit', words: { ...s.words, [g]: [...s.words[g], { id: 'w' + this.n++, t: w }] }, wpast: n ? s.wpast : [...s.wpast, s.words[g]], keyAt: u }); this.refresh(u); }); this.mark(l, 'New words'); this.done = l + .5; }

  /* a new row at the end of the list. From the open definition, the examples come under it */
  add(t) {
    const s = this.s(t), k = s.what === 'defs' ? 'd' : 'e', id = k + this.n++, list = this.rows(s), a = this.act(id); a.show = new Track(0).ease(t + .1, 1, .3); a.own.set(t, 1); a.fly.set(t, 1); a.slot = new Track(list.length);
    const made = { id, k, text: '', made: 1, of: k === 'e' ? this.dn(s).id : id, src: k === 'e' ? this.dn(s).src : 3 }, at = k === 'd' ? s.items.findLastIndex(i => i.k === 'd') + 1 : s.items.length; this.put(t, { mode: 'edit', kb: 1, list: +(k === 'e'), items: [...s.items.slice(0, at), made, ...s.items.slice(at)], aim: id, ex: k === 'e' ? list.length : s.ex, cur: 0, es: 0, sure: false, kept: [...(s.kept ?? []), ...s.past], past: [], keyAt: t });
    this.see(t); this.Y[id] = new Track(this.plan(t).y[id] + 14); this.focus(t); this.refresh(t);
  }
  undo(t) {
    const s = this.s(t); if (s.what === 'words') { const w = s.wpast.at(-1); if (!w) return; this.put(t, { words: { ...s.words, [s.group]: w }, wpast: s.wpast.slice(0, -1), keyAt: t }); return this.refresh(t); }
    const p = s.past.at(-1); if (!p) return; this.edit(t, p.id, { text: p.text, wrote: undefined }); this.act(p.id).think.set(t, 1).ramp(t + .001, 0, .25); this.put(t, { mode: 'edit', kb: 1, home: 0, aim: p.id, cur: p.cur, past: s.past.slice(0, -1), sure: false, keyAt: t }); this.focus(t); this.see(t); this.refresh(t);
  }
  /* one row less: the others close up and the cursor goes to the one that takes its place */
  bin(t) {
    if (this.s(t).mode === 'wait') this.stop(t); let s = this.s(t); const i = this.item(s, s.aim), n = this.rows(s).indexOf(i); if (!s.sure && i.text.trim()) { this.put(t, { sure: true }); return this.refresh(t); }
    this.away(t, i.id); s = this.s(t); if (i.k === 'o' || i.k === 'd' && s.what === 'text') { if (i.k === 'd') this.put(t, { pin: i.id }); this.close(t); if (i.k === 'd') this.lower(t); return; }
    const list = this.rows(s), next = list[Math.min(n, list.length - 1)] ?? (s.def ? this.dn(s) : null); if (!next) return this.close(t); this.put(t, { mode: 'edit', aim: next.id, ex: i.k === 'e' ? Math.max(0, list.indexOf(next)) : s.ex, cur: next.text.length, sure: false, draft: '', past: [], keyAt: t }); this.focus(t); this.see(t); this.refresh(t);
  }
  away(t, id) { this.act(id).show.ease(t, 0, .2); this.edit(t, id, { gone: 1 }); const s = this.s(t); this.put(t, { ex: cl(s.ex, 0, Math.max(0, this.exs(s).length - 1)) }); }
  rest(t) { let s = this.s(t); if (s.mode === 'wait') this.stop(t); if (s.lift) this.drop(t); if (s.what === 'words' && s.draft.trim() && s.mode !== 'wait') { this.enter(t); } else if (s.aim) this.tidy(t, s.aim); this.close(t); }
  close(t, how = { quick: .16 }) { const s = this.s(t); this.F.fog.ease(t, 0, .7); for (const id in this.A) this.act(id).hi.ease(t, 0, .7); this.put(t, { mode: 'rest', kb: 0, what: null, def: 0, list: 0, aim: null, lift: null, last: s.aim, home: 0, es: 0, draft: '', kept: [...(s.kept ?? []).filter(p => p.id !== s.aim), ...s.past], past: [], sure: false, hush: 0 }); this.refresh(t, how); }

  /* ---- AI ---- */
  ask(t) { this.put(t, { mode: 'ask', kb: 1, sure: false }); this.refresh(t); }
  back(t) { this.put(t, { mode: 'edit', kb: 1, home: 0, draft: '', sure: false, keyAt: t }); this.refresh(t); }
  own_(t) { this.put(t, { mode: 'line', kb: 1, sure: false, draft: '', keyAt: t }); this.refresh(t, { quick: .25 }); }
  /* A text alone on its open card: the page closes itself around the new words. In a list nothing moves and the keyboard stays */
  send(t, style, key, busy) {
    const s = this.s(t), aim = s.aim, l = t + WAIT, i = this.item(s, aim), said = i.k === 'o' ? O : SAY[i.src][i.k], home = +(!!s.open && !s.list), from = { mode: 'edit', past: s.past, kb: 1, home: 0 }; this.put(t, { mode: 'wait', kb: home ? 0 : s.kb, home, busy: { key, t: busy, a: t }, from, sure: false }); if (i.text) this.act(aim).think.ramp(t, 1, .6); this.refresh(t, { fog: 1 });
    const used = s.items.filter(i => !i.gone).map(i => i.text).concat([...this.tried], s.past.map(p => p.text)), text = [...(said[style] ?? []), ...said.other, ...Object.values(said).flat()].find(x => !used.includes(x)) ?? said.other.find(x => x !== i.text) ?? said.other[0]; this.tried.add(text);
    if (i.text) this.act(aim).think.ramp(l, 0, .25); this.edit(l, aim, { text, wrote: l }); const c = l + (text.split(' ').length - 1) * .02 + .9; this.put(l, { mode: 'edit', hush: 1, keyAt: c, draft: '', cur: text.length, past: i.text ? [...s.past, { id: aim, text: i.text, cur: s.cur }] : s.past }); this.mark(l, 'New words'); this.see(l); this.refresh(l, { fog: 1 }); this.done = c; if (home) { this.mark(c, 'The page comes back'); return this.close(c); } this.put(l + .45, { hush: 0, keyAt: c }); this.see(l + .45); this.refresh(l + .45, { back: 1 });
  }
  stop(t) { const s = this.s(t); if (s.what === 'words') { this.put(t, { mode: 'edit', keyAt: t }); return this.refresh(t); } this.act(s.aim).think.ramp(t, 0, .25); this.put(t, { ...s.from, draft: '', hush: 0, keyAt: t }); this.refresh(t); }

  /* ---- what can be touched now ---- */
  spots(t) {
    const p = this.plan(t), o = p.o, s = o.s, out = [], add = (n, x, y, w, h, id) => out.push({ n, x, y, w, h, id }), low = q => q.on && !s.kb ? LOW : 0; if (!o.on) { if (s.deck) add('deck', DECK.x, DECK.y, DECK.w, DECK.h); else add('x', 20, 52, 44, 44); return out; }
    const l = p.seats.rw; if (o.typing && s.draft.trim()) add('send', l.x + l.w - 52, l.y + low(l) + l.h - 48, 52, 48); for (const id of Object.keys(p.seats).reverse()) { const q = p.seats[id]; if (q.busy) continue; const pad = Math.max(0, (44 - q.h) / 2); add(q.kind === 'line' ? 'line' : id, q.x, q.y + low(q) - pad, q.w, q.h + 2 * pad); }
    if (o.words && !o.wait) for (const w of s.words[s.group]) { const q = o.flow.pos[w.id]; add('word', TX + q.x - 4, p.y[s.group] + q.y - 4, q.w + 8, TILE + 8, w.id); }
    if (!o.wait) this.col(s).forEach(i => { const y = p.y[i.id], h = this.room(s, i); if (y > ROW || y + h < TY) return; if (o.ed && this.rows(s).length > 1 && this.rows(s).includes(i)) add('grip', 6, y - 10, 38, h + 20, i.id); add('text', 28, y - 10, 320, h + 20, i.id); }); if (s.kb) { add('return', 282, KT + 212, 88, 46); add('kb', 0, KT, 375, 335); } return out;
  }
  hit(t, x, y) { return this.spots(t).find(s => x >= s.x && x <= s.x + s.w && y >= s.y && y <= s.y + s.h); }
  near(t, i, x, y) { const s = this.s(t), z = this.size(s, i); return near(i.k, i.text, (x - TX) / z, (y - this.Y[i.id].goal(t)) / z); }
  touch(t, sp, x, y) {
    const o = this.want(t), s = o.s, n = sp.n; if (n === 'deck') return this.enter_(t); if (n === 'x') return s.open ? this.lower(t) : this.leave(t); if (n !== 'bin' && s.sure) { this.put(t, { sure: false }); this.refresh(t); }
    if (o.words) { if (n === 'ok') return this.rest(t); if (n === 'return') return this.enter(t); if (n === 'word') return this.drop_(t, sp.id); if (n === 'more') return this.find(t); if (n === 'undo') return this.undo(t); return; }
    if (n === 'send' || n === 'return' && o.typing) return s.draft.trim() ? this.send(t, 'other', 'rw', 'Writing your change…') : 0; if (n === 'return' || n === 'ok') return this.rest(t); if (n === 'bin') return this.bin(t); if (n === 'undo') return this.undo(t); if (n === 'ex') return this.add(t); if (n === 'rw') return this.ask(t); if (n === 'gen') return this.send(t, 'fresh', 'gen', 'Generating…'); if (n === 'line') return o.ask ? this.own_(t) : 0;
    if (isName(n)) { const q = NAMES[o.k].find(q => q[0] === n); return this.send(t, q[3], n, q[2]); }
    if (n === 'text' || n === 'grip') { const i = this.item(s, sp.id); this.to(t, i.id, snap(i.text, this.near(t, i, x, y))); }
  }
  aside(t) { const s = this.s(t); if (s.mode === 'rest') return this.lower(t); if (s.sure) { this.put(t, { sure: false }); return this.refresh(t); } if (s.mode === 'wait') this.stop(t); else if (s.mode === 'line' || s.mode === 'ask') this.back(t); }
  push(t, n, on, id) { const k = n === 'send' ? this.F.push : n === 'word' ? this.W[id]?.s : this.K[n === 'line' ? 'rw' : n]?.s; if (k && k.goal(9e9) !== on) k.go(t, on, on ? .12 : .2); }

  /* ---- the played scenes ---- */
  finger(t, x, y) { const F = this.F; F.fx.set(t - .16, x); F.fy.set(t - .16, y); F.fo.ramp(t - .16, 1, .12); }
  press(t, n, say, k) { const sp = this.spots(t).find(s => s.n === n && (k === undefined || s.id === k)); if (!sp) throw Error(`${this.run}: no ${n} at ${t.toFixed(2)}`); const x = Math.min(sp.x + sp.w * (n === 'text' ? .6 : .5), 330), y = sp.y + sp.h * (n === 'text' ? .35 : .5); this.finger(t, x, y); this.F.fo.ramp(t + .05, 0, .16); this.mark(t, say); this.push(t - .12, n, 1, sp.id); this.push(t, n, 0, sp.id); this.touch(t, sp, x, y); }
  /* a finger on a place of a card, in points of the open card */
  spot(t, key, x, y) { return this.on(this.pose(key, t), x, y); }
  tapCard(t, key) { const p = this.spot(t, key, 150, 60); this.finger(t, p.x, p.y); this.F.fo.ramp(t + .05, 0, .16); this.C[key].s.go(t - .1, 1, .12); this.C[key].s.go(t, 0, .2); this.mark(t, 'Tap the card'); this.lift(t, key); }
  hold(t, key, x, y, cur) { const p = this.spot(t, key, x, y), h = this.grip(t, p.x, p.y); if (!h) throw Error(this.run + ': nothing to hold'); this.finger(t, p.x, p.y); this.mark(t, 'Hold'); this.down(t, h); this.open(t + HOLD, h, cur); this.F.fo.ramp(t + HOLD + .2, 0, .16); }
  swipe(t, to) { const a = this.s(t).ex, y = 652, r = .22, d = 84 * (to - a); this.finger(t, 200, y); this.F.fy.ramp(t, y - d, r); this.mark(t, 'Swipe up'); for (let u = 0; u <= r + 1e-6; u += 1 / 60) this.F.px.set(t + u, a + d * u / r / STEP); this.F.fo.ramp(t + r, 0, .16); this.turn(t + r + .01, to); }
  move(t, from, to, r) { const ids = this.rows(this.s(t)).map(i => i.id), Y = this.plan(t).y, id = ids[from], dy = Y[ids[to]] - Y[id], y = Y[id] + 12; this.finger(t, GRIP + 4, y); this.mark(t, 'Take a handle'); this.grab(t + .08, id); for (let u = 0; u <= r + 1e-6; u += 1 / 60) { const v = dy * INOUT(u / r); this.F.fy.set(t + .16 + u, y + v); this.carry(t + .16 + u, v); } this.mark(t + r + .3, 'Let go'); this.F.fo.ramp(t + r + .3, 0, .16); this.drop(t + r + .3); return t + r + .3; }
  write(t, x) { [...x].forEach((c, n) => this.type(t + n * .11, c)); return t + x.length * .11; }
  shot(t, say) { this.shots.push([t, say]); }
  scene() {
    const R = this.run, id = (t, g, w) => this.s(t).words[g].find(o => o.t === w).id; let t;
    if (R === 'card') {
      this.shot(0, 'The deck card shows definition 1'); this.press(1, 'deck', 'Tap the card'); this.shot(1.14, 'It becomes card 1'); this.hold(2, 'D1', 150, 62); this.shot(3.2, 'Hold: a line marks the top place'); t = this.move(3.6, 1, 0, .8); this.shot(4.2, 'Drag it to the top'); this.shot(t + .1, 'The line lights up'); this.press(t + 1.3, 'ok', 'Done'); this.shot(t + 2.7, 'It is now card 1'); this.press(t + 3.1, 'x', 'Close the page'); this.shot(t + 4.2, 'The deck card has the new text'); this.done = t + 3.2;
    }
    if (R === 'new') {
      this.shot(0, 'Three definitions'); this.hold(1, 'D0', 150, 100, 18); this.shot(2.1, 'Hold any of them'); this.press(2.5, 'ex', 'Tap Another'); this.shot(3.3, 'A new line: write it, or Generate'); this.press(3.7, 'gen', 'Generate'); this.shot(4.5, 'The keyboard stays'); t = this.done; this.shot(t + .4, 'It is the fourth'); this.press(t + .9, 'ok', 'Done'); this.shot(t + 1.08, 'It becomes a card'); this.shot(t + 2.3, 'The pile makes room'); this.done = t + 1.2;
    }
    if (R === 'words') {
      this.shot(0, 'Synonyms in the pile'); this.hold(1, 'S', 150, 44); this.shot(1.52, 'Hold the card'); this.shot(2.4, 'Each plus turns into a cross'); this.press(2.8, 'word', 'Tap a word', id(2.8, 'S', 'Rosy')); this.shot(3.7, 'Tap a word: it is gone'); t = this.write(4.1, 'upbeat'); this.shot(t + .2, 'Type a new one'); this.press(t + .5, 'return', 'Return'); this.shot(t + 1.2, 'Return adds it'); this.press(t + 1.6, 'ok', 'Done'); this.shot(t + 1.76, 'Back to the card'); this.shot(t + 3, 'The pile'); this.done = t + 1.9;
    }
    if (R === 'origin') {
      const far = this.reach(this.s(.6)); this.shot(0, 'The pile'); this.finger(.7, 300, 640); this.F.fy.ramp(.7, 300, .3); this.mark(.7, 'Scroll'); for (let u = 0; u <= .3; u += 1 / 60) this.roll(.7 + u, 340 * u / .3); this.roll(1.01, far, 1); this.F.fo.ramp(1, 0, .16); this.tapCard(1.9, 'O'); this.shot(2.8, 'Open the last card'); this.hold(3.2, 'O', 120, 90, 21); this.shot(4.3, 'Hold the text: write in it'); this.press(4.7, 'rw', 'Tap Rewrite'); this.shot(5.8, 'The same names as for a definition'); this.press(6.1, 'shorter', 'Tap a name'); this.shot(6.9, 'The page comes back'); this.shot(this.done + 1.4, 'The new text on the card'); this.done += .2;
    }
    if (R === 'hint') { this.put(0, { hint: 1 }); this.shot(0, 'The first word page'); this.tapCard(1, 'D0'); this.shot(1.25, 'Tap a card'); this.shot(2.8, 'One line under it says how'); this.hold(3.4, 'D0', 120, 90, 10); this.shot(4.5, 'It goes with your first hold'); this.press(5, 'ok', 'Done'); this.shot(6.4, 'It does not come back'); this.done = 5.4; }
    if (R === 'ex') {
      this.shot(0, 'The pile'); this.tapCard(.8, 'D0'); this.shot(1.7, 'The open card'); this.swipe(2, 1); this.shot(2.8, 'Swipe up for the next example'); this.hold(3.2, 'D0', 90, 420, 18); this.shot(4.4, 'Hold it: all examples'); this.press(4.8, 'ok', 'Done'); this.hold(6, 'D0', 100, 90, 10); this.shot(7.1, 'Hold the definition: only this one'); this.press(7.5, 'ok', 'Done'); this.shot(8.8, 'The open card'); this.done = 7.9;
    }
    if (R === 'del') { this.shot(0, 'Three definitions'); this.hold(.8, 'D1', 150, 62); this.shot(1.9, 'Hold one'); this.press(2.3, 'bin', 'Tap the bin'); this.shot(3, 'It asks once'); this.press(3.4, 'bin', 'Delete'); this.shot(4.3, 'The others close up'); this.press(4.7, 'ok', 'Done'); this.shot(4.86, 'Back to their cards'); this.shot(6.1, 'Two definitions'); this.done = 5; }
    if (R === 'root') { this.roll(0, this.reach(this.s(0)), 1); this.F.scroll.set(0, this.reach(this.s(0))); this.shot(.01, 'The end of the pile'); this.tapCard(.8, 'O'); this.shot(1.7, 'The open card'); this.hold(2.1, 'O', 60, 325); this.shot(3.2, 'Hold Same root'); this.press(3.6, 'more', 'Generate more'); this.shot(4.4, 'It looks for more'); this.shot(this.done + .6, 'Two new words'); t = this.done + 1; this.press(t, 'ok', 'Done'); this.shot(t + 1.4, 'The card'); this.done = t + .3; }
    this.end = this.done + 1.9; return this;
  }
}
