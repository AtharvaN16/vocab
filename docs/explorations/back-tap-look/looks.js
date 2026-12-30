/* the height of a card; the text on the glass also needs its own margins */
const high = n => n === 'glass' ? 142 : SIZE[n][3];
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
      p.other('book'); const f = p.panel = panel(p), low = e => (e.style.marginTop = q + 'px', e); p.q = ask && p.pic(ask, f.g); p.hint = low(p.pic(hint, f.g)); p.word = low(p.pic('fieldTyped', f.g)); p.caret = low(node(f.g, 'caret', 'background:#0a84ff;top:72px;height:22px;width:2px'));
      if (card) p.card = p.pic(card, f.g); p.k1 = p.pic('cancelDone', f.g); p.k2 = p.pic('cancelAdd', f.g); p.keys(0, 9, 9, []);
    },
    draw(p, t) {
      const at = done + .1, u = calm ? +(t > at) : spring(t - at, .42), H = card ? high(card) : 0, h = mix(q + 46, H, u), n = L.filter(x => t >= x).length, go = OUT((t - at) / .12), old = go < 1; p.panel(t, box, add + .16, 12 + h + FOOT);
      if (p.q) p.q.style.opacity = 1 - go; p.hint.style.opacity = old ? (n ? 1 - go : 1) : 0; p.word.style.opacity = n ? 1 - go : 0;
      p.word.style.clipPath = n < 7 ? `inset(0 ${(317 - WIDTHS.field[n]).toFixed(1)}px 0 0 round 23px 0 0 23px)` : ''; p.hint.style.clipPath = n ? `inset(0 0 0 ${n < 7 ? (18 + WIDTHS.field[n]).toFixed(1) : 335}px)` : ''; const idle = n ? t - L[n - 1] : t; p.caret.style.left = 38 + WIDTHS.field[n] + 'px'; p.caret.style.opacity = idle % 1 < .55 && t < at ? 1 : 0;
      if (n && n < 7) { p.hint.style.background = '#fff'; p.hint.style.borderRadius = '23px'; p.hint.style.backgroundImage = 'none'; } else { p.hint.style.backgroundImage = `url(${IMG[hint]})`; }
      if (p.card) { p.card.style.opacity = OUT((t - at) / .16); p.card.style.clipPath = h < H - .5 ? `inset(0 0 ${(H - h).toFixed(1)}px 0${card === 'glass' ? '' : ' round 26px'})` : ''; }
      for (const k of [p.k1, p.k2]) k.style.transform = up(h + 11); p.k1.style.opacity = t < at ? press(t, done) : 0; p.k2.style.opacity = t < at ? 0 : press(t, add); p.keys(t, box + .1, done + .05, L);
    },
  };
}
const BOX = x => ({ ...look({ L: type(1.8), box: .95, done: 99, add: 99, ...x }), knock: .5, end: 4.2, rest: 1.7, marks: [[0, 'Reading'], [.5, 'Double tap'], [.95, 'The box comes in'], [1.8, 'Type the word']] });
const CARD = card => ({ ...look({ hint: 'hintSearch', card, L: type(-3), box: -9, done: .6, add: 4 }), knock: -9, end: 5.2, rest: 2.4, taps: [[.6, 274, 60 + 46 + 11 + 23], [4, 274, 60 + high(card) + 11 + 23]], marks: [[0, 'The word is typed'], [.6, 'Done'], [.7, 'The card'], [4, 'Add'], [4.5, 'Back in the book']] });
const CON = {
  search: { ...BOX({ hint: 'hintSearch' }), name: '“Search a word”', line: 'Only a hint inside the field. Rune’s own search has the same words.', good: ['The smallest box'], cost: ['It does not say which app asks'] },
  which: { ...BOX({ ask: 'askWhich', hint: 'field' }), name: '“Which word?”', line: 'A short question above the field.', good: ['Reads like the iPhone asks you'], cost: ['A taller box'] },
  rune: { ...BOX({ ask: 'askRune', hint: 'field' }), name: '“Look up a word in Rune”', line: 'It says what happens, and which app asks.', good: ['Clear, also after months'], cost: ['The most words, each time'] },
  deck: { ...CARD('deck'), name: 'Deck card', line: 'The same card you will find in your deck.', good: ['You see exactly what you add'], cost: ['The tallest one, so it covers the most'] },
  first: { ...CARD('first'), name: 'Meaning first', line: 'You just typed the word, so the meaning is the big text.', good: ['You read the answer at once'], cost: ['A wrong spelling is easier to miss'] },
  small: { ...CARD('small'), name: 'Small', line: 'Covers the least of your page.', good: ['Quick to read and gone again'], cost: ['Little of Rune’s character'] },
  sentence: { ...CARD('sentence'), name: 'In a sentence', line: 'First how the word is used, then what it means.', good: ['You see how to use it yourself'], cost: ['Not every word has a sentence'] },
  all: { ...CARD('all'), name: 'All meanings', line: 'For a word with more than one meaning.', good: ['The right meaning is there'], cost: ['More to read'] },
  glass: { ...CARD('glass'), name: 'On the glass', line: 'No card of ours. The text sits on Apple’s glass.', good: ['Calm, looks like part of the iPhone'], cost: ['Does not look like Rune'] },
};
const GROUPS = { box: ['1. The box', ['search', 'which', 'rune']], card: ['2. The card', ['deck', 'first', 'small', 'sentence', 'all', 'glass']] };
