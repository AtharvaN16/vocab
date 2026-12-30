/* ---- the clock ---- */
const $ = i => document.getElementById(i), css = document.documentElement.style, q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches;
const opt = { run: q.get('run') || 'edit', speed: q.get('speed') || '1', calm: still ? 'on' : 'off' };
let clock = 0, end = 9, playing = !still && !q.has('t'), own = false, last = 0, big, lead;
const build = () => new Sim(opt.run).scene();
function start() { own = false; lead = build(); end = lead.end; big = new Phone($('live'), lead.lang); hands(big.S); }
function again() { own = false; clock = 0; lead = build(); end = lead.end; }
function mine() { if (!own) lead.tried.clear(); own = true; lead.cut(clock); playing = true; last = 0; more(); }
const more = () => { end = Math.max(lead.end ?? 9, clock + 5); };
/* the scene as still pictures. One tap goes to that moment */
function frames() { const g = $('grid'); g.innerHTML = ''; const sim = build(); lead.shots.forEach(([t, say]) => { const b = el('pick', '', '', 'button'), sm = el('sm', '', '', 'span'); b.append(sm, el('', '', say, 'b')); b.onclick = () => { if (own) again(); playing = false; clock = t; draw(); ui(); if ($('live').getBoundingClientRect().bottom < 200) $('live').scrollIntoView({ block: 'start', behavior: still ? 'auto' : 'smooth' }); }; g.append(b); const p = new Phone(sm, sim.lang); for (const u of [0, t - .02, t]) p.draw(sim, Math.max(0, u), false); }); }

