const alone = !getComputedStyle(root).getPropertyValue('--background').trim(); if (alone) root.classList.add('alone');
const STEP = 1 / 480, stage = $('stage'), phones = {}, PAGE_KEY = e => e.x < 90 && e.y < 120;
for (const id of ORDER) { const f = make('figure', stage), cap = make('figcaption', f); cap.textContent = CONCEPTS[id].name; phones[id] = new Phone(make('div', f, 'pw'), CONCEPTS[id]); phones[id].fig = f; }

/* a finger that moves: the page is held from the first 10 pt down, in both phones */
const drop = Phone.prototype.reset; Phone.prototype.reset = function () { drop.call(this); this.held = false; this.at = null; this.armed = false; this.ticks = 0; };
const landUp = Phone.prototype.up;
Phone.prototype.move = function (x, y, t) {
  if (!this.at || !this.open) return; const dy = y - this.at.y; this.trail = (this.trail || []).filter(q => t - q.t < .08).concat({ y, t });
  if (!this.held) { if (dy < 10 || PAGE_KEY(this.at)) return; this.held = true; this.slack = dy; if (!opt.calm) this.c.hold(this); }
  const d = dy - this.slack, over = d > LINE - (this.armed ? SLACK : 0), crossed = over !== this.armed; this.armed = over; this.pulled = d; if (!opt.calm) this.c.drag(this, d, over, crossed);
};
Phone.prototype.up = function (x, y, t) {
  if (!this.held) { landUp.call(this, x, y); this.at = null; return; }
  const a = this.trail[0], b = this.trail[this.trail.length - 1], vy = b && t - b.t < .1 && b.t > a.t ? (b.y - a.y) / (b.t - a.t) : 0, goes = this.armed ? vy > -300 : vy > FLICK && this.pulled > 24;
  this.held = false; this.at = null; this.armed = false; this.trail = []; if (goes) this.open = false; if (opt.calm) { if (goes) this.calm.go(0, .16); } else this.c.free(this, goes, vy);
};

const tap = (t, x, y) => [{ t, k: 'down', x, y }, { t: t + .08, k: 'up', x, y }], ease = u => u * u * (3 - 2 * u);
const pull = (t, x, y, d, time, rest) => { const ev = [{ t, k: 'down', x, y }]; for (let s = 1 / 60; s <= time; s += 1 / 60) ev.push({ t: t + s, k: 'move', x: x + 6 * ease(s / time), y: y + d * ease(s / time) }); ev.push({ t: t + time + rest, k: 'up', x: x + 6, y: y + d }); return ev; };
const demo = () => ({ len: 5.6, marks: [[.58, 'Open'], [1.88, 'Close'], [2.78, 'Open'], [3.95, 'Pull'], [4.62, 'Let go']], ev: [...tap(.5, 196, 440), ...tap(1.8, 42, 74), ...tap(2.7, 196, 440), ...pull(3.7, 180, 330, 140, .6, .32)] });
let take = demo(), own = false, live = null, at = 0, clock = 0, head = 0, finger = null, playing = !url.has('t'), ended = 0;
const list = ORDER.map(id => phones[id]), reset = () => { list.forEach(p => p.reset()); at = 0; clock = 0; head = 0; finger = null; };
function run(to) {
  if (to < clock - 1e-6) reset(); head = to;
  for (let n = Math.round(clock / STEP); (n + 1) * STEP <= to + 1e-9; n++) {
    clock = (n + 1) * STEP;
    while (at < take.ev.length && take.ev[at].t <= clock) { const e = take.ev[at++]; finger = e.k === 'up' ? null : e; list.forEach(p => p[e.k](e.x, e.y, clock)); }
    list.forEach(p => p.step(STEP));
  }
}
const range = $('range');
function show_() {
  for (const p of list) { p.draw(); p.dot.style.opacity = finger && state.touch === 'on' ? 1 : 0; if (finger) p.dot.style.transform = `translate(${finger.x}px,${finger.y}px)`; }
  if (!live) range.value = clamp(clock / take.len); $('time').textContent = clock.toFixed(2) + ' s';
}
function panel() {
  document.querySelectorAll('[data-k]').forEach(s => s.querySelectorAll('button').forEach(b => b.setAttribute('aria-pressed', b.dataset.v === state[s.dataset.k])));
  $('glyph').setAttribute('d', playing ? 'M15 14h5v16h-5zM24 14h5v16h-5z' : 'M17 13.5v17l14-8.5z'); $('play').setAttribute('aria-label', playing ? 'Pause' : 'Play'); $('back').hidden = !own;
  $('marks').innerHTML = own ? '' : take.marks.map(([t, n]) => `<span style="left:${100 * t / take.len}%">${n}</span>`).join('');
}
function fit() {
  if (window.clearArea) { stage.style.setProperty('--phone', (clearArea.height - 16 - 30) * 375 / 812 + 'px'); stage.style.setProperty('--cols', 2); return; }
  const wide = alone && innerWidth > 760, W = wide ? innerWidth - 48 - 252 - 36 : document.body.clientWidth - (alone ? 24 : 0), H = wide ? innerHeight - 48 : 1e5;
  stage.style.setProperty('--phone', 2 * Math.floor(Math.min((W - 24) / 2, (H - 28) * 375 / 812, wide ? 400 : 340) / 2) + 'px'); stage.style.setProperty('--cols', 2);
}
function restart() { own = false; live = null; take = demo(); reset(); playing = true; panel(); show_(); }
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
document.querySelectorAll('[data-k]').forEach(s => s.addEventListener('click', e => { const b = e.target.closest('button'); if (!b) return; state[s.dataset.k] = b.dataset.v; if (s.dataset.k === 'calm') restart(); panel(); show_(); }));
for (const id of ORDER) {
  const s = phones[id].scr, spot = e => { const r = s.getBoundingClientRect(), k = r.width / 375; return { x: (e.clientX - r.left) / k, y: (e.clientY - r.top) / k }; }; let on = null;
  s.style.touchAction = 'none';
  s.addEventListener('pointerdown', e => {
    if (on !== null || e.button) return; on = e.pointerId; s.setPointerCapture(on); const q = spot(e);
    if (!own || clock > 30) { own = true; const open = phones[id].open; take = { len: .1, marks: [], ev: open ? tap(0, 196, 440) : [] }; reset(); if (open) run(1.4); }
    else if (!live) { take.ev = take.ev.filter(v => v.t <= clock); }
    playing = false; live = { up: 0 }; take.ev.push({ t: clock + STEP / 2, k: 'down', ...q }); panel();
  });
  s.addEventListener('pointermove', e => { if (e.pointerId === on) take.ev.push({ t: clock + STEP / 2, k: 'move', ...spot(e) }); });
  const up = e => { if (e.pointerId !== on) return; on = null; take.ev.push({ t: clock + STEP / 2, k: 'up', ...spot(e) }); if (live) live.up = clock; };
  s.addEventListener('pointerup', up); s.addEventListener('pointercancel', up);
}
addEventListener('resize', fit); fit(); panel();
window.__at = (t, set) => { Object.assign(state, set || {}); fit(); own = false; live = null; playing = false; take = demo(); reset(); run(t); panel(); show_(); return true; };
window.__ready = Promise.all([...document.images].map(i => i.decode().catch(() => {}))).then(() => { ready.forEach(f => f()); if (url.has('t')) run(+url.get('t')); show_(); requestAnimationFrame(t => { last = t; requestAnimationFrame(frame); }); return true; });
