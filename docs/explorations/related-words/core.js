/* ---------- words ---------- */
const WORDS = {
  many: { w: 'Sanguine', def: 'Cheerfully hopeful, even when things look bad.', ex: ['She stayed *sanguine* all through the trial.', 'He took a *sanguine* view of his debts.'], ori: 'From {la|Latin} sanguis, blood, which was once thought to make people cheerful.',
    lines: [['She stayed', 'all through the trial.'], ['Everyone noticed his', 'face.']], syn: [['Hopeful', 0, 1], ['Optimistic', 0], ['Buoyant', 0], ['Confident', 0, 1], ['Assured', 0], ['Ruddy', 1, 1], ['Florid', 1], ['Rosy', 1]], ant: [['Despondent', 0], ['Pessimistic', 0], ['Gloomy', 0, 1], ['Pallid', 1], ['Wan', 1]], pairs: [['Hopeful', 'Despondent'], ['Optimistic', 'Pessimistic'], ['Buoyant', 'Gloomy'], ['Ruddy', 'Pallid'], ['Rosy', 'Wan']] },
  few: { w: 'Petulance', def: 'Childish impatience or sulkiness; testiness.', ex: ['He slammed the door in a fit of *petulance*.'], ori: 'From {fr|French} pétulance, from {la|Latin} petulans, bold, always pushing.',
    lines: [['Her sudden', 'surprised no one.']], syn: [['Sulkiness', 0, 1], ['Irritability', 0], ['Pique', 0]], ant: [['Patience', 0]], pairs: [['Sulkiness', 'Patience'], ['Irritability', null], ['Pique', null]] },
};
const MEAN = { Hopeful: 'Expecting that something good will happen.', Buoyant: 'Cheerful and full of hope.', Optimistic: 'Hopeful that things will turn out well.', Confident: 'Sure that things will go well.', Assured: 'Confident and certain.', Ruddy: 'Having a healthy red colour.', Florid: 'Red in the face; flushed.', Rosy: 'Pink, or full of hope.', Despondent: 'Low in spirits from loss of hope.', Gloomy: 'Dark and sad, without hope.', Pallid: 'Unusually pale, often from poor health.', Wan: 'Pale and tired-looking.', Pessimistic: 'Expecting the worst.', Sulkiness: 'Silent bad temper.', Irritability: 'The state of being quick to get annoyed.', Pique: 'Annoyance at a small slight.', Patience: 'The ability to wait calmly.' };
const TABS = ['Definition', 'Synonyms', 'Antonyms', 'Origin'];
const burst = 'M' + Array.from({ length: 16 }, (_, k) => { const a = Math.PI * k / 8 - Math.PI / 2, r = k % 2 ? 13.5 : 21; return (24 + Math.cos(a) * r).toFixed(2) + ' ' + (24 + Math.sin(a) * r).toFixed(2); }).join('L') + 'Z', wave = y => `<path fill="none" stroke="currentColor" stroke-width="6.6" stroke-linecap="round" stroke-linejoin="round" d="M8 ${y}l8-8 8 8 8-8 8 8"/>`, tri = (x, y) => `<path d="M${x} ${y + 7.875}l9.5-15.75h-19z"/>`;
const MARK = [`<path d="${burst}"/>`, wave(20.5) + wave(35.5), '<path d="M22.5 9A15 15 0 0 0 22.5 39ZM25.5 9A15 15 0 0 1 25.5 39Z"/>', tri(24, 15.125) + tri(13.5, 32.875) + tri(34.5, 32.875)].map(p => `<svg width="19" height="19" viewBox="3 3 42 42" fill="currentColor">${p}</svg>`);
const PLUS = '<svg viewBox="0 0 13 13" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M6.5 1.1v10.8M1.1 6.5h10.8"/></svg>', ARMS = '<svg class="pl" viewBox="0 0 24 24"><path d="M6.6 12h10.8M12 6.6v10.8"/></svg>';

