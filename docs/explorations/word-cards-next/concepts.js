const CON = {};

/* ================= the approved page ================= */
CON.now = {
  name: 'The approved page', line: 'The pile with plain words, as we agreed.', len: 6, vals: { s: 0 },
  build(root) { const p = add(root, pile()), w = add(root, heading()); veils(root); root.append(topKeys()); w.style.zIndex = 30; return v => move(p, 0, -v('s')); },
  scene(P) { P.say(1, 'Scroll'); P.swipe(1, 's', 0, 330, { x: [200, 200], y: [620, 380], r: .8, z: 1 }); P.say(3.6, 'Back up'); P.swipe(3.6, 's', 330, 0, { x: [200, 200], y: [380, 620], r: .8, z: 1 }); },
  hand: { move(P, t, g) { P.v.s.set(t, Math.max(-60, Math.min(420, g.s0 - g.dy))); }, down: (P, t, g) => { g.s0 = P.at('s', t); }, up(P, t, g) { P.v.s.go(t, cl(P.at('s', t) - g.vy * .2, 0, 360), .6, 1); } },
};

/* ================= real cards, drawn by the app ================= */
const KW = 325, KH = 457, MID = 187.5, DECK = 403;
const card = (root, n, z) => { const e = add(root, el('a cd', '<i></i>', `background-image:url(${IMG[n]});z-index:${z}`)); e.veil = e.firstChild; return e; };
/* the word card: one title, three texts. The old text is gone before the next one comes, so nothing is seen twice */
const wordCard = (root, w, z) => { const e = card(root, 't0-' + w, z); e.ly = [1, 2, 3].map(n => { const l = el('ly', '', `background-image:url(${IMG['t' + n + '-' + w]})`); e.insertBefore(l, e.veil); return l; }); return e; };
const text = (e, n, m = 0) => { const f = x => x < 0 ? 0 : x; const a = [1 - sm(win(n, 0, .42)), sm(win(n, .5, 1)) * (1 - sm(win(m, 0, .42))), sm(win(m, .5, 1))]; e.ly.forEach((l, i) => seen(l, a[i])); };
/* place a card by its middle */
const put = (e, x, y, s = 1, r = 0) => { e.style.transform = `translate3d(${(x - KW / 2).toFixed(2)}px,${(y - KH / 2).toFixed(2)}px,0)${r ? ` rotate(${r.toFixed(3)}deg)` : ''} scale(${s.toFixed(4)})`; };
const shade = (e, a) => { a = cl(a); if (e.dark !== (a = +a.toFixed(3))) { e.dark = a; e.veil.style.background = a < 0 ? '' : `rgba(8,8,8,${a})`; } };
const lay = (a, b, t) => a.map((x, i) => mix(x, b[i], t));
const im = (n, x, y, w, h, z = 40) => el('a im', '', `background-image:url(${IMG[n]});left:${x}px;top:${y}px;width:${w}px;height:${h}px;z-index:${z}`);

/* the deck screen around the card */
function deck(root) {
  add(root, el('a floor')); const far = add(root, el('a plate', '', `width:255px;height:458px;background:#161616;z-index:1`)), near = add(root, el('a plate', '', `width:291px;height:458px;background:#1b1b1b;z-index:1`));
  const top = add(root, el('a', '', 'z-index:40')), foot = add(root, el('a', '', 'z-index:0')); top.append(im('k-settings', 20, 52, 48, 48), el('a ttl', 'All words'), im('k-plus', 307, 52, 48, 48)); foot.append(im('k-list', 20, 710, 56, 56), im('k-shuffle', 123.5, 706, 128, 64), im('k-study', 299, 710, 56, 56));
  const page = topKeys(); page.style.zIndex = 41; const st = page.querySelector('.status'); st.remove(); root.append(page); st.style.cssText += ';position:absolute;left:0;top:0;z-index:42'; root.append(st);
  /* o: 0 the deck, 1 the word */
  return o => { const a = 1 - sm(win(o, 0, .45)); seen(top, a); seen(foot, a); move(foot, 0, 26 * (1 - a)); seen(page, sm(win(o, .5, 1))); const b = 1 - sm(win(o, 0, .3)); move(near, 42, 185 - 22 * (1 - b)); move(far, 60, 196 - 44 * (1 - b)); seen(near, b); seen(far, b); };
}
const hit = (x, y, c) => { const [cx, cy, s, r = 0] = c, a = -r * rad, dx = x - cx, dy = y - cy; return Math.abs(dx * Math.cos(a) - dy * Math.sin(a)) < KW * s / 2 && Math.abs(dx * Math.sin(a) + dy * Math.cos(a)) < KH * s / 2; };

