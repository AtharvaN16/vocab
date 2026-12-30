const CON = {};

/* ================= the approved page ================= */
CON.now = {
  name: 'The approved page', line: 'The pile with plain words, as we agreed.', len: 6, vals: { s: 0 },
  build(root) { const p = add(root, pile()), w = add(root, heading()); veils(root); root.append(topKeys()); w.style.zIndex = 30; return v => move(p, 0, -v('s')); },
  scene(P) { P.say(1, 'Scroll'); P.swipe(1, 's', 0, 330, { x: [200, 200], y: [620, 380], r: .8, z: 1 }); P.say(3.6, 'Back up'); P.swipe(3.6, 's', 330, 0, { x: [200, 200], y: [380, 620], r: .8, z: 1 }); },
  hand: { move(P, t, g) { P.v.s.set(t, Math.max(-60, Math.min(420, g.s0 - g.dy))); }, down: (P, t, g) => { g.s0 = P.at('s', t); }, up(P, t, g) { P.v.s.go(t, cl(P.at('s', t) - g.vy * .2, 0, 360), .6, 1); } },
};

/* ================= 1. a line from a book ================= */
const LINES = [
  { t: 'All his @ expectations, all his confidence had been justified.', a: 'Jane Austen', b: 'Persuasion, 1817' },
  { t: 'He had been foolishly @ and confident.', a: 'George Eliot', b: 'Adam Bede, 1859' },
  { t: '@ by nature, Troy had a power of eluding grief by simply adjourning it.', a: 'Thomas Hardy', b: 'Far from the Madding Crowd, 1874', up: 1 },
];
CON.line = {
  name: 'A line from a book', line: 'The page opens on a real sentence. Swipe, and the next one forms around the word.', len: 10.6, vals: { o: 0, L: 0, p: 0 },
  build(root, big) {
    const pl = add(root, pile()), V = veils(root), box = add(root, el('a', '', 'z-index:25'));
    const sets = LINES.map(l => { const q = add(box, el('a quote')); l.t.split(' ').forEach((w, i) => { if (i) q.append(' '); q.append(el(w === '@' ? 'me' : '', w === '@' ? (l.up ? 'Sanguine' : 'sanguine') : w, '', 'span')); }); return { q, up: l.up || 0 }; });
    const src = LINES.map(l => add(box, el('a from', `<b>${l.a}</b>${l.b}`))), dots = add(box, el('a dots', '<i></i><i></i><i></i>'));
    const hero = add(root, el('a hero', '<span class="cap"><i>S</i><i>s</i></span><span>anguine</span>')), [S, s] = hero.querySelectorAll('i'), cap = hero.firstChild, spk = add(root, el('a', sym('s-speaker', 38), 'color:#8f8f8f;z-index:30')); root.append(topKeys());
    const wide = (ch, w) => { const e = add(root, el('a hero', ch)); e.style.fontWeight = w; const x = e.getBoundingClientRect().width / root.getBoundingClientRect().width * 375; e.remove(); return x; };
    const WS = [wide('S', 600), wide('S', 800)], ws = [wide('s', 600), wide('s', 800)];
    sets.forEach(x => { const m = x.q.querySelector('.me'); x.x = 36 + m.offsetLeft; x.y = 124 + m.offsetTop; x.h = x.q.offsetHeight; x.w = [...x.q.children].filter(e => e !== m).map(e => { const dx = e.offsetLeft + e.offsetWidth / 2 - m.offsetLeft - m.offsetWidth / 2, dy = e.offsetTop - m.offsetTop, d = Math.hypot(dx, dy * 1.4); return { e, d: cl(d / 330) }; }); });
    const along = (L, k) => { const i = cl(Math.floor(L), 0, 1), u = L - i; return mix(sets[i][k], sets[i + 1][k], u); };
    return v => {
      const o = v('o'), L = v('L'), p = v('p'), e = cl(p), home = Math.max(1 - o, sm(e)), at = L < 0 ? L * .3 : L > 2 ? 2 + (L - 2) * .3 : L;
      const x = mix(along(at, 'x'), 35, home), y = mix(along(at, 'y') - 40 * p * (1 - e), 121.5, home), k = mix(1, 40 / 36, home), w = home, up = Math.max(cl(along(at, 'up')), home); move(hero, x, y, k); hero.style.fontWeight = Math.round(mix(600, 800, cl(w))); hero.style.letterSpacing = mix(-.7, -.9, cl(w)) + 'px'; hero.style.color = '#e0e0e0';
      cap.style.width = mix(mix(ws[0], ws[1], w), mix(WS[0], WS[1], w), up) + -.7 + 'px'; S.style.opacity = sm(up * 2); s.style.opacity = 1 - sm(up * 2 - 1); S.style.transform = `scale(${mix(.746, 1, up)})`; s.style.transform = `scale(${mix(1, 1.34, up)})`;
      sets.forEach((q, i) => { const d = at - i, far = Math.abs(d); q.q.style.visibility = far > .9 ? 'hidden' : 'visible'; if (far > .9) return; q.w.forEach(({ e: b, d: n }) => { const late = i === 0 && o < .999 ? sm(win(o, .8 + .1 * n, .96 + .035 * n)) : 1, a = (1 - sm(win(far, .02 + .1 * (1 - n), (.3 + .13 * (1 - n))))) * late * (1 - sm(win(e, .22 * (1 - n), .32 + .22 * (1 - n)))); b.style.opacity = a.toFixed(3); b.style.transform = `translate3d(${(-d * (34 + 60 * n)).toFixed(2)}px,${((1 - late) * 7 - e * 54).toFixed(2)}px,0)`; }); if (big) soft(q.q, 7 * win(far, .05, .6) + 5 * win(e, .1, .6)); });
      const sy = 124 + along(at, 'h') + 16, sa = sm(win(o, .7, 1)) * (1 - sm(win(e, 0, .3))); src.forEach((c, i) => { move(c, 0, sy - e * 54); seen(c, sa * (1 - sm(Math.abs(at - i) * 2.4))); }); move(dots, 309, sy + 17 - e * 54); seen(dots, sa); [...dots.children].forEach((c, i) => c.style.opacity = mix(.25, 1, cl(1 - Math.abs(at - i))));
      move(pl, 0, mix(268, 0, p) + (1 - o) * 150); seen(pl, sm(win(o, .2, .8))); move(spk, 222, 126); seen(spk, sm(win(home, .82, 1))); V.up.style.opacity = sm(win(e, .6, 1));
    };
  },
  scene(P) {
    P.say(.6, 'Opens'); P.v.o.go(.6, 1, .8, 1); P.tick(1.05, .35);
    P.say(2.9, 'Swipe'); P.swipe(2.9, 'L', 0, 1, { x: [290, 120], y: [300, 300], r: .62, z: .88 }); P.tick(3.3, .4); P.say(5, 'Swipe'); P.swipe(5, 'L', 1, 2, { x: [290, 120], y: [300, 300], r: .62, z: .88 }); P.tick(5.4, .4);
    P.say(7.2, 'Scroll'); P.swipe(7.2, 'p', 0, 1, { x: [200, 200], y: [620, 420], r: .6, z: 1 }); P.tick(7.75, .5); P.say(9.2, 'Back up'); P.swipe(9.2, 'p', 1, 0, { x: [200, 200], y: [420, 620], r: .6, z: 1 });
  },
  hand: { down(P, t, g) { g.L0 = P.at('L', t); g.p0 = P.at('p', t); }, move(P, t, g) { g.side ? P.at('p', t) < .3 && P.v.L.set(t, g.L0 - g.dx / 300) : P.v.p.set(t, Math.max(-.08, g.p0 - g.dy / 268)); }, up(P, t, g) { if (g.side) { const to = cl(Math.round(cl(P.at('L', t) - g.vx / 900, g.L0 - 1, g.L0 + 1)), 0, 2); P.v.L.go(t, to, .62, .88, -g.vx / 300); P.tick(t + .2, .4); } else P.v.p.go(t, P.at('p', t) - g.vy / 900 > .5 ? 1 : 0, .6, 1, -g.vy / 268); } },
};

