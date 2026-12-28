/* ---- the deck card, drawn at its own size and only ever scaled, as in MiniCard ---- */
const FACE = { w: 327, h: 457.8, room: 263 };
class Face {
  constructor(o) { Object.assign(this, { big: 1, W: FACE.w, H: FACE.h }, o); const e = this.e = el('face a' + (o.word ? ' w' : ''), '', `<div class="ft"><span>${o.title}</span></div><div class="fd">${o.mean}</div><div class="shade"></div>`); e.dataset.id = o.id; [this.t, this.d, this.shade] = e.children; if (o.word && !o.saved) { this.plus = el('fp', '', PLUS); e.append(this.plus); } this.chips = []; }
  paint() {} measure() { const k = this.k = cl(FACE.room / this.t.firstChild.offsetWidth, 32 / 44, 1); this.t.style.fontSize = 44 * k + 'px'; this.t.style.lineHeight = 52.5 * k + 'px'; this.t.style.letterSpacing = -1.1 * k + 'px'; const d = this.ds = Math.max(22, 30 * k); this.d.style.fontSize = d + 'px'; this.d.style.lineHeight = d * 1.2 + 'px'; this.top = 32 + 52.5 * k + 20; this.d.style.top = this.top + 'px'; }
  cast(s) { this.e.style.boxShadow = `0 ${.5 / s}px ${2 / s}px rgba(0,0,0,.35), 0 ${4 / s}px ${14 / s}px rgba(0,0,0,.5)`; }
  draw(P, s) {
    const e = this.e.style; if (P.hide) { e.visibility = 'hidden'; return; } e.visibility = 'inherit'; const k = P.w / FACE.w; e.zIndex = P.z ?? ''; e.opacity = P.alpha ?? 1; e.transform = `translate(${(P.x - FACE.w / 2).toFixed(2)}px,${(P.y - FACE.h / 2).toFixed(2)}px) rotate(${P.lean.toFixed(3)}deg) scale(${(k * (1 - .03 * (P.press ?? 0))).toFixed(5)})`; const c = Math.round(k * 50); if (c !== this.c0) { this.c0 = c; this.cast(k); }
    this.shade.style.opacity = P.dim ?? 0; if (this.word) { const f = this.saved ? 1 : s.tile(this.id)[0], g = f * 112 - 12, t = this.t.firstChild.style; t.backgroundImage = f >= 1 ? 'linear-gradient(#e0e0e0,#e0e0e0)' : `linear-gradient(90deg,#e0e0e0 ${g}%,#8f8f8f ${g + 12}%)`; if (this.plus) { const q = s.tile(this.id)[1]; this.plus.style.opacity = 1 - q; this.plus.style.transform = `scale(${mix(1, .4, q)})`; } }
  }
}

