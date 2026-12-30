/* ---- the clock ---- */
const $ = i => document.getElementById(i), css = document.documentElement.style, q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const opt = { run: q.get('run') || 'ex', speed: q.get('speed') || '1', calm: still ? 'on' : 'off', pen: q.get('pen') || 'on' };
let clock = 0, end = 9, playing = !still && !q.has('t'), own = false, last = 0, big, lead;
const build = () => new Sim(opt.run).scene();
function start() { own = false; lead = build(); end = lead.end; big = new Phone($('live')); hands(big.S); }
function again() { own = false; clock = 0; lead = build(); end = lead.end; }
function mine() { own = true; lead.cut(clock); playing = true; last = 0; more(); }
const more = () => { end = Math.max(lead.end ?? 9, clock + 5); };
/* the scene as still pictures. One tap goes to that moment */
function frames() { const g = $('grid'); g.innerHTML = ''; const sim = build(); lead.shots.forEach(([t, say]) => { const b = el('pick', '', '', 'button'), sm = el('sm', '', '', 'span'); b.append(sm, el('', '', say, 'b')); b.onclick = () => { if (own) again(); playing = false; clock = t; draw(); ui(); if ($('live').getBoundingClientRect().bottom < 200) $('live').scrollIntoView({ block: 'start', behavior: still ? 'auto' : 'smooth' }); }; g.append(b); const p = new Phone(sm); for (const u of [0, t - .02, t]) p.draw(sim, Math.max(0, u), false); }); }

