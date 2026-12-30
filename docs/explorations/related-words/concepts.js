const CONCEPTS = {};

/* ---------- Today: the card as it is in the app ---------- */
CONCEPTS.today = {
  name: 'Today', shared: false, line: 'Every word looks the same, and more than half of the card is empty.', tryIt: ['Tap a word to look it up', 'Hold a word to add it'], cost: [],
  flow(i) { let x = 0, y = 0; return listOf(i).map(([w, , on]) => { const l = on ? 14 : 35, wd = l + tw(w, 17) + 14; if (x && x + wd > 285) { x = 0; y += 56; } const r = { w, x: 24 + x, y: 36 + y, wd, l }; x += wd + 8; return r; }); },
  hit(S, x, y) { return this.flow(here()).find(r => x >= r.x && x <= r.x + r.wd && y >= r.y && y <= r.y + 48)?.w ?? null; },
  where(w, i = 1) { return () => { const r = this.flow(i).find(r => r.w === w); return [P + r.x + r.wd / 2, CY + r.y + 24]; }; },
  tap(S, w) { if (w && !S.hold[w].saved.to) lookUp(w); },
  make(c, slots) { c.t = [1, 2].flatMap(i => { const f = el('face'); slots[i].append(f); return this.flow(i).map(r => { const t = mk(r.w, 17); t.r = r; t.e.style.borderRadius = '16px'; f.append(t.e); return t; }); }); },
  draw(c, S) { for (const t of c.t) { const r = t.r; t.e.style.width = r.wd + 'px'; t.e.style.height = '48px'; t.e.style.transform = `translate(${r.x}px,${r.y}px) scale(${pressOf(t.w)})`; ink(t, { width: r.wd, x: r.l === 14 ? 14 : 35 - 10.5 * S.hold[t.w].saved.x, y: 13.5, plusX: 20.5, plusY: 24, scale: 1 }); } },
  demo() { arrive(); const [a, b] = W().syn.filter(s => !s[2]).map(s => s[0]); press(2, this.where(a), 1.15); mark(2, a); if (b) { tap(4.2, this.where(b)); mark(4.2, b); tap(6.9, pt(272, 752)); } mark(8, 'Antonyms'); tap(8, tabMid(2)); return 9.4; },
};

