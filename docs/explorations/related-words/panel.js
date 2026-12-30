/* ---------- the panel ---------- */
let clock = 0, last = 0;
const LIST = ['today', 'line', 'mosaic', 'twist', 'map', 'fall'], SEG = { c: LIST.map(k => [k, CONCEPTS[k].name]), speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], word: [['many', 'Many words'], ['few', 'Few']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
function paint() { V.draw(); $('range').value = clock; $('time').textContent = clock.toFixed(2); $('at').textContent = own ? 'Your touch' : [...marks].reverse().find(m => m.t <= clock + 1e-6)?.name ?? ''; }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); $('range').max = end; $('range').value = clock; $('marks').innerHTML = own ? '' : marks.map(x => `<i style="left:${x.t / end * 100}%"></i>`).join(''); }
function scene() { own = false; log = []; marks = []; end = C.demo(); log.sort((a, b) => a.n - b.n); fresh(); clock = 0; V = new Phone($('live')); }
function load() {
  C = CONCEPTS[opt.c]; scene(); const n = LIST.indexOf(opt.c), list = l => `<ul>${l.map(x => `<li>${x}</li>`).join('')}</ul>`;
  $('note').innerHTML = `<h2>${C.name}</h2><p>${C.line}</p><h3>Try it</h3>${list(C.tryIt)}${C.cost.length ? `<h3>Cost</h3>${list(C.cost)}` : ''}`; press_(); ui(); paint();
}
function press_() { document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); }
function tick(now) { if (playing) { if (last) clock += Math.min(.05, (now - last) / 1000) * +opt.speed; last = now; if (S.ptr && own) end = Math.max(end, clock + 2.6); if (clock >= end) { clock = end; playing = false; ui(); } const to = Math.round(clock / H); while (S.n < to) advance(); paint(); if (own) $('range').max = end; } else last = 0; requestAnimationFrame(tick); }
/* the reader takes over: later touches of the scene are dropped */
function mine() { if (S.li < log.length || !own) { log.length = S.li; snaps.length = Math.floor(S.n / 24) + 1; if (S.ptr) log.push({ n: S.n, k: 'up', cancel: true }); own = true; } playing = true; end = clock + 3; ui(); }
let hand = null; const box = $('live'), loc = e => { const r = box.getBoundingClientRect(), k = r.width / 375; return [(e.clientX - r.left) / k, (e.clientY - r.top) / k]; }, live = (k, e) => { const [x, y] = loc(e); log.push({ n: S.n, k, x, y, own: true }); };
box.addEventListener('pointerdown', e => { if (hand !== null) return; hand = e.pointerId; box.setPointerCapture(hand); mine(); live('down', e); });
box.addEventListener('pointermove', e => { if (e.pointerId === hand) live('move', e); }); for (const k of ['pointerup', 'pointercancel']) box.addEventListener(k, e => { if (e.pointerId === hand) { hand = null; live('up', e); end = clock + 3; } });
document.querySelectorAll('[data-k]').forEach(s => { const k = s.dataset.k; SEG[k].forEach(([v, n]) => { const b = document.createElement('button'); b.textContent = n; b.dataset.v = v; if (v === 'today') b.className = 'first'; b.onclick = () => { opt[k] = v; if (k !== 'speed') { load(); playing = true; last = 0; } press_(); ui(); }; s.append(b); }); });
const root = document.documentElement; if (!getComputedStyle(root).getPropertyValue('--background').trim()) root.classList.add('alone');
const fit = () => { if (window.clearArea) { root.style.setProperty('--k', clearArea.fit(1).k); return; } const tall = root.classList.contains('alone'), w = innerWidth, room = w <= 600 ? w - 24 : w - 300 - (tall && w >= 1000 ? 290 : 0); root.style.setProperty('--full', tall ? innerHeight + 'px' : '0'); root.style.setProperty('--k', cl(Math.min(tall && w > 600 ? (innerHeight - 48) / 812 : 1, room / 375), .4, 1)); };
addEventListener('resize', fit);
$('play').onclick = () => { if (!playing && clock >= end - .01) { if (own) load(); else { seek(0); clock = 0; } } playing = !playing; last = 0; ui(); };
$('range').oninput = e => { playing = false; clock = +e.target.value; seek(clock); paint(); ui(); };
$('moreBtn').onclick = () => { const m = $('more'); m.hidden = !m.hidden; $('moreBtn').setAttribute('aria-expanded', !m.hidden); };
addEventListener('keydown', e => { if (e.key === ' ' && !/BUTTON|INPUT/.test(e.target.tagName)) { e.preventDefault(); $('play').click(); } });
window.__P = { seek(t) { playing = false; clock = t; seek(t); paint(); ui(); }, opt, load, get S() { return S; }, get end() { return end; }, set(k, v) { opt[k] = v; load(); playing = false; ui(); } };
document.fonts.ready.then(() => { fit(); load(); if (q0.get('t')) __P.seek(+q0.get('t')); else { playing = true; ui(); } requestAnimationFrame(tick); });
