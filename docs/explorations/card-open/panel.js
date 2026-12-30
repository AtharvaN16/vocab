const alone = !getComputedStyle(root).getPropertyValue('--background').trim(); if (alone) root.classList.add('alone');
const STEP = 1 / 480, PLACES = { top: [74, 214], middle: [196, 440], low: [312, 590] };
const stage = $('stage'), phones = {};
for (const id of ORDER) {
  const f = make('figure', stage), cap = make('figcaption', f), b = make('button', cap); b.textContent = CONCEPTS[id].name; b.onclick = () => { if (!window.clearArea) look(state.view === 'all' ? id : 'all'); };
  phones[id] = new Phone(make('div', f, 'pw'), CONCEPTS[id]); phones[id].fig = f;
}

/* the deck as one picture, for the concept that bends the whole screen */
function deckPicture(p) {
  const c = document.createElement('canvas'), k = 3; c.width = 375 * k; c.height = 812 * k; const g = c.getContext('2d'); g.scale(k, k); g.fillStyle = grey(G.deck); g.fillRect(0, 0, 375, 812);
  const plate = (e, inset, drop) => { const s = 1 - 2 * inset / 327; g.save(); g.translate(187.5, 150 + CARD.h + 24 + drop); g.scale(s, s); g.drawImage(e, -187.5, -(CARD.h + 24), 375, 506); g.restore(); };
  plate(p.far, 36, 22); plate(p.near, 18, 11); for (const n in p.deck) g.drawImage(p.deck[n], ...p.deck[n].at); g.drawImage(p.cast, 0, 150, 375, 506);
  g.save(); g.translate(24, 174); g.clip(new Path2D(PATHS.card)); g.drawImage(p.grain, 0, 0, 327, 458); g.drawImage(p.light, 0, 0, 327, 458); g.restore();
  const m = RECTS['c-meaning']; g.drawImage(p.meaning, 24 + m[0], 174 + m[1], m[2], m[3]);
  g.fillStyle = '#fff'; for (const q of PATHS.w44) { g.save(); g.translate(WORD0.x + q.x, WORD0.y); g.fill(new Path2D(q.d)); g.restore(); }
  return c;
}

/* the page the same way, from the same parts it rests on */
function pagePicture(p) {
  const c = document.createElement('canvas'), k = 3; c.width = 375 * k; c.height = 812 * k; const g = c.getContext('2d'); g.scale(k, k); g.fillStyle = grey(G.page); g.fillRect(0, 0, 375, 812);
  for (const e of [p.plate, ...Object.values(p.keys), p.tile, ...p.tabs, p.dots, p.def, p.speaker]) g.drawImage(e, ...e.at);
  g.drawImage(p.lines[0].firstChild, ...RECTS['p-foot']); g.fillStyle = grey(.88);
  PATHS.w44.forEach((q, i) => { g.save(); g.translate(WORD1.x + PATHS.w40[i].x, WORD1.y); g.scale(40 / 44, 40 / 44); g.fill(new Path2D(q.d)); g.restore(); });
  return c;
}