/* ================= 1. under the card ================= */
{
  const HOME = [MID, DECK, 1, 0], HIGH = [MID, 270, .72, -2.5], OPEN = [MID, 426, 1, 0], BACK = [MID, 320, .92, 0];
  const SPOT = { 3: [[100, 562, .56, -5], [278, 572, .56, 4.5], [186, 724, .56, -2]], 2: [[102, 566, .58, -4.5], [272, 584, .58, 4]] }, WAIT = { 3: [[66, 806, .37, -2.5], [309, 806, .37, 2.5], [MID, 802, .37, 0]], 2: [[120, 806, .37, -2.5], [255, 804, .37, 2.5]] };
  const WORDS = [['sanguine', ['s-syn', 's-ant', 's-org']], ['gossamer', ['s-g-syn', 's-g-org']]];
  const one = (P, t, k, r = .5) => { for (let i = 0; i < 4; i++) { const n = 'g' + i, to = i === k ? 1 : 0; if (Math.abs(P.at(n, t) - to) > .001) P.v[n].go(t, to, r, .88); } };
  CON.under = {
    name: 'Under the card', line: 'The card from your deck never leaves. It steps up, and the rest of the word slides out from under it.', len: 12.4, vals: { o: 0, u: 0, g0: 0, g1: 0, g2: 0, g3: 0 },
    build(root) {
      const chrome = deck(root), sets = WORDS.map(([w, s]) => ({ word: wordCard(root, w, 12), kids: s.map((n, i) => card(root, n, 5 + i)) }));
      return v => {
        const o = v('o'), u = v('u'), gs = [0, 1, 2, 3].map(i => v('g' + i)); chrome(o);
        sets.forEach((S, w) => {
          const rel = w - u, on = Math.abs(rel) < .999, spread = rel <= 0 ? 1 - sm(-rel * 1.8) : sm(win(1 - rel, .45, 1)), out = o * spread, g = Math.abs(rel) < .5 ? gs : [0, 0, 0, 0], kids = cl(g[1] + g[2] + g[3], 0, 1.05), any = cl(kids + g[0], 0, 1.05), spot = SPOT[S.kids.length], wait = WAIT[S.kids.length];
          let W = lay(HOME, HIGH, o); W[0] += rel * 430; W[3] += rel * 8; W = lay(lay(W, BACK, kids), HOME, g[0]);
          put(S.word, ...W); seen(S.word, on ? 1 : 0); text(S.word, o, g[0]);
          S.kids.forEach((e, i) => { const own = g[i + 1], under = lay([W[0], W[1] + 10, .5, 0], [spot[i][0] + rel * 430, ...spot[i].slice(1)], out), p = lay(lay(under, wait[i], cl(any - own, 0, 1.05)), OPEN, own); put(e, ...p); seen(e, on && out > .01 ? 1 : 0); e.style.zIndex = own > .02 ? 20 + Math.round(own * 5) : 5 + i; });
        });
      };
    },
    scene(P) {
      P.say(.8, 'Tap the card'); P.tap(.8, 187, 420); P.v.o.go(.86, 1, .56, .86); P.tick(.9, .35); P.tick(1.2, .6);
      P.say(2.8, 'Tap Synonyms'); P.tap(2.8, 90, 570); one(P, 2.86, 1); P.tick(2.9, .35); P.tick(3.2, .6);
      P.say(4.5, 'Tap Origin, waiting below'); P.tap(4.5, 187, 752); one(P, 4.56, 3); P.tick(4.6, .35); P.tick(4.9, .6);
      P.say(6.2, 'Pull it down'); P.swipe(6.2, 'g3', 1, 0, { x: [190, 176], y: [440, 610], far: .4, r: .5, z: .88 }); P.tick(6.7, .5);
      P.say(7.8, 'Swipe to the next word'); P.swipe(7.8, 'u', 0, 1, { x: [280, 110], y: [280, 290], far: .42, r: .62, z: .92 }); P.tick(8.2, .6);
      P.say(10, 'Pull down, it is your deck again'); P.swipe(10, 'o', 1, 0, { x: [190, 184], y: [260, 420], far: .42, r: .5, z: .9 }); P.tick(10.5, .6);
    },
    hand: {
      down(P, t, g) { g.o0 = P.at('o', t); g.u0 = P.at('u', t); g.w = cl(Math.round(g.u0), 0, 1); g.k = [0, 1, 2, 3].find(i => P.at('g' + i, t) > .5) ?? -1; if (g.k >= 0) g.g0 = P.at('g' + g.k, t); },
      move(P, t, g) { if (g.k >= 0) { P.v['g' + g.k].set(t, Math.min(1.03, g.g0 - g.dy / 420)); return; } if (g.side && g.o0 > .5) { const x = g.u0 - g.dx / 400; P.v.u.set(t, x < 0 ? x * .3 : x > 1 ? 1 + (x - 1) * .3 : x); } else P.v.o.set(t, Math.max(-.04, Math.min(1.05, g.o0 - g.dy / 380))); },
      up(P, t, g) { if (g.k >= 0) P.v['g' + g.k].go(t, P.at('g' + g.k, t) - g.vy / 1500 > .6 ? 1 : 0, .5, .88, -g.vy / 420); else if (g.side && g.o0 > .5) P.v.u.go(t, cl(Math.round(P.at('u', t) - g.vx / 1100), 0, 1), .6, .92, -g.vx / 400); else P.v.o.go(t, P.at('o', t) - g.vy / 1500 > .5 ? 1 : 0, .54, .88, -g.vy / 380); P.tick(t + .3, .5); },
      tap(P, t, g) {
        const list = WORDS[g.w][1].length; if (g.o0 < .5) { P.v.o.go(t, 1, .56, .86); return; }
        if (g.k >= 0) { let k = WAIT[list].findIndex((s, i) => i + 1 !== g.k && hit(g.x, g.y, s)); if (k >= 0) { one(P, t, k + 1); P.tick(t + .33, .6); } else if (!hit(g.x, g.y, OPEN)) one(P, t, -1); return; }
        let k = hit(g.x, g.y, HIGH) ? 0 : -1; for (let i = list - 1; i >= 0 && k < 0; i--) if (hit(g.x, g.y, SPOT[list][i])) k = i + 1; if (k < 0) P.v.o.go(t, 0, .54, .9); else { one(P, t, k); P.tick(t, .4); P.tick(t + .33, .6); }
      },
    },
  };
}