/* ---------- maths ---------- */
const $ = i => document.getElementById(i), cl = (x, a = 0, b = 1) => Math.min(b, Math.max(a, x)), mix = (a, b, t) => a + (b - a) * t, win = (x, a, b) => cl((x - a) / (b - a)), sm = x => { x = cl(x); return x * x * (3 - 2 * x); }, grey = v => { v = Math.round(v); return `rgb(${v},${v},${v})`; };
const H = 1 / 240, STEP = 351, P = 24, CY = 220, CW = 327, CH = 470, TY = 714, R = .32;
/* a spring: response in seconds, bounce 0 to 1, as in SwiftUI */
const sp = (x, r = R, b = 0) => ({ x, v: 0, to: x, r, b });
const run = s => { const w = 6.28318 / s.r; s.v += (-w * w * (s.x - s.to) - 2 * (1 - s.b) * w * s.v) * H; s.x += s.v * H; }, still = (s, e = .002) => Math.abs(s.x - s.to) < e && Math.abs(s.v) < e * 20;
const pull = (x, lo, hi, k = .16) => x < lo ? lo - (lo - x) * k : x > hi ? hi + (x - hi) * k : x;
const wide = {}, tw = (text, px, ls = 0, weight = 600) => wide[text + px + ls + weight] ??= (() => { const e = document.createElement('span'); e.style.cssText = `position:absolute;visibility:hidden;white-space:nowrap;font:${weight} ${px}px -apple-system,BlinkMacSystemFont,system-ui;letter-spacing:${ls}px`; e.textContent = text; document.body.append(e); const w = e.getBoundingClientRect().width; e.remove(); return w; })();