/* a take is a list of taps, so any moment can be built again in both directions */
const shown = () => ORDER.filter(id => state.view === 'all' || id === 'today' || id === state.view).map(id => phones[id]);
const tap = (t, x, y) => [{ t, k: 'down', x, y }, { t: t + .08, k: 'up', x, y }];
function demo() { const at = PLACES[state.place]; return state.turn === 'on' ? { len: 3.2, marks: [[.58, 'Open'], [.74, 'Close'], [1.9, 'Open']], ev: [...tap(.5, ...at), ...tap(.66, 42, 74), ...tap(1.82, ...at)] } : { len: 4, marks: [[.58, 'Open'], [2.88, 'Close']], ev: [...tap(.5, ...at), ...tap(2.8, 42, 74)] }; }
if (window.clearArea && state.view === 'all') state.view = ORDER[1];
let take = demo(), own = false, live = null, at = 0, clock = 0, head = 0, finger = null, playing = !url.has('t'), ended = 0;
const reset = () => { for (const id of ORDER) phones[id].reset(); at = 0; clock = 0; head = 0; finger = null; };
function run(to) {
  if (to < clock - 1e-6) reset(); head = to; const list = shown();
  for (let n = Math.round(clock / STEP); (n + 1) * STEP <= to + 1e-9; n++) {
    clock = (n + 1) * STEP;
    while (at < take.ev.length && take.ev[at].t <= clock) { const e = take.ev[at++]; if (e.k === 'down') { finger = e; list.forEach(p => p.down(e.x, e.y)); } else { finger = null; list.forEach(p => p.up(e.x, e.y)); } }
    list.forEach(p => p.step(STEP));
  }
}
const range = $('range');
function show_() {
  for (const p of shown()) { p.draw(); p.dot.style.opacity = finger && state.touch === 'on' ? 1 : 0; if (finger) p.dot.style.transform = `translate(${finger.x}px,${finger.y}px)`; }
  if (!live) range.value = clamp(clock / take.len); $('time').textContent = clock.toFixed(2) + ' s';
}
function panel() {
  document.querySelectorAll('[data-k]').forEach(s => s.querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === state[s.dataset.k])));
  document.querySelectorAll('.pick').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === state.view));
  $('glyph').setAttribute('d', playing ? 'M15 14h5v16h-5zM24 14h5v16h-5z' : 'M17 13.5v17l14-8.5z'); $('play').setAttribute('aria-label', playing ? 'Pause' : 'Play'); $('back').hidden = !own;
  $('marks').innerHTML = own ? '' : take.marks.map(([t, n]) => `<span style="left:${100 * t / take.len}%">${n}</span>`).join('');
  const c = CONCEPTS[state.view]; $('about').hidden = !c?.line; if (c?.line) $('about').innerHTML = `<p>${c.line}</p><ul>${c.why.map(w => `<li><b>+</b> ${w}</li>`).join('')}${c.cost.map(w => `<li><b>−</b> ${w}</li>`).join('')}</ul>`;
}
function fit() {
  const list = shown(); for (const id of ORDER) phones[id].fig.hidden = !list.includes(phones[id]);
  if (window.clearArea) { stage.style.setProperty('--phone', (clearArea.height - 16 - 30) * 375 / 812 + 'px'); stage.style.setProperty('--cols', list.length); return; }
  const wide = alone && innerWidth > 760, W = wide ? innerWidth - 48 - 252 - 36 : document.body.clientWidth - (alone ? 24 : 0), H = wide ? innerHeight - 48 : 1e5, n = list.length; let best = 0, cols = 1;
  for (let c = 1; c <= n; c++) { const rows = Math.ceil(n / c), w = Math.min((W - (c - 1) * 24) / c, ((H - (rows - 1) * 18) / rows - 28) * 375 / 812, 400); if (w > best + .5) { best = w; cols = c; } }
  if (!wide) { cols = n > 2 ? (W > 560 ? 3 : 2) : 2; best = Math.min(300, (W - (cols - 1) * 24) / cols); }
  stage.style.setProperty('--phone', best + 'px'); stage.style.setProperty('--cols', cols);
}
function restart() { own = false; live = null; take = demo(); reset(); playing = true; panel(); show_(); }
function look(id) { state.view = id; fit(); const t = clock; reset(); run(t); panel(); show_(); }
$('list').innerHTML = (window.clearArea ? [] : [['all', 'All']]).concat(ORDER.slice(1).map(id => [id, CONCEPTS[id].name])).map(([v, n]) => `<button class="pick" data-v="${v}">${n}</button>`).join('');
$('list').onclick = e => { const b = e.target.closest('button'); if (b) look(b.dataset.v); };
let last = 0;
function frame(now) {
  const dt = Math.min(.05, (now - last) / 1000); last = now;
  if (live) { run(head + dt); take.len = Math.max(take.len, clock); if (live.up && clock > live.up + 1.2) { live = null; take.len = clock; panel(); } show_(); }
  else if (playing) { const to = head + dt * state.speed; if (to >= take.len) { if ((ended += dt) > .4) { ended = 0; reset(); } } else run(to); show_(); }
  requestAnimationFrame(frame);
}
$('play').onclick = () => { playing = !playing; if (playing && clock >= take.len - .01) reset(); panel(); };
range.oninput = () => { live = null; playing = false; run(range.value * take.len); show_(); panel(); };
$('demo').onclick = restart;
$('moreBtn').onclick = e => { const open = $('more').hidden; $('more').hidden = !open; e.currentTarget.setAttribute('aria-expanded', open); };
document.querySelectorAll('[data-k]').forEach(s => s.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; state[s.dataset.k] = b.dataset.v; if (['place', 'turn', 'calm'].includes(s.dataset.k)) restart(); panel(); show_(); }));
for (const id of ORDER) {
  const s = phones[id].scr, spot = e => { const r = s.getBoundingClientRect(), k = r.width / 375; return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k }; }; let on = null;
  s.addEventListener('pointerdown', e => {
    if (on !== null || e.button) return; on = e.pointerId; s.setPointerCapture(on); const q = spot(e);
    if (!own || clock > 30) { own = true; const open = phones[id].open; take = { len: .1, marks: [], ev: open ? tap(0, ...PLACES.middle) : [] }; reset(); if (open) run(1.4); }
    else if (!live) { take.ev = take.ev.filter(v => v.t <= clock); }
    playing = false; live = { up: 0 }; take.ev.push({ t: clock + STEP / 2, k: 'down', ...q }); panel();
  });
  const up = e => { if (e.pointerId !== on) return; on = null; take.ev.push({ t: clock + STEP / 2, k: 'up', ...spot(e) }); if (live) live.up = clock; };
  s.addEventListener('pointerup', up); s.addEventListener('pointercancel', up);
}
addEventListener('resize', fit); fit(); panel();
window.__at = (t, view, set) => { Object.assign(state, set || {}); if (view) state.view = view; fit(); own = false; live = null; playing = false; take = demo(); reset(); run(t); panel(); show_(); return true; };
window.__ready = Promise.all([...document.images].map(i => i.decode().catch(() => {}))).then(() => { ready.forEach(f => f()); if (url.has('t')) run(+url.get('t')); show_(); requestAnimationFrame(t => { last = t; requestAnimationFrame(frame); }); return true; });