/* ---- the reader's own hand ---- */
let g = null;
function hands(S) {
  const loc = ev => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; };
  S.addEventListener('pointerdown', ev => {
    mine(); const [x, y] = loc(ev), m = lead, o = m.want(clock), s = o.s; if (o.on) m.refresh(clock); const sp = m.hit(clock, x, y); g = { x, y, on: o.on, sp, n: sp?.n, last: [[clock, x, y]] }; big.pressed = g.n; if (o.on && g.n) m.push(clock, g.n, 1); S.setPointerCapture(ev.pointerId);
    /* as in the app: up and down turns the examples, 110 pt for one. Sideways is the next card, which is not in this mock */
    if (!o.on && x > CARD.x && x < CARD.x + CARD.w && y > CARD.y && y < CARD.y + CARD.h) { g.card = 1; g.low = y > m.mid(s) - 46; g.px = m.F.px.at(clock); }
    if (!o.on && sp) { m.down(clock, sp.id); m.mark(clock, 'Your hold'); wait(HOLD, () => { const s = m.s(clock), i = m.item(s, sp.id); g.open = 1; m.open(clock, sp.id, near(i.k, i.text, x - TX, y - m.restY(s)[sp.id])); }); }
    const row = o.ed && s.kb && sp?.id && (g.n === 'text' || g.n === 'grip'), some = row && sp.id[0] === 'e' && m.exs(s).length > 1; if (row) { g.it = m.item(s, sp.id); g.es = s.es; g.long = m.plan(clock).o.max > 0; } if (some && g.n === 'text') wait(.3, () => take(sp.id)); ui();
  });
  /* the hand takes a row: at once on the handle, after a hold on the text */
  const wait = (d, f) => g.wait = setTimeout(() => { if (!g) return; mine(); g.wait = 0; f(); if (navigator.vibrate) navigator.vibrate(8); ui(); }, d * 1000), take = id => { g.took = 1; g.y = g.last.at(-1)[2]; lead.mark(clock, 'You take a row'); lead.grab(clock, id); };
  S.addEventListener('pointermove', ev => {
    if (!g) return; const [x, y] = loc(ev), m = lead, dx = x - g.x, dy = y - g.y, far = Math.hypot(dx, dy) > (g.n === 'grip' ? 3 : 6); g.last = [...g.last.filter(l => clock - l[0] < .1), [clock, x, y]]; if (g.took) { m.carry(clock, dy); more(); if (!playing) { playing = true; last = 0; } return; } if (!g.moved && !far) return;
    if (!g.moved) { g.moved = 1; if (g.wait) { clearTimeout(g.wait); g.wait = 0; mine(); if (!g.on) m.cancel(clock); } g.way = Math.abs(dx) > Math.abs(dy) ? 'x' : 'y'; if (g.n === 'grip') { mine(); return take(g.sp.id); } }
    if (g.card && !g.open) { const s = m.s(clock), n = m.exs(s).length; if (g.way === 'y' && n > 1 && (g.low || dy < 0)) { let v = g.px - dy / STEP; v = v < 0 ? v * .3 : v > n - 1 ? n - 1 + (v - n + 1) * .3 : v; m.F.px.set(clock, cl(v, s.ex - 1.1, s.ex + 1.1)); } }
    else if (g.long && !g.open && g.way === 'y') m.slide(clock, g.es - dy);
    else if (g.it && g.on) { const s = m.s(clock); if (s.mode === 'edit' && s.aim === g.it.id) { big.drag = true; const i = near(g.it.k, g.it.text, x - TX, y - m.Y[g.it.id].at(clock)); if (i !== s.cur) m.caret(clock, i); } }
    more(); own = true; if (!playing) { playing = true; last = 0; }
  });
  S.addEventListener('pointerup', ev => {
    const c = g, m = lead, [x, y] = loc(ev); g = null; big.pressed = null; big.drag = false; if (!c) return; clearTimeout(c.wait); mine(); if (c.on && c.n) m.push(clock, c.n, 0); const a = c.last[0], v = i => (([x, y][i - 1] - a[i]) / Math.max(.016, clock - a[0]));
    if (c.took) m.drop(clock);
    else if (!c.on) { if (!c.moved && c.wait) m.cancel(clock); else if (c.card && c.moved && !c.open) { const s = m.s(clock), n = m.exs(s).length, dy = y - c.y; if (c.way === 'y' && n > 1 && (c.low || dy < 0)) m.turn(clock, cl(s.ex - (Math.abs(dy) > STEP * .45 || Math.abs(v(2)) > 250 && v(2) * dy > 0 ? Math.sign(dy) : 0), 0, n - 1)); } }
    else if (c.long && c.moved && c.way === 'y') m.slide(clock, c.es - (y - c.y) - v(2) * .12, 1); else if (!(c.moved && c.it)) { m.mark(clock, 'Tap'); const sp = m.hit(clock, x, y); if (sp?.n === 'kb') return letter(x, y - KT); if (sp) m.touch(clock, sp, x, y); else m.aside(clock); }
    more(); ui();
  });
  S.addEventListener('pointercancel', () => { if (g) clearTimeout(g.wait); if (g?.took) { mine(); lead.drop(clock); } g = null; big.pressed = null; big.drag = false; });
}
const put = c => { mine(); lead.type(clock, c); more(); };
function letter(x, y) { const r = y < 100 ? ['qwertyuiop', 6.5] : y < 154 ? ['asdfghjkl', 25] : y < 208 ? ['zxcvbnm', 61.5] : null; if (!r) return x > 98 && x < 277 && y < 262 ? put(' ') : 0; if (y > 154 && x > 322) return put('back'); const c = r[0][Math.floor((x - r[1] + 3) / 36.8)]; if (c && y > 46) put(c); }
addEventListener('keydown', e => {
  const m = lead, o = m.want(clock); if (own && (o.ed || o.typing) && !e.metaKey && !e.ctrlKey) { const by = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (e.key === 'Enter') { mine(); m.touch(clock, { n: 'return' }); more(); } else if (e.key === 'Escape') { mine(); if (o.typing) m.back(clock); else m.rest(clock); } else if (e.key === 'Backspace') put('back'); else if (by && o.it && o.ed) { mine(); m.caret(clock, cl(o.s.cur + by, 0, o.it.text.length)); } else if (e.key.length === 1) put(e.key); else return; e.preventDefault(); return; }
  if (e.target.tagName === 'INPUT' || e.target.tagName === 'BUTTON') return; if (e.key === ' ') { e.preventDefault(); $('play').click(); }
});

