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
function look({ ask, hint, card, box, L, done, add }) {
  const q = ask ? ASK : 0;
  return {
    light: 1, make(p) {
      const base = p.base = p.layer(); p.pic('book', base); p.status(!dark, base); p.bar(!dark, base); p.ph.classList.toggle('dark', dark); const f = p.panel = panel(p), low = e => (e.style.marginTop = q + 'px', e); p.q = ask && p.pic(ask, f.g); p.hint = low(p.pic(hint, f.g)); p.word = low(p.pic('fieldTyped', f.g)); p.caret = low(node(f.g, 'caret', 'background:#0a84ff;top:72px;height:22px;width:2px'));
      if (card) p.card = p.pic(card, f.g); p.k1 = p.pic('cancelDone', f.g); p.k2 = p.pic('cancelAdd', f.g); p.keys(0, 9, 9, []); if (dark) p.cap.style.background = 'rgba(255,255,255,.3)';
    },
    draw(p, t) {
      const at = done + .1, u = calm ? +(t > at) : spring(t - at, .42), H = card ? SIZE[card][3] : 0, h = mix(q + 46, H, u), n = L.filter(x => t >= x).length, go = OUT((t - at) / .12), old = go < 1; p.panel(t, box, add + .16, 12 + h + FOOT);
      if (p.q) p.q.style.opacity = 1 - go; p.hint.style.opacity = old ? (n ? 1 - go : 1) : 0; p.word.style.opacity = n ? 1 - go : 0;
      p.word.style.clipPath = n < 7 ? `inset(0 ${(317 - WIDTHS.field[n]).toFixed(1)}px 0 0 round 23px 0 0 23px)` : ''; p.hint.style.clipPath = n ? `inset(0 0 0 ${n < 7 ? (18 + WIDTHS.field[n]).toFixed(1) : 335}px)` : ''; const idle = n ? t - L[n - 1] : t; p.caret.style.left = 38 + WIDTHS.field[n] + 'px'; p.caret.style.opacity = idle % 1 < .55 && t < at ? 1 : 0;
      if (n && n < 7) { p.hint.style.background = dark ? '#404040' : '#fff'; p.hint.style.borderRadius = '23px'; p.hint.style.backgroundImage = 'none'; } else { p.hint.style.backgroundImage = `url(${IMG[dark ? hint + 'D' : hint]})`; }
      if (p.card) { p.card.style.opacity = OUT((t - at) / .16); p.card.style.clipPath = h < H - .5 ? `inset(0 0 ${(H - h).toFixed(1)}px 0${''})` : ''; }
      for (const k of [p.k1, p.k2]) k.style.transform = up(h + 11); p.k1.style.opacity = t < at ? press(t, done) : 0; p.k2.style.opacity = t < at ? 0 : press(t, add); p.keys(t, box + .1, done + .05, L);
    },
  };
}
/* the whole way, from the double tap to the word in Rune. name: how "Rune" is written in the box */
const FLOW = name => ({ ...look({ ask: name, hint: 'field', card: 'icon', L: type(1.8), box: .95, done: 3.3, add: 6.4 }), knock: .5, end: 7.8, taps: [[3.3, 274, 60 + ASK + 46 + 11 + 23], [6.4, 274, 60 + SIZE.icon[3] + 11 + 23]], marks: [[0, 'Reading'], [.5, 'Double tap'], [.95, 'The box'], [1.8, 'Type the word'], [3.3, 'Done'], [3.4, 'The card'], [6.4, 'Add'], [6.9, 'Back in the book']] });
const CON = { bold: FLOW('askBold'), plain: FLOW('askPlain') };
/* two moments of the same way, as small stills */
const MOMENTS = { box: { name: 'The box', rest: 1.6, line: '“Search in Rune”. The field, the keyboard and the buttons are Apple’s.' }, card: { name: 'The card', rest: 4.6, line: 'Your icon before the word, and the meaning as the big text.' } };