/* ---------- the page's state. It is plain data, stepped 240 times a second from a list of touches, so any moment can be rebuilt. ---------- */
const opt = { c: 'line', speed: '1', word: 'many', calm: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'on' : 'off' }, q0 = new URLSearchParams(window.__Q ?? location.search);
for (const k in opt) if (q0.get(k)) opt[k] = q0.get(k);
const calm = () => opt.calm === 'on', W = () => WORDS[opt.word], other = () => S.far ?? S.a + Math.sign(S.o.x || S.o.to), here = () => Math.abs(S.o.x) < .5 ? S.a : other(), rel = i => i === 1 || i === 2, listOf = i => i === 2 ? W().ant : W().syn, senseOf = w => [...W().syn, ...W().ant].find(x => x[0] === w)?.[1] ?? 0;
let C, S, V, log = [], snaps = [], marks = [], end = 1, own = false, playing = false;
function fresh() {
  S = { n: 0, li: 0, a: 0, o: sp(0), far: null, on: [1, 0, 0, 0].map(x => sp(x, .24)), q: 0, ptr: null, hold: {}, sheet: sp(0, .4), found: sp(0, .45), foundAt: 0, look: null, fx: 187, fy: 500, fo: sp(0, .16), tilt: sp(0, .8), c: {} };
  for (const [w, , on] of [...W().syn, ...W().ant]) S.hold[w] = { press: sp(0, .16), ring: 0, saved: sp(on ? 1 : 0, .35), at: 0 };
  C.init?.(S); snaps = [];
}
const time = () => S.n * H;
function goSec(i, push = 9) {
  if (S.o.to) { const b = other(), s = S.o.to; S.a = b; S.o.x -= s; S.far = null; S.o.to = 0; }
  if (i === S.a) { S.o.to = 0; return; }
  const s = Math.sign(i - S.a); if (S.o.x * s < 0) S.o.x = 0; S.far = Math.abs(i - S.a) > 1 ? i : null; S.o.to = s;
  const pair = rel(i) && rel(S.a) && C.shared; S.o.r = pair && C.flight || R; S.o.v = pair && C.flight ? 0 : s * push; C.leave?.(S, S.a, i);
}
function apply(e) {
  const t = time(), p = S.ptr;
  if (e.k === 'tilt') { S.tilt.to = e.to; return; }
  if (e.k === 'down') {
    const [x, y] = e.at ? e.at(S) : [e.x, e.y], n = S.ptr = { x, y, x0: x, y0: y, t0: t, lt: t, vx: 0, vy: 0, w: null, zone: null, lock: null, held: false }; S.fx = x; S.fy = y; S.fo.to = e.own ? 0 : 1;
    if (S.sheet.to === 1) n.zone = 'sheet'; else if (y >= TY - 6 && y <= TY + 54) n.zone = 'tab';
    else if (y >= CY && y <= CY + CH) { n.zone = 'card'; if (rel(here())) { n.w = C.hit(S, x - P, y - CY); C.down?.(S, n); if (n.w) { S.hold[n.w].press.to = 1; } } }
    return;
  }
  if (!p) return;
  if (e.k === 'move') {
    const x = e.x ?? p.x0 + e.dx, y = e.y ?? p.y0 + e.dy, dt = Math.max(H, t - p.lt), k = 1 - Math.exp(-dt / .028); p.vx = mix(p.vx, (x - p.x) / dt, k); p.vy = mix(p.vy, (y - p.y) / dt, k); p.lt = t; p.x = x; p.y = y; S.fx = x; S.fy = y;
    const dx = x - p.x0, dy = y - p.y0;
    if (!p.lock) {
      if (Math.hypot(dx, dy) < 8) return; p.lock = Math.abs(dx) > Math.abs(dy) ? 'x' : 'y'; p.ox = dx; p.oy = dy; if (p.w) S.hold[p.w].press.to = 0;
      if (p.zone === 'card' && rel(here()) && !p.held && C.claim?.(S, p)) { p.mine = true; C.grab?.(S, p); }
      else if (p.lock === 'x' && p.zone !== 'sheet' && p.zone && !p.held) { if (S.o.to && Math.abs(S.o.x) > .5) { const b = other(), s = S.o.to; S.a = b; S.o.x -= s; S.far = null; } S.o.to = 0; p.sec = true; p.from = S.o.x; }
    }
    if (p.mine) C.drag(S, p, dx - p.ox, dy - p.oy);
    else if (p.sec) { S.o.x = pull(p.from - (dx - p.ox) / STEP, S.a ? -1 : 0, S.a < 3 ? 1 : 0); S.o.v = 0; S.o.to = 0; if (S.far !== null) S.far = null; }
    return;
  }
  /* up */
  S.ptr = null; S.fo.to = 0; if (p.w) S.hold[p.w].press.to = 0; const vx = t - p.lt > .09 ? 0 : p.vx, vy = t - p.lt > .09 ? 0 : p.vy;
  if (p.mine) { C.end?.(S, p, e.cancel ? 0 : vx, e.cancel ? 0 : vy); return; }
  if (p.sec) { const go = S.o.x - vx / STEP * .12, s = Math.sign(go), ok = Math.abs(go) > .32 && S.o.x * s > 0 && S.a + s >= 0 && S.a + s <= 3; S.o.r = R; S.o.b = 0; S.o.to = ok ? s : 0; S.o.v = cl(-vx / STEP, -9, 9); if (ok) C.leave?.(S, S.a, S.a + s); return; }
  if (p.lock || p.held || e.cancel || t - p.t0 > .35) { C.lift?.(S, p); return; }
  if (p.zone === 'sheet') { if (p.y < 812 - 8 - 556) S.sheet.to = 0; else if (p.y > 730 && p.x > 187 && S.found.x > .6) { S.sheet.to = 0; const h = S.hold[S.look]; h.at = t + .25; } else if (p.y > 730) S.sheet.to = 0; return; }
  if (p.zone === 'tab') { const i = tabAt(p.x); if (i !== null) goSec(i); return; }
  if (p.zone === 'card' && rel(here())) C.tap(S, p.w, p.x - P, p.y - CY);
}
function lookUp(w) { S.look = w; S.sheet.to = 1; S.found.x = S.found.v = S.found.to = 0; S.foundAt = time() + 1.3; }
function advance() {
  while (log[S.li] && log[S.li].n <= S.n) apply(log[S.li++]);
  const t = time(), p = S.ptr;
  if (!p?.sec) run(S.o); if (S.o.to && still(S.o, .0015) ) S.o.x = S.o.to;
  if (S.o.to && S.o.x === S.o.to) { S.a = other(); S.far = null; S.o = sp(0); }
  const k = Math.min(1, Math.abs(S.o.x)), b = k ? other() : null; S.on.forEach((s, i) => { s.to = i === S.a ? 1 - k : i === b ? k : 0; run(s); });
  S.q = rel(S.a) && rel(b) ? (b === 2 ? k : 1 - k) : S.a === 2 || b === 2 ? 1 : S.a === 1 || b === 1 ? 0 : S.q;
  for (const w in S.hold) {
    const h = S.hold[w]; run(h.press);
    if (p && p.w === w && !p.lock && !h.saved.to && !h.at && t - p.t0 > .15) { h.ring = Math.min(1, h.ring + H / .85); if (h.ring === 1) { h.at = t + .15; h.press.to = 0; p.held = true; C.added?.(S, w); } } else if (h.ring && !h.at && !h.saved.to) h.ring = Math.max(0, h.ring - H / .2);
    if (h.at && t >= h.at) { h.saved.to = 1; h.at = 0; } run(h.saved);
  }
  run(S.sheet); if (S.foundAt && t >= S.foundAt) { S.found.to = 1; S.foundAt = 0; } run(S.found); run(S.fo); run(S.tilt);
  C.step?.(S); S.n++; if (S.n % 24 === 0) snaps[S.n / 24] = structuredClone(S);
}
function seek(t) { const n = Math.round(t / H); let k = Math.floor(n / 24); while (k > 0 && !snaps[k]) k--; if (k > 0) S = structuredClone(snaps[k]); else { const keep = snaps; fresh(); snaps = keep; } while (S.n < n) advance(); }