/* ================= 2. one table ================= */
{
  /* the cards never move; only the eye above them does. x, y, lean */
  const AT = [[0, 0, -1.5, 'sanguine'], [-166, -426, -3.5, 's-syn'], [170, -420, 3, 's-ant'], [-172, 432, 2.5, 's-ex'], [166, 430, -3, 's-org']], FAR = .53, HIGHY = 452, SPACE = .12;
  const view = (v) => { const z = v('z'), k = win(z, FAR, 1); return { z, a: v('a') * rad, x: v('x'), y: v('y'), cy: mix(HIGHY, DECK, k), k }; };
  const see = (e, V) => { const c = Math.cos(V.a), s = Math.sin(V.a), dx = (e[0] - V.x) * V.z, dy = (e[1] - V.y) * V.z; return [MID + dx * c - dy * s, V.cy + dx * s + dy * c, V.z, e[2] + V.a / rad]; };
  const fly = (P, t, i, r = .62, d = .9) => { const c = AT[i]; P.v.x.go(t, c[0] * (1 + SPACE), r, d); P.v.y.go(t, c[1] * (1 + SPACE), r, d); P.v.a.go(t, -c[2], r, d); P.v.i.set(t, i); };
  CON.table = {
    name: 'One table', line: 'The whole word lies on one table. The cards never move, you do: step back to see all, lean in to read one.', len: 10.6, vals: { o: 0, z: 1, x: 0, y: 0, a: 1.5, i: 0, d: 0 },
    build(root) {
      const chrome = deck(root), cs = AT.map((c, i) => i ? card(root, c[3], 5 + i) : wordCard(root, c[3], 11));
      return v => {
        const o = v('o'), V = view(v), dip = v('d'), far = sm(win(V.k, .25, 1)), i = Math.round(v('i')); V.z *= 1 - .2 * dip; chrome(o);
        AT.forEach((c, n) => { const wide = 1 + SPACE * V.k + .3 * (1 - o), p = see([c[0] * wide, c[1] * wide, c[2]], V); put(cs[n], ...p); const near = cl(1 - Math.hypot(c[0] * wide - V.x, c[1] * wide - V.y) / 340); shade(cs[n], n || o > .5 ? .68 * far * (1 - sm(near)) * (1 - dip) : 0); seen(cs[n], n ? sm(win(o, .02, .5)) : 1); if (!n) text(cs[0], o); });
      };
    },
    scene(P) {
      P.say(.8, 'Step back from the card'); P.tap(.8, 187, 420); P.v.o.go(.86, 1, .6, 1); P.v.z.go(.86, FAR, .66, .86); P.v.a.go(.86, 0, .66, .86); P.tick(.9, .35); P.tick(1.25, .55);
      P.say(2.8, 'Lean in on Synonyms'); P.tap(2.8, 90, 240); fly(P, 2.86, 1); P.v.z.go(2.86, 1, .62, .9); P.tick(2.9, .35); P.tick(3.3, .6);
      P.say(4.6, 'Drag the table'); P.touch(4.5, 290, 430); for (let i = 1; i <= 14; i++) { const u = sm(i / 14), T = 4.6 + .26 * i / 14; P.v.fx.set(T, mix(290, 130, u)); P.v.x.set(T, AT[1][0] * (1 + SPACE) + 160 * u); P.v.a.set(T, mix(3.5, .8, u)); } P.lift(4.86); fly(P, 4.861, 2, .56, .9); P.v.d.go(4.62, .55, .3, 1); P.v.d.go(4.9, 0, .56, 1); P.tick(5.2, .6);
      P.say(6.4, 'Step back'); P.tap(6.4, 330, 740); P.v.z.go(6.46, FAR, .62, .88); P.v.x.go(6.46, 0, .62, .9); P.v.y.go(6.46, 0, .62, .9); P.v.a.go(6.46, 0, .62, .9); P.tick(6.9, .5);
      P.say(8.2, 'Tap the word, it is your deck again'); P.tap(8.2, 187, 440); fly(P, 8.26, 0); P.v.z.go(8.26, 1, .6, .9); P.v.o.go(8.3, 0, .56, 1); P.tick(8.7, .6);
    },
    hand: {
      down(P, t, g) { g.in = P.at('z', t) > .75; g.o0 = P.at('o', t); g.X = P.at('x', t); g.Y = P.at('y', t); g.A = P.at('a', t); g.z0 = P.at('z', t); if (g.in && g.o0 > .5) P.v.d.go(t, .5, .35, 1); },
      move(P, t, g) { if (g.o0 < .5) { const p = cl(-g.dy / 300, 0, 1); P.v.o.set(t, p); P.v.z.set(t, mix(1, FAR, p)); return; } const k = 1 / P.at('z', t), a = -g.A * rad; P.v.x.set(t, g.X - (g.dx * Math.cos(a) - g.dy * Math.sin(a)) * k * (g.in ? 1 : .35)); P.v.y.set(t, g.Y - (g.dx * Math.sin(a) + g.dy * Math.cos(a)) * k * (g.in ? 1 : .35)); },
      up(P, t, g) { P.v.d.go(t, 0, .5, 1); if (g.o0 < .5) { const far = P.at('o', t) > .3; P.v.o.go(t, far ? 1 : 0, .6, 1); P.v.z.go(t, far ? FAR : 1, .6, .88); P.v.a.go(t, far ? 0 : 1.5, .6, .9); return; } if (!g.in) { ['x', 'y'].forEach(k => P.v[k].go(t, 0, .55, .9)); return; } const x = P.at('x', t) - g.vx * .22, y = P.at('y', t) - g.vy * .22; let b = 0, m = 1e9; AT.forEach((c, i) => { const d = Math.hypot(c[0] * (1 + SPACE) - x, c[1] * (1 + SPACE) - y); if (d < m) { m = d; b = i; } }); fly(P, t, b, .56, .9); P.tick(t + .3, .6); },
      tap(P, t, g) { P.v.d.go(t, 0, .5, 1); if (g.o0 < .5) { P.v.o.go(t, 1, .6, 1); P.v.z.go(t, FAR, .66, .86); P.v.a.go(t, 0, .66, .86); return; } if (g.in) { P.v.z.go(t, FAR, .62, .88); ['x', 'y', 'a'].forEach(k => P.v[k].go(t, 0, .62, .9)); return; } const V = { z: FAR, a: 0, x: 0, y: 0, cy: HIGHY }; let k = -1; [0, 4, 3, 2, 1].forEach(i => { if (k < 0 && hit(g.x, g.y, see(AT[i], V))) k = i; }); if (k < 0) return; fly(P, t, k); P.v.z.go(t, 1, .62, .9); if (!k) P.v.o.go(t + .04, 0, .56, 1); P.tick(t + .35, .6); },
    },
  };
}