/* ---------- 1 In a sentence: one wheel of words inside the example ---------- */
CONCEPTS.line = {
  name: 'In a sentence', shared: true, flight: .75, line: 'You try each word in the example. The sentence opens, the words roll through it, and it closes on the one you stop at.',
  tryIt: ['Swipe up or down for the next word', 'Go past the word itself to reach the opposites', 'Tap the other tab: the words run past', 'Hold the word to add it'], cost: ['Each meaning needs an example.', 'Some words will sound wrong in the sentence. Often that is the lesson.'],
  GAP: 62, all() { return [...W().ant.map(x => x[0]).reverse(), W().w, ...W().syn.map(x => x[0])]; },
  init(S) { const m = W().ant.length; S.c = { ps: sp(m + 1, .42, .06), pa: sp(m - 1, .42, .06), op: sp(0, .36), rest: 0 }; },
  pos(S) { return mix(S.c.ps.x, S.c.pa.x, S.q); }, me(S) { return here() === 2 ? S.c.pa : S.c.ps; }, now(S) { return this.all()[cl(Math.round(this.pos(S)), 0, this.all().length - 1)]; },
  hit(S, x, y) { const w = this.now(S); return Math.abs(y - 235) < 34 && w !== W().w && S.hold[w] ? w : null; },
  claim(S, p) { return p.lock === 'y'; },
  grab(S, p) { const s = this.me(S), m = W().ant.length; p.from = s.x; p.home = Math.abs(s.x - m) < .3; },
  drag(S, p, dx, dy) {
    const m = W().ant.length, n = this.all().length - 1; let s = this.me(S), x = p.from - dy / this.GAP;
    if (p.home && here() === 1 && x < m - .5) { S.a = 2; s = S.c.pa; S.c.ps = sp(m + 1, .42, .06); } else if (p.home && here() === 2 && x > m + .5) { S.a = 1; s = S.c.ps; S.c.pa = sp(m - 1, .42, .06); }
    const two = S.a === 2, lo = two ? 0 : p.home ? 0 : m, hi = two ? p.home ? n : m : n; s.x = s.to = pull(x, lo, hi, .22); s.v = 0; S.q = two ? 1 : 0;
  },
  end(S, p, vx, vy) { const m = W().ant.length, n = this.all().length - 1, s = this.me(S), two = S.a === 2, v = -vy / this.GAP; s.to = cl(Math.round(s.x + v * .17), two ? 0 : m, two ? m : n); s.v = v; s.r = .4 + Math.min(.45, Math.abs(s.to - s.x) * .06); },
  tap(S, w, x, y) { if (w) { if (!S.hold[w].saved.to) lookUp(w); return; } const d = Math.round((y - 235) / this.GAP), s = this.me(S), m = W().ant.length; if (d && Math.abs(d) < 3) { s.to = cl(s.to + d, S.a === 2 ? 0 : m, S.a === 2 ? m : this.all().length - 1); s.r = .4; } },
  leave(S, a, b) { const m = W().ant.length; if (rel(a) && rel(b)) (b === 2 ? S.c.pa : S.c.ps).to = (b === 2 ? S.c.pa : S.c.ps).x = b === 2 ? m - 1 : m + 1; },
  step(S) {
    const c = S.c, p = S.ptr; if (!(p?.mine)) { run(c.ps); run(c.pa); } const s = this.me(S), pair = rel(S.a) && rel(other()) && (S.o.to || p?.sec) && Math.abs(S.o.x - S.o.to) > .05, busy = p?.mine || Math.abs(s.x - s.to) > .06 || pair;
    c.rest = busy ? 0 : c.rest + H; c.op.to = busy || c.rest < .16 ? 1 : 0; if (!busy && !c.seen) c.op.to = 0; if (busy) c.seen = true; run(c.op);
  },
  make(c, slots) {
    const f = el('face'); slots[1].append(f); c.top = W().lines.map(([a]) => { const e = el('a big', 'left:24px;width:285px'); e.textContent = a; f.append(e); return e; }); c.bot = W().lines.map(([, b]) => { const e = el('a big', 'left:24px;width:285px'); e.textContent = b; f.append(e); return e; });
    c.tile = el('t', 'border-radius:18px'); f.append(c.tile); c.t = this.all().map((w, i) => { const t = mk(w, 34, -.6); t.nm.textContent = w.toLowerCase(); t.W = tw(w.toLowerCase(), 34, -.6); t.i = i; t.e.style.background = 'none'; t.e.style.overflow = 'visible'; f.append(t.e); t.e.append(t.nm); c.tile.append(t.fill); t.e.append(t.plus); return t; });
    c.dots = el('dots'); slots[1].append(c.dots); c.d = c.t.map(() => { const e = document.createElement('i'); c.dots.append(e); return e; }); c.dots.style.left = '337px';
  },
  draw(c, S) {
    const x = this.pos(S), all = this.all(), m = W().ant.length, op = cl(S.c.op.x, 0, 1.1), n = all.length;
    const wide = i => { const t = c.t[cl(i, 0, n - 1)], h = S.hold[t.w]; return t.W + 32 + (h ? 25 * (1 - h.saved.x) : 0); }, f = Math.floor(x), width = mix(wide(f), wide(f + 1), x - f), tile = sm(Math.abs(x - m) * 1.6), ind = 16 * tile;
    c.tile.style.width = width + 'px'; c.tile.style.height = '56px'; c.tile.style.transform = `translate(24px,207px) scale(${pressOf(this.now(S))})`; c.tile.style.opacity = tile;
    for (const t of c.t) {
      const d = t.i - x, k = Math.abs(d), near = 1 - sm(k * 1.15); if (k > 2.4) { t.e.style.display = 'none'; t.fill.style.opacity = 0; continue; } t.e.style.display = '';
      t.e.style.transform = calm() ? `translate(24px,${207 + 62 * d}px)` : `translate(24px,${207 + 62 * d * (1 - .05 * k)}px) perspective(500px) rotateX(${(-20 * d).toFixed(2)}deg)`; t.e.style.width = t.W + 60 + 'px'; t.e.style.height = '56px'; t.e.style.transformOrigin = '0 50%';
      const see = near + (1 - near) * sm(win(op, .35, 1)) * mix(.55, 0, win(k, 1, 1.9)); ink(t, { width: wide(t.i), x: ind, y: 7, scale: 1, plusX: ind + t.W + 19, plusY: 29, plus: near, dim: 218, see, plusSize: 1.35 }); t.fill.style.width = wide(t.i) + 'px'; if (k > .5) t.fill.style.opacity = 0; soft(t.e, 1.6 * (1 - near));
    }
    /* the sentence belongs to the meaning, so it changes when the words cross from one meaning to the next */
    const se = i => { const w = c.t[cl(i, 0, n - 1)].w; return w === W().w ? 0 : senseOf(w); }, A = se(f), B = se(f + 1), u = x - f, part = i => A === B ? +(i === A) : i === A ? 1 - win(u, .12, .5) : i === B ? win(u, .5, .88) : 0;
    c.top.forEach((e, i) => { const p = part(i); fade(e, p); soft(e, 5 * (1 - p)); e.style.transform = `translateY(calc(${197 - 74 * op}px - 100%))`; }); c.bot.forEach((e, i) => { const p = part(i); fade(e, p); soft(e, 5 * (1 - p)); e.style.transform = `translateY(${273 + 74 * op}px)`; });
    const on = S.on[1].x + S.on[2].x, top = 195 - (n * 14 - 8) / 2; fade(c.dots, 1 - win(1 - on, .03, .3)); c.d.forEach((e, i) => { e.style.top = top + i * 14 + 'px'; e.style.background = grey(mix(77, 218, 1 - Math.min(1, Math.abs(i - x)))); });
  },
  demo() { arrive(); mark(2, 'Swipe'); path(2, pt(150, 500), [[.55, 0, -62], [.35, 0, -84], [.3, 0, -132]]); mark(4.3, 'Hold'); press(4.3, pt(140, 455), 1.15); mark(6.3, 'Flick'); swipe(6.3, pt(150, 540), 0, -150, .13); mark(8.6, 'Antonyms'); tap(8.6, tabMid(2)); path(10.4, pt(150, 420), [[.5, 0, 66]]); return 12; },
};