/* ---- the reader's own hand ---- */
let g = null;
function hands(S) {
  const loc = ev => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; };
  const wait = (d, f) => g.wait = setTimeout(() => { if (!g) return; mine(); g.wait = 0; f(); if (navigator.vibrate) navigator.vibrate(8); ui(); }, d * 1000), take = id => { g.took = 1; g.y = g.last.at(-1)[2]; lead.mark(clock, 'You take a row'); lead.grab(clock, id); };
  const point = (h, x, y) => { const m = lead, i = h.id && m.item(m.s(clock), h.id); if (!i) return; const P = m.home(i, clock), [a, b] = turned(x - P.x, y - P.y, -P.l); return near(i.k, i.text, a / P.k, b / P.k); };
  S.addEventListener('pointerdown', ev => {
    mine(); const [x, y] = loc(ev), m = lead, o = m.want(clock), s = o.s; m.refresh(clock); const sp = m.hit(clock, x, y); g = { x, y, on: o.on, open: s.open, deck: s.deck, sp, n: sp?.n, last: [[clock, x, y]], sc: m.F.scroll.at(clock), row: m.F.at.at(clock) }; big.pressed = g.n; if (g.n && g.n !== 'deck') m.push(clock, g.n, 1, sp.id); S.setPointerCapture(ev.pointerId); if (g.n === 'toast') return;
    if (s.deck) { if (sp) m.C[s.face].s.go(clock, 1, .14); return; }
    /* a swipe to the side goes to the next card, at rest and while you write */
    g.side = s.open && (!o.on || s.mode === 'edit' && !s.list && [undefined, 'text', 'word', 'field'].includes(g.n));
    if (!o.on && !sp) {
      if (!s.open) m.F.scroll.set(clock, g.sc); g.key = s.open ? null : m.cardAt(clock, x, y); g.tile = m.tileAt(clock, x, y);
      if (s.open) { const e = m.exs(s); g.card = x > CARD.x && x < CARD.x + CARD.w && y > CARD.y && y < CARD.y + CARD.h; g.low = e.length && y > m.mid(s, s.card.slice(1)) - 46; g.px = m.C[s.card].px.at(clock); }
      const h = !g.tile || g.tile.w.saved ? m.grip(clock, x, y) : null;
      if (h) { m.down(clock, h); m.mark(clock, 'Your hold'); wait(HOLD, () => { if (h.hand) { g.up = h; const l = g.last.at(-1); g.ux = l[1]; g.uy = l[2]; m.mark(clock, 'It lifts'); return m.raise(clock, h.key); } g.held = 1; m.open(clock, h, point(h, x, y)); }); }
      else if (g.tile) { m.W[g.tile.w.id].s.go(clock, 1, .14); wait(1, () => { m.W[g.tile.w.id].s.go(clock, 0, .2); m.keep(clock, g.tile); g.held = 1; }); }
    }
    const row = s.list && o.ed && s.kb && sp?.id && (g.n === 'text' || g.n === 'grip'), some = row && m.rows(s).length > 1 && m.rows(s).some(i => i.id === sp.id); if (o.ed) { g.es = s.es; g.long = m.plan(clock).o.max > 0; } if (some && g.n === 'text') wait(.3, () => take(sp.id)); g.some = some; ui();
  });
  S.addEventListener('pointermove', ev => {
    if (!g) return; const [x, y] = loc(ev), m = lead, dx = x - g.x, dy = y - g.y, go = () => { more(); own = true; if (!playing) { playing = true; last = 0; } }; if (g.deck || g.n === 'toast') { if (Math.hypot(dx, dy) > 8) g.moved = 1; return; } const far = Math.hypot(dx, dy) > (g.n === 'grip' ? 3 : 6); g.last = [...g.last.filter(l => clock - l[0] < .1), [clock, x, y]];
    if (g.up) { if (!g.hauled && Math.hypot(x - g.ux, y - g.uy) < 5) return; if (!g.hauled) { g.hauled = 1; g.ux = x; g.uy = y; m.mark(clock, 'You move the card'); } m.haul(clock, x - g.ux, y - g.uy); return go(); }
    if (g.took) { m.carry(clock, dy); return go(); } if (!g.moved && !far) return;
    if (!g.moved) { g.moved = 1; if (g.wait) { clearTimeout(g.wait); g.wait = 0; mine(); if (!g.on) m.cancel(clock); if (g.tile) m.W[g.tile.w.id].s.go(clock, 0, .2); } g.way = Math.abs(dx) > Math.abs(dy) ? 'x' : 'y'; if (g.n === 'grip' && g.some) { mine(); return take(g.sp.id); } }
    if (g.held) return; if (g.way === 'x' && g.side) { const s = m.s(clock), dir = -Math.sign(dx), v = -dx / STEPX; g.swept = 1; m.F.at.set(clock, g.row + (dir && !m.can(s, dir) ? v * .16 : cl(v, -1, 1))); return go(); }
    if (!g.on && g.way === 'y') {
      if (!g.open) m.roll(clock, g.sc - dy);
      else if (g.card) { const s = m.s(clock), n = m.exs(s).length, ex = m.leaf(s); if (n > 1 && (g.low && (dy < 0 || g.px > .5) || dy < 0)) { let v = g.px - dy / STEP; v = v < 0 ? v * .3 : v > n - 1 ? n - 1 + (v - n + 1) * .3 : v; m.C[s.card].px.set(clock, cl(v, ex - 1.1, ex + 1.1)); g.leaf = 1; } else { g.pull = 1; m.F.pull.set(clock, dy > 0 ? dy : dy * .2); } }
    }
    else if (g.long && g.way === 'y') m.slide(clock, g.es - dy); go();
  });
  S.addEventListener('pointerup', ev => {
    const c = g, m = lead, [x, y] = loc(ev); g = null; big.pressed = null; if (!c) return; clearTimeout(c.wait); mine(); if (c.n && c.n !== 'deck') m.push(clock, c.n, 0, c.sp?.id); const a = c.last[0], v = i => (([x, y][i - 1] - a[i]) / Math.max(.016, clock - a[0])), dy = y - c.y, dx = x - c.x;
    if (c.deck) { if (c.sp && c.n !== 'toast') m.C[m.s(clock).face].s.go(clock, 0, .2); if (c.sp && !c.moved) { m.mark(clock, 'You open the page'); m.touch(clock, c.sp); } }
    else if (c.n === 'toast') { if (!c.moved) { m.mark(clock, 'Undo'); m.touch(clock, c.sp); } }
    else if (c.up) { m.mark(clock, 'You let go'); m.land(clock, !c.hauled); if (!c.hauled) m.open(clock, c.up, point(c.up, c.x, c.y)); }
    else if (c.took) m.drop(clock);
    else if (c.held) { }
    else if (c.swept) { const dir = -Math.sign(dx); m.mark(clock, 'You swipe'); m.pass(clock, Math.abs(dx) > STEPX * .35 || Math.abs(v(1)) > 260 && v(1) * dx > 0 ? dir : 0); }
    else if (!c.on) {
      if (!c.moved && c.wait) m.cancel(clock); if (c.tile && !c.moved) m.W[c.tile.w.id].s.go(clock, 0, .2);
      if (!c.moved) { if (c.sp) m.touch(clock, c.sp); else if (!c.open) { if (c.key) { m.mark(clock, 'You open a card'); m.lift(clock, c.key); } } else if (!c.card) m.lower(clock); }
      else if (!c.open) { if (c.way === 'y') m.roll(clock, m.F.scroll.at(clock) - v(2) * .25, 1); }
      else if (c.pull) { if (dy > 110 || v(2) > 700 && dy > 20) m.lower(clock); else m.F.pull.go(clock, 0, .34); }
      else if (c.leaf) { const s = m.s(clock), n = m.exs(s).length; m.turn(clock, cl(m.leaf(s) - (Math.abs(dy) > STEP * .45 || Math.abs(v(2)) > 250 && v(2) * dy > 0 ? Math.sign(dy) : 0), 0, n - 1)); }
    }
    else if (c.long && c.moved && c.way === 'y') m.slide(clock, c.es - dy - v(2) * .12, 1); else if (!c.moved || c.sp && !['text', 'word', 'field'].includes(c.n)) { m.mark(clock, 'Tap'); const sp = m.hit(clock, x, y); if (sp?.n === 'kb') return letter(x, y - KT); if (sp) m.touch(clock, sp, x, y); else m.aside(clock); }
    more(); ui();
  });
  S.addEventListener('pointercancel', () => { if (g) clearTimeout(g.wait); if (g?.took) { mine(); lead.drop(clock); } else if (g?.up) { mine(); lead.land(clock); } else if (g?.swept) { mine(); lead.pass(clock, 0); } else if (g && !g.on && !g.held) { mine(); lead.cancel(clock); } g = null; big.pressed = null; });
}
const put = c => { mine(); lead.type(clock, c); more(); };
function letter(x, y) { const r = y < 100 ? ['qwertyuiop', 6.5] : y < 154 ? ['asdfghjkl', 25] : y < 208 ? ['zxcvbnm', 61.5] : null; if (!r) return x > 98 && x < 277 && y < 262 ? put(' ') : 0; if (y > 154 && x > 322) return put('back'); const c = r[0][Math.floor((x - r[1] + 3) / 36.8)]; if (c && y > 46) put(c); }
addEventListener('keydown', e => {
  const m = lead, o = m.want(clock); if (own && (o.ed || o.typing || o.words) && !e.metaKey && !e.ctrlKey) { const by = { ArrowLeft: -1, ArrowRight: 1 }[e.key]; if (e.key === 'Enter') { mine(); m.touch(clock, { n: 'return' }); more(); } else if (e.key === 'Escape') { mine(); if (o.typing) m.back(clock); else m.rest(clock); more(); } else if (e.key === 'Backspace') put('back'); else if (by && o.it && o.ed) { mine(); m.caret(clock, cl(o.s.cur + by, 0, o.it.text.length)); } else if (e.key.length === 1) put(e.key); else return; e.preventDefault(); return; }
  if (e.target.tagName === 'INPUT' || e.target.tagName === 'BUTTON') return; if (e.key === ' ') { e.preventDefault(); $('play').click(); }
});

