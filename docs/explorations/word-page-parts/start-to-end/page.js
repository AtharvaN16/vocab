/* ---- the clock ---- */
const $ = i => document.getElementById(i), q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches, opt = { mode: q.get('by') === 'hand' ? 'hand' : 'film', speed: q.get('speed') ?? '1', calm: still ? 'on' : 'off' };
let clock = +(q.get('t') ?? 0), playing = false, own = false, last = 0, end = 9, big, lead, film, minis = [], shape = '', said = '', shown = -2;
const nested = self !== top && !/[?&]framed\b/.test(location.search);
/* Watch: the eight steps play. Try it: the same phone, empty clock, your hand. A touch while it plays goes on from that moment */
function watch(from = 0, go = true) { own = false; opt.mode = 'film'; lead = film = new Flow().scene(); end = lead.end; clock = Math.min(from, end); playing = go; last = 0; ui(); draw(); }
function byHand() { own = true; opt.mode = 'hand'; lead = new Flow(); clock = .02; end = 5; playing = true; last = 0; ui(); draw(); }
function mine() { if (!own) { lead.tried.clear(); own = true; opt.mode = 'hand'; ui(); } lead.cut(clock); playing = true; last = 0; more(); }
const more = () => { end = clock + 5; };

/* ---- your own hand, on the edit page ---- */
let e_ = null;
function editHands(S) {
  const loc = ev => { const r = S.getBoundingClientRect(), k = r.width / 375; return [(ev.clientX - r.left) / k, (ev.clientY - r.top) / k]; }, on = (n, f) => S.addEventListener(n, ev => { if (n === 'pointerdown' ? lead.s(clock).ed : e_) { ev.stopImmediatePropagation(); f(ev, ...loc(ev)); } }, true), take = y => { const c = e_; mine(); c.took = 1; c.y0 = y; lead.pick(clock, c.sp.id); navigator.vibrate?.(8); };
  on('pointerdown', (ev, x, y) => { mine(); const sp = lead.hit(clock, x, y), s = lead.s(clock); e_ = { x, y, sp, tab: lead.F.tab.at(clock), roll: lead.F['r' + s.tab].at(clock), last: [[clock, x, y]] }; S.setPointerCapture(ev.pointerId); if (sp) lead.push(clock, sp.n, 1, sp.id); if (sp?.n === 'erow') e_.wait = setTimeout(() => { if (e_ && !e_.moved) take(e_.last.at(-1)[2]); }, 300); });
  on('pointermove', (ev, x, y) => {
    const c = e_, dx = x - c.x, dy = y - c.y, s = lead.s(clock), go = () => { more(); playing = true; }; c.last = [...c.last.filter(l => clock - l[0] < .1), [clock, x, y]]; if (c.took) { lead.pull(clock, y - c.y0); return go(); }
    if (!c.moved) { const grab = c.sp?.n === 'erow' && c.x < ED.x + 46; if (Math.hypot(dx, dy) < (grab ? 3 : 6)) return; c.moved = 1; clearTimeout(c.wait); if (c.sp) { lead.push(clock, c.sp.n, 0, c.sp.id); } if (grab) return take(y); c.way = Math.abs(dx) > Math.abs(dy) ? 'x' : 'y'; }
    if (c.sp?.n === 'toast') return; if (c.way === 'x') { const v = c.tab - dx / ED.step; lead.F.tab.set(clock, v < 0 ? v * .2 : v > 4 ? 4 + (v - 4) * .2 : v); } else { const max = lead.deep(lead.sheet(s).far[s.tab]), v = c.roll - dy; lead.F['r' + s.tab].set(clock, v < 0 ? v * .35 : v > max ? max + (v - max) * .35 : v); } go();
  });
  const up = (ev, x, y) => {
    const c = e_, s = lead.s(clock); e_ = null; clearTimeout(c.wait); mine(); if (c.sp) lead.push(clock, c.sp.n, 0, c.sp.id); const a = c.last[0], v = i => ([x, y][i - 1] - a[i]) / Math.max(.016, clock - a[0]), dx = x - c.x;
    if (c.took) lead.letgo(clock); else if (c.way === 'x') lead.flip(clock, s.tab - (Math.abs(dx) > 120 || Math.abs(v(1)) > 260 && v(1) * dx > 0 ? Math.sign(dx) : 0)); else if (c.way === 'y') lead.F['r' + s.tab].go(clock, cl(lead.F['r' + s.tab].at(clock) - v(2) * .2, 0, lead.deep(lead.sheet(s).far[s.tab])), .5); else if (c.sp && ev.type === 'pointerup') lead.touch(clock, c.sp, x, y); more(); ui();
  };
  on('pointerup', up); on('pointercancel', up);
}

/* ---- your own hand, everywhere else: the one of edit-in-place ---- */
/*HANDS*/

