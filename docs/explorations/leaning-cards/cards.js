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

/* ---- the word's own cards in one scroll: small, leaning, side to side. Tap one and it grows into today's page ---- */
class LooseCard extends NowCard {
  /* o = 0 the small card, o = 1 exactly today's card. Only synonyms and antonyms need a name: a meaning and an origin say what they are */
  get head() { return this.sec === 'syn' || this.sec === 'ant' ? 49 : 23; }
  draw(P, s) {
    const e = this.e.style; if (P.hide) { e.visibility = 'hidden'; return; } const o = cl(P.o), k = P.w / 327, side = mix(18, 24, o), deep = this.sec === 'syn' || this.sec === 'ant' ? 36 : 28; e.visibility = 'inherit'; e.zIndex = P.z; e.width = P.w.toFixed(2) + 'px'; e.height = P.h.toFixed(2) + 'px'; e.borderRadius = mix(22, 28, o) + 'px'; e.opacity = P.alpha ?? 1;
    e.transform = `translate3d(${(P.x - P.w / 2).toFixed(2)}px,${(P.y - P.h / 2).toFixed(2)}px,0) rotate(${P.lean.toFixed(3)}deg) scale(${(1 - .025 * (P.press ?? 0)).toFixed(4)})`; e.boxShadow = `0 1px 2px rgba(0,0,0,.35), 0 ${mix(6, 10, o)}px 20px rgba(0,0,0,${mix(.5, .3, o)})`;
    this.nm.style.transform = `translate(${side}px,16px)`; fade(this.nm, this.head > 40 ? 1 - win(o, 0, .35) : 0); this.tp.style.transform = `translate(${side}px,${mix(this.head, deep, o)}px) scale(${k})`; this.fo.style.transform = `translate(${side}px,${-mix(20, 30, o)}px) scale(${k})`; fade(this.fo, this.last ? 1 : sm(win(o, .42, .92))); drawChips(this.chips, s, 1); fade(this.shade, 0);
  }
}
const SMALL_W = 244, OPEN_AT = { x: 187.5, y: 455, w: 327, h: 470 }, FLY = [.3, 1], LEANS = [-3, 2.5, -2.5, 3, -3.5, 2.5], arrives = p => sm(win(p, .42, .92));
class WordDeck {
  constructor(host, c, live) {
    host.innerHTML = ''; this.c = c; this.tl = new Time(); this.cards = []; const S = this.S = el('scr'); host.append(S);
    const six = [...DEFS.map(([d, ...x]) => ['def', `<div class="def">${d}</div>`, `<div class="foot">${says(x)}</div>`]), ['syn', chips(SYN)], ['ant', chips(ANT)], ['ori', origin, `<div class="say" style="margin-bottom:12px">Same root</div>${chips(KIN)}`]];
    const set = (box, only) => six.map(([sec, top, foot], i) => { const k = new LooseCard({ id: String(i), sec, title: NAMES[SEC.indexOf(sec)], tops: [top], feet: foot ? [foot] : [], last: i === 5 }); k.i = i; box.append(k.e); return k; });
    const pair = () => [el('a wf up'), el('a wf down')]; this.list = el('a list'); this.tint = el('a tint'); this.host = el('a pagein'); this.page = el('a pagein'); this.over = el('a over'); this.clip = el('a over'); this.fades = pair(); this.clip.append(this.over, ...this.fades);
    S.append(this.list, ...pair(), this.tint, this.host, this.page, this.clip, el('a status', `background-image:url(${IMG.status})`), ...[['s-x', 20], ['s-ask', 207], ['s-save', 259], ['s-edit', 311]].map(([g, x]) => el('key', `left:${x}px`, sym(g, 36))), el('a word', 'left:34px;top:120px', 'Sanguine' + sym('s-speaker', 40)));
    this.small = set(this.list); this.fly = set(this.host); this.lids = set(this.over);
    const flat = [DEFS.map(([d, ...x]) => `<div class="pg" style="inset:0"><div class="def">${d}</div></div><div class="pg" style="inset:0"><div class="foot">${says(x)}</div></div>`).join(''), chips(SYN, 't'), chips(ANT, 't'), `${origin}<div class="foot"><div class="say" style="margin-bottom:12px">Same root</div>${chips(KIN)}</div>`];
    this.cards = SEC.map((s, i) => { const k = new Card({ id: s, sec: s, tab: i, plain: flat[i], W: 327, H: 470 }); this.page.append(k.e); return k; }); this.row = new Row(); S.append(this.row.e); this.row.measure(); this.dots = el('a dots', 'left:361px;top:394px;z-index:40', '<i></i>'.repeat(3)); S.append(this.dots); this.finger = el('a finger'); S.append(this.finger);
    this.tall = this.small.map(k => k.pt[0].firstChild.offsetHeight); this.layout(); if (live) wordDeckHands(this);
  }
  /* each card shows its text and a margin, then the next one lies on it. Straight cards keep their sides */
  layout() { const k = SMALL_W / 327, h = SMALL_W * 470 / 327; let top = 200; this.rest = this.tall.map((n, i) => { const r = { x: i % 2 ? 229 : 146, y: top + h / 2, w: SMALL_W, h, lean: opt.lean === 'on' ? LEANS[i] : 0 }; top += Math.max(104, this.small[i].head + n * k + 22); return r; }); this.max = this.rest.at(-1).y + h / 2 - 734; }
  front() { return null; } next() { return null; } back(t) { this.close(t); } get tabbed() { return this.isOpen(clock); }
  isOpen(t) { return this.tl.p.goal(t) > .5; }
  /* which of the six is open: the first three are the three meanings of the Definition tab */
  at(t) { const z = cl(Math.round(this.tl.z.goal(t)), 0, 3); return z ? z + 2 : cl(Math.round(this.tl.v.goal(t)), 0, 2); }
  draw(t, flow, calm) {
    const T = this.tl, p0 = T.p.at(t), i = this.at(t), y = T.y.at(t), z = T.z.at(t), v = cl(T.v.at(t), -.3, 2.3), py = T.pl.at(t), p = calm ? (p0 > .5 ? 1 : 0) : p0 < .002 ? 0 : cl(p0), alpha = calm ? win(p0, .5, 1) : 1, here = calm ? alpha : arrives(p), whole = p > .9985;
    const s = { v, calm, flow, tile: id => { const o = T.tiles[id]; return o ? [cl(o.f.at(t)), cl(o.k.at(t)), cl(o.p.at(t))] : [0, 0, 0]; } }, at = n => { const r = this.rest[n]; return { ...r, y: r.y - y, o: 0, z: n + 1 }; };
    this.small.forEach((k, n) => { const r = at(n); k.draw({ ...r, press: T.press(k.id).at(t), hide: r.y < -10 || r.y > 990 || (n === i && p > 0 && !calm) }, s); }); fade(this.tint, calm ? win(p0, 0, .5) : sm(win(p, 0, .75)));
    const flying = p > 0 && !whole; this.host.style.display = flying ? '' : 'none'; this.clip.style.display = flying ? '' : 'none'; this.page.style.display = whole ? '' : 'none';
    if (flying) {
      const r = at(i), P = { x: mix(r.x, OPEN_AT.x, p), y: mix(r.y, OPEN_AT.y, p) + py, w: mix(r.w, OPEN_AT.w, p), h: mix(r.h, OPEN_AT.h, p), lean: r.lean * (1 - p), o: p, z: 1 }; this.fly.forEach((k, n) => k.draw({ ...P, hide: n !== i }, s));
      fade(this.over, 1 - win(p, .02, .24)); this.fades.forEach(e => fade(e, 1 - sm(win(p, 0, .42)))); this.lids.forEach((k, n) => k.draw({ ...at(n), hide: n <= i || p > .24 }, s));
      const g = P.lean * Math.PI / 180, C = Math.cos(g), D = Math.sin(g); this.clip.style.clipPath = `polygon(${[[-1, -1], [1, -1], [1, 1], [-1, 1]].map(([a, b]) => { const U = a * (P.w / 2 + 14), V = b * P.h / 2 + (b > 0 ? 26 : 0); return `${(P.x + U * C - V * D).toFixed(1)}px ${(P.y + U * D + V * C).toFixed(1)}px`; }).join(',')})`;
    }
    if (whole) this.cards.forEach((k, n) => { const q = n - z, side = calm ? 0 : q * STEP; k.draw({ x: 187.5 + side, y: 455 + py, w: 327, h: 470, o: 1, lean: 0, k: calm ? 1 : 1 - .04 * Math.min(1, Math.abs(q)), z: 1, hide: Math.abs(q) > .999, alpha: alpha * (calm ? 1 - Math.abs(q) : 1) }, s); });
    const away = here * (1 - win(py, 0, 80)); this.row.draw(z); this.row.e.style.opacity = away; this.row.e.style.visibility = away < .004 ? 'hidden' : 'visible'; this.row.e.style.transform = `translateY(${calm ? 0 : 14 * (1 - here)}px)`;
    fade(this.dots, away * (1 - win(Math.abs(z), .03, .3))); [...this.dots.children].forEach((e, n) => { e.style.background = grey(mix(77, 224, 1 - Math.min(1, Math.abs(n - v)))); });
    const o = cl(T.fo.at(t)); this.finger.style.transform = `translate(${T.fx.at(t)}px,${T.fy.at(t)}px) scale(${mix(1.25, 1, o)})`; fade(this.finger, o);
  }

