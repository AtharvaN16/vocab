/* light or dark iPhone: pictures with a D at the end are the dark ones */
let dark = false; Phone.prototype.pic = function (n, to = this.in) { const [x, y, w, h] = SIZE[n]; return node(to, 'l', `left:${x}px;top:${y}px;width:${w}px;height:${h}px;background-image:url(${IMG[dark && IMG[n + 'D'] ? n + 'D' : n]})`); };
const type = a => [0, .15, .32, .46, .63, .77, .94].map(x => a + x), FOOT = 11 + 46 + 12, ASK = 44;
/* Apple's glass panel at the top of the screen. What is inside moves with it. */
function panel(p) {
  const g = p.layer(), box = node(g, 'glass'), back = p.pic('blurred', box); node(box, 'veil'); back.style.left = '-8px'; back.style.top = '-48px';
  const f = (t, at, off, h) => { const far = h + 70, y = calm ? 0 : -far * (1 - spring(t - at, .5)) - far * OUT((t - off) / .34), on = t > at && t < off + .34; g.style.visibility = on ? 'visible' : 'hidden'; g.style.opacity = !on ? 0 : calm ? span(t, at, off, .25, .2) : 1; if (!on) return; g.style.transform = up(y); back.style.transform = up(-y); box.style.height = h.toFixed(1) + 'px'; };
  f.g = g; return f;
}
const press = (t, at) => 1 - .12 * span(t, at - .08, at + .06, .08, .16);
/* the box, the word being typed, then the card that the box grows into */
function look({ effect, ask, hint, card, box, L, done, add }) {
  const q = ask ? ASK : 0;
  return {
    light: 1, make(p) {
      const base = p.base = p.layer(); p.pic('book', base); p.status(!dark, base); p.bar(!dark, base); p.ph.classList.toggle('dark', dark); const f = p.panel = panel(p), low = e => (e.style.marginTop = q + 'px', e); p.q = ask && p.pic(ask, f.g); p.hint = low(p.pic(hint, f.g)); p.word = low(p.pic('fieldTyped', f.g)); p.caret = low(node(f.g, 'caret', 'background:#0a84ff;top:72px;height:22px;width:2px'));
      p.card = node(f.g, 'l', `left:20px;top:60px;width:335px;height:${SIZE.icon[3]}px`); p.run = effect(p, p.card); p.k1 = p.pic('cancelDone', f.g); p.k2 = p.pic('cancelAdd', f.g); p.keys(0, 9, 9, []); if (dark) p.cap.style.background = 'rgba(255,255,255,.3)';
    },
    draw(p, t) {
      const at = done + .1, u = calm ? +(t > at) : spring(t - at, .42), H = card ? SIZE[card][3] : 0, h = mix(q + 46, H, u), n = L.filter(x => t >= x).length, go = OUT((t - at) / .12), old = go < 1; p.panel(t, box, add + .16, 12 + h + FOOT);
      if (p.q) p.q.style.opacity = 1 - go; p.hint.style.opacity = old ? (n ? 1 - go : 1) : 0; p.word.style.opacity = n ? 1 - go : 0;
      p.word.style.clipPath = n < 7 ? `inset(0 ${(317 - WIDTHS.field[n]).toFixed(1)}px 0 0 round 23px 0 0 23px)` : ''; p.hint.style.clipPath = n ? `inset(0 0 0 ${n < 7 ? (18 + WIDTHS.field[n]).toFixed(1) : 335}px)` : ''; const idle = n ? t - L[n - 1] : t; p.caret.style.left = 38 + WIDTHS.field[n] + 'px'; p.caret.style.opacity = idle % 1 < .55 && t < at ? 1 : 0;
      if (n && n < 7) { p.hint.style.background = dark ? '#404040' : '#fff'; p.hint.style.borderRadius = '23px'; p.hint.style.backgroundImage = 'none'; } else { p.hint.style.backgroundImage = `url(${IMG[dark ? hint + 'D' : hint]})`; }
      if (p.card) { p.card.style.opacity = OUT((t - at) / .16); p.run(t - at); p.card.style.clipPath = h < H - .5 ? `inset(0 0 ${(H - h).toFixed(1)}px 0${''})` : ''; }
      for (const k of [p.k1, p.k2]) k.style.transform = up(h + 11); p.k1.style.opacity = t < at ? press(t, done) : 0; p.k2.style.opacity = t < at ? 0 : press(t, add); p.keys(t, box + .1, done + .05, L);
    },
  };
}

/* The answer. Apple opens the card (first state), then the card is refreshed (second state) and we choose how the parts change. GO: the refresh, after the card is open.
   Every effect is one move with one lead. Not moving: the panel, the buttons, and the icon unless it leads. */