/* ---------- the phone around the concept ---------- */
const el = (cls, css = '', html = '') => { const e = document.createElement('div'); e.className = cls; e.style.cssText = css; e.innerHTML = html; return e; };
const sym = (n, s) => `<i class="g" style="width:${s}px;height:${s}px;--m:url(${IMG[n]})"></i>`, fade = (e, p) => { p = cl(p); e.style.opacity = p; e.style.visibility = p < .004 ? 'hidden' : 'visible'; }, soft = (e, r) => { e.style.filter = r > .05 && !calm() ? `blur(${r.toFixed(2)}px)` : 'none'; };
const SMALL = 16 / 19; let NAT;
const lay = on => { let at = 0; const x = [], w = []; NAT.forEach((n, i) => { x[i] = at; w[i] = mix(n * SMALL + 8, n + 36, on[i]); at += w[i] + 20; }); return { x, w, all: at - 20 }; };
const rest = i => { const { x, w, all } = lay(TABS.map((_, j) => +(i === j))); return cl(187.5 - x[i] - w[i] / 2, 375 - P - all, P); };
const row = () => { const sum = S.on.reduce((a, s) => a + cl(s.x), 0) || 1, a = S.on.map(s => cl(s.x) / sum); return { a, ...lay(a), off: a.reduce((t, p, i) => t + p * rest(i), 0) }; };
const tabAt = x => { const { x: xs, w, off } = row(); let hit = null; xs.forEach((l, i) => { if (x >= off + l - 10 && x <= off + l + w[i] + 10) hit = i; }); return hit; };
const tabMid = i => () => { const { x, w, off } = row(); return [cl(off + x[i] + w[i] / 2, 18, 357), TY + 24]; };