/* ---- the page ---- */
/* what you can do now, in one line */
function coach() {
  const s = lead.s(clock), o = lead.want(clock), k = s.card?.[0]; if (s.ed) return s.held ? 'Let go when it is in its place.' : s.na ? 'This key works as in the app today. It is not in this mock.' : s.tab ? 'Swipe for the other cards. Done brings you back.' : 'Hold a row and drag it. The first one shows in the deck.'; if (s.deck) return 'Tap the card.';
  if (o.wait) return 'The new words come in the same place.'; if (o.words) return 'Tap a word to remove it, or the empty one to add your own.'; if (o.ask || o.line) return 'Tap a line, or type what should change.'; if (o.empty) return 'Write it, or tap Generate.'; if (o.ed) return o.k === 'e' ? 'Type, tap Another, or tap Rewrite. The tick is Done.' : 'Type, or tap Rewrite. The tick is Done.';
  if (s.open) return k === 'D' ? 'Hold the definition or the example. Swipe to the next card. Pull down to close.' : k === 'O' ? 'Hold the text or the words.' : 'Hold the card to change its words.'; return 'Tap a card to open it, or hold it to write at once. The pencil opens the edit page.';
}
const stepNow = () => own ? -1 : film.chap.findLastIndex(c => c.t <= clock + .001);
function words() { const n = stepNow(), c = film.chap[n]; return c ? [`${n + 1}. ${c.name}`, c.say, c.hand] : ['Your turn', coach(), '']; }
function draw() {
  big.draw(lead, clock, opt.calm === 'on'); $('range').max = end; $('range').value = clock; $('time').textContent = clock.toFixed(1); $('at').textContent = own ? 'Your turn' : lead.marks.filter(b => b[0] <= clock + 1e-6).sort((a, b) => a[0] - b[0]).at(-1)?.[1] ?? '';
  const w = words(), n = stepNow(); if (said !== w.join()) { said = w.join(); document.querySelectorAll('.say').forEach(e => e.innerHTML = `${n < 0 || window.clearArea ? `<h2>${w[0]}</h2>` : ''}<p>${w[1]}</p>${w[2] ? `<p class="try"><b>By hand</b>${w[2]}</p>` : ''}`); }
  if (shown !== n) { shown = n; [...$('steps').children].forEach((b, i) => b.setAttribute('aria-pressed', i === n)); document.querySelectorAll('.clear-small button').forEach((b, i) => b.setAttribute('aria-pressed', i === n)); }
}
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); $('marks').innerHTML = own ? '' : film.chap.slice(1).map(c => `<i style="left:${c.t / end * 100}%"></i>`).join(''); document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); }
function tick(at) { if (playing) { if (last) clock += Math.min(.05, (at - last) / 1000) * +opt.speed; last = at; if (clock >= end) { clock = end; playing = false; ui(); } draw(); } else last = 0; requestAnimationFrame(tick); }
const phone = (host, k) => { const e = el('pw', `--k:${k.toFixed(4)}`); host.append(e); return new FlowPhone(e); }, live = p => { big = p; editHands(p.S); hands(p.S); };
function stills() { const m = new Flow().scene(); minis.forEach(([p, n]) => { const t = m.chap[n].still; for (const u of [0, t - .02, t]) p.draw(m, u, false); }); }
function stage() {
  const S = $('stage'); minis = []; S.innerHTML = ''; said = ''; shown = -2;
  if (window.clearArea) { clearArea.show(S, { ids: film.chap.map((c, n) => n), pick: 0, name: n => film.chap[n].name, choose: n => watch(film.chap[n].t), words: () => el(''), put: (h, n, k, b) => { const p = phone(h, k); b ? live(p) : minis.push([p, n]); } }); const w = S.querySelector('.clear-words'); w.innerHTML = ''; w.append(el('say')); }
  else { const M = getComputedStyle(S.parentElement), W = S.parentElement.clientWidth - parseFloat(M.paddingLeft) * 2, H = (nested ? 520 : innerHeight) - 24; live(phone(S, Math.min(1, innerWidth < 560 ? Math.min(W / 375, H / 812) : H / 812))); }
  stills(); draw();
}
function fit() { const now = [innerWidth, nested ? 0 : innerHeight].join(); if (now !== shape) { shape = now; stage(); } }
$('play').onclick = () => { if (!playing && clock >= end - .01 && !own) return watch(); playing = !playing; last = 0; ui(); };
$('range').oninput = e => { playing = false; clock = +e.target.value; draw(); ui(); };
$('moreBtn').onclick = () => { const o = $('more'); o.hidden = !o.hidden; $('moreBtn').setAttribute('aria-expanded', !o.hidden); };
addEventListener('resize', () => big && fit());
const pic = new Image(); pic.src = IMG.keyboard;
Promise.all([document.fonts.ready, pic.decode().catch(() => 0)]).then(() => {
  document.body.append(el('', 'position:absolute;width:0;height:0;overflow:hidden', '<svg width="0" height="0"><linearGradient id="lilac" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0dbf0"/><stop offset="1" stop-color="#8677b4"/></linearGradient></svg>'));
  ruler = el('t', 'visibility:hidden;left:-999px;top:0;transform:none'); const box = el('', 'position:absolute;width:0;height:0;overflow:hidden;font-size:17px;line-height:22px'); box.append(ruler); document.body.append(box); ruler.style.width = '';
  const set = { mode: [['film', 'Watch'], ['hand', 'Try it']], speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
  for (const k in set) { const s = document.querySelector(`[data-k=${k}]`); set[k].forEach(([v, n]) => { const b = el('', '', n, 'button'); b.dataset.v = v; b.onclick = () => { if (k === 'mode') return v === 'film' ? watch() : byHand(); opt[k] = v; ui(); draw(); }; s.append(b); }); }
  lead = film = new Flow().scene(); end = lead.end; film.chap.forEach((c, n) => { const b = el('', '', `${n + 1}. ${c.name}`, 'button'); b.onclick = () => watch(c.t); $('steps').append(b); }); fit(); if (opt.mode === 'hand') byHand(); else watch(clock, !still && !q.has('t')); requestAnimationFrame(tick);
});