  open(t, i) { const T = this.tl; T.y.set(t, T.y.at(t)); T.z.set(t, i < 3 ? 0 : i - 2); T.v.set(t, i < 3 ? i : 0); T.pl.set(t, 0); T.p.go(t, 1, ...FLY, 12); T.press(String(i)).go(t, 0, .3, 1); }
  close(t) { const T = this.tl; T.z.set(t, Math.round(T.z.goal(t))); T.v.set(t, Math.round(T.v.goal(t))); T.p.go(t, 0, .28, 1, -12 * T.p.at(t)); T.pl.go(t, 0, .28, 1); }
  /* the scroll follows behind the open page, so the card always has a place to go back to */
  follow(t) { const T = this.tl, r = this.rest[this.at(t)], y = T.y.at(t), top = r.y - r.h / 2 - y; if (top < 196 || top > 520) T.y.set(t, cl(r.y - r.h / 2 - 330, 0, this.max)); }
  tab(t, to) { this.tl.z.go(t, cl(to, 0, 3), ...TAB); this.follow(t); }
  mean(t, to) { this.tl.v.go(t, cl(to, 0, 2), ...TAB); this.follow(t); }
  fling(t, v) { const T = this.tl, y = T.y.at(t), to = y + v * .325; if (y < 0 || y > this.max || to < 0 || to > this.max) T.y.go(t, cl(to, 0, this.max), .5, 1, y < 0 || y > this.max ? 0 : v); else T.y.add({ t, k: 'd', to, r: .325 }); }