/* one word on a surface: it fills from left to right while held, then its plus folds away */
const mk = (w, px, ls = 0) => { const e = el('t', '', `<i class="fill"></i>${ARMS}<span class="nm" style="font-size:${px}px;letter-spacing:${ls}px;line-height:${Math.round(px * 1.22)}px">${w}</span>`); return { e, w, px, lh: Math.round(px * 1.22), W: tw(w, px, ls), fill: e.children[0], plus: e.children[1], nm: e.children[2] }; };
function ink(t, { width, x, y, scale = 1, plusX, plusY, plus = 1, dim = 140, hi = 218, press = true, see = 1, plusSize = scale * t.px / 17 }) {
  const h = S.hold[t.w], r = h ? cl(h.ring) : 0, s = h ? cl(h.saved.x) : 1, d = mix(dim, hi, s), X = mix(-3, width + 3, r), on = r > .001 && r < .999;
  t.nm.style.transform = `translate(${x}px,${y}px) scale(${scale})`; t.nm.style.opacity = see;
  if (on) { const at = (X - x) / scale; t.nm.style.backgroundImage = `linear-gradient(90deg, ${grey(hi)} ${(at - 3).toFixed(1)}px, ${grey(d)} ${(at + 3).toFixed(1)}px)`; t.nm.style.color = 'transparent'; } else { t.nm.style.backgroundImage = 'none'; t.nm.style.color = grey(r >= .999 ? hi : d); }
  t.fill.style.opacity = r > .001 ? 1 - s : 0; t.fill.style.clipPath = `inset(0 ${(100 - 100 * r).toFixed(2)}% 0 0)`;
  t.plus.style.transform = `translate(${plusX}px,${plusY}px) scale(${plusSize * (calm() ? 1 : mix(1, .4, s))})`; fade(t.plus, (1 - s) * plus); soft(t.plus, 2 * s); t.plus.style.stroke = grey(on && plusX < X || r >= .999 ? hi : d);
}
const pressOf = w => w && S.hold[w] ? 1 - .03 * cl(S.hold[w].press.x) : 1;

class Phone {
  constructor(host) {
    const w = W(), s = this.scr = el('scr'), B = this.back = el('back'); host.replaceChildren(s); s.append(B); NAT = TABS.map(t => 28 + tw(t, 19, -.1));
    B.append(el('status', `background-image:url(${IMG.status})`)); [['s-x', 20], ['s-ask', 207], ['s-save', 259], ['s-edit', 311]].forEach(([g, x]) => B.append(el('key', `left:${x}px`, sym(g, 36))));
    B.append(el('a', 'left:34px;top:120px;display:flex;gap:12px', `<span class="word">${w.w}</span><span style="color:var(--ink3);margin-top:4px">${sym('s-speaker', 40)}</span>`));
    const flags = s => s.replace(/\{(\w+)\|([^}]+)\}/g, (_, f, name) => `<span class="root"><svg viewBox="0 0 26 26">${FLAG[f]}</svg><b>${name}</b></span>`), bold = s => s.replace(/\*(.+?)\*/g, '<b>$1</b>');
    this.slots = [0, 1, 2, 3].map(i => { const e = el('slot'); B.append(e); return e; });
    this.slots[0].innerHTML = `<div class="face"><div class="plain-card"><div class="big">${w.def}</div><div class="exs">${w.ex.map(x => `<div class="say">${bold(x)}</div>`).join('')}</div></div></div>`;
    this.slots[3].innerHTML = `<div class="face"><div class="plain-card"><div class="big ori">${flags(w.ori)}</div></div></div>`;
    this.tabs = el('a', `top:${TY}px;width:375px;height:48px`); this.slab = el('slab'); this.tabs.append(this.slab); this.names = TABS.map((t, i) => { const e = el('tab', '', `<span class="in">${MARK[i]}<span>${t}</span></span>`); this.tabs.append(e); return { e, in: e.firstChild }; }); B.append(this.tabs);
    this.fog = el('fog'); this.sheet = el('sheet', '', `<div class="tt">Searching</div><div class="mini"><div class="mw"></div><div class="md"></div></div><div class="foot" style="left:16px">Ask AI</div><div class="foot white" style="right:16px">${PLUS}Add</div>`); s.append(this.fog, this.sheet); this.sp = ['.tt', '.mini', '.mw', '.md'].map(x => this.sheet.querySelector(x)).concat([...this.sheet.querySelectorAll('.foot')]);
    this.finger = el('finger'); s.append(this.finger); this.c = {}; C.make(this.c, this.slots, this);
  }
  draw() {
    const o = S.o.x, b = o || S.o.to ? other() : null, pair = C.shared && rel(S.a) && rel(b), at = i => i === S.a ? -o : i === b ? Math.sign(o || S.o.to) - o : null;
    this.slots.forEach((e, i) => { let d = at(i); if (C.shared && i === 1) d = pair ? 0 : at(1) ?? at(2); if (C.shared && i === 2) d = null; const p = d === null ? 0 : calm() ? 1 - Math.abs(d) : 1; fade(e, p); if (d !== null) e.style.transform = `translateX(${calm() ? 0 : d * STEP}px) scale(${calm() ? 1 : 1 - .04 * Math.min(1, Math.abs(d))})`; });
    const { a, x, w, off } = row(); this.names.forEach((t, i) => { t.e.style.transform = `translateX(${off + x[i]}px)`; t.in.style.transform = `translateX(${mix(4, 18, a[i])}px) scale(${mix(SMALL, 1, a[i])})`; t.e.style.color = grey(mix(140, 218, a[i])); });
    this.slab.style.transform = `translateX(${off + a.reduce((t, p, i) => t + p * x[i], 0)}px)`; this.slab.style.width = a.reduce((t, p, i) => t + p * (NAT[i] + 36), 0) + 'px';
    C.draw(this.c, S); this.look(); this.scr.parentNode.style.rotate = Math.abs(S.tilt.x) > .01 ? `${S.tilt.x.toFixed(2)}deg` : '';
    this.finger.style.transform = `translate(${S.fx}px,${S.fy}px) scale(${mix(1.25, 1, S.fo.x)})`; fade(this.finger, S.fo.x);
  }
  look() {
    const p = S.sheet.x, f = cl(S.found.x), [t, mini, mw, md, ask, add] = this.sp, h = mix(506, 556, f), hide = p < .002; this.fog.style.background = `rgba(25,25,25,${.7 * cl(p)})`; this.back.style.filter = p > .004 ? `blur(${(8 * cl(p)).toFixed(2)}px)` : 'none'; this.fog.style.visibility = this.sheet.style.visibility = hide ? 'hidden' : 'visible'; if (hide) { [t, mini, mw, md, ask, add].forEach(e => { e.style.visibility = ''; }); return; }
    this.sheet.style.height = h + 'px'; this.sheet.style.transform = `translateY(${calm() ? 0 : (1 - p) * (h + 8)}px)`; this.sheet.style.opacity = calm() ? cl(p) : 1;
    if (S.look !== this.was) { this.was = S.look; mw.textContent = S.look; md.textContent = MEAN[S.look] || ''; }
    fade(t, 1 - f * 1.6); mini.style.transform = `translateY(${mix(100, 90, f)}px) scale(${mix(.52, .72, f)})`; [mw, md].forEach((e, i) => { const x = cl(f * 1.5 - .3 - i * .2); fade(e, x); soft(e, 6 * (1 - x)); }); fade(ask, f * 1.5 - .5); fade(add, S.hold[S.look]?.saved.to ? 0 : f * 1.5 - .5);
  }
}