/* ---------- 2 Mosaic: the card breaks into its words ---------- */
CONCEPTS.mosaic = {
  name: 'Mosaic', shared: false, line: 'The card breaks into its words and uses all of its space. The word you tap grows and shows its meaning. No sheet covers the page.',
  tryIt: ['Tap a word to open it, tap again to close it', 'With a word open, swipe sideways: the space passes to the next word', 'Hold a word to add it'], cost: ['Size follows the order in the list. The app cannot measure how close two words are.', 'Long words set the limit: about eight words fit.'],
  G: 8, rows(i) { const n = listOf(i).length, r = { 8: [1, 2, 2, 3], 5: [1, 2, 2], 3: [1, 2], 1: [1] }[n] || [n], base = { 4: [150, 112, 98, 86], 3: [190, 144, 120], 2: [260, 202], 1: [470] }[r.length], size = { 4: [34, 22, 20, 17], 3: [34, 22, 20], 2: [34, 22], 1: [34] }[r.length]; const out = r.map((c, k) => ({ c, h: base[k], fs: size[k] })); return i === 2 ? out.reverse() : out; },
  /* antonyms are the same wall upside down: the first word is the big one at the bottom */
  cells(i) { const l = listOf(i).map(x => x[0]), rs = this.rows(i), out = []; let k = 0; const order = i === 2 ? rs.map((_, j) => rs.length - 1 - j) : rs.map((_, j) => j); for (const r of order) for (let c = 0; c < rs[r].c; c++) out.push({ w: l[k++], r, c, n: rs[r].c, fs: rs[r].fs, h: rs[r].h }); return out; },
  init(S) { S.c = { split: [0, 1, 2, 3].map(() => sp(0, .5, .1)), o: { 1: W().syn.map(() => sp(0, .4, .1)), 2: W().ant.map(() => sp(0, .4, .1)) }, sel: { 1: null, 2: null } }; },
  lay(S, i) {
    const cs = this.cells(i), o = S.c.o[i].map(s => s.x), O = o.reduce((a, b) => a + b, 0), g = this.G * cl(S.c.split[i].x, 0, 1.2), rs = this.rows(i), nr = rs.length, room = CH - g * (nr - 1), sum = rs.reduce((a, r) => a + r.h, 0), small = nr > 1 ? 48 : 0, big = room - small * (nr - 1);
    const hs = rs.map((r, k) => { const Or = cs.reduce((a, c, j) => a + (c.r === k ? o[j] : 0), 0); return r.h / sum * room * (1 - O) + Or * big + (O - Or) * small; }), ys = hs.map((_, k) => hs.slice(0, k).reduce((a, b) => a + b, 0) + g * k), left = rs.map(() => 0);
    return cs.map((c, j) => { const Or = cs.reduce((a, d, k) => a + (d.r === c.r ? o[k] : 0), 0), full = CW - g * (c.n - 1), w = full / c.n * (1 - Or) + o[j] * (full - 24 * (c.n - 1)) + (Or - o[j]) * 24, x = left[c.r]; left[c.r] += w + g; return { ...c, x, y: ys[c.r], w0: c.w, w: w, H: hs[c.r], o: o[j], O, j }; });
  },
  hit(S, x, y) { return this.lay(S, here()).find(c => x >= c.x - 4 && x <= c.x + c.w + 4 && y >= c.y - 4 && y <= c.y + c.H + 4)?.w0 ?? null; },
  where(w) { return S => { const i = W().syn.some(s => s[0] === w) ? 1 : 2, c = this.lay(S, i).find(c => c.w0 === w); return [P + c.x + c.w * .6, CY + c.y + c.H * .6]; }; },
  pick(S, i, j) { S.c.sel[i] = j; S.c.o[i].forEach((s, k) => { s.to = +(k === j); }); },
  tap(S, w) { const i = here(), j = listOf(i).findIndex(x => x[0] === w); if (j >= 0) this.pick(S, i, S.c.sel[i] === j ? null : j); },
  claim(S, p) { return p.lock === 'x' && S.c.sel[here()] !== null; }, grab(S, p) { p.i = here(); p.j = S.c.sel[p.i]; },
  drag(S, p, dx) { const o = S.c.o[p.i], u = pull(-dx / 260, p.j ? -1 : 0, p.j < o.length - 1 ? 1 : 0), k = p.j + Math.sign(u); p.u = u; o.forEach((s, j) => { s.x = s.to = o[k] ? j === p.j ? 1 - Math.abs(u) : j === k ? Math.abs(u) : 0 : +(j === p.j); s.v = 0; }); },
  end(S, p, vx) { const go = (p.u || 0) - vx / 260 * .12, o = S.c.o[p.i], j = p.j + (Math.abs(go) > .35 ? Math.sign(go) : 0); this.pick(S, p.i, cl(j, 0, o.length - 1)); },
  leave(S, a) { if (rel(a)) this.pick(S, a, null); },
  step(S) { for (const i of [1, 2]) { S.c.split[i].to = S.on[i].x > .55 && (S.a === i ? !S.o.to || Math.abs(S.o.x) < .4 : true) ? 1 : 0; run(S.c.split[i]); if (!(S.ptr?.mine && S.ptr.i === i)) S.c.o[i].forEach(run); } },
  make(c, slots) { c.s = [1, 2].map(i => { const box = el('a', 'width:327px;height:470px;border-radius:28px;box-shadow:0 10px 20px rgba(0,0,0,.3)'); slots[i].append(box); return { i, box, t: this.cells(i).map(d => { const t = mk(d.w, 36, -.4); t.mean = el('a big', 'font-size:26px;line-height:33px'); t.mean.textContent = MEAN[d.w]; t.e.append(t.mean); slots[i].append(t.e); return t; }) }; }); },
  draw(c, S) {
    for (const { i, box, t: ts } of c.s) {
      const cells = this.lay(S, i), s = cl(S.c.split[i].x), nr = this.rows(i).length, n = cells.length; box.style.opacity = 1 - s;
      cells.forEach((d, j) => {
        const t = ts[j], e = t.e.style, press = pressOf(t.w), other = cl(d.O - d.o), rim = 18 * s, r = (a, b) => Math.min(a && b ? mix(28, 24, s) : rim, d.w / 2, d.H / 2).toFixed(1) + 'px', T = d.r === 0, B = d.r === nr - 1, L = d.c === 0, Rr = d.c === d.n - 1;
        e.width = d.w + .3 * (1 - s) + 'px'; e.height = d.H + .3 * (1 - s) + 'px'; e.transform = `translate(${d.x}px,${d.y}px) scale(${press})`; e.borderRadius = `${r(T, L)} ${r(T, Rr)} ${r(B, Rr)} ${r(B, L)}`; e.background = grey(mix(38, mix(54, 40, n > 1 ? j / (n - 1) : 0), s));
        const fs = d.fs * (1 - cl(d.O)) + cl(d.o) * 36 + other * 17, k = fs / 36, unsaved = 1 - cl(S.hold[t.w].saved.x), pad = mix(mix(18, 24, cl(d.o)), 14, other), gap = (fs * .62 + 9) * unsaved, need = pad * 2 + t.W * k + gap, y = 17 * (1 - cl(d.O)) + 25 * cl(d.o) + other * (24 - t.lh * 17 / 72), late = sm(win(s, .35 + .06 * d.r, .85 + .05 * d.r)), see = late * sm(win(d.w, need * .72, need * .96));
        ink(t, { width: d.w, x: pad + gap, y, scale: k, plusX: pad + fs * .3, plusY: y + t.lh * k / 2 + .5, plus: see, see, plusSize: fs / 19, dim: mix(140, 190, cl(d.o)) });
        const m = sm(win(d.o, .5, 1)); t.mean.style.width = Math.max(200, 327 - 24 * (d.n - 1) - 8 * (d.n - 1) - 46) + 'px'; t.mean.style.transform = `translate(24px,${d.H - 31}px) translateY(-100%)`; fade(t.mean, m); soft(t.mean, 6 * (1 - m)); t.nm.style.filter = see < .98 && see > .01 && !calm() ? `blur(${(4 * (1 - see)).toFixed(1)}px)` : 'none';
      });
    }
  },
  demo() {
    arrive(); const s = W().syn.map(x => x[0]), a = W().ant.map(x => x[0]), [b, c] = [s[1], s[2]]; tap(2.4, this.where(b)); mark(2.4, b); mark(4, c); path(4, this.where(b), [[.5, -110, 0], [.35, -70, 0], [.4, -230, 0]]); mark(6.2, 'Hold'); press(6.2, this.where(c), 1.15); tap(8.1, this.where(c)); mark(8.1, 'Close'); mark(9.2, 'Antonyms'); swipe(9.2, pt(300, 480), -190, 0, .2); mark(10.8, a[0]); tap(10.8, this.where(a[0])); return 12.4;
  },
};

