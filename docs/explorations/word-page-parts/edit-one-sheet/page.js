/* ---- the clock, the hand and the page ---- */
const $ = i => document.getElementById(i), q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const opt = { run: SCENES[q.get('run')] ? q.get('run') : 'rewrite', speed: '1', calm: still ? 'on' : 'off' };
let clock = +(q.get('t') ?? 0), playing = !still && !q.has('t'), last = 0, phones = [], shape = '', m, own = false, end = 8;
/* inside another page (the thread) the window height says nothing, so there it is always 520 */
const nested = self !== top && !/[?&]framed\b/.test(location.search);
function draw() { for (const p of phones) p.draw(m, clock, opt.calm === 'on'); $('range').value = clock; $('time').textContent = clock.toFixed(1); $('at').textContent = own ? 'Your turn' : m.beats.findLast(b => b[0] <= clock + 1e-6)[1]; }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); }
function marks() { $('range').max = end; $('marks').innerHTML = own ? '' : m.beats.slice(1).map(b => `<i style="left:${b[0] / end * 100}%"></i>`).join(''); }
function run(id, from = 0, go = true) { const other = opt.run !== id; opt.run = id; own = false; m = scene(id); end = m.end; clock = from; last = 0; playing = go; marks(); press(); ui(); other && window.clearArea ? stage() : draw(); }
function press() { document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v && !(own && b.parentNode.dataset.k === 'run'))); }
function tick(at) { if (playing) { if (last) clock += Math.min(.05, (at - last) / 1000) * +opt.speed; last = at; if (clock >= end) { if (own) { clock = end; playing = false; ui(); } else clock = 0; } draw(); } else last = 0; requestAnimationFrame(tick); }

/* the reader's own hand: what it does is written on the same timeline */
let g = null;
function mine(f) { if (!own) { m.fo.set(clock, 0); } m.cut(clock); if (!own) { m.taps = []; own = true; } f(clock); end = clock + 5; $('range').max = end; marks(); press(); if (!playing) { playing = true; last = 0; } ui(); draw(); }
const letter = (x, y) => { const r = y < 100 ? ['qwertyuiop', 6.5] : y < 154 ? ['asdfghjkl', 25] : y < 208 ? ['zxcvbnm', 61.5] : null; if (!r) return x > 98 && x < 277 && y < 262 ? ' ' : ''; if (y > 154 && x > 322) return 'back'; return y > 46 ? r[0][Math.floor((x - r[1] + 3) / 36.8)] ?? '' : ''; };
function hands(P) {
  const S = P.S, loc = e => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(e.clientX - r.left) / k, (e.clientY - r.top) / k]; }, spot = (x, y) => near('d', m.def(m.s(clock)).text, x - TX, y - DEF);
  S.addEventListener('pointerdown', e => {
    e.preventDefault(); document.activeElement?.blur?.(); const [x, y] = loc(e), on = P.hit(x, y); if (!on) return; S.setPointerCapture(e.pointerId); g = { on, x, y, log: [[performance.now(), y]] }; phones.forEach(p => p.pressed = on); const s = m.s(clock);
    if (!s.on && (on === 'word' || on === 'card')) { mine(t => m.press(t)); g.wait = setTimeout(() => { if (!g) return; g.done = 1; mine(t => m.open(t, on === 'word', spot(x, y))); navigator.vibrate?.(8); }, HOLD * 1000); }
    else if (!playing) draw();
  });
  S.addEventListener('pointermove', e => {
    if (!g || g.done) return; const [x, y] = loc(e), dy = y - g.y; g.log = [...g.log.filter(l => performance.now() - l[0] < 90), [performance.now(), y]];
    if (g.wait && Math.hypot(x - g.x, dy) > 9) { clearTimeout(g.wait); g.wait = 0; g.done = 1; phones.forEach(p => p.pressed = null); return mine(t => m.free(t)); }
    const s = m.s(clock); if (!g.drag && s.on && !s.kb && !s.busy && g.y > P.top && Math.abs(dy) > 7) { g.drag = 1; phones.forEach(p => p.pressed = null); } if (g.drag) mine(t => m.pull.set(t, dy));
  });
  const up = e => {
    const c = g; g = null; phones.forEach(p => p.pressed = null); if (!c) return; clearTimeout(c.wait); if (c.done) return; const [x, y] = loc(e), s = m.s(clock);
    if (c.wait) return mine(t => m.free(t)); if (c.drag) { const a = c.log[0], v = (y - a[1]) / Math.max(.016, (performance.now() - a[0]) / 1000), dy = y - c.y; return mine(t => dy > P.h * .25 || v > 600 && dy > 0 ? m.close(t) : m.pull.go(t, 0, .4)); }
    if (e.type === 'pointercancel' || P.hit(x, y) !== c.on) return draw(); const on = c.on;
    mine(t => { m.taps.push([t, on]); if (on === 'toast') m.undo(t); else if (on === 'ok') m.close(t); else if (on === 'ret') m.lower(t); else if (on === 'kb') { const k = letter(x, y - KT); if (k) m.put(t, k); } else if (on === 'word') m.write(t, spot(x, y)); else if (on === 'line') m.write(t, s.draft.length, 'e'); else if (on === 'fog') s.kb ? m.lower(t) : m.close(t); else if (on === 'rw') m.level(t, s.lvl ? 0 : 1); else if (on === 'ex') m.write(t, s.draft?.length ?? 0, 'e'); else if (on === 'deck') m.deck(t); else if (on === 'del') m.drop(t); else if (on[0] === 'n') m.ask(t, +on[1]); });
  };
  S.addEventListener('pointerup', up); S.addEventListener('pointercancel', up);
}
addEventListener('keydown', e => {
  if (e.metaKey || e.ctrlKey) return; const s = m.s(clock); if (own && s.on && s.kb) { const c = e.key === 'Backspace' ? 'back' : e.key.length === 1 ? e.key : null; if (c) mine(t => m.put(t, c)); else if (e.key === 'Enter' || e.key === 'Escape') mine(t => m.lower(t)); else return; return e.preventDefault(); }
  if (!e.target.closest?.('button,input') && e.key === ' ') { e.preventDefault(); $('play').click(); }
});