/* ---- a section card as it looks now: grey, only text. Small = the same card, scaled; only its name keeps its size ---- */
class NowCard {
  constructor(o) { Object.assign(this, o); const e = this.e = el('card a now'); e.dataset.id = o.id; e.innerHTML = `<div class="tp" style="width:291px">${o.tops.map(h => `<div class="pt">${h}</div>`).join('')}</div><div class="fo" style="width:279px">${o.feet.map(h => `<div class="pf">${h}</div>`).join('')}</div><div class="nm">${mark(o.sec)}<span>${o.title}</span></div><div class="shade"></div>`; [this.tp, this.fo, this.nm, this.shade] = e.children; this.pt = [...this.tp.children]; this.pf = [...this.fo.children]; this.chips = chipsIn(e); }
  paint() {} measure() {}
  draw(P, s) {
    const e = this.e.style, o = cl(P.o); if (P.hide) { e.visibility = 'hidden'; return; } e.visibility = 'visible'; e.zIndex = P.z; e.width = P.w.toFixed(2) + 'px'; e.height = P.h.toFixed(2) + 'px'; e.borderRadius = mix(P.r, 28, o) + 'px'; e.opacity = P.alpha ?? 1;
    e.transform = `translate3d(${(P.x - P.w / 2).toFixed(2)}px,${(P.y - P.h / 2).toFixed(2)}px,0) rotate(${P.lean.toFixed(3)}deg) scale(${(1 + .035 * (P.press ?? 0)).toFixed(4)})`; const k = P.w / this.W, pad = mix(P.side, 24, o), up = mix(P.side - 1, 24, o);
    this.nm.style.transform = `translate(${pad}px,${up}px) scale(${mix(P.n ?? 1, 1, o)})`; this.nm.style.color = grey(mix(214, 143, o)); this.tp.style.transform = `translate(${pad}px,${up + 22 + mix(9, 14, o)}px) scale(${k})`; this.fo.style.transform = `translate(${pad}px,${-mix(P.side, 30, o)}px) scale(${k})`;
    const roll = (x, d, far) => { const a = sm(1 - win(Math.abs(d), .06, .72)); x.style.transform = `translateY(${s.calm ? 0 : cl(d, -1, 1) * far}px)`; fade(x, a); soft(x, s.calm ? 1 : a, 6); }, v = this.sec === 'def' ? s.v : 0; this.pt.forEach((x, i) => roll(x, i - v, 76)); this.pf.forEach((x, i) => roll(x, i - v, 48)); drawChips(this.chips, s, 1); this.shade.style.opacity = P.dim ?? 0;
  }
}