/* ---- the page ---- */
const NOTE = {
  edit: ['Edit', 'Hold a small card and let go. The card opens and the cursor is in its text.', 'Fixes: the text flew into a list. Now it never leaves its card.'],
  move: ['Order and deck card', 'Hold a definition and drag it. The first card is the one on the deck, and it says so.', 'Fixes: the order needed a list.'],
  new: ['New definition', 'Hold an empty place beside the cards. The new card comes there.', 'Fixes: “Another” was only in the list.'],
  del: ['Delete', 'One tap. The message with Undo is the one the app has now.', 'Fixes: a deleted text was gone for good.'],
  words: ['Synonyms, antonyms, same root', 'Hold the card. Tap a word to remove it, or the empty one to add.', 'Fixes: the words moved up. Now they stay, and the removed ones can come back.'],
  next: ['Many changes', 'While you write, swipe to the side. The next card comes, with the cursor in it.', 'Fixes: each card needed its own hold and its own Done.'],
  origin: ['Origin', 'It has its own button to look it up again.', 'Fixes: you had to delete it first.'],
  empty: ['Empty card', 'The last definition can go too. Then “add” puts the cursor on the card itself.', 'Fixes: “add your own” had no place to go.'],
  ex: ['Examples', 'As before: swipe up and down, hold for all of them.', ''],
  lang: ['Other languages', 'The same holds. A translation has no Rewrite and no Generate, as today.', 'Fixes: this was not drawn.'],
  hint: ['First time', 'A hold cannot be seen, so one line says it on the first open card.', 'It goes with your first hold.'],
};
const SEG = { speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], run: [['edit', 'Edit'], ['move', 'Order'], ['new', 'New'], ['del', 'Delete'], ['words', 'Words'], ['next', 'Many changes'], ['origin', 'Origin'], ['empty', 'Empty card'], ['ex', 'Examples'], ['lang', 'Spanish'], ['hint', 'First time']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
function draw() { big.draw(lead, clock, opt.calm === 'on'); $('range').value = clock; $('time').textContent = clock.toFixed(2); $('at').textContent = [...lead.marks].reverse().find(m => m[0] <= clock + 1e-6)?.[1] ?? ''; const n = own ? -1 : lead.shots.findLastIndex(s => s[0] <= clock + .01); [...$('grid').children].forEach((b, i) => { const v = String(i === n); if (b.getAttribute('aria-pressed') !== v) b.setAttribute('aria-pressed', v); }); }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); $('range').max = end; $('range').value = clock; $('marks').innerHTML = lead.marks.map(x => `<i style="left:${x[0] / end * 100}%"></i>`).join(''); }
function press() { document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); const [h, a, b] = NOTE[opt.run]; $('note').innerHTML = `<h1>${h}</h1><p>${a}</p><p class="cost">${b}</p>`; }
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
