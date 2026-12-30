/* ---- the clock and the page ---- */
const $ = i => document.getElementById(i), q = new URLSearchParams(location.search), still = matchMedia('(prefers-reduced-motion: reduce)').matches, ALL = Object.keys(FILM);
const opt = { pick: FILM[q.get('c')] ? q.get('c') : 'tools', speed: '1', calm: still ? 'on' : 'off', view: q.get('v') === 'b' ? 'b' : 'a' }, films = {};
let clock = +(q.get('t') ?? 0), playing = !still && !q.has('t'), last = 0, phones = [], shape = '';
const end = 11.6, film = () => films[opt.pick];
function draw() { for (const p of phones) p.draw(films[p.id], clock, opt.calm === 'on'); $('range').value = clock; $('time').textContent = clock.toFixed(2); $('at').textContent = film().beats.findLast(b => b[0] <= clock + 1e-6)[1]; }
function ui() { $('glyph').setAttribute('d', playing ? 'M16 14h4v16h-4zM24 14h4v16h-4z' : 'M17 13.5v17l14-8.5z'); }
function pick(id) { opt.pick = id; $('marks').innerHTML = film().beats.slice(1).map(b => `<i style="left:${b[0] / end * 100}%"></i>`).join(''); const s = FILM[id].say; $('note').innerHTML = `<p>${s[0]}</p><p><b>Long press</b> ${s[1]}</p><p><b>Good</b> ${s[2]}</p><p><b>Cost</b> ${s[3]}</p>`; stage(); }
function press() { document.querySelectorAll('[data-k] button').forEach(b => b.setAttribute('aria-pressed', opt[b.parentNode.dataset.k] === b.dataset.v)); document.querySelectorAll('[data-id]').forEach(b => b.setAttribute('aria-pressed', b.dataset.id === opt.pick)); }
function tick(at) { if (playing) { if (last) clock += Math.min(.05, (at - last) / 1000) * +opt.speed; last = at; if (clock >= end) clock = 0; draw(); } else last = 0; requestAnimationFrame(tick); }
/* the page is made for 1080 x 520. Inside another page (the thread) the window height says nothing, so there it is always 520 */
const nested = self !== top && !/[?&]framed\b/.test(location.search);
const phone = (host, id, k) => { const e = el('pw', `--k:${k.toFixed(4)}`, '', 'span'); e.style.display = 'block'; host.append(e); phones.push(new Phone(e, id)); };
function stage() {
  const H = (nested ? 520 : innerHeight) - 24, m = getComputedStyle($('stage').parentElement), W = $('stage').parentElement.clientWidth - parseFloat(m.paddingLeft) * 2, stack = innerWidth < 560, room = W - 320, k = stack ? Math.min(1, W / 375) : cl(H / 812, .5, 1), both = room >= 375 * k + 24 + 300, S = $('stage');
  phones = []; S.innerHTML = ''; S.className = !stack && both && opt.view === 'b' ? 'three' : ''; const [one, two] = $('view').children; one.textContent = both ? 'One idea' : 'Whole'; two.textContent = both ? 'Compare' : 'Close up';
  if (S.className) { const i = ALL.indexOf(opt.pick), z = Math.min((H - 24) / 812, (room - 32) / 1125, 1); for (const id of ALL.slice(i - i % 3, i - i % 3 + 3)) { const b = el('pick', '', `<b>${FILM[id].name}</b>`, 'button'); b.dataset.id = id; b.onclick = () => pick(id); S.append(b); phone(b, id, z); } }
  else { const near = !stack && (both ? k < .9 : opt.view === 'b'); if (stack || both || !near) phone(S, opt.pick, k);
    if (near) { const z = Math.min(1, (room - (both ? 375 * k + 24 : 0)) / 375), n = el('near', `height:${H}px;width:${375 * z}px`), cut = () => { n.style.setProperty('--a', Math.min(24, n.scrollTop) + 'px'); n.style.setProperty('--b', cl(n.scrollHeight - H - n.scrollTop, 0, 24) + 'px'); }; S.append(n); phone(n, opt.pick, z); n.scrollTop = 9999; n.onscroll = cut; cut(); } }
  press(); draw();
}
function fit() { const now = [innerWidth, nested ? 0 : innerHeight].join(); if (now !== shape) { shape = now; stage(); } }
$('play').onclick = () => { playing = !playing; last = 0; ui(); };
$('range').oninput = e => { playing = false; clock = +e.target.value; draw(); ui(); };
$('moreBtn').onclick = () => { const m = $('more'); m.hidden = !m.hidden; $('moreBtn').setAttribute('aria-expanded', !m.hidden); };
addEventListener('resize', fit); addEventListener('keydown', e => { if (e.target.closest?.('button,input')) return; if (e.key === ' ') { e.preventDefault(); $('play').click(); } });
/* the section marks come on a dark ground. Take it away, so they lie clean on every grey */
const clean = n => new Promise(done => { const i = new Image(); i.onload = () => { const c = document.createElement('canvas'); c.width = i.width; c.height = i.height; const x = c.getContext('2d'); x.drawImage(i, 0, 0); const d = x.getImageData(0, 0, c.width, c.height), a = d.data, base = Math.max(a[0], a[1], a[2]); for (let k = 0; k < a.length; k += 4) a[k + 3] *= sm(win(Math.max(a[k], a[k + 1], a[k + 2]), base + 8, base + 60)); x.putImageData(d, 0, 0); IMG[n] = c.toDataURL(); done(); }; i.onerror = done; i.src = IMG[n]; });
const pic = new Image(); pic.src = IMG.keyboard;
Promise.all([clean('motif'), clean('syn'), clean('ant'), document.fonts.ready, pic.decode().catch(() => 0)]).then(() => {
  document.body.append(el('', 'position:absolute;width:0;height:0;overflow:hidden', '<svg width="0" height="0"><linearGradient id="lilac" x1="0" y1="0" x2="1" y2="1"><stop stop-color="#e0dbf0"/><stop offset="1" stop-color="#8677b4"/></linearGradient></svg>'));
  ruler = el('t', 'visibility:hidden;left:0;top:0'); const box = el('', 'position:absolute;left:-999px;top:0;width:0;height:0;font-size:17px;line-height:22px'); box.append(ruler); document.body.append(box);
  for (const id of ALL) { films[id] = new Film(id); const b = el('', '', FILM[id].name, 'button'); b.dataset.id = id; b.onclick = () => pick(id); $('list').append(b); }
  [['speed', [['1', '1×'], ['0.5', '½×'], ['0.2', '⅕×']]], ['view', [['a', ''], ['b', '']]], ['calm', [['off', 'Full motion'], ['on', 'Reduced']]]].forEach(([k, list]) => { const s = document.querySelector(`[data-k=${k}]`); list.forEach(([v, n]) => { const b = el('', '', n, 'button'); b.dataset.v = v; b.onclick = () => { opt[k] = v; k === 'view' ? stage() : (press(), draw()); }; s.append(b); }); });
  $('range').max = end; pick(opt.pick); ui(); requestAnimationFrame(tick);
});