/* one whole phone. With two clear areas: beside it a small still picture of each part, and the words about the chosen one */
const TRY = 'Hold the card or the words on the big phone.', phone = (host, k) => { const e = el('pw', `--k:${k.toFixed(4)}`); host.append(e); return new Phone(e); };
let minis = [];
const rest = () => minis.forEach(([p, id]) => p.draw(scene(id), ABOUT[id][0], opt.calm === 'on'));
function stage() {
  const S = $('stage'); phones = []; minis = []; S.innerHTML = '';
  if (window.clearArea) clearArea.show(S, { ids: Object.keys(SCENES), pick: opt.run, name: id => SCENES[id][0], choose: id => run(id), words: id => { const w = el(''); w.append(el('', '', ABOUT[id][1], 'p'), el('try', '', TRY, 'p')); return w; }, put: (h, id, k, big) => { const p = phone(h, k); if (big) { phones.push(p); hands(p); } else minis.push([p, id]); } });
  else { const M = getComputedStyle(S.parentElement), W = S.parentElement.clientWidth - parseFloat(M.paddingLeft) * 2, H = (nested ? 520 : innerHeight) - 24, p = phone(S, Math.min(1, innerWidth < 560 ? W / 375 : H / 812)); phones.push(p); hands(p); }
  rest(); draw();
}
function fit() { const now = [innerWidth, nested ? 0 : innerHeight].join(); if (now !== shape) { shape = now; stage(); } }
$('play').onclick = () => { if (own) return run(opt.run); playing = !playing; last = 0; ui(); };
$('range').oninput = e => { playing = false; clock = +e.target.value; draw(); ui(); };
$('moreBtn').onclick = () => { const o = $('more'); o.hidden = !o.hidden; $('moreBtn').setAttribute('aria-expanded', !o.hidden); };
addEventListener('resize', fit);
/* the section mark comes on a dark ground. Take it away, so it lies clean on the card */
const clean = n => new Promise(done => { const i = new Image(); i.onload = () => { const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const x = c.getContext('2d'); x.drawImage(i, 0, 0); const d = x.getImageData(0, 0, c.width, c.height), a = d.data, base = Math.max(a[0], a[1], a[2]); for (let k = 0; k < a.length; k += 4) a[k + 3] *= sm(win(Math.max(a[k], a[k + 1], a[k + 2]), base + 8, base + 60)); x.putImageData(d, 0, 0); IMG[n] = c.toDataURL(); done(); }; i.onerror = done; i.src = IMG[n]; });
const pic = new Image(); pic.src = IMG.keyboard;
Promise.all([clean('motif'), document.fonts.ready, pic.decode().catch(() => 0)]).then(() => {
  document.body.append(el('', 'position:absolute;width:0;height:0;overflow:hidden', '<svg width="0" height="0"><linearGradient id="lilac" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0dbf0"/><stop offset="1" stop-color="#8677b4"/></linearGradient></svg>'));
  ruler = el('t', 'visibility:hidden;left:0;top:0'); const box = el('', 'position:absolute;left:-999px;top:0;width:0;height:0;font-size:17px;line-height:22px'); box.append(ruler); document.body.append(box);
  const set = { run: Object.entries(SCENES).map(([k, v]) => [k, v[0]]), speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
  for (const k in set) { const s = document.querySelector(`[data-k=${k}]`); if (k === 'run' && window.clearArea) s.className = 'list'; set[k].forEach(([v, n]) => { const b = el('', '', n, 'button'); b.dataset.v = v; b.onclick = () => { if (k === 'run') return run(v); opt[k] = v; press(); rest(); draw(); }; s.append(b); }); }
  m = scene(opt.run); fit(); run(opt.run, clock, playing); requestAnimationFrame(tick);
});