/* ================= 2. one shape ================= */
CON.shape = {
  name: 'One shape', line: 'One big mark leads the page. As you swipe, it turns into the next section’s mark.', len: 12, vals: { q: 0 },
  build(root, big) {
    root.append(Object.assign(heading(), {})); const card = add(root, el('a paper', '', 'left:24px;top:190px;width:327px;height:588px;border-radius:28px;box-shadow:0 1px 2px rgba(0,0,0,.35),0 14px 40px rgba(0,0,0,.5)'));
    const m = new Mark(card, 216, big ? 2 : 1.2); m.cv.style.left = (327 - 216) / 2 - 24 + 'px'; m.cv.style.top = 50 - 24 + 'px';
    const T = CARDS.map(c => { const e = add(card, el('a', `<div class="nm">${c.name}${c.of ? `<em>${c.of}</em>` : ''}</div><div class="tx${c.low ? ' low ' + c.k : ''}">${c.body}</div>${c.foot ? `<div class="say" style="position:absolute;left:0;top:186px;width:271px;color:#8f8f8f">${c.foot}</div>` : ''}`, 'left:28px;top:326px;width:271px')); return e; }); root.append(topKeys());
    return v => {
      const q = v('q'), i = cl(Math.floor(q), 0, 4), u = q - i, a = CARDS[i].k, b = CARDS[i + 1].k; m.draw(a, b, u, a === 'def' ? q * 45 * rad : 0);
      T.forEach((e, n) => { const d = q - n, f = Math.abs(d); seen(e, 1 - sm(win(f, .04, .42))); move(e, -d * 90, 0); if (big) soft(e, 8 * win(f, .06, .5)); });
    };
  },
  scene(P) { const go = (t, a, b) => { P.say(t, 'Swipe'); P.swipe(t, 'q', a, b, { y: [420, 420], r: .62, z: .74 }); P.tick(t + .36, b > 2 ? .8 : .4); }; go(.9, 0, 1); go(2.5, 1, 2); go(4.1, 2, 3); go(6.1, 3, 4); go(8.1, 4, 5); P.say(10.3, 'Swipe back'); P.swipe(10.3, 'q', 5, 4, { x: [130, 290], y: [420, 420], r: .62, z: .74 }); P.tick(10.66, .8); },
  hand: { down(P, t, g) { g.q0 = P.at('q', t); }, move(P, t, g) { const x = g.q0 - g.dx / 280; P.v.q.set(t, x < 0 ? x * .3 : x > 5 ? 5 + (x - 5) * .3 : x); }, up(P, t, g) { P.v.q.go(t, cl(Math.round(P.at('q', t) - g.vx / 900), Math.ceil(g.q0) - 1, Math.floor(g.q0) + 1) * 1 || 0, .62, .74, -g.vx / 280); P.v.q.ev.at(-1).to = cl(P.v.q.ev.at(-1).to, 0, 5); P.tick(t + .15, .6); } },
};