/* ---------- 3 Twist: every word has its opposite on the back ---------- */
CONCEPTS.twist = {
  name: 'Twist', shared: true, flight: .42, line: 'A word and its opposite are two sides of one bar. A sideways swipe turns the bar under your finger, and the turn runs through the others.',
  tryIt: ['Swipe sideways slowly, then stop half way', 'Start at the top bar, then at the bottom bar', 'Hold a word to add it'], cost: ['It needs pairs. A word without an opposite has an empty back.', 'Five words at a time.'],
  G: 8, rows() { return W().pairs.length; }, size() { const n = this.rows(); return (CH - this.G * (n - 1)) / n; }, init(S) { S.c = { row: 2, a: W().pairs.map(() => sp(0, .19, .28)) }; },
  rowAt(y) { return cl(Math.floor(y / (this.size() + this.G)), 0, this.rows() - 1); }, hit(S, x, y) { return W().pairs[this.rowAt(y)][here() === 2 ? 1 : 0]; },
  where(w) { return () => [P + 190, CY + W().pairs.findIndex(p => p.includes(w)) * (this.size() + this.G) + this.size() / 2]; },
  down(S, p) { S.c.next = this.rowAt(p.y0 - CY); }, tap(S, w) { if (w && !S.hold[w].saved.to) lookUp(w); }, leave(S) { if (!S.ptr && S.c.next === undefined) S.c.row = this.rows() - 1; },
  step(S) {
    const c = S.c, n = this.rows(), idle = c.a.every(s => Math.abs(s.x - S.q) < .04); if (S.ptr?.zone === 'tab' && idle) c.row = n - 1; if (S.ptr?.sec && c.next !== undefined && idle) { c.row = c.next; } c.row = Math.min(c.row, n - 1);
    const lead = c.a[c.row]; lead.x = S.q; lead.v = 0; for (let k = 1; k < n; k++) for (const r of [c.row - k, c.row + k]) if (c.a[r]) { c.a[r].to = c.a[r + Math.sign(c.row - r)].x; run(c.a[r]); }
  },
  make(c, slots) {
    const h = this.size(), box = el('a', `width:327px;height:470px;perspective:1300px`); slots[1].append(box);
    c.b = W().pairs.map((pair, r) => { const b = el('bar', `top:${r * (h + this.G)}px;height:${h}px`); const ly = [-5, -3, -1, 1, 3, 5].map(z => { const e = el('ly', `height:${h}px;transform:translateZ(${z}px)`); b.append(e); return e; }); const t = pair.map((w, k) => { const t = mk(w || '', 28, -.3); t.e.style.height = h + 'px'; t.e.style.transform = k ? 'rotateY(180deg) translateZ(6px)' : 'translateZ(6px)'; b.append(t.e); return t; }); box.append(b); return { b, t, ly }; });
  },
  draw(c, S) {
    const h = this.size();
    c.b.forEach(({ b, t, ly }, r) => {
      const q = S.c.a[r].x, th = q * Math.PI, s = Math.sin(th), k = Math.cos(th), flat = calm(), press = pressOf(t[here() === 2 ? 1 : 0].w); b.style.transform = flat ? '' : `translateZ(${(-70 * Math.abs(s)).toFixed(2)}px) rotateY(${(-q * 180).toFixed(3)}deg) scale(${press})`;
      const lit = l => cl(.3 + .7 * l / .94, .3, 1.08), F = lit(.35 * s + .94 * k), Bk = lit(-.35 * s - .94 * k);
      t.forEach((x, i) => { const L = i ? Bk : F, w = x.w; x.e.style.background = grey(44 * L); if (flat) { x.e.style.transform = 'none'; fade(x.e, i ? win(q, .5, 1) : 1 - win(q, 0, .5)); } x.nm.style.visibility = x.plus.style.visibility = w ? '' : 'hidden'; if (w) { const u = 1 - cl(S.hold[w].saved.x); ink(x, { width: 327, x: 24 + 27 * u, y: h / 2 - x.lh / 2 - .5, plusX: 32, plusY: h / 2, dim: 140 * mix(.55, 1, L), hi: 218 * mix(.45, 1, L), plusSize: 1.35 }); x.fill.style.background = grey(92 * L); } });
      ly.forEach(e => { e.style.background = grey(mix(58, 34, Math.abs(k))); e.style.visibility = flat ? 'hidden' : ''; });
    });
  },
  demo() { arrive(); const [p0, p1, p2] = W().pairs; mark(2.1, 'Slow swipe'); path(2.1, () => this.where(p0[0])().map((v, i) => i ? v : 300), [[.7, -120, 0], [.45, -120, 0], [.6, -190, 0], [.5, -90, 0], [.5, -250, 0]]); mark(6.4, 'Synonyms'); tap(6.4, tabMid(1)); mark(8, 'Flick'); swipe(8, pt(290, CY + 235), -170, 0, .14); const last = W().ant.find(x => !x[2])[0]; mark(9.7, 'Hold'); press(9.7, this.where(last), 1.15); return 11.6; },
};