  scene() {
    const T = this.tl, M = [[0, 'All cards of the word']], m = 22, name = i => i < 3 ? `meaning ${i + 1}` : NAMES[i - 2];
    const flick = (t, way, v, d = .22) => { const y0 = way > 0 ? 600 : 360, from = T.y.at(t); T.finger(t, 300, y0); for (let k = 1; k <= m; k++) { const s = v * d * .62 * (k / m) ** 1.6; T.fy.set(t + d * k / m, y0 - way * s); T.y.set(t + d * k / m, cl(from + way * s, 0, this.max)); } this.fling(t + d + .001, way * v); T.lift(t + d); };
    const tap = (t, i) => { const r = this.rest[i], y = r.y - r.h / 2 + 90 - T.y.at(t); T.finger(t, r.x, y); T.press(String(i)).go(t - .06, 1, .12, 1); T.lift(t + .05); this.open(t, i); M.push([t, `Tap ${name(i)}`]); };
    const page = (t, way) => { const x0 = 187 - way * 70, d = .24, z = T.z.goal(t); T.finger(t, x0, 600); for (let i = 1; i <= m; i++) { const x = way * 150 * (i / m) ** 1.5; T.fx.set(t + d * i / m, x0 + x); T.z.set(t + d * i / m, z - x / STEP); } this.tab(t + d + .001, z - way); T.lift(t + d); };
    const next = t => { const d = .2, v = T.v.goal(t); T.finger(t, 187, 560); for (let i = 1; i <= m; i++) { const y = 70 * (i / m) ** 1.4; T.fy.set(t + d * i / m, 560 - y); T.v.set(t + d * i / m, v + y / 150); } this.mean(t + d + .001, v + 1); T.lift(t + d); };
    const pull = t => { const d = .28; T.finger(t, 187, 330); for (let i = 1; i <= m; i++) { const y = 135 * (i / m) ** 1.4; T.fy.set(t + d * i / m, 330 + y); T.pl.set(t + d * i / m, y); T.p.set(t + d * i / m, 1 - .15 * Math.min(1, y / 110)); } this.close(t + d + .001); T.lift(t + d); M.push([t, 'Pull down: back to its place']); };
    tap(.9, 1); next(2.1); M.push([2.1, 'Swipe up: meaning 3']); pull(3.3); flick(4.4, 1, 900); M.push([4.4, 'Scroll']); tap(5.7, 3); page(7, -1); M.push([7, 'Swipe: Antonyms']); pull(8.2); flick(9.1, -1, 1500); return M;
  }
}