/* ---------- played scenes ---------- */
const ev = (t, k, o = {}) => log.push({ n: Math.round(t / H), k, ...o }), mark = (t, name) => marks.push({ t, name });
const tap = (t, at) => { ev(t, 'down', { at }); ev(t + .09, 'up'); }, press = (t, at, d = 1.1) => { ev(t, 'down', { at }); ev(t + d, 'up'); };
const swipe = (t, at, dx, dy, d = .2, curve = u => u ** 1.5) => { ev(t, 'down', { at }); const n = Math.round(d * 120); for (let i = 1; i <= n; i++) ev(t + .06 + d * i / n, 'move', { dx: dx * curve(i / n), dy: dy * curve(i / n) }); ev(t + .06 + d + .004, 'up'); };
const path = (t, at, points) => { ev(t, 'down', { at }); let was = [0, 0], now = t + .08; for (const [d, dx, dy] of points) { const n = Math.max(1, Math.round(d * 120)); for (let i = 1; i <= n; i++) { const u = sm(i / n); ev(now + d * i / n, 'move', { dx: mix(was[0], dx, u), dy: mix(was[1], dy, u) }); } now += d; was = [dx, dy]; } ev(now + .02, 'up'); return now; };
const pt = (x, y) => () => [x, y], arrive = (t = .7) => { mark(0, 'Definition'); mark(t, 'Synonyms'); swipe(t, pt(280, 480), -170, 0, .2); };