/* ================= 3. its neighbours ================= */
const ROWS = [
  { w: 'Despondent', k: 'ant', tag: 'Opposite', m: 'Low in spirits, with no hope left.', add: 1 }, { w: 'Gloomy', k: 'ant', tag: 'Opposite', m: 'Feeling that nothing good is coming.', add: 1 },
  { w: 'Sanguine' },
  { w: 'Hopeful', k: 'syn', tag: 'Similar', m: 'Feeling that what you want may well happen.' }, { w: 'Confident', k: 'syn', tag: 'Similar', m: 'Sure of yourself, or of how things will go.' }, { w: 'Optimistic', k: 'syn', tag: 'Similar', m: 'Expecting the best, often as a habit.', add: 1 }, { w: 'Buoyant', k: 'syn', tag: 'Similar', m: 'Cheerful, and hard to keep down.', add: 1 },
];
const FACTS = [CARDS[0], CARDS[1], CARDS[2], CARDS[5]];
CON.near = {
  name: 'Between its neighbours', line: 'Up and down: similar words and opposites, each with its own meaning. Sideways: more about this word.', len: 12, vals: { i: 2, h: 0 },
  build(root, big) {
    const R = ROWS.map(r => { const e = add(root, el('a nb', `<div class="w">${r.w}</div>`)); e.ins = (r.m ? [{ k: r.k, name: r.tag, body: r.m }] : FACTS).map(c => add(e, el('in', `<div class="lb">${label(c)}</div><div class="mn${c.low ? ' low ' + c.k : ''}">${c.body}</div>`))); if (r.add) e.plus = add(e, el('a plus', '<svg viewBox="0 0 24 24" width="24" height="24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"><path d="M12 5.5v13M5.5 12h13"/></svg>', 'left:259px;top:3px')); return e; });
    const hs = R.map(e => e.ins.map(x => x.offsetHeight + 60 + 46)), dots = add(root, el('a dots', FACTS.map(() => '<i></i>').join(''))), V = veils(root); V.up.style.background = 'linear-gradient(#191919 62%, rgba(25,25,25,.9) 69%, rgba(25,25,25,.65) 77%, rgba(25,25,25,.35) 85%, rgba(25,25,25,.1) 93%, rgba(25,25,25,0))'; V.up.style.height = '170px'; root.append(topKeys());
    return v => {
      const i = v('i'), h = v('h'), a = cl(Math.floor(h), 0, 2), own = mix(hs[2][a], hs[2][a + 1], cl(h - a)), open = ROWS.map((_, n) => sm(1 - Math.abs(i - n))), size = n => mix(62, n === 2 ? own : hs[n][0], open[n]), Y = [0]; for (let n = 1; n < ROWS.length; n++) Y[n] = Y[n - 1] + size(n - 1);
      const j = cl(Math.floor(i), 0, ROWS.length - 2), at = mix(Y[j], Y[j + 1], i - j);
      R.forEach((e, n) => {
        const d = Math.abs(i - n), y = 268 + Y[n] - at, o = open[n]; move(e, 0, y); const g = d < 1 ? mix(.26, .88, o) : mix(.26, .15, cl((d - 1) / 2)), c = Math.round(g * 255); e.firstChild.style.color = `rgb(${c},${c},${c})`; e.firstChild.style.transform = `scale(${mix(.8, 1, o)})`; if (e.plus) seen(e.plus, sm(win(o, .6, 1)));
        e.ins.forEach((x, m) => { const f = n === 2 ? h - m : 0, s = Math.abs(f); seen(x, sm(win(o, .68, 1)) * (1 - sm(win(s, .04, .45)))); x.style.transform = `translate3d(${-f * 90}px,${(1 - o) * -10}px,0)`; if (big) soft(x, 7 * win(s, .05, .5)); });
      });
      move(dots, 36, 268 + own - 46 + 14); seen(dots, sm(win(open[2], .94, 1))); [...dots.children].forEach((c, m) => c.style.opacity = mix(.25, 1, cl(1 - Math.abs(h - m))));
    };
  },
  scene(P) {
    const go = (t, a, b, name = 'Up') => { P.say(t, name); const up = b > a; P.swipe(t, 'i', a, b, { x: [210, 210], y: up ? [560, 440] : [440, 580], r: .5, z: .9, far: .4 }); for (let k = 1; k <= Math.abs(b - a); k++) P.tick(t + .2 + k * .11, .45); };
    go(.9, 2, 3); go(2.7, 3, 4); go(4.5, 4, 1, 'Down'); go(6.5, 1, 2); P.say(8.2, 'Sideways'); P.swipe(8.2, 'h', 0, 1, { y: [420, 420], r: .5, z: .9 }); P.tick(8.5, .3); P.swipe(9.7, 'h', 1, 3, { y: [420, 420], r: .55, z: .95 }); P.say(9.7, 'Sideways'); P.tick(10, .3); P.tick(10.12, .3);
  },
  hand: { down(P, t, g) { g.i0 = P.at('i', t); g.h0 = P.at('h', t); }, move(P, t, g) { if (g.side) { if (Math.abs(g.i0 - 2) < .5) P.v.h.set(t, Math.max(-.15, Math.min(3.15, g.h0 - g.dx / 280))); } else { const x = Math.max(-.2, Math.min(6.2, g.i0 - g.dy / 130)); if (Math.round(x) !== Math.round(P.at('i', t))) P.tick(t, .45); P.v.i.set(t, x); } }, up(P, t, g) { g.side ? P.v.h.go(t, cl(Math.round(cl(P.at('h', t) - g.vx / 1100, g.h0 - 1, g.h0 + 1)), 0, 3), .5, .9, -g.vx / 280) : P.v.i.go(t, cl(Math.round(P.at('i', t) - g.vy / 700), 0, 6), .5, .9, -g.vy / 130); } },
};

