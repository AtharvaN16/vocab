const CON = {
  today: { name: 'Today', idea: 'A strip of 30 pt under the word covers the cards.', bad: 'Text and card edges go from full to nothing in one line of text, along one straight line across the page.',
    draw(E, s, say) { homes(s).forEach(P => E.stamp(E.g, E.set.cards[P.n].face, P)); E.veil(LINE, LINE + 30, 1); E.keys(); E.word(say, s); } },
  long: { name: 'Long fade', idea: 'The place of the pronunciation line stays empty at all times, with some room below it. After that, the cards come out of a long, soft fade. The fade grows with your scroll, so the first card is clear at rest.', good: 'The line always stands on the plain page. Nothing moves when it appears. No extra cost.', bad: 'The top card is always partly dim while you scroll. You still see a fade.',
    draw(E, s, say) { homes(s).forEach(P => E.stamp(E.g, E.set.cards[P.n].face, P)); E.veil(LINE + CALM, LINE + mix(30, 140, smooth(s, 0, 110)), 1.6); E.keys(); E.word(say, s); } },
  focus: { name: 'Out of focus', idea: 'Cards lose their sharpness first and then their light. No edge stays sharp long enough to look cut.', good: 'The softest look. The app already has soft pictures of each card.', bad: 'Heavier to draw during a scroll than a fade. Must be measured on the phone.',
    draw(E, s, say) {
      const u = smooth(s, 0, 110), all = homes(s), pass = (pic, y0, y1) => { const [c, g] = E.a; E.wipe(g); g.fillStyle = PAGE; g.fillRect(0, 0, c.width, c.height); all.forEach(P => E.stamp(g, E.set.cards[P.n][pic], P)); E.cut(g, y0, y1, true); E.lay(E.g, c); };
      all.forEach(P => E.stamp(E.g, E.set.cards[P.n].face, P)); if (u > .01) { pass('near', LINE + 40 * u, LINE + mix(20, 130, u)); pass('far', LINE + 8 * u, LINE + mix(14, 82, u)); } E.veil(LINE - 6, LINE + mix(30, 96, u), 1.3); E.keys(); E.word(say, s); } },
  under: { name: 'Under the word', idea: 'The text goes first. The empty grey card moves on under the word and gets lost slowly near the buttons.', good: 'No line across the page. The cards stay real objects that go under the word.', bad: 'There is always a faint card behind the word.',
    draw(E, s, say) {
      homes(s).forEach(P => { E.stamp(E.g, E.set.flat, P); const [c, g] = E.a; if (P.y - HALF > 830) return; E.wipe(g); E.stamp(g, E.set.cards[P.n].text, P); E.cut(g, LINE + 2, LINE + 58, false); E.lay(E.g, c); });
      E.veil(44, TOP + 6, .85); E.keys(); E.word(say, s); } },
  sink: { name: 'Sinks back', idea: 'A card stops below the word. The next card comes over it, and the old one gets smaller and darker until it is gone.', good: 'No fade under the word at all. Nothing gets near the word.', bad: 'The card at the top stops while your finger moves on. The next card covers its text a little sooner.',
    draw(E, s, say) { held(s).forEach(P => { const o = P.over, a = 1 - smooth(o, .3, 1.02), t = 1 - smooth(o, .12, .62); if (a < .004) return; const Q = { ...P, k: P.k * (1 - .1 * smooth(o, 0, 1.1)), y: P.y - 6 * smooth(o, 0, 1) }; E.stamp(E.g, E.set.flat, Q, a); E.stamp(E.g, E.set.cards[P.n].text, Q, a * t); }); E.keys(); E.word(say, s); } },
  stack: { name: 'Stacks up', idea: 'Cards stop below the word and lie on each other. The edges of the last two stay visible.', good: 'The cards you have read stay in sight. No fade under the word.', bad: 'The word page gets a second pile at the top. The old text must go before the next card covers it.',
    draw(E, s, say) { const all = held(s); all.forEach(P => { let deep = 0; for (let n = P.n; n < N - 1; n++) deep += cl(all[n].over); if (deep > 3) return; const d = Math.min(deep, 2), t = 1 - smooth(P.over, .12, .62), Q = { ...P, y: P.y - 8 * d, k: P.k * (1 - .025 * d) }, a = 1 - smooth(deep, 2, 3); E.stamp(E.g, E.set.flat, Q, a); E.stamp(E.g, E.set.cards[P.n].text, Q, a * t); }); E.keys(); E.word(say, s); } },
  word: { name: 'Word goes up', idea: 'The word moves up with the cards and becomes small between the buttons. The fade moves to the top of the screen and is long.', good: 'About 100 pt more room for the cards. No fixed block in the middle of the page.', bad: 'The speaker and the pronunciation are gone while you read. Long words need a cut.',
    draw(E, s, say) {
      const go = 71, p = cl(s / go), q = sm(p), y = 143.5 - go * p; homes(s).forEach(P => E.stamp(E.g, E.set.cards[P.n].face, P));
      E.veil(mix(LINE - 9, 86, p), mix(LINE + 24, 208, q), 1); E.keys(); E.fog(say ? say.fog * (1 - smooth(p, 0, .4)) : 0, s);
      E.piece(24, 118, 188, 51, 1, mix(24, 70, q), y, mix(1, .5, q)); E.piece(220, 118, 54, 51, 1 - smooth(p, 0, .5), 220, y); E.line(say, 1 - smooth(p, 0, .4), s); } },
};