/* ================= 3. trays ================= */
{
  const X = 24, TW = 327, GAP = 10, TILT = [-6, 2.5, -2, 5], DROP = [3, -1, 2, 1];
  const fan = (n, w, step) => { const all = (n - 1) * w * step; return Array.from({ length: n }, (_, i) => { const p = n - 1 - i; return [MID - all / 2 + p * w * step, w / KW, n === 1 ? 0 : n === 2 ? [-4, 4][p] : TILT[(p + 4 - n) % 4], DROP[p]]; }); };
  const NEW = new Set(['w-buoyant', 'w-optimistic', 'w-despondent', 'w-gloomy']), TRAYS = [
    { k: 'def', name: 'Meanings', n: 3, h: 372, cards: ['sanguine', 'blank', 'blank'], at: [[MID, .58, -1.5, 0], [MID + 17, .56, 5.5, 4], [MID - 17, .56, -7, 4]], mid: 72 + 133 },
    { k: 'syn', name: 'Synonyms', n: 4, h: 246, cards: ['w-hopeful', 'w-buoyant', 'w-optimistic', 'w-confident'], at: fan(4, 100, .63), mid: 70 + 70 },
    { k: 'ant', name: 'Antonyms', n: 2, h: 246, cards: ['w-despondent', 'w-gloomy'], at: fan(2, 100, .9), mid: 70 + 70 },
    { k: 'org', name: 'Origin', n: 3, h: 246, cards: ['w-sanguis', 'w-sangfroid', 'w-sangria'], at: fan(3, 100, .82), mid: 70 + 70 },
  ]; TRAYS.reduce((y, T) => (T.y = y, y + T.h + GAP), 108); const REACH = TRAYS[3].y + 246 + 40 - 812;
  CON.trays = {
    name: 'Trays', line: 'The page works like your collections. Every related word is a real card with its own meaning, and a tray opens into a small deck.', len: 11.4, vals: { o: 0, s: 0, g: 0, w: 1, u: 0 },
    build(root) {
      const chrome = deck(root), sets = TRAYS.map((T, n) => { const tray = add(root, el('a tray', '', 'z-index:2')), head = add(root, el('a th', `<img src="${IMG['t-' + T.k]}" alt=""><span>${T.name}</span>${T.n ? `<em>${T.n}</em>` : ''}`, 'z-index:3')); return { tray, head, cs: T.cards.map((c, i) => c === 'sanguine' ? wordCard(root, c, 9) : card(root, c, 9 - i)) }; }), keys = [...root.querySelectorAll('.keys .key')].slice(1), plus = im('k-plus', 159.5, 710, 56, 56, 25); root.append(plus);
      const plates = [[255, 60, 196, '#161616'], [291, 42, 185, '#1b1b1b']].map(([w, x, y, c]) => add(root, el('a plate', '', `width:${w}px;height:458px;left:${x}px;top:${y}px;background:${c};z-index:4`))), back = el('a veil up', '', 'height:112px;z-index:30;background:linear-gradient(#0f0f0f 82%, rgba(15,15,15,.6) 91%, rgba(15,15,15,0))'); root.append(back);
      return v => {
        const o = v('o'), s = v('s'), g = v('g'), w = Math.round(v('w')), u = v('u'), at = win(u - Math.floor(u), .3, .7); chrome(o); keys.forEach(k => seen(k, 1 - sm(win(g, 0, .5)))); const free = i => NEW.has(TRAYS[w].cards[cl(i, 0, TRAYS[w].cards.length - 1)]) ? 1 : 0, can = mix(free(Math.floor(u)), free(Math.floor(u) + 1), sm(at)); seen(plus, can * sm(win(g, .6, 1)) * (w === 3 ? 0 : 1)); move(plus, 0, 20 * (1 - g), mix(.8, 1, can)); seen(back, sm(win(o, .5, 1)) * (1 - g)); plates.forEach(p => seen(p, sm(win(g, .55, 1))));
        sets.forEach((S, n) => {
          const T = TRAYS[n], me = n === w, G = me ? g : 0, y = T.y - s + (n ? 640 * (1 - o) : 0) + (!me && g ? (n < w ? -1 : 1) * 620 * g : 0), a = n ? 1 : sm(win(o, .15, .8));
          const L = mix(X, 0, G), R = mix(TW, 375, G), Y = mix(y, 0, G), H = mix(T.h, 812, G); S.tray.style.width = R + 'px'; S.tray.style.height = H + 'px'; S.tray.style.borderRadius = mix(28, 0, G) + 'px'; S.tray.style.background = blend('#1b1b1b', '#0f0f0f', sm(G)); move(S.tray, L, Y); seen(S.tray, a);
          S.tray.style.zIndex = me && g > .001 ? 7 : 2; S.head.style.zIndex = me && g > .001 ? 8 : 3; move(S.head, 24, mix(y + 20, 60, G)); seen(S.head, a);
          S.cs.forEach((e, i) => {
            const c = T.at[i], rest = [c[0], y + T.mid + c[3], c[1], c[2]], off = i - (me ? u : 0); let p;
            if (!n) { const D = i ? [MID, DECK, .9, 0] : [MID, DECK, 1, 0]; p = lay(D, rest, o); }
            else if (me && off < -.97) p = lay(rest, [MID + 430, DECK, 1, 8], G); else if (me) { const D = off < 0 ? [MID + off * 420, DECK, 1, off * 12] : [MID, DECK + 22 * Math.min(off, 2), 1 - .1 * Math.min(off, 2), 0]; p = lay(rest, D, G); }
            else p = rest;
            put(e, ...p); seen(e, !n ? (i && o < .02 ? 0 : 1) : me ? (off > 2.2 ? 1 - G : 1) : o > .02 ? 1 : 0); shade(e, me && off > 0 ? Math.min(1, off) * .3 * sm(G) : 0); 
            e.veil.style.background = `rgba(${me && off > 0 && G > .5 ? '8,8,8' : '255,255,255'},${(me && off > 0 && G > .5 ? Math.min(1, off) * .3 * win(G, .5, 1) : .07 * o * (1 - Math.min(1, G * 2))).toFixed(3)})`;
            e.style.zIndex = me && g > .001 ? 20 - i : 9 - i + (n ? 0 : 3); if (!n && !i) text(e, 0);
          });
        });
        plates.forEach(p => { p.style.zIndex = 9; });
      };
    },
    scene(P) {
      P.say(.8, 'Tap the card'); P.tap(.8, 187, 420); P.v.o.go(.86, 1, .6, .88); P.tick(.9, .35); P.tick(1.25, .55);
      P.say(2.5, 'Scroll'); P.swipe(2.5, 's', 0, 290, { x: [210, 210], y: [640, 420], far: .5, r: .75, z: 1 });
      P.say(4.1, 'Tap Synonyms'); P.v.w.set(4, 1); P.v.u.set(4, 0); P.tap(4.1, 187, 330); P.v.g.go(4.16, 1, .56, .9); P.tick(4.2, .35); P.tick(4.6, .6);
      P.say(5.8, 'Swipe through the words'); P.swipe(5.8, 'u', 0, 1, { x: [280, 90], y: [420, 430], far: .5, r: .5, z: .95 }); P.tick(6.1, .5); P.swipe(7, 'u', 1, 2, { x: [280, 90], y: [420, 430], far: .5, r: .5, z: .95 }); P.tick(7.3, .5);
      P.say(8.4, 'Pull down, back in its tray'); P.swipe(8.4, 'g', 1, 0, { x: [190, 186], y: [380, 540], far: .4, r: .54, z: .92 }); P.v.u.set(9.4, 0); P.tick(8.95, .5);
      P.say(9.6, 'Back up'); P.swipe(9.6, 's', 290, 0, { x: [210, 210], y: [380, 600], far: .5, r: .75, z: 1 });
    },
    hand: {
      down(P, t, g) { g.s0 = P.at('s', t); g.g0 = P.at('g', t); g.u0 = P.at('u', t); g.o0 = P.at('o', t); g.n = TRAYS[Math.round(P.at('w', t))].cards.length - 1; },
      move(P, t, g) { if (g.o0 < .5) P.v.o.set(t, cl(-g.dy / 340)); else if (g.g0 > .5) { if (g.side) { const x = g.u0 - g.dx / 380; P.v.u.set(t, x < 0 ? x * .25 : x > g.n ? g.n + (x - g.n) * .25 : x); } else P.v.g.set(t, Math.min(1.02, g.g0 - g.dy / 400)); } else { const y = g.s0 - g.dy; if (y < 0) P.v.o.set(t, Math.max(0, 1 + y / 420)); P.v.s.set(t, y < 0 ? 0 : y > REACH ? REACH + (y - REACH) * .3 : y); } },
      up(P, t, g) { if (g.o0 < .5) P.v.o.go(t, P.at('o', t) - g.vy / 1500 > .4 ? 1 : 0, .6, .9); else if (g.g0 > .5) { if (g.side) { P.v.u.go(t, cl(Math.round(P.at('u', t) - g.vx / 1000), Math.max(0, Math.round(g.u0) - 1), Math.min(g.n, Math.round(g.u0) + 1)), .5, .95, -g.vx / 380); P.tick(t + .2, .5); } else { const stay = P.at('g', t) - g.vy / 1500 > .6; P.v.g.go(t, stay ? 1 : 0, .54, .92, -g.vy / 400); if (!stay) P.v.u.set(t + .7, 0); } } else { P.v.o.go(t, P.at('o', t) - g.vy / 2500 > .7 ? 1 : 0, .56, .9); P.v.s.go(t, cl(P.at('s', t) - g.vy * .25, 0, REACH), .7, 1); } },
      tap(P, t, g) { if (g.o0 < .5) { P.v.o.go(t, 1, .6, .88); return; } if (g.g0 > .5) return; const n = TRAYS.findIndex(T => g.y > T.y - g.s0 && g.y < T.y - g.s0 + T.h); if (n < 0) return; if (!n) { P.v.s.go(t, 0, .5, 1); P.v.o.go(t, 0, .56, .9); return; } P.v.w.set(t, n); P.v.u.set(t, 0); P.v.g.go(t + .01, 1, .56, .9); P.tick(t + .4, .6); },
    },
  };
}
const ORDER = ['under', 'table', 'trays'];