/* ---- the page ---- */
const NOTE = {
  ex: ['All together', 'At rest one example shows, and you swipe up and down, as in the app. Hold it, and all of them come out as a list.', 'Tap another one to write there.'],
  order: ['Order', 'Drag a handle, or hold a sentence and drag it.', 'New: in the app only definitions can be moved today.'],
  add: ['Add', 'A new example is a new last row. The plus is gone at four.', ''],
  rw: ['Rewrite', 'The names lie on the sentence you are in. The others go soft, and nothing moves.', 'The list stays open after it. The check mark closes it.'],
  def: ['From the definition', 'The examples come under the definition, so you still read the meaning.', ''],
  del: ['Delete', 'The bin takes the sentence with the cursor. The others close up.', ''],
  long: ['Long examples', 'More than fits: the list scrolls between the keys.', ''],
};
const SEG = { speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], run: [['ex', 'All together'], ['order', 'Order'], ['add', 'Add'], ['rw', 'Rewrite'], ['def', 'From definition'], ['del', 'Delete'], ['long', 'Long']], pen: [['on', 'Pencil'], ['off', 'No pencil']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
function draw() { big.draw(lead, clock, opt.calm === 'on'); $('range').value = clock; $('time').textContent = clock.toFixed(2); $('at').textContent = [...lead.marks].reverse().find(m => m[0] <= clock + 1e-6)?.[1] ?? ''; const n = own ? -1 : lead.shots.findLastIndex(s => s[0] <= clock + .01); [...$('grid').children].forEach((b, i) => { const v = String(i === n); if (b.getAttribute('aria-pressed') !== v) b.setAttribute('aria-pressed', v); }); }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); $('range').max = end; $('range').value = clock; $('marks').innerHTML = lead.marks.map(x => `<i style="left:${x[0] / end * 100}%"></i>`).join(''); }
function press() { document.querySelector('main').classList.toggle('nopen', opt.pen === 'off'); document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); const [h, a, b] = NOTE[opt.run]; $('note').innerHTML = `<h1>${h}</h1><p>${a}</p><p class="cost">${b}</p>`; }
function reset(at = 0) { start(); clock = Math.min(at, end); frames(); press(); draw(); playing = !at && !still; last = 0; ui(); fit(); }
function tick(at) { if (playing) { if (last) clock += Math.min(.05, (at - last) / 1000) * +opt.speed; last = at; if (clock >= end) { if (own) { clock = end; playing = false; } else again(); ui(); } draw(); } else last = 0; requestAnimationFrame(tick); }
document.querySelectorAll('[data-k]').forEach(s => { const k = s.dataset.k, [a, b] = (s.dataset.of ?? '0,9').split(','); SEG[k].slice(+a, +b).forEach(([v, n]) => { const b = el('', '', n, 'button'); b.dataset.v = v; b.onclick = () => { opt[k] = v; if (k === 'run') return reset(); press(); draw(); ui(); }; s.append(b); }); });
function fit() { const h = innerHeight, w = $('grid').parentElement.clientWidth; let k, s; if (innerWidth > 1159) { k = cl(Math.min((h - 40) / 812, (w - 424) / (375 * 2.95)), .5, 1); s = Math.min((h - 40 - 102) / 1624, (w - 48 - 272 - 80 - 375 * k - 48) / 1500, 1); } else if (innerWidth > 639) { k = cl((w - 340) / 375, .5, 1); s = (w - 50) / 1500; } else { k = cl(w / 375, .5, 1); s = (w - 18) / 750; } css.setProperty('--k', k); css.setProperty('--s', s); }
$('play').onclick = () => { if (!playing && clock >= end - .01) again(); playing = !playing; last = 0; ui(); draw(); };
$('range').oninput = e => { playing = false; if (own) again(); clock = +e.target.value; draw(); ui(); };
$('moreBtn').onclick = () => { const m = $('more'); m.hidden = !m.hidden; $('moreBtn').setAttribute('aria-expanded', !m.hidden); };
addEventListener('resize', fit);
const pic = new Image(); pic.src = IMG.keyboard;
Promise.all([document.fonts.ready, pic.decode().catch(() => 0)]).then(() => {
  document.body.append(el('', 'position:absolute;width:0;height:0;overflow:hidden', '<svg width="0" height="0"><linearGradient id="lilac" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0dbf0"/><stop offset="1" stop-color="#8677b4"/></linearGradient></svg>'));
  ruler = el('t', 'visibility:hidden;left:-999px;top:0;transform:none'); const box = el('', 'position:absolute;width:0;height:0;overflow:hidden;font-size:17px;line-height:22px'); box.append(ruler); document.body.append(box); ruler.style.width = '';
  const go = playing, at = +(q.get('t') ?? 0); reset(at); playing = go && !at; ui(); requestAnimationFrame(tick);
});