/* ---- the deck in one scroll ---- */
const LAY = {
  one: { n: 1, w: 327, top: 174, step: 0 },
  lean2: { n: 2, w: 172, x: [98, 277], top: 122, step: 212, off: [0, 44], lean: [-3.5, 3, 3, -4, -2, 4, 4, -2.5], dx: [0, 2, 5, -4, -3, 0, 3, -3] }, flat2: { n: 2, w: 159.5, x: [99.75, 275.25], top: 122, step: 239, off: [0, 0] },
  lean3: { n: 3, w: 120, x: [66, 187.5, 309], top: 122, step: 150, off: [0, 26, 6], lean: [-4, 2.5, 4, 3, -3.5, -2.5, -2.5, 4, 3], dx: [0, 0, 0, 3, -3, -3, -2, 2, 2] }, flat3: { n: 3, w: 103, x: [71.5, 187.5, 303.5], top: 122, step: 157, off: [0, 0, 0] },
};
const BIG = { x: 187.5, y: 455, w: 327, h: 470 }, FLAG = l => MARKS[l], lead = p => 1 - Math.pow(Math.max(0, 1 - p), 1.29), leaves = p => 1 - sm(win(p, 0, .42)), arrives = p => sm(win(p, .42, .92)), FLY = [.3, 1];
class DeckPhone {
  constructor(host, c, live) {
    host.innerHTML = ''; this.c = c; this.tl = new Time(); const S = this.S = el('scr deck'); host.append(S); this.cards = [];
    this.pile = ['far', 'near'].map((n, i) => { const e = el('a pic', `background-image:url(${IMG[n]});left:0;top:150px;width:375px;height:506px;transform-origin:50% 481.8px;transform:translateY(${i ? 11 : 22}px) scale(${i ? .89 : .78})`); S.append(e); return e; });
    this.list = el('a list'); S.append(this.list); this.faces = DECK.map((w, i) => { const f = new Face({ id: String(i), title: w[0], mean: w[1] }); f.i = i; this.list.append(f.e); return f; }); this.faces.forEach(f => f.measure());
    const pair = () => [el('a df up'), el('a df down')]; this.low = pair(); this.fades = pair(); this.over = el('a over'); this.clip = el('a over'); this.clip.append(this.over, ...this.fades); this.bars = [['d-lead', 20, 52, 48, 48], ['d-title', 136, 67.7, 102.7, 17.7], ['d-plus', 307, 52, 48, 48], ['d-cards', 20, 710, 56, 56], ['d-shuffle', 123.7, 706, 128, 64], ['d-study', 299, 710, 56, 56]].map(([n, x, y, w, h]) => el('a pic', `background-image:url(${IMG[n]});left:${x}px;top:${y}px;width:${w}px;height:${h}px`)); this.tint = el('a tint'); 
    this.keys = [['s-x', 20], ['s-ask', 207], ['s-save', 259], ['s-edit', 311]].map(([g, x]) => el('key', `left:${x}px`, sym(g, 36))); this.host = el('a pagein'); this.word = el('a fly', '', '<span></span>'); this.speaker = el('a spk', '', sym('s-speaker', 40)); /* the card in flight lies under the deck's fades and keys, so it can leave and land without a jump */
    S.append(...this.low, this.tint, this.host, this.word, this.clip, ...this.bars, ...this.keys, this.speaker, el('a status', `background-image:url(${IMG.status});z-index:80`));
    this.finger = el('a finger'); S.append(this.finger); this.layout(); this.built = -1; if (live) deckHands(this);
  }
  lay() { return LAY[this.c === 'deckToday' ? 'one' : (opt.lean === 'on' ? 'lean' : 'flat') + opt.across]; }
  layout() { const L = this.L = this.lay(), h = L.w * FACE.h / FACE.w; this.rest = this.faces.map((_, i) => { const r = Math.floor(i / L.n), c = i % L.n; return L.n === 1 ? { x: 187.5, y: L.top + h / 2, w: L.w, h, lean: 0 } : { x: L.x[c] + (L.dx ? L.dx[i % L.dx.length] : 0), y: L.top + h / 2 + r * L.step + L.off[c], w: L.w, h, lean: L.lean ? L.lean[i % L.lean.length] : 0 }; }); this.max = L.n === 1 ? 0 : Math.max(0, Math.max(...this.rest.map(r => r.y)) + h / 2 - 690); this.pile.forEach(e => fade(e, L.n === 1 ? 1 : 0)); }
  /* the word page of one word, built when it is needed */
  build(i) {
    if (this.built === i) return; this.built = i; const [w, d, x, syn, ant, lang, from, kin] = DECK[i], none = n => `<div class="org none">No ${n} yet. <u>Find</u> ${n} or <u>add</u> your own</div>`, key = lang === 'Latin' ? 'Latin' : lang; this.host.innerHTML = '';
    const origin = `<div class="org">From <span class="root"><svg viewBox="0 0 26 26" aria-hidden="true">${FLAG(key)}</svg><b>${lang}</b></span> ${from}</div>${kin.length ? `<div class="foot"><div class="say" style="margin-bottom:12px">Same root</div>${chips(kin)}</div>` : ''}`;
    const flat = [`<div class="pg" style="inset:0"><div class="def">${d}</div></div><div class="pg" style="inset:0"><div class="foot">${says([x])}</div></div>`, syn.length ? chips(syn, 't') : none('synonyms'), ant.length ? chips(ant, 't') : none('antonyms'), origin];
    this.cards = SEC.map((s, n) => { const c = new Card({ id: 'p' + s, sec: s, tab: n, plain: flat[n], W: 327, H: 470 }); this.host.append(c.e); return c; }); this.row = new Row(); this.host.append(this.row.e); this.row.measure(); const first = this.cards[0]; first.def = first.e.querySelector('.def'); first.ft = first.e.querySelector('.foot'); this.grain = el('fgrain'); first.e.prepend(this.grain);
    this.word.firstChild.textContent = w; this.ww = this.word.firstChild.offsetWidth; const f = this.faces[i]; first.def.style.width = Math.min(279, FACE.room / f.ds * 28) + 'px';
    /* the cards that lie on top of this one: they come back over it as it lands */
    this.over.innerHTML = ''; this.lids = this.L.step && this.L.step < this.rest[0].h ? DECK.map((w, n) => n).filter(n => n > i && Math.abs(this.rest[n].y - this.rest[i].y) < this.rest[0].h + 12).map(n => { const l = new Face({ id: 'l' + n, title: DECK[n][0], mean: DECK[n][1] }); l.n = n; this.over.append(l.e); l.measure(); return l; }) : [];
  }
  front() { return null; } next() { return null; } back(t) { this.close(t); } get tabbed() { return this.isOpen(clock); }
  isOpen(t) { return this.tl.p.goal(t) > .5; }
  draw(t, flow, calm) {
    const T = this.tl, p0 = T.p.at(t), i = T.w.goal(t), y = T.y.at(t), z = T.z.at(t), pull = T.pl.at(t), p = calm ? (p0 > .5 ? 1 : 0) : p0 < .002 ? 0 : cl(p0), alpha = calm ? win(p0, .5, 1) : 1, gone = calm ? 1 - win(p0, 0, .5) : leaves(p), here = calm ? alpha : arrives(p); this.list.style.transform = `translateY(${(-y).toFixed(2)}px)`;
    const s = { v: 0, calm, flow, tile: id => { const o = T.tiles[id]; return o ? [cl(o.f.at(t)), cl(o.k.at(t)), cl(o.p.at(t))] : [0, 0, 0]; } };
    this.faces.forEach((f, n) => { const r = this.rest[n], out = this.L.n === 1 ? n !== i : r.y - y < -160 || r.y - y > 980; f.draw({ ...r, z: n + 1, hide: out || (n === i && p > 0 && !calm), press: T.press(f.id).at(t) }, s); });
    fade(this.tint, calm ? 1 - gone : sm(win(p, 0, .75))); this.bars.forEach(e => fade(e, gone)); this.keys.forEach(e => fade(e, here)); const many = this.L.n === 1 ? 0 : 1; this.low.forEach(e => fade(e, many)); this.fades.forEach(e => fade(e, many * gone)); this.clip.style.display = p > 0 ? '' : 'none'; fade(this.over, p > 0 && !calm ? 1 - win(p, .02, .24) : 0);
    this.host.style.display = p > 0 ? '' : 'none'; fade(this.word, p > 0 ? alpha : 0); fade(this.speaker, here); if (p > 0) {
      this.build(i); const f = this.faces[i], r = this.rest[i], k = r.w / FACE.w, a = lead(p), py = pull, cx = mix(r.x, BIG.x, p), cy = mix(r.y - y, BIG.y, p) + py, w = mix(r.w, BIG.w, p), h = mix(r.h, BIG.h, p), lean = r.lean * (1 - p), fly = p < .999, at = fly ? Math.round(cl(z, 0, 3)) : 0;
      this.cards.forEach((c, n) => { const q = n - z; if (n) c.draw({ x: 187.5 + q * STEP, y: 455 + py, w: 327, h: 470, o: 1, lean: 0, k: 1 - .04 * Math.min(1, Math.abs(q)), z: 1, hide: Math.abs(q) > .999 || fly, alpha }, s); if (n) { c.e.style.background = ''; c.e.style.boxShadow = ''; } });
      const c = this.cards[0], q = at - z, e = c.e.style; c.draw({ x: cx + q * STEP, y: cy, w, h, o: 1, r: 28, lean, k: 1 - .04 * Math.min(1, Math.abs(q)), z: 1, hide: Math.abs(q) > .999, alpha }, s); e.borderRadius = mix(28 * k, 28, p) + 'px'; e.background = grey(mix(33, 38, p)); { const g = lean * Math.PI / 180, C = Math.cos(g), S = Math.sin(g), X = cx + q * STEP; this.clip.style.clipPath = `polygon(${[[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([a, b]) => { const U = a * (w / 2 + 14), V = b * h / 2 + (b > 0 ? 26 : 0); return `${(X + U * C - V * S).toFixed(1)}px ${(cy + U * S + V * C).toFixed(1)}px`; }).join(',')})`; } fade(this.grain, 1 - p); e.boxShadow = `0 ${mix(4, 10, p)}px ${mix(14, 20, p)}px rgba(0,0,0,${mix(.5, .3, p)})`;
      const ds = mix(k * f.ds / 28, 1, p); c.def.style.transform = `translate(${mix(32 * k - 24, 0, p)}px,${mix(f.top * k - 28, 0, p)}px) scale(${ds})`; c.def.style.color = grey(mix(143, 189, p)); fade(c.ft, at ? 0 : arrives(p));
      /* closed from another section: that section leaves the card first, then the meaning comes back */
      fade(c.def, at ? 1 - win(p, .4, .62) : 1); if (at) { const k = this.cards[at]; k.draw({ x: cx + q * STEP, y: cy, w, h, o: 1, lean, z: 2, alpha: win(p, .6, .84) }, s); k.e.style.background = 'none'; k.e.style.boxShadow = 'none'; } if (p < .24) this.lids.forEach(l => { const q = this.rest[l.n]; l.draw({ ...q, y: q.y - y, z: l.n }, s); });
      /* the word leaves the card a little ahead of it and becomes the title */
      const g = r.lean * Math.PI / 180, dx = (32 - FACE.w / 2) * k, dy = (32 - FACE.h / 2) * k, x0 = r.x + dx * Math.cos(g) - dy * Math.sin(g), y0 = r.y - y + dx * Math.sin(g) + dy * Math.cos(g), end = Math.min(40 / 44, 262 / this.ww); const wx = mix(x0, 34, a), wy = mix(y0, 120, a) + py, ws = mix(k * f.k, end, a); this.word.style.transform = `translate(${wx.toFixed(2)}px,${wy.toFixed(2)}px) rotate(${(r.lean * (1 - a)).toFixed(3)}deg) scale(${ws.toFixed(5)})`; this.speaker.style.transform = `translate(${wx + this.ww * ws + 12}px,${wy + 4}px)`;
      this.row.draw(z); this.row.e.style.opacity = here * (1 - win(pull, 0, 80)); this.row.e.style.transform = `translateY(${calm ? 0 : 14 * (1 - here)}px)`;
    }
    const o = cl(T.fo.at(t)); this.finger.style.transform = `translate(${T.fx.at(t)}px,${T.fy.at(t)}px) scale(${mix(1.25, 1, o)})`; fade(this.finger, o);
  }

