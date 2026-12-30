/* ---- the clock, the hand and the page ---- */
const $ = i => document.getElementById(i), q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const PART = { order: ['Order', 5.2, 'Hold a card and move it.'], go: ['To a sentence', 3.1, 'Tap “2 of 3”, then a sentence.'], add: ['Add', 3.1, 'The last row makes a new card.'], place: ['In place', 3.2, 'Hold and let go: as before.'] };
const opt = { kind: KIND[q.get('kind')] ? q.get('kind') : 'stack', part: PART[q.get('part')] ? q.get('part') : 'order', speed: '1', calm: still ? 'on' : 'off' };
let clock = +(q.get('t') ?? 0), playing = !still && !q.has('t'), last = 0, m, own = false, end = 8, big, minis = [], shape = '';
const nested = self !== top && !/[?&]framed\b/.test(location.search), build = (part = opt.part, kind = opt.kind) => new Both(part, kind).act_();
function draw() { big.draw(m, clock, opt.calm === 'on'); $('range').value = clock; $('time').textContent = clock.toFixed(1); $('at').textContent = own ? 'Your turn' : [...m.marks].filter(b => b[0] <= clock + 1e-6).sort((a, b) => a[0] - b[0]).at(-1)?.[1] ?? ''; }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); $('range').max = end; $('marks').innerHTML = own ? '' : m.marks.slice(1).map(b => `<i style="left:${b[0] / end * 100}%"></i>`).join(''); document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); }
function run(patch = {}, from = 0, go = true) { Object.assign(opt, patch); own = false; m = build(); end = m.end; clock = from; last = 0; playing = go; if (patch.kind || patch.part) stage(); ui(); draw(); }
function tick(at) { if (playing) { if (last) clock += Math.min(.05, (at - last) / 1000) * +opt.speed; last = at; if (clock >= end) { if (own) { clock = end; playing = false; ui(); } else { m = build(); clock = 0; } } draw(); } else last = 0; requestAnimationFrame(tick); }