/* ---------- 4 Map: words are places ---------- */
CONCEPTS.map = {
  name: 'Map', shared: true, flight: 1.05, line: 'The words are places around the word, and the opposites are a long flight away. Only the word in the middle is large. The far ones are only points of light.',
  tryIt: ['Drag to travel, or tap a word to go there', 'Tap the other tab: the camera flies across', 'Hold the word in the middle to add it'], cost: ['You read one word at a time.', 'A sideways swipe moves the map, so only the tabs change the card.'],
  FAR: 960, RING: [[0, -108], [100, -58], [100, 58], [0, 108], [-100, 58], [-100, -58], [100, -168], [-100, 168], [-100, -168], [100, 168]],
  spots() { return this.memo?.w === opt.word ? this.memo.l : (this.memo = { w: opt.word, l: [{ w: W().w, x: 0, y: 0, i: 1 }, ...W().syn.map(([w], k) => ({ w, x: this.RING[k][0], y: this.RING[k][1], i: 1 })), ...W().ant.map(([w], k) => ({ w, x: this.FAR + (k ? this.RING[k - 1][0] : 0), y: k ? this.RING[k - 1][1] : 0, i: 2 }))] }).l; },
  init(S) { S.c = { x: sp(0, .5, .06), y: sp(0, .5, .06), fly: null, z: 1, f: 0 }; },
  near(S, x = S.c.x.x, y = S.c.y.x) { let b = 0, d = 1e9; this.spots().forEach((s, i) => { const k = Math.hypot(s.x - x, (s.y - y) * 1.1); if (k < d) { d = k; b = i; } }); return b; },
  go(S, k, vx = 0, vy = 0) { const s = this.spots()[k], c = S.c; c.fly = null; c.x.to = s.x; c.y.to = s.y; if (vx || vy) { c.x.v = vx; c.y.v = vy; } },
  hit(S, x, y) { const c = S.c, s = this.spots()[this.near(S)]; return !c.fly && s.w !== W().w && Math.abs(x - 163.5) < 110 && Math.abs(y - 190) < 32 ? s.w : null; },
  claim() { return true; }, down(S) { const c = S.c; if (c.fly) { c.fly = null; c.x.to = c.x.x; c.y.to = c.y.x; S.o = sp(0); S.a = c.x.x > this.FAR / 2 ? 2 : 1; } }, grab(S, p) { p.cx = S.c.x.x; p.cy = S.c.y.x; },
  drag(S, p, dx, dy) { const c = S.c, l = this.spots().filter(s => s.i === S.a), X = l.map(s => s.x), Y = l.map(s => s.y); c.x.x = c.x.to = pull(p.cx - dx, Math.min(...X) - 30, Math.max(...X) + 30, .3); c.y.x = c.y.to = pull(p.cy - dy, Math.min(...Y) - 20, Math.max(...Y) + 20, .3); c.x.v = c.y.v = 0; },
  end(S, p, vx, vy) { const c = S.c; this.go(S, this.near(S, c.x.x - vx * .16, c.y.x - vy * .16), -vx, -vy); }, lift(S) { const c = S.c; if (Math.abs(c.x.x - c.x.to) < .01) this.go(S, this.near(S)); },
  tap(S, w, x, y) { if (w) { if (!S.hold[w].saved.to) lookUp(w); return; } const c = S.c, k = this.near(S, c.x.x + x - 163.5, c.y.x + y - 190); this.go(S, k); },
  leave(S, a, b) { if (rel(a) && rel(b)) { const s = this.spots()[b === 2 ? 1 + W().syn.length : 1], c = S.c; c.fly = { t: time(), x0: c.x.x, y0: c.y.x, x1: s.x, y1: s.y }; } },
  step(S) { const c = S.c; if (c.fly && calm()) { const f = c.fly, u = cl((time() - f.t) / .4); c.f = 1 - Math.abs(2 * u - 1); if (u >= .5) { c.x.x = c.x.to = f.x1; c.y.x = c.y.to = f.y1; } if (u === 1) { c.fly = null; c.f = 0; } } else if (c.fly) { const f = c.fly, u = cl((time() - f.t) / 1.25), e = u * u * u * (u * (6 * u - 15) + 10), m = Math.sin(Math.PI * u) ** 1.2; c.x.x = c.x.to = mix(f.x0, f.x1, e); c.y.x = c.y.to = mix(f.y0, f.y1, e); c.x.v = c.y.v = 0; c.z = 1 - .73 * m; if (u === 1) c.fly = null; } else { c.z += (1 - c.z) * (1 - Math.exp(-H * 12)); if (!S.ptr?.mine) { run(c.x); run(c.y); } } },
  make(c, slots) {
    const f = el('face'), m = el('a', 'width:327px;height:470px'); slots[1].append(f); f.append(m); c.m = m; const ramp = Array.from({ length: 9 }, (_, i) => sm(i / 8).toFixed(3)); const melt = (deg, a, b) => `linear-gradient(${deg}, ${ramp.map((v, i) => `rgba(0,0,0,${v}) ${i / 8 * a}px`).join(',')}, ${ramp.slice().reverse().map((v, i) => `rgba(0,0,0,${v}) calc(100% - ${b[0] - i / 8 * (b[0] - b[1])}px)`).join(',')})`; m.style.maskImage = m.style.webkitMaskImage = melt('90deg', 20, [20, 0]) + ', ' + melt('180deg', 28, [160, 108]); m.style.maskComposite = 'intersect'; m.style.webkitMaskComposite = 'source-in';
    c.t = this.spots().map(s => { const t = mk(s.w, 34, -.6); t.s = s; t.dot = el('a', 'width:6px;height:6px;margin:-3px 0 0 -3px;border-radius:50%'); m.append(t.dot, t.e); t.e.style.borderRadius = '18px'; t.e.style.background = 'none'; t.bg = el('a', 'inset:0;background:#333'); t.e.prepend(t.bg); t.mean = el('a say', 'left:24px;width:279px'); t.mean.textContent = s.w === W().w ? W().def : MEAN[s.w]; f.append(t.mean); return t; });
  },
  draw(c, S) {
    const m = S.c, X = m.x.x, Y = m.y.x; c.m.style.opacity = 1 - m.f;
    for (const t of c.t) {
      const rx = t.s.x - X, ry = t.s.y - Y, d = Math.hypot(rx, ry * 1.1), k = m.z, f = sm(1 - d / 92) * sm(win(k, .7, 1)), sx = 163.5 + rx * k, sy = 190 + ry * k, off = sx < -140 || sx > 470 || sy < -60 || sy > 520; t.e.style.display = off ? 'none' : ''; if (off) { t.dot.style.visibility = t.mean.style.visibility = 'hidden'; continue; }
      const u = 1 - cl(S.hold[t.w]?.saved.x ?? 1), scale = mix(.5, 1, f), read = sm(win(d, 228, 190)) * sm(win(k, .42, .72)), star = Math.max(sm(win(d, 236, 270)), sm(win(k, .62, .44))), pad = 18, plus = 25 * u, w = t.W + 2 * pad + plus; t.e.style.width = w + 'px'; t.e.style.height = '58px'; t.e.style.transform = `translate(${sx - w / 2}px,${sy - 29}px) scale(${scale * pressOf(t.w)})`;
      t.bg.style.opacity = t.s.w === W().w ? 0 : f; const lum = mix(t.s.w === W().w ? 181 : 118, 218, f); ink(t, { width: w, x: pad + plus, y: 8, plusX: pad + 8, plusY: 29, plus: f, see: read, dim: mix(lum, 190, f), hi: lum, plusSize: 1.35 }); soft(t.e, 1.4 * (1 - f) * (1 - win(d, 60, 200) * .4));
      fade(t.dot, star * sm(win(d * k, 420, 200)) * mix(.55, 1, win(k, .8, .35))); t.dot.style.transform = `translate(${sx}px,${sy}px) scale(${t.s.w === W().w ? 1.1 : .7})`; t.dot.style.background = grey(t.s.w === W().w ? 218 : 160);
      const s = sm(win(f, .62, .96)); fade(t.mean, s); soft(t.mean, 5 * (1 - s)); t.mean.style.transform = 'translateY(calc(439px - 100%))';
    }
  },
  demo() { arrive(); const n = W().syn.length; mark(1.9, 'Drag'); path(1.9, pt(240, 520), [[.7, -8, 104], [.35, -8, 100]]); mark(3.7, 'Tap'); tap(3.7, pt(290, CY + 245)); mark(5.2, 'Hold'); press(5.2, pt(188, CY + 190), 1.15); mark(7.2, 'Antonyms'); tap(7.2, tabMid(2)); path(9.2, pt(290, 500), [[.55, -116, 50]]); mark(9.2, 'Drag'); mark(10.9, 'Synonyms'); tap(10.9, tabMid(1)); return 12.8; },
};