  open(t, i) { const T = this.tl; T.y.set(t, T.y.at(t)); T.w.set(t, i); T.z.set(t, 0); T.pl.set(t, 0); T.p.go(t, 1, ...FLY, 12); T.press(String(i)).go(t, 0, .3, 1); }
  close(t) { const T = this.tl; T.p.go(t, 0, .28, 1, -12 * T.p.at(t)); T.pl.go(t, 0, .28, 1); }
  fling(t, v) { const T = this.tl, y = T.y.at(t), to = y + v * .325; if (y < 0 || y > this.max || to < 0 || to > this.max) T.y.go(t, cl(to, 0, this.max), .5, 1, y < 0 || y > this.max ? 0 : v); else T.y.add({ t, k: 'd', to, r: .325 }); }
  near(t, x, y) { const d = this.rest.map((r, i) => Math.hypot(r.x - x, r.y - T0(this, t) - y)); return d.indexOf(Math.min(...d)); }
  tab(t, to) { this.tl.z.go(t, cl(to, 0, 3), ...TAB); }
  scene() {
    const T = this.tl, M = [[0, 'The whole deck']], one = this.L.n === 1; if (one) T.w = new Track(3);
    const flick = (t, way, v, d = .22) => { const y0 = way > 0 ? 560 : 330, m = 20, from = T.y.at(t); T.finger(t, 210, y0); for (let k = 1; k <= m; k++) { const s = v * d * .62 * (k / m) ** 1.6; T.fy.set(t + d * k / m, y0 - way * s); T.y.set(t + d * k / m, cl(from + way * s, 0, this.max)); } this.fling(t + d + .001, way * v); T.lift(t + d); };
    const tap = (t, i) => { const r = this.rest[i]; T.finger(t, r.x, r.y - T.y.at(t)); T.press(String(i)).go(t - .06, 1, .12, 1); T.lift(t + .05); this.open(t, i); }, page = (t, way) => { const x0 = 187 - way * 70, m = 22, d = .24, z = T.z.goal(t); T.finger(t, x0, 470); for (let i = 1; i <= m; i++) { const x = way * 150 * (i / m) ** 1.5; T.fx.set(t + d * i / m, x0 + x); T.z.set(t + d * i / m, z - x / STEP); } T.z.go(t + d + .001, z - way, ...TAB); T.lift(t + d); };
    const pull = t => { const m = 22, d = .3; T.finger(t, 187, 330); for (let i = 1; i <= m; i++) { const y = 135 * (i / m) ** 1.4; T.fy.set(t + d * i / m, 330 + y); T.pl.set(t + d * i / m, y); T.p.set(t + d * i / m, 1 - .15 * Math.min(1, y / 110)); } this.close(t + d + .001); T.lift(t + d); };
    if (!one) { flick(.7, 1, 1500); M.push([.7, 'Scroll']); } const at = one ? 3 : this.near(2.3, 270, 420); tap(2.3, at); M.push([2.3, `Tap ${DECK[at][0]}`]); page(3.9, -1); M.push([3.9, 'Swipe: Synonyms']); T.finger(5.3, 60, 738); T.lift(5.35); this.tab(5.3, 0); M.push([5.3, 'Tab: Definition']); pull(6.4); M.push([6.4, 'Pull down: back to its place']); if (!one) { flick(7.9, -1, 1900); M.push([7.9, 'Scroll back']); }
    return M;
  }
}
const T0 = (ph, t) => ph.tl.y.at(t);