/* ---- the reader's own hand. In place: the same as on the page edit-in-place. New: a card that moves calls the sheet ---- */
let g = null;
const more = () => { end = Math.max(m.end ?? 9, clock + 5); $('range').max = end; };
function mine() { if (!own) { m.tried.clear(); own = true; } m.cut(clock); m.F.fo.set(clock, 0); playing = true; last = 0; more(); }
function hands(S) {
  const loc = ev => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; }, wait = (d, f) => g.wait = setTimeout(() => { if (!g) return; mine(); g.wait = 0; f(); navigator.vibrate?.(8); ui(); }, d * 1000);
  const point = (h, x, y) => { const i = h.id && m.item(m.s(clock), h.id); if (!i) return; const P = m.home(i, clock), [a, b] = turned(x - P.x, y - P.y, -P.l); return near(i.k, i.text, a / P.k, b / P.k); };
  S.addEventListener('pointerdown', ev => {
    document.activeElement?.blur?.(); mine(); const [x, y] = loc(ev), o = m.want(clock), s = o.s; m.refresh(clock); const sp = m.hit(clock, x, y); g = { x, y, on: o.on, open: s.open, deck: s.deck, sheet: s.sheet, sp, n: sp?.n, last: [[clock, x, y]], sc: m.F.scroll.at(clock), row: m.F.at.at(clock) }; if (g.n && g.n !== 'deck') m.push(clock, g.n, 1, sp.id); S.setPointerCapture(ev.pointerId); if (g.n === 'toast') return;
    if (s.sheet) { if (g.n === 'row') wait(.3, () => take(g.sp.id, g.last.at(-1)[2])); return ui(); }
    if (s.deck) { if (sp) m.C[s.face].s.go(clock, 1, .14); return; } g.side = s.open && (!o.on || s.mode === 'edit' && !s.list && [undefined, 'text', 'word', 'field'].includes(g.n));
    if (!o.on && !sp) {
      if (!s.open) m.F.scroll.set(clock, g.sc); g.key = s.open ? null : m.cardAt(clock, x, y); g.tile = m.tileAt(clock, x, y); if (s.open) { const e = m.exs(s); g.card = x > CARD.x && x < CARD.x + CARD.w && y > CARD.y && y < CARD.y + CARD.h; g.low = e.length && y > m.mid(s, s.card.slice(1)) - 46; g.px = m.C[s.card].px.at(clock); }
      const h = !g.tile || g.tile.w.saved ? m.grip(clock, x, y) : null;
      if (h) { m.down(clock, h); wait(HOLD, () => { if (h.hand) { g.up = h; const l = g.last.at(-1); g.ux = l[1]; g.uy = l[2]; return m.raise(clock, h.key); } g.held = 1; m.open(clock, h, point(h, x, y)); }); } else if (g.tile) { m.W[g.tile.w.id].s.go(clock, 1, .14); wait(1, () => { m.W[g.tile.w.id].s.go(clock, 0, .2); m.keep(clock, g.tile); g.held = 1; }); }
    }
    const rows = m.rows(s), row = s.list && o.ed && s.kb && sp?.id && (g.n === 'text' || g.n === 'grip'); if (o.ed) { g.es = s.es; g.long = m.plan(clock).o.max > 0; } g.some = row && rows.length > 1 && rows.some(i => i.id === sp.id); if (g.some && g.n === 'text') wait(.3, () => { g.took = 1; g.y = g.last.at(-1)[2]; m.grab(clock, g.sp.id); }); ui();
  });
  const take = (id, y) => { const s = m.s(clock), L = m.list(s).rows[id]; g.row_ = 1; g.off = m.top(s) + m.kd.head + L.y + L.h / 2 - y; m.take(clock, id); };
  S.addEventListener('pointermove', ev => {
    if (!g) return; const [x, y] = loc(ev), dx = x - g.x, dy = y - g.y, go = () => { more(); own = true; if (!playing) { playing = true; last = 0; } }; if (g.deck || g.n === 'toast') { if (Math.hypot(dx, dy) > 8) g.moved = 1; return; } const far = Math.hypot(dx, dy) > (g.n === 'grip' ? 3 : 6); g.last = [...g.last.filter(l => clock - l[0] < .1), [clock, x, y]];
    if (g.up) { if (!g.hauled && Math.hypot(x - g.ux, y - g.uy) < 5) return; if (!g.hauled) { g.hauled = 1; m.gather(clock, g.up.id, y); ui(); } m.trail(clock, y); return go(); }
    if (g.sheet) { if (g.row_) { m.trail(clock, y + g.off); return go(); } if (!g.moved && !far) return; if (!g.moved) { g.moved = 1; clearTimeout(g.wait); g.wait = 0; mine(); if (g.n) m.push(clock, g.n, 0, g.sp.id); if (g.n === 'grip') return take(g.sp.id, y); g.y = y; g.tug = g.n !== 'fog' && g.n !== 'ok'; } if (g.tug) m.tug(clock, y - g.y); return go(); }
    if (g.took) { m.carry(clock, dy); return go(); } if (!g.moved && !far) return;
    if (!g.moved) { g.moved = 1; if (g.wait) { clearTimeout(g.wait); g.wait = 0; mine(); if (!g.on) m.cancel(clock); if (g.tile) m.W[g.tile.w.id].s.go(clock, 0, .2); } g.way = Math.abs(dx) > Math.abs(dy) ? 'x' : 'y'; if (g.n === 'grip' && g.some) { mine(); g.took = 1; g.y = y; return m.grab(clock, g.sp.id); } }
    if (g.held) return; if (g.way === 'x' && g.side) { const s = m.s(clock), dir = -Math.sign(dx), v = -dx / STEPX; g.swept = 1; m.F.at.set(clock, g.row + (dir && !m.can(s, dir) ? v * .16 : cl(v, -1, 1))); return go(); }
    if (!g.on && g.way === 'y') { if (!g.open) m.roll(clock, g.sc - dy); else if (g.card) { const s = m.s(clock), n = m.exs(s).length, ex = m.leaf(s); if (n > 1 && (g.low && (dy < 0 || g.px > .5) || dy < 0)) { let v = g.px - dy / STEP; v = v < 0 ? v * .3 : v > n - 1 ? n - 1 + (v - n + 1) * .3 : v; m.C[s.card].px.set(clock, cl(v, ex - 1.1, ex + 1.1)); g.leaf = 1; } else { g.pull = 1; m.F.pull.set(clock, dy > 0 ? dy : dy * .2); } } }
    else if (g.long && g.way === 'y') m.slide(clock, g.es - dy); go();
  });
  S.addEventListener('pointerup', ev => {
    const c = g, [x, y] = loc(ev); g = null; if (!c) return; clearTimeout(c.wait); mine(); if (c.n && c.n !== 'deck') m.push(clock, c.n, 0, c.sp?.id); const a = c.last[0], v = i => (([x, y][i - 1] - a[i]) / Math.max(.016, clock - a[0])), dy = y - c.y, dx = x - c.x;
    if (c.deck) { if (c.sp && c.n !== 'toast') m.C[m.s(clock).face].s.go(clock, 0, .2); if (c.sp && !c.moved) m.touch(clock, c.sp); }
    else if (c.n === 'toast') { if (!c.moved) m.touch(clock, c.sp); }
    else if (c.up) { if (c.hauled) m.release(clock); else { m.land(clock, 1); m.open(clock, c.up, point(c.up, c.x, c.y)); } }
    else if (c.sheet) { if (c.row_) m.release(clock); else if (c.tug) dy > 60 || v(2) > 400 && dy > 0 ? m.down_(clock) : m.tug(clock, 0, 1); else if (!c.moved && c.sp) m.touch(clock, c.sp); }
    else if (c.took) m.drop(clock); else if (c.held) { }
    else if (c.swept) { const dir = -Math.sign(dx); m.pass(clock, Math.abs(dx) > STEPX * .35 || Math.abs(v(1)) > 260 && v(1) * dx > 0 ? dir : 0); }
    else if (!c.on) {
      if (!c.moved && c.wait) m.cancel(clock); if (c.tile && !c.moved) m.W[c.tile.w.id].s.go(clock, 0, .2);
      if (!c.moved) { if (c.sp) m.touch(clock, c.sp); else if (!c.open) { if (c.key) m.lift(clock, c.key); } else if (!c.card) m.lower(clock); }
      else if (!c.open) { if (c.way === 'y') m.roll(clock, m.F.scroll.at(clock) - v(2) * .25, 1); } else if (c.pull) { if (dy > 110 || v(2) > 700 && dy > 20) m.lower(clock); else m.F.pull.go(clock, 0, .34); }
      else if (c.leaf) { const s = m.s(clock), n = m.exs(s).length; m.turn(clock, cl(m.leaf(s) - (Math.abs(dy) > STEP * .45 || Math.abs(v(2)) > 250 && v(2) * dy > 0 ? Math.sign(dy) : 0), 0, n - 1)); }
    }
    else if (c.long && c.moved && c.way === 'y') m.slide(clock, c.es - dy - v(2) * .12, 1); else if (!c.moved || c.sp && !['text', 'word', 'field'].includes(c.n)) { const sp = m.hit(clock, x, y); if (sp?.n === 'kb') return letter(x, y - KT); if (sp) m.touch(clock, sp, x, y); else m.aside(clock); }
    more(); ui();
  });
  S.addEventListener('pointercancel', () => { const c = g; g = null; if (!c) return; clearTimeout(c.wait); mine(); if (c.row_ || c.hauled) m.release(clock); else if (c.sheet) m.tug(clock, 0, 1); else if (c.took) m.drop(clock); else if (c.up) m.land(clock); else if (c.swept) m.pass(clock, 0); else if (!c.on && !c.held) m.cancel(clock); });
}
const type = c => { mine(); m.type(clock, c); more(); };
function letter(x, y) { const r = y < 100 ? ['qwertyuiop', 6.5] : y < 154 ? ['asdfghjkl', 25] : y < 208 ? ['zxcvbnm', 61.5] : null; if (!r) return x > 98 && x < 277 && y < 262 ? type(' ') : 0; if (y > 154 && x > 322) return type('back'); const c = r[0][Math.floor((x - r[1] + 3) / 36.8)]; if (c && y > 46) type(c); }
addEventListener('keydown', e => { const o = m.want(clock); if (own && (o.ed || o.typing || o.words) && !e.metaKey && !e.ctrlKey) { if (e.key === 'Enter') { mine(); m.touch(clock, { n: 'return' }); } else if (e.key === 'Escape') { mine(); o.typing ? m.back(clock) : m.rest(clock); } else if (e.key === 'Backspace') type('back'); else if (e.key.length === 1) type(e.key); else return; return e.preventDefault(); } if (!e.target.closest?.('button,input') && e.key === ' ') { e.preventDefault(); $('play').click(); } });