/* ================= 4. under your finger ================= */
CON.touch = {
  name: 'Under your finger', line: 'Run a finger over the word. The letters rise, and you hear and feel each syllable.', len: 7.4, vals: { h: 0, x: 20, on: 0 },
  build(root) {
    const pl = add(root, pile()), V = veils(root), w = add(root, el('a lt', [...'Sanguine'].map(c => `<span>${c}</span>`).join(''), 'z-index:30;font-size:62px')), L = [...w.children], SY = [0, 0, 0, 1, 1, 1, 1, 1], spk = add(root, el('a', sym('s-speaker', 38), 'color:#8f8f8f;z-index:30')), sy = ['SANG', 'gwin'].map(s => add(root, el('a syl', s))); root.append(topKeys());
    L.forEach(e => { e.style.letterSpacing = '-1.55px'; }); let mid = [];
    const rest = () => { L.forEach(e => { e.style.fontWeight = 800; e.style.marginLeft = 0; }); mid = L.map(e => 36 + e.offsetLeft + e.offsetWidth / 2); }; rest();
    return v => {
      const h = v('h'), x = v('x'), on = v('on'), H = cl(h); move(w, mix(35, 36, h), mix(106, 262, h), mix(40 / 62, 1, h)); const lit = [0, 0];
      L.forEach((e, n) => { const d = (x - mid[n]) / 34, near = Math.exp(-d * d) * on, s = SY[n]; lit[s] = Math.max(lit[s], Math.exp(-(d * d) * .5) * on); e._n = near; });
      L.forEach((e, n) => { const s = SY[n], strong = s ? .72 : 1, up = (e._n * 38 + lit[s] * 14) * strong; e.style.transform = `translate3d(0,${(-up).toFixed(2)}px,0)`; const c = Math.round(255 * mix(.88, mix(.4, .88, cl(.25 * lit[s] + e._n * 1.1)), H * on)); e.style.color = `rgb(${c},${c},${c})`; e.style.fontWeight = Math.round(mix(800, mix(640, 900, cl(e._n * strong + .2 * lit[s])), H * on)); e.style.marginLeft = n === 3 ? 14 * h + 'px' : '0px'; });
      const X = [36, 36 + L[3].offsetLeft]; sy.forEach((e, s) => { move(e, X[s] + 2, 262 + 104 + (1 - H) * -14); const c = Math.round(255 * mix(.4, .88, lit[s])); e.style.color = `rgb(${c},${c},${c})`; seen(e, sm(win(H, .7, 1))); });
      move(pl, 0, 260 * h); seen(pl, 1 - .72 * H); V.up.style.opacity = 1 - sm(win(H, 0, .4)); move(spk, 222, 126); seen(spk, 1 - sm(win(H, 0, .3)));
    };
  },
  scene(P) {
    P.say(.8, 'Hold the word'); P.touch(.7, 60, 160); P.v.h.go(.82, 1, .5, .8); P.v.on.go(.95, 1, .3); P.tick(.82, .5); P.v.x.set(.8, 58); P.v.fy.go(.82, 338, .5, 1);
    const run = (t, d, a, b) => { for (let i = 1; i <= 40; i++) { const u = i / 40, x = mix(a, b, sm(u) * .7 + u * .3); P.v.x.set(t + d * u, x); P.v.fx.set(t + d * u, x); } }; P.say(1.5, 'Slowly'); run(1.5, 1.9, 58, 318); P.tick(1.75, 1); P.tick(2.5, .55); P.say(3.8, 'Quickly'); run(3.8, .7, 318, 50); P.tick(4, .55); P.tick(4.32, 1);
    P.say(5.1, 'Let go'); P.lift(5.1); P.v.on.go(5.1, 0, .35, .6); P.v.h.go(5.14, 0, .55, .82); P.tick(5.5, .4);
  },
  hand: { down(P, t, g) { g.on = g.y > 110 && g.y < 200; if (g.on) { P.v.x.set(t, g.x); P.v.h.go(t, 1, .5, .8); P.v.on.go(t + .06, 1, .3); P.tick(t, .5); } }, move(P, t, g) { if (g.on) { const a = P.at('x', t), b = g.x + g.dx, edge = 36 + 118; if ((a - edge) * (b - edge) < 0) P.tick(t, b < edge ? 1 : .55); P.v.x.set(t, b); } }, up(P, t, g) { if (g.on) { P.v.on.go(t, 0, .35, .6); P.v.h.go(t + .04, 0, .55, .82); P.tick(t + .35, .4); } } },
};