function wordDeckHands(ph) {
  const S = ph.S; let g = null; const loc = ev => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; }, T = () => ph.tl, band = v => v < 0 ? v * .4 : v > ph.max ? ph.max + (v - ph.max) * .4 : v, stop = (r, n, hi) => { const a = Math.max(0, n - 1), b = Math.min(hi, n + 1); return r < a ? a - (a - r) * .16 : r > b ? b + (r - b) * .16 : r; };
  S.addEventListener('wheel', ev => { if (ph.isOpen(clock)) return; ev.preventDefault(); mine(); T().y.set(clock, cl(T().y.at(clock) + ev.deltaY, 0, ph.max)); say('Scroll'); ui(); }, { passive: false });
  S.addEventListener('pointerdown', ev => {
    if (g) return; const [x, y] = loc(ev); S.setPointerCapture(ev.pointerId); g = { x, y, lx: x, ly: y, lt: performance.now(), vx: 0, vy: 0, open: ph.isOpen(clock) }; mine();
    if (!g.open) { const f = ev.target.closest('.now'), a = T().y.at(clock); g.moving = Math.abs(T().y.at(clock + .02) - a) > 1; T().y.set(clock, a); if (f && !g.moving && y > 196) { g.i = +f.dataset.id; T().press(f.dataset.id).go(clock, 1, .16, 1); } g.y0 = a; }
    else { const chip = ev.target.closest('.chip.new'); if (chip && T().tile(chip.dataset.id).f.goal(clock) < 1) g.wait = setTimeout(() => { if (!g || g.m) return; g.m = 'fill'; g.fill = chip.dataset.id; T().hold(clock, g.fill); say(`Hold “${g.fill}”`); const t0 = clock, look = () => { if (!g || g.m !== 'fill') return; if (clock - t0 < HOLD + .01) { more(); setTimeout(look, 16); return; } g.m = 'kept'; T().keep(clock, g.fill); say('Saved'); ui(); }; setTimeout(look, 16); }, 190); }
  });
  S.addEventListener('pointermove', ev => {
    if (!g || g.m === 'kept' || g.m === 'none') return; const [x, y] = loc(ev), n = performance.now(); if (n > g.lt) { const f = 1000 / (n - g.lt); g.vx = mix(g.vx, (x - g.lx) * f, .6); g.vy = mix(g.vy, (y - g.ly) * f, .6); g.lt = n; g.lx = x; g.ly = y; } const dx = x - g.x, dy = y - g.y;
    if (!g.m || g.m === 'fill') {
      if (Math.hypot(dx, dy) < 8) return; clearTimeout(g.wait); if (g.m === 'fill') T().drop(clock, g.fill); if (g.i !== undefined) T().press(String(g.i)).go(clock, 0, .25, 1); g.ox = dx; g.oy = dy; const side = Math.abs(dx) > Math.abs(dy), z = Math.round(T().z.goal(clock)), v = Math.round(T().v.goal(clock));
      if (!g.open) { g.m = side ? 'none' : 'scroll'; if (g.m === 'scroll') say('Scroll'); } else if (side) { g.m = 'page'; g.z = T().z.at(clock); g.n = z; say('Swipe'); } else if (!z && (dy < 0 || v)) { g.m = 'mean'; g.v = v; say('Next meaning'); } else if (dy > 0) { g.m = 'pull'; say('Pull down'); } else g.m = 'none';
    }
    mine(); more(); if (g.m === 'scroll') T().y.set(clock, band(g.y0 - (dy - g.oy))); if (g.m === 'page') T().z.set(clock, stop(g.z - (dx - g.ox) / STEP, g.n, 3)); if (g.m === 'mean') T().v.set(clock, stop(g.v - (dy - g.oy) / 150, g.v, 2));
    if (g.m === 'pull') { const d = Math.max(0, dy - g.oy); T().pl.set(clock, d < 160 ? d : 160 + (d - 160) * .35); T().p.set(clock, 1 - .15 * Math.min(1, d / 110)); } ui();
  });
  const done = ev => {
    const o = g; g = null; if (!o) return; clearTimeout(o.wait); if (o.i !== undefined) T().press(String(o.i)).go(clock, 0, .3, 1); if (o.m === 'kept' || o.m === 'none') return; mine(); const fresh = performance.now() - o.lt < 90 ? 1 : 0, vx = fresh * o.vx, vy = fresh * o.vy, dx = o.lx - o.x - (o.ox ?? 0), dy = o.ly - o.y - (o.oy ?? 0), way = (v, d, far) => Math.abs(v) > 260 ? (Math.sign(v) === Math.sign(d) ? -Math.sign(v) : 0) : Math.abs(d) > far ? -Math.sign(d) : 0;
    if (o.m === 'fill') T().drop(clock, o.fill); else if (o.m === 'scroll') ph.fling(clock, -vy);
    else if (o.m === 'page') { ph.tab(clock, o.n + way(vx, dx, 98)); say(NAMES[T().z.goal(clock)]); } else if (o.m === 'mean') { ph.mean(clock, o.v + way(vy, dy, 44)); say(`Meaning ${T().v.goal(clock) + 1}`); }
    else if (o.m === 'pull') { if (dy > 110 || vy > 700 && dy > 24) { ph.close(clock); say('Back to its place'); } else { T().p.go(clock, 1, .3, 1); T().pl.go(clock, 0, .3, 1); } }
    else if (ev.type !== 'pointerup') return;
    else if (!o.open) { if (o.i !== undefined) { ph.open(clock, o.i); say('Tap ' + (o.i < 3 ? `meaning ${o.i + 1}` : NAMES[o.i - 2])); } else if (o.moving) ph.fling(clock, 0); }
    else if (o.y > 48 && o.y < 100 && o.x < 70) { ph.close(clock); say('Back to its place'); }
    else if (o.y > 702) { const w = Math.abs(o.x - 187.5) > ph.row.W / 2 ? Math.sign(o.x - 187.5) : 0; if (w) { ph.tab(clock, Math.round(T().z.goal(clock)) + w); say(NAMES[T().z.goal(clock)]); } } ui();
  };
  S.addEventListener('pointerup', done); S.addEventListener('pointercancel', done);
}