/* ---- one whole phone, a small still picture of each concept beside it, and the words about the chosen one ---- */
const phone = (host, k) => { const e = el('pw', `--k:${k.toFixed(4)}`); host.append(e); return new BothPhone(e); }, live = p => { big = p; hands(p.S); }, words = id => { const w = el(''); w.append(el('', '', KIND[id].say, 'p'), el('try', '', PART[opt.part][2], 'p')); return w; };
const rest = () => minis.forEach(([p, id]) => { const t = PART[opt.part][1], s = build(opt.part, id); for (const u of [0, t - .02, t]) p.draw(s, u, opt.calm === 'on'); });
function stage() {
  const S = $('stage'); minis = []; S.innerHTML = '';
  if (window.clearArea) clearArea.show(S, { ids: Object.keys(KIND), pick: opt.kind, name: id => KIND[id].name, choose: kind => run({ kind }), words, put: (h, id, k, b) => { const p = phone(h, k); b ? live(p) : minis.push([p, id]); } });
  else { const M = getComputedStyle(S.parentElement), W = S.parentElement.clientWidth - parseFloat(M.paddingLeft) * 2, H = (nested ? 520 : innerHeight) - 24; live(phone(S, Math.min(1, innerWidth < 560 ? W / 375 : H / 812))); $('say').textContent = KIND[opt.kind].say; }
  rest(); draw();
}
function fit() { const now = [innerWidth, nested ? 0 : innerHeight].join(); if (now !== shape) { shape = now; stage(); } }
$('play').onclick = () => { if (own) return run(); playing = !playing; last = 0; ui(); };
$('range').oninput = e => { playing = false; clock = +e.target.value; draw(); ui(); };
$('moreBtn').onclick = () => { const o = $('more'); o.hidden = !o.hidden; $('moreBtn').setAttribute('aria-expanded', !o.hidden); };
addEventListener('resize', () => big && fit());
const pic = new Image(); pic.src = IMG.keyboard;
Promise.all([document.fonts.ready, pic.decode().catch(() => 0)]).then(() => {
  document.body.append(el('', 'position:absolute;width:0;height:0;overflow:hidden', '<svg width="0" height="0"><linearGradient id="lilac" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0dbf0"/><stop offset="1" stop-color="#8677b4"/></linearGradient></svg>'));
  ruler = el('t', 'visibility:hidden;left:-999px;top:0;transform:none'); const box = el('', 'position:absolute;width:0;height:0;overflow:hidden;font-size:17px;line-height:22px'); box.append(ruler); document.body.append(box); ruler.style.width = '';
  const set = { kind: Object.entries(KIND).map(([k, v]) => [k, v.name]), part: Object.entries(PART).map(([k, v]) => [k, v[0]]), speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
  for (const k in set) { const s = document.querySelector(`[data-k=${k}]`); set[k].forEach(([v, n]) => { const b = el('', '', n, 'button'); b.dataset.v = v; b.onclick = () => { if (k === 'kind' || k === 'part') return run({ [k]: v }); opt[k] = v; ui(); rest(); draw(); }; s.append(b); }); }
  m = build(); end = m.end; fit(); run({}, clock, playing); requestAnimationFrame(tick);
});