/* ================= 5. rooms of colour ================= */
const HUES = { def: ['#1f2f86', '#c6d6ff', '#2b3d9f'], syn: ['#1f5a43', '#d8f04a', '#2b7156'], ant: ['#561520', '#f4b6d2', '#6e1f2c'], org: ['#8f4413', '#fff0c8', '#a85a22'] };
CON.colour = {
  name: 'Rooms of colour', line: 'The pile stays grey. A card you open fills the screen with its own deep colour.', len: 12.4, vals: { o: 0, r: 0, c: 0 },
  build(root, big) {
    const pl = add(root, pile()), V = veils(root), over = add(root, pile()), room = add(root, el('a room')), rs = CARDS.map(c => { const e = add(room, el('in', `<div class="tone"></div><div class="big a"></div><div class="gr"></div><div class="lb">${label(c)}</div><div class="bd${c.low ? ' low ' + c.k : ''}">${c.body}</div>${c.foot ? `<div class="say a">${c.foot}</div>` : ''}`)); e.classList.add('paper'); const [bg, ink, mk] = HUES[c.k]; e.children[0].style.background = bg; Object.assign(e.children[1].style, { width: '560px', height: '560px', background: mk, webkitMask: `url(${BIG[c.k]}) center / 100% no-repeat`, mask: `url(${BIG[c.k]}) center / 100% no-repeat` }); return e; }), w = add(root, heading()); w.style.zIndex = 30; root.append(topKeys()); over.style.zIndex = 26; V.down.style.zIndex = 27;
    return v => {
      const o = v('o'), O = cl(o), r = v('r'), c = Math.round(v('c')), W = mix(CW, 375, o), H = mix(CH, 812, o), cx = mix(SIDE[c], 187.5, o), cy = mix(TOPS[c] + CH / 2 - v('s0'), 406, o), i = cl(Math.round(r), 0, 5);
      room.style.width = W + 'px'; room.style.height = H + 'px'; room.style.borderRadius = mix(22, 46, O) + 'px'; room.style.transform = `translate3d(${cx - W / 2}px,${cy - H / 2}px,0) rotate(${LEANS[c] * (1 - o)}deg)`; seen(room, o > .003 ? 1 : 0); room.style.boxShadow = `0 14px 40px rgba(0,0,0,${.5 * sm(O * 4)})`; pl.cards.forEach((e, n) => { e.style.visibility = n === c && o > .003 ? 'hidden' : 'visible'; }); const lid = o > .003 ? 1 - sm(win(O, .03, .34)) : 0; seen(over, lid); over.cards.forEach((e, n) => { e.style.visibility = n > c && lid > .004 ? 'visible' : 'hidden'; }); V.down.style.opacity = 1 - sm(win(O, .03, .4));
      rs.forEach((e, n) => {
        const d = n - r; e.style.visibility = Math.abs(d) < 1 ? 'visible' : 'hidden'; if (Math.abs(d) >= 1) return; e.style.width = W + 'px'; e.style.transform = `translate3d(${(d * W).toFixed(2)}px,0,0)`; const col = sm(win(O, 0, .55)), [bg, ink] = HUES[CARDS[n].k], [tone, mark, , lb, bd, say] = e.children, low = CARDS[n].low; tone.style.opacity = col;
        const k = mix(1, 303 / 202, o); lb.style.transform = `translate(${mix(0, 18, o)}px,${mix(0, 199, o)}px) scale(${mix(1, 1.2, o)})`; bd.style.transform = `translate(${mix(0, 18, o)}px,${mix(0, 201 + (low ? 5 : 2), o)}px) scale(${k})`; lb.style.color = blend('#bdbdbd', ink, col); bd.style.color = blend('#8f8f8f', ink, col); bd.querySelectorAll('b').forEach(b => { b.style.color = blend('#bdbdbd', ink, col); }); if (CARDS[n].k === 'syn') bd.style.opacity = 1; lb.querySelectorAll('em').forEach(x => { x.style.color = 'inherit'; x.style.opacity = mix(.55, .6, col); }); lb.firstChild.style.filter = col > .01 ? `brightness(${mix(1, 1.05, col)})` : 'none';
        mark.style.transform = `translate(${mix(40, 10, o) + d * -120}px,${mix(230, 420, o)}px) rotate(${(CARDS[n].k === 'def' ? 12 + n * 45 : 0) + (1 - o) * -30 + d * 16}deg) scale(${mix(.6, 1, o)})`; mark.style.opacity = col; if (say) { say.style.color = ink; say.style.width = '290px'; say.style.transform = `translate(${mix(18, 36, o)}px,${mix(0, 201 + 2, o) + 54 + (e._h ??= bd.offsetHeight) * k + 18}px)`; say.style.opacity = .72 * sm(win(O, .6, 1)); say.style.whiteSpace = 'normal'; }
      });
      const j = cl(Math.floor(r), 0, 4), inkNow = blend(HUES[CARDS[j].k][1], HUES[CARDS[j + 1].k][1], r - j).match(/\d+/g).map(Number), g = 224, f = sm(win(O, .35, 1)); w.style.color = `rgb(${inkNow.map(q => Math.round(mix(g, q, f))).join(',')})`; w.children[1].style.color = `rgb(${inkNow.map(q => Math.round(mix(143, q, f))).join(',')})`; w.children[1].style.opacity = mix(1, .7, f); move(pl, 0, -v('s0'));
    };
  },
  scene(P) {
    const open = (t, n, x, y) => { P.say(t, 'Tap a card'); P.v.c.set(t - .01, n); P.v.r.set(t - .01, n); P.tap(t, x, y); P.v.o.go(t, 1, .5, .86); P.tick(t, .4); P.tick(t + .38, .8); }, shut = t => { P.say(t, 'Pull down'); P.touch(t - .12, 187, 380); for (let i = 1; i <= 12; i++) { P.v.fy.set(t + .24 * i / 12, 380 + 130 * i / 12); P.v.o.set(t + .24 * i / 12, 1 - .2 * i / 12); } P.lift(t + .24); P.v.o.go(t + .25, 0, .46, .92, -1.4); P.tick(t + .55, .6); };
    const go = (t, a, b) => { P.say(t, 'Swipe'); P.swipe(t, 'r', a, b, { y: [560, 560], r: .5, z: 1 }); P.v.c.set(t + .9, b); P.tick(t + .34, .4); };
    open(.9, 0, 146, 290); go(2.7, 0, 1); shut(4.4); open(5.7, 3, 250, 640); go(7.5, 3, 4); go(9.2, 4, 5); shut(11);
  },
  hand: { tapCard: 1, down(P, t, g) { g.o0 = P.at('o', t); g.r0 = P.at('r', t); g.open = g.o0 > .5; }, move(P, t, g) { if (!g.open) return; g.side ? P.v.r.set(t, Math.max(-.12, Math.min(5.12, g.r0 - g.dx / 375))) : g.dy > 0 && P.v.o.set(t, 1 - Math.min(.45, g.dy / 640)); }, up(P, t, g) { if (!g.open) return; if (g.side) { const to = cl(Math.round(cl(P.at('r', t) - g.vx / 900, g.r0 - 1, g.r0 + 1)), 0, 5); P.v.r.go(t, to, .5, 1, -g.vx / 375); P.v.c.set(t, to); P.tick(t + .1, .4); } else if (g.dy > 100 || g.vy > 700) { P.v.o.go(t, 0, .46, .92); P.tick(t + .3, .6); } else P.v.o.go(t, 1, .4, 1); }, tap(P, t, g) { if (g.open) { if (g.x < 70 && g.y < 100) P.v.o.go(t, 0, .46, .92); return; } const n = cardAt(g.x, g.y); if (n < 0) return; P.v.c.set(t, n); P.v.r.set(t, n); P.v.o.go(t + .001, 1, .5, .86); P.tick(t, .4); P.tick(t + .38, .8); } },
};
CON.colour.vals.s0 = 0;
const cardAt = (x, y) => { for (let n = 5; n >= 0; n--) { const cx = SIDE[n], cy = TOPS[n] + CH / 2, a = -LEANS[n] * rad, X = x - cx, Y = y - cy; if (Math.abs(X * Math.cos(a) - Y * Math.sin(a)) < CW / 2 && Math.abs(X * Math.sin(a) + Y * Math.cos(a)) < CH / 2) return n; } return -1; };

