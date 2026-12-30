/* ---- the clock and the page: two phones, each with its own page ---- */
const $ = i => document.getElementById(i), q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches, opt = { speed: q.get('speed') || '1', calm: still ? 'on' : 'off' };
const nested = self !== top && !/[?&]framed\b/.test(location.search), build = () => [play(new Sim('ex0')), play(new Tray())], both = [], big = {}; let clock = +(q.get('t') ?? 0), playing = !still && !q.has('t'), last = 0, lead, models, own = false, end = 8, shape = '';
function draw() { both.forEach((p, n) => p.draw(models[n], clock, opt.calm === 'on')); $('range').value = clock; $('time').textContent = clock.toFixed(1); $('at').textContent = own ? 'Your turn' : [...models[1].marks].filter(b => b[0] <= clock + 1e-6).sort((a, b) => a[0] - b[0]).at(-1)?.[1] ?? ''; }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); $('range').max = end; $('marks').innerHTML = own ? '' : models[1].marks.slice(1).map(b => `<i style="left:${b[0] / end * 100}%"></i>`).join(''); document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); }
function again() { own = false; clock = 0; models = build(); lead = models[1]; end = Math.max(...models.map(m => m.end)); }
function mine() { if (!own) models.forEach(m => { m.tried.clear(); m.cut(clock); m.F.fo.set(clock, 0); }); own = true; lead.cut(clock); lead.F.fo.set(clock, 0); playing = true; last = 0; more(); }
const more = () => { end = Math.max(lead.end ?? 9, clock + 5); };
function tick(at) { if (playing) { if (last) clock += Math.min(.05, (at - last) / 1000) * +opt.speed; last = at; if (clock >= end) { if (own) { clock = end; playing = false; } else again(); ui(); } draw(); } else last = 0; requestAnimationFrame(tick); }
/*HANDS*/
function stage() {
  const S = $('stage'), A = window.clearArea, W = A ? A.width - 32 : S.parentElement.clientWidth, side = A ? 0 : innerWidth < 560 ? 0 : 204, H = A ? A.height - 16 : innerWidth < 560 ? 900 : nested ? 504 : innerHeight - 24, k = Math.min(1, (H - 30) / 812, (W - side - 16) / 2 / 375); S.innerHTML = ''; both.length = 0;
  [['Now', Phone], ['One change', TrayPhone]].forEach(([name, P], n) => { const b = el('one'), w = el('pw', `--k:${k.toFixed(4)}`); b.append(w, el('cap2', '', name, 'p')); S.append(b); const p = new P(w); both.push(p); hands(p.S, n); }); draw();
}
function fit() { const now = [innerWidth, nested ? 0 : innerHeight].join(); if (now !== shape) { shape = now; stage(); } }
$('play').onclick = () => { if (own) { again(); playing = true; } else playing = !playing; last = 0; ui(); };
$('range').oninput = e => { playing = false; clock = +e.target.value; draw(); ui(); };
$('moreBtn').onclick = () => { const o = $('more'); o.hidden = !o.hidden; $('moreBtn').setAttribute('aria-expanded', !o.hidden); };
addEventListener('resize', () => both.length && fit());
const pic = new Image(); pic.src = IMG.keyboard;
Promise.all([document.fonts.ready, pic.decode().catch(() => 0)]).then(() => {
  document.body.append(el('', 'position:absolute;width:0;height:0;overflow:hidden', '<svg width="0" height="0"><linearGradient id="lilac" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0dbf0"/><stop offset="1" stop-color="#8677b4"/></linearGradient></svg>'));
  ruler = el('t', 'visibility:hidden;left:-999px;top:0;transform:none'); const box = el('', 'position:absolute;width:0;height:0;overflow:hidden;font-size:17px;line-height:22px'); box.append(ruler); document.body.append(box); ruler.style.width = '';
  const set = { speed: [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']], calm: [['off', 'Full motion'], ['on', 'Reduced']] };
  for (const k in set) { const s = document.querySelector(`[data-k=${k}]`); set[k].forEach(([v, n]) => { const b = el('', '', n, 'button'); b.dataset.v = v; b.onclick = () => { opt[k] = v; ui(); draw(); }; s.append(b); }); }
  const from = clock; again(); clock = from; fit(); ui(); requestAnimationFrame(tick);
});
