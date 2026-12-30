const dirOf = H => H.x < 187 ? -1 : 1, near = (n, i) => Math.abs(n - i);
const CON = {
  today: {
    name: 'Today', who: 'The others stay', fade: 1, idea: 'The card goes straight to the middle. The rest only goes soft and dark.', bad: 'The card passes through the cards that lie on it. On the way back it fades in under them, and nothing makes room.',
    move(P, { t, i, open, home, OPEN }) { P.mv(i, t, { ...(open ? OPEN : home(i)), up: open ? 1 : 0 }, open ? .38 : .34, 1, 4); },
    look(P, pose) { const most = Math.max(...pose.map(x => x.up)), p = cl(most), i = pose.findIndex(x => x.up === most); pose.forEach((x, n) => { if (n !== i) { x.sh = .45 * sm(p); x.bl = 7 * sm(p); } }); },
  },
  out: {
    name: 'Slide out', who: 'The others stay', idea: 'The card slides out at its free side, comes around and lands in front. The cards on it move over, then close up behind it. Back the same way.', good: 'This is how a hand takes a card from a pile. Nothing passes through.', bad: 'The longest way of all. The card almost leaves the screen.',
    move(P, { t, i, open, home, OPEN, others, over, S }) {
      const H = home(i), d = dirOf(H), far = OX + d * 330, turn = .13; P.p[i].x.go(t, far, open ? .28 : .26); P.p[i].x.go(t + turn, open ? OX : H.x, open ? .36 : .3);
      if (open) { P.mv(i, t, { y: OPEN.y }, .42); P.mv(i, t + .05, { w: OW, h: OH }, .4); P.mv(i, t, { l: d * 1.5 }, .3); P.mv(i, t + turn, { l: 0, o: 1 }, .36); P.z[i].set(t + turn, 90); } else { P.mv(i, t, { y: H.y, w: SW, h: SH, o: 0 }, .28); P.mv(i, t, { l: d * 1.5 }, .28); P.mv(i, t + turn, { l: H.l }, .3); P.z[i].set(t + turn, 2 * i + 2); }
      over.forEach(n => { const h = home(n); P.p[n].x.go(t, h.x - d * 32, .26); P.p[n].x.go(t + turn + (open ? .02 : .05), h.x, open ? .36 : .3, .95); }); others.forEach(n => P.mv(n, t + (open ? turn : 0), { sh: open ? .45 : 0, bl: open ? 6 : 0 }, open ? .36 : .28));
    },
  },
  down: {
    name: 'Set down', who: 'The others stay', idea: 'The closest to today. The card comes up over the edge of the next card. On the way back it lands with weight, and the two cards it touches give way a little.', good: 'The smallest change. You see and feel the landing.', bad: 'The two neighbours still move for a moment after the card is home.',
    move(P, { t, i, open, home, OPEN, others }) {
      const H = home(i); if (open) { P.tw(i, t, { up: 1 }, .17, IO); P.mv(i, t, OPEN, .4, .92); } else { P.mv(i, t, { x: H.x, y: H.y, l: H.l, o: 0 }, .32); P.mv(i, t, { w: SW, h: SH }, .36, .78); P.tw(i, t + .1, { up: 0 }, .13, IO); }
      others.forEach(n => { P.mv(n, t, { sh: open ? .42 : 0, bl: open ? 5 : 0 }, open ? .4 : .24); if (open || near(n, i) > 1) return; const h = home(n), s = Math.sign(n - i); P.p[n].y.go(t + .16, h.y, .27, .6, s * 270); P.p[n].l.go(t + .16, h.l, .27, .6, -Math.sign(h.l) * 26); });
    },
  },
  page: {
    name: 'Full page', who: 'The others stay', hint: .3, idea: 'The card grows until it is the page. The pile does not move at all, it is only covered. On the way back the edges come in again.', good: 'The calmest one for the other cards: no blur, no dark. The text gets the most room.', bad: 'While you read there is no card, and nothing shows the pile.',
    move(P, { t, i, open, home, S }) { const r = open ? .44 : .38; if (open) { P.tw(i, t, { up: 1 }, .15, IO); P.mv(i, t, { x: OX, y: 406 + S, w: 415, h: 852, l: 0, o: 1, pg: 1 }, r); } else { P.mv(i, t, { ...home(i), pg: 0 }, r); P.tw(i, t + .16, { up: 0 }, .13, IO); } },
  },
  lens: {
    name: 'Lean in', who: 'The others stay', idea: 'You come closer, not the card. The cards on top pass by out of focus, the ones under it stay behind.', good: 'One move for the whole pile, so nothing has to wait for anything.', bad: 'Large, blurred cards for a moment. The heaviest one to draw on the phone.',
    move(P, { t, i, open, home, OPEN, over, under, S }) {
      const H = home(i), a = -H.l * Math.PI / 180, r = open ? .44 : .36; P.mv(i, t, open ? OPEN : H, r);
      [...over, ...under].forEach(n => { const h = home(n), top = n > i, k = OW / SW * (top ? 1.3 : .93), X = h.x - H.x, Y = h.y - H.y; P.mv(n, t, open ? { x: OX + k * (X * Math.cos(a) - Y * Math.sin(a)) * (top ? 1.3 : .8), y: OPEN.y + k * (X * Math.sin(a) + Y * Math.cos(a)) + (top ? 170 : 0), w: SW * k, h: SH * k, l: h.l - H.l } : h, r); if (top) { P.tw(n, t + (open ? 0 : .08), { a: open ? 0 : 1 }, open ? .18 : .2, IO); P.mv(n, t, { bl: open ? 16 : 0 }, .34); } else P.mv(n, t, { bl: open ? 6 : 0, sh: open ? .5 : 0 }, r); });
    },
  },
  uncover: {
    name: 'Uncover', who: 'The others make room', idea: 'The card opens where it lies. The cards on top slide down together and show what they covered. Closing slides them back up.', good: 'No card changes its layer, so nothing can pass through. One move, and the next card stays in reach.', bad: 'The next card stays in view while you read.',
    move(P, { t, i, open, home, OPEN, over, under, S }) {
      const r = open ? .42 : .36, H = home(i), D = over.length ? 698 + S - (home(i + 1).y - SH / 2) : 0, U = Math.min(0, 241 + S - (H.y - SH / 2)) - 60; P.mv(i, t, open ? OPEN : H, r, .94);
      over.forEach(n => { const h = home(n); P.mv(n, t, { ...h, y: h.y + (open ? D : 0), sh: open ? .3 : 0 }, r, .94); }); under.forEach(n => { const h = home(n); P.mv(n, t, { ...h, y: h.y + (open ? U : 0), sh: open ? .5 : 0 }, r, .94); });
    },
  },
  row: {
    name: 'Side by side', who: 'The others make room', idea: 'The pile straightens into a row. Earlier cards go left, later cards go right. Closing slides them back together.', good: 'You see at once that a swipe goes sideways, and what is next.', bad: 'Every card moves, and some of them far.',
    move(P, { t, i, open, home, OPEN, others, S }) { P.mv(i, t, open ? OPEN : home(i), open ? .4 : .34); others.forEach(n => { const k = cl(n - i, -2, 2), H = open ? { ...OPEN, x: OX + k * 341, sh: .3 } : { ...home(n), sh: 0 }, { x, ...rest } = H; P.mv(n, t + (open ? 0 : .1), { x }, .3); P.mv(n, t + (open ? .08 : 0), rest, open ? .34 : .24); }); },
  },
  fall: {
    name: 'Let go', who: 'The others make room', idea: 'You keep one card, the rest falls together. On the way back the pile comes up from below and lies on the card again.', good: 'You pull the card down to close, and the pile comes from there.', bad: 'The most playful one. Maybe too much when you open five cards in a row.',
    move(P, { t, i, open, home, OPEN, others, over, S }) { P.mv(i, t, open ? OPEN : home(i), open ? .42 : .34, open ? .92 : 1); others.forEach(n => { const h = home(n), up = n > i; if (open) P.tw(n, t, { y: h.y + 760, l: h.l + Math.sign(h.l) * 5 }, .34, FALL); else P.tw(n, t + (up ? .07 : 0), { y: h.y, l: h.l }, .32, RISE); }); },
  },
  clear: {
    name: 'Clear away', who: 'The others make room', idea: 'The cards on top dissolve quickly, because they are in the way. The rest goes softly behind the card. On the way back the card lands first, then the others come back over it.', good: 'Only blur and fade, and no card meets another one.', bad: 'While you read, nothing shows the pile.',
    move(P, { t, i, open, home, OPEN, others }) { P.mv(i, t, open ? OPEN : home(i), open ? .42 : .34); others.forEach(n => { const top = n > i, a = t + (!open && top ? .13 : 0), r = open ? (top ? .16 : .26) : top ? .2 : .26; P.tw(n, a, { a: open ? 0 : 1, bl: open ? 12 : 0 }, r, IO); }); },
  },
  words: {
    name: 'Only the words', who: 'The others make room', idea: 'The cards dissolve and only the text travels. A new card forms around it.', good: 'One small thing moves. The quietest travel of all.', bad: 'You lose the feeling of paper. A card is not taken, it is replaced.',
    move(P, { t, i, open, home, OPEN, others }) { P.mv(i, t + (open ? .05 : 0), open ? OPEN : home(i), open ? .38 : .32); P.p[i].wd.tween(t, open ? 1 : 0, open ? .34 : .28, LIN); others.forEach(n => { P.tw(n, t + (open ? 0 : .16), { a: open ? 0 : 1, bl: open ? 8 : 0 }, open ? .14 : .18, IO); }); },
  },
  square: {
    name: 'Square up', who: 'The others gather', idea: 'The pile squares up behind the card, like the deck on the main screen. Closing spreads it out again.', good: 'An open card looks like the deck you already know.', bad: 'You do not see the place the card goes back to.',
    move(P, { t, i, open, home, OPEN, others, S }) { P.mv(i, t, open ? OPEN : home(i), open ? .4 : .34); P.tw(i, t + (open ? 0 : .11), { up: open ? 1 : 0 }, open ? .13 : .12, IO); [...others].reverse().forEach((n, k) => { const s = k ? .8 : .89, h = OH * s; P.mv(n, t, open ? { x: OX, y: OY + S + OH / 2 + (k ? 23 : 12) - h / 2, w: OW * s, h, l: 0, sh: k ? .6 : .3 } : { ...home(n), sh: 0 }, open ? .4 : .34); P.tw(n, t + (open ? 0 : .11), { tx: open ? 0 : 1 }, open ? .09 : .16, IO); }); },
  },
  stack: {
    name: 'Stack below', who: 'The others gather', foot: 1, idea: 'The other cards slide down into a low stack at the bottom edge. Closing brings them back up together. Apple Wallet does this.', good: 'You always see the pile. A tap on it is the way back, right at the thumb.', bad: 'The stack takes the bottom of the screen while you read.',
    move(P, { t, i, open, home, OPEN, others, S }) { P.mv(i, t, open ? OPEN : home(i), open ? .4 : .34); others.forEach((n, k) => { const w = 296, h = w * 470 / 327; P.mv(n, t, open ? { x: OX, y: 738 + 9 * k + h / 2 + S, w, h, l: 0, sh: .4 - .08 * k } : { ...home(n), sh: 0 }, open ? .4 : .34); P.tw(n, t + (open ? .02 : .04), { tx: open ? 0 : 1 }, open ? .16 : .2, IO); }); },
  },
  one: {
    name: 'One always open', who: 'A new rule', first: 0, idea: 'One card is always open at the top. Tap another card and the two trade places, like your shuffle.', good: 'Nothing has to close, so nothing has to settle back.', bad: 'The page looks different at rest. The open card has 316 pt of height, today it has 470.',
    home(P, n, w) { if (n === w.open) return { x: OX, y: 226 + 158, w: OW, h: 316, l: 0, o: 1 }; const k = w.order.filter(x => x !== w.open).indexOf(n); return { x: k % 2 ? 229 : 146, y: 562 + 56 * k + SH / 2, w: SW, h: SH, l: LEANS[k], o: 0 }; },
    move(P, { t, home, was }) { LIST.forEach((_, n) => P.mv(n, t, home(n), .44, .92)); P.tw(was.open, t, { tx: 0 }, .09, IO); P.p[was.open].tx.tween(t + .16, 1, .2, IO); },
  },
  end: {
    name: 'To the end', who: 'A new rule', idea: 'The pile closes the gap as soon as a card leaves it. A card you put back goes to the end of the pile.', good: 'The card never has to slip under others. You pull it down, and that is where it goes.', bad: 'The order changes, so Synonyms are not always in the same place.',
    move(P, { t, i, open, w, others, OPEN }) {
      if (open) { w.gone = i; P.tw(i, t, { up: 1 }, .16, IO); P.mv(i, t, OPEN, .4, .94); } else { const rest = w.order.filter(n => n !== i), side = [...w.side], lean = [...w.lean]; side[i] = 1 - side[rest.at(-1)]; lean[i] = side[i] ? 2.5 : -3; Object.assign(w, { order: [...rest, i], side, lean }); P.top = (P.top ?? 20) + 2; P.z[i].set(t, P.top); P.p[i].up.set(t + .001, 0); P.mv(i, t, P.home(i, w), .36); }
      others.forEach(n => { P.mv(n, t + (open ? .03 : 0), P.home(n, w), open ? .38 : .34); P.mv(n, t, { sh: open ? .45 : 0, bl: open ? 6 : 0 }, open ? .4 : .28); });
    },
    again(P, t) { const w = { ...P.past[0], t }; P.past.push(w); LIST.forEach((_, n) => { P.z[n].set(t + .12, 2 * n + 2); P.mv(n, t, P.home(n, w), .4); }); P.top = 20; },
  },
};