const GO = .32, LINE = [0, 1, 2, 3].map(i => 42 + 33 * i);
const cut = (to, x, y, w, h) => node(to, 'l', `left:${x}px;top:${y}px;width:${w}px;height:${h}px;background:url(${IMG[dark ? 'iconD' : 'icon']}) -${x}px -${y}px / 335px ${SIZE.icon[3]}px no-repeat`);
const parts = to => ({ icon: cut(to, 14, 5, 28, 28), word: cut(to, 51, 3, 110, 32), lines: LINE.map(y => cut(to, 0, y, 335, 33)) });
/* out of a soft blur, 8 points up: the way a meaning arrives in Rune's own search */
const focus = (e, s, d = .4, rise = 8) => { const u = OUT(s / d); set(e, s > 0 ? u : 0, up(rise * (1 - u)), blur(6 * (1 - u))); };
const EFFECTS = {
  apple: { name: 'Apple only', line: 'No effect of ours. The card is there at once.', ready: .2, cost: 'Nothing in it is Rune', still: .3, run: (p, g) => { parts(g); return () => {}; } },
  steps: { name: 'The word steps aside', line: 'You see your word large. Then it moves up to the icon and leaves its place to the meaning.', ready: .7, cost: 'The longest way for the eye', still: .46, run(p, g) {
    const k = parts(g), mk = n => node(g, 'l', `left:0;top:0;width:200px;height:56px;transform-origin:0 0;background-image:url(${IMG[dark ? n + 'D' : n]})`), a = mk('wordInk'), b = mk('wordSoft');
    return s => { const u = spring(s - GO, .46), right = spring(s - GO, .28), end = u > .998, m = `translate(${mix(14, 51, right).toFixed(2)}px, ${mix(50, 5, u).toFixed(2)}px) scale(${mix(1, .5, u).toFixed(4)})`; set(b, end ? 0 : sm(u), m); set(a, end ? 0 : 1 - sm(win(u, .1, .9)), m); set(k.word, end ? 1 : 0); k.lines.forEach(e => focus(e, s - GO - .16)); };
  } },
  focus: { name: 'Into focus', line: 'The meaning comes out of a soft blur, as in Rune’s own search.', ready: .6, cost: 'Quiet, so easy to miss', still: .4, run(p, g) { const k = parts(g); return s => k.lines.forEach(e => focus(e, s - GO)); } },
  lines: { name: 'Line by line', line: 'The same soft blur, but each line follows the one above.', ready: .8, cost: 'A long meaning takes longer', still: .5, run(p, g) { const k = parts(g), late = [0, .075, .135, .18]; return s => k.lines.forEach((e, i) => focus(e, s - GO - late[i], .42, 10 - i)); } },
  icon: { name: 'The icon opens it', line: 'Your icon stands large in the card. Then it goes to its place and the answer comes in.', ready: .8, cost: 'Shows our brand before the answer, each time', still: .42, run(p, g) {
    const k = parts(g), big = node(g, 'l', `left:0;top:0;width:84px;height:84px;transform-origin:0 0;background-image:url(${IMG.iconBig})`);
    return s => { const u = spring(s - GO, .48), end = u > .998; set(big, end ? 0 : 1, `translate(${mix(125.5, 14, u).toFixed(2)}px, ${mix(51, 5, u).toFixed(2)}px) scale(${mix(1, 1 / 3, u).toFixed(4)})`); set(k.icon, end ? 1 : 0); focus(k.word, s - GO - .28, .36, 0); k.lines.forEach(e => focus(e, s - GO - .26)); };
  } },
  light: { name: 'Light from the icon', line: 'The lilac light of your icon fills the glass and fades as the meaning comes in.', ready: .6, cost: 'In Rune, lilac light means AI', still: .42, run(p, g) {
    const k = parts(g), l = node(p.panel.g.querySelector('.glass'), 'l', `inset:0;background:radial-gradient(330px 270px at 40px 31px, rgba(150,130,205,${dark ? .75 : .7}), rgba(150,130,205,${dark ? .6 : .55}) 26%, rgba(150,130,205,.28) 56%, rgba(150,130,205,.07) 84%, transparent)`);
    return s => { set(l, sm(win(s, .02, .3)) * (1 - sm(win(s, GO + .02, GO + 1)))); k.lines.forEach(e => focus(e, s - GO)); };
  } },
  ink: { name: 'Ink runs in', line: 'The meaning is there at once, but faint. Then the ink runs through it as you read.', ready: .2, cost: 'It sets a reading speed', still: .62, run(p, g) {
    const k = parts(g), faint = LINE.map(y => cut(g, 0, y, 335, 33)), late = [0, .13, .25, .36]; faint.forEach(e => { e.style.opacity = .3; });
    return s => k.lines.forEach((e, i) => { const x = calm ? 200 : mix(-30, 130, sm(win(s, GO - .06 + late[i], GO + .36 + late[i]))), m = x >= 130 ? '' : `linear-gradient(90deg, #000 ${x.toFixed(1)}%, rgba(0,0,0,.5) ${(x + 15).toFixed(1)}%, transparent ${(x + 30).toFixed(1)}%)`; if (e._k !== m) { e._k = m; e.style.webkitMaskImage = e.style.maskImage = m; } });
  } },
};
const DONE = .6, CON = Object.fromEntries(Object.entries(EFFECTS).map(([i, e]) => [i, { ...e, ...look({ effect: e.run, ask: 'askBold', hint: 'field', card: 'icon', L: type(-3), box: -9, done: DONE, add: 99 }), knock: -9, taps: [[DONE, 274, 60 + ASK + 46 + 11 + 23]], marks: [[0, 'The word is typed'], [DONE, 'Done'], [DONE + .1, 'Apple opens the card'], [DONE + .1 + GO, i === 'apple' ? 'Read' : 'Our effect'], [DONE + 1.6, 'Read']] }]));