function deckHands(ph) {
  const S = ph.S; let g = null; const loc = ev => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; }, T = () => ph.tl, soft = v => v < 0 ? v * .4 : v > ph.max ? ph.max + (v - ph.max) * .4 : v;
  S.addEventListener('wheel', ev => { if (ph.isOpen(clock) || ph.L.n === 1) return; ev.preventDefault(); mine(); T().y.set(clock, cl(T().y.at(clock) + ev.deltaY, 0, ph.max)); say('Scroll'); ui(); }, { passive: false });
  S.addEventListener('pointerdown', ev => {
    if (g) return; const [x, y] = loc(ev); S.setPointerCapture(ev.pointerId); g = { x, y, lx: x, ly: y, lt: performance.now(), vx: 0, vy: 0, open: ph.isOpen(clock) }; mine();
    if (!g.open) { const f = ev.target.closest('.face'), a = T().y.at(clock), b = T().y.at(clock + .02); g.moving = Math.abs(b - a) > 1; T().y.set(clock, a); if (f && !g.moving && y < 700) { g.i = +f.dataset.id; T().press(f.dataset.id).go(clock, 1, .16, 1); } g.y0 = T().y.at(clock); }
    else { const chip = ev.target.closest('.chip.new'); if (chip && T().tile(chip.dataset.id).f.goal(clock) < 1) g.wait = setTimeout(() => { if (!g || g.m) return; g.m = 'fill'; g.fill = chip.dataset.id; T().hold(clock, g.fill); say(`Hold “${g.fill}”`); const t0 = clock, look = () => { if (!g || g.m !== 'fill') return; if (clock - t0 < HOLD + .01) { more(); setTimeout(look, 16); return; } g.m = 'kept'; T().keep(clock, g.fill); say('Saved'); ui(); }; setTimeout(look, 16); }, 190); }
  });
  S.addEventListener('pointermove', ev => {
    if (!g || g.m === 'kept' || g.m === 'none') return; const [x, y] = loc(ev), n = performance.now(); if (n > g.lt) { const f = 1000 / (n - g.lt); g.vx = mix(g.vx, (x - g.lx) * f, .6); g.vy = mix(g.vy, (y - g.ly) * f, .6); g.lt = n; g.lx = x; g.ly = y; } const dx = x - g.x, dy = y - g.y;
    if (!g.m || g.m === 'fill') { if (Math.hypot(dx, dy) < 8) return; clearTimeout(g.wait); if (g.m === 'fill') T().drop(clock, g.fill); if (g.i !== undefined) T().press(String(g.i)).go(clock, 0, .25, 1); g.ox = dx; g.oy = dy; const side = Math.abs(dx) > Math.abs(dy); if (!g.open) { g.m = side || ph.L.n === 1 ? 'none' : 'scroll'; if (g.m === 'scroll') say('Scroll'); } else if (side) { g.m = 'page'; g.z = T().z.at(clock); g.n = Math.round(T().z.goal(clock)); say('Swipe'); } else if (dy > 0) { g.m = 'pull'; say('Pull down'); } else g.m = 'none'; }
    mine(); more(); if (g.m === 'scroll') T().y.set(clock, soft(g.y0 - (dy - g.oy))); if (g.m === 'page') { const r = g.z - (dx - g.ox) / STEP, lo = Math.max(0, g.n - 1), hi = Math.min(3, g.n + 1); T().z.set(clock, r < lo ? lo - (lo - r) * .16 : r > hi ? hi + (r - hi) * .16 : r); }
    if (g.m === 'pull') { const d = Math.max(0, dy - g.oy); T().pl.set(clock, d < 160 ? d : 160 + (d - 160) * .35); T().p.set(clock, 1 - .15 * Math.min(1, d / 110)); } ui();
  });
  const done = ev => {
    const o = g; g = null; if (!o) return; clearTimeout(o.wait); if (o.i !== undefined) T().press(String(o.i)).go(clock, 0, .3, 1); if (o.m === 'kept' || o.m === 'none') return; mine(); const fresh = performance.now() - o.lt < 90 ? 1 : 0, vx = fresh * o.vx, vy = fresh * o.vy, dx = o.lx - o.x - (o.ox ?? 0), dy = o.ly - o.y - (o.oy ?? 0);
    if (o.m === 'fill') T().drop(clock, o.fill); else if (o.m === 'scroll') ph.fling(clock, -vy);
    else if (o.m === 'page') { const way = Math.abs(vx) > 260 ? (Math.sign(vx) === Math.sign(dx) ? -Math.sign(vx) : 0) : Math.abs(dx) > 98 ? -Math.sign(dx) : 0; ph.tab(clock, o.n + way); say(NAMES[T().z.goal(clock)]); }
    else if (o.m === 'pull') { if (dy > 110 || vy > 700 && dy > 24) { ph.close(clock); say('Back to its place'); } else { T().p.go(clock, 1, .3, 1); T().pl.go(clock, 0, .3, 1); } }
    else if (ev.type !== 'pointerup') return;
    else if (!o.open) { if (o.i !== undefined) { ph.open(clock, o.i); say(`Tap ${DECK[o.i][0]}`); } else if (o.moving) ph.fling(clock, 0); }
    else if (o.y > 48 && o.y < 100 && o.x < 70) { ph.close(clock); say('Back to its place'); }
    else if (o.y > 702) { const w = Math.abs(o.x - 187.5) > ph.row.W / 2 ? Math.sign(o.x - 187.5) : 0; if (w) { ph.tab(clock, Math.round(T().z.goal(clock)) + w); say(NAMES[T().z.goal(clock)]); } } ui();
  };
  S.addEventListener('pointerup', done); S.addEventListener('pointercancel', done);
}