/* ================= 6. it gains weight ================= */
const LIFE = [['3 October', 'You saved it.', 230, 0], ['9 October', 'Right, for the first time.', 380, 1], ['21 October', 'It slipped.', 300, -1], ['27 October', 'Right again.', 450, 1], ['16 November', 'Right, two in a row.', 620, 1], ['Today', 'You know it now. It comes back on 14 March.', 860, 1]];
CON.weight = {
  name: 'It gains weight', line: 'A new word is thin. Every right answer makes it heavier, until it is yours.', len: 9, vals: { h: 0, d: 5, in: 0 },
  build(root, big) {
    const pl = add(root, pile()), V = veils(root), w = add(root, el('a lt', 'Sanguine', 'z-index:30;font-size:62px')), spk = add(root, el('a', sym('s-speaker', 38), 'color:#8f8f8f;z-index:30')), T = LIFE.map(l => add(root, el('a nb', `<div class="lb" style="margin-bottom:6px">${l[0]}</div><div class="mn">${l[1]}</div>`))), bars = LIFE.map(() => add(root, el('a', '', 'width:4px;border-radius:2px;background:#e0e0e0'))); root.append(topKeys());
    T.forEach(e => { e.style.width = '303px'; });
    return v => {
      const h = v('h'), H = cl(h), d = cl(v('d'), 0, 5), i = Math.min(4, Math.floor(d)), wt = mix(LIFE[i][2], LIFE[i + 1][2], d - i), now = mix(wt, 800, (1 - H) * cl(v('d') / 5)); w.style.fontWeight = Math.round(now); w.style.letterSpacing = mix(-.4, -1.55, cl((now - 230) / 600)) + 'px'; move(w, mix(35, 36, h), mix(106, 220, h), mix(40 / 62, 1, h));
      bars.forEach((b, n) => { const near = cl(1 - Math.abs(d - n)), hh = mix(16, 34, near) * mix(.2, 1, H); b.style.height = hh + 'px'; move(b, 36 + n * 58.8, 350 - hh); seen(b, sm(win(H, .4, 1)) * mix(n <= d + .01 ? .56 : .24, 1, near)); });
      T.forEach((e, n) => { const f = Math.abs(d - n); move(e, 0, 384); seen(e, sm(win(H, .78, 1)) * (1 - sm(win(f, .1, .5)))); if (big) soft(e, 6 * win(f, .1, .5)); });
      move(pl, 0, 330 * h); seen(pl, 1 - .72 * H); V.up.style.opacity = 1 - sm(win(H, 0, .4)); move(spk, 222, 126); seen(spk, 1 - sm(win(H, 0, .3)));
    };
  },
  scene(P) {
    P.say(.8, 'Hold the word'); P.touch(.7, 330, 160); P.v.h.go(.82, 1, .5, .86); P.tick(.82, .5); P.v.fy.go(.82, 350, .5, 1); P.v.d.set(.8, 5); const run = (t, d, a, b) => { for (let i = 1; i <= 40; i++) { const u = i / 40, x = mix(a, b, sm(u)); P.v.d.set(t + d * u, x); P.v.fx.set(t + d * u, 38 + x * 58.8); } };
    P.say(1.6, 'Back to the first day'); run(1.6, 1.1, 5, 0); P.say(3.2, 'Up to today'); run(3.2, 3.2, 0, 5); [1.5, 2.5, 3.2, 4, 5].forEach((f, n) => P.tick(3.5 + n * .58, .25 + n * .18)); P.say(7.2, 'Let go'); P.lift(7.2); P.v.h.go(7.22, 0, .55, .9); P.tick(7.6, .4);
  },
  hand: { down(P, t, g) { g.on = g.y > 110 && g.y < 200; if (g.on) { P.v.h.go(t, 1, .5, .86); P.tick(t, .5); } }, move(P, t, g) { if (g.on) { const a = P.at('d', t), b = cl((g.x + g.dx - 38) / 58.8, 0, 5); if (Math.round(a) !== Math.round(b)) P.tick(t, .25 + b * .15); P.v.d.set(t, b); } }, up(P, t, g) { if (g.on) { P.v.h.go(t, 0, .55, .9); P.v.d.go(t, 5, .4, 1); P.tick(t + .35, .4); } } },
};
const ORDER = ['line', 'shape', 'near', 'touch', 'colour', 'weight'];
