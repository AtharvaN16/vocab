const pen = document.createElement('canvas').getContext('2d'), wide = w => { pen.font = '800 40px -apple-system, BlinkMacSystemFont, "SF Pro Display", system-ui'; pen.letterSpacing = '-1.1px'; return pen.measureText(w).width; };
const ico = (n, s) => `<i class="g" style="width:${s}px;height:${s}px;--m:var(--i-${n})"></i>`;
const say = (...l) => l.map(x => `<p class="say">${x.replace(/\*(.+?)\*/g, '<b>$1</b>')}</p>`).join('');
/* a card on the wall: w and h on the screen, in a window that starts at the page's word */
const small = (cx, cy, w, h, l, o = {}) => { const x0 = 4, x1 = 330, s = w / (x1 - x0), y0 = o.y0 ?? 99; return { cx, cy, s, l, x0, x1, y0, y1: y0 + h / s, r: o.r ?? 18, g: o.g ?? 33 }; };
const like = (...l) => `<div class="lb">Similar</div><div class="tags">${l.map(x => `<span>${x}</span>`).join('')}</div>`;
const top_ = t => `<div class="ttl">${t}</div><div class="key x">${ico('x', 48)}</div>`;

const FLOWS = {
  choose: {
    name: 'Choose words', foot: 484, where: 'Describe a collection, before Save', shade: .5,
    today: 'The cards already lie like this. A tap only makes a card lean.',
    why: ['You do not know these words yet, so you open many, one after another.', 'Each card goes back to its own place, so you never lose where you were.', 'Swipe away stays the same.'],
    cost: ['The cards get shorter, so none lies under another.', 'Each word needs an example before you save.'],
    cards: [
      { word: 'Gobsmacked', def: 'Very surprised.', more: say('I was *gobsmacked* when she won.', 'He just stood there, *gobsmacked*.') + like('Astonished', 'Stunned') },
      { word: 'Faff', def: 'To waste time on small things.', more: say('Stop *faffing* about and get in the car.') + like('Dither', 'Dawdle', 'Fiddle') },
      { word: 'Chuffed', def: 'Very pleased.', more: say('She was *chuffed* with her results.', 'I’m dead *chuffed* for you.') + like('Delighted', 'Proud') },
      { word: 'Dodgy', def: 'Not honest, or not safe.', more: say('That ladder looks a bit *dodgy*.') + like('Shady', 'Risky') },
      { word: 'Knackered', def: 'Very tired.', more: say('I’m *knackered* after that walk.') + like('Exhausted', 'Spent') },
      { word: 'Telly', def: 'A television.', more: say('What’s on the *telly* tonight?') + like('Television', 'Box') }],
    homes: () => [[-3, 96, 226], [2.4, 280, 288], [2, 95, 428], [-2.6, 281, 490], [-2.2, 96, 630], [3, 280, 692]].map(([l, x, y]) => small(x, y, 172, 190, l)),
    wall: () => top_('British slang'),
    edges: () => `<div class="fade" style="top:560px;height:252px"></div><div class="hint">Swipe to remove from collection</div><div class="round" style="left:26px;top:716px">${ico('undo', 34)}</div><div class="cap white" style="left:94px;top:716px;width:187px">Save 20</div><div class="round" style="left:293px;top:716px">${ico('pencil', 32)}</div>`,
    demo(p) { p.demoTap(.6, 1); p.demoPull(2, 1, [214, 300], [250, 500], .5); p.demoTap(3.15, 2); p.demoPull(4.3, 2, [190, 330], [160, 470], .24); }
  },
  quiz: {
    name: 'Quiz results', where: 'After a quiz', fades: true, shade: .5,
    today: 'A list of names with a check or a cross. A tap does nothing.',
    why: ['You just got a word wrong, so you want to see why.', 'A word you looked at goes dim, so you see what is left.', 'There are only a few cards, so the page stays calm.'],
    cost: ['A perfect quiz has no cards, so that page needs its own look.'],
    cards: [
      { word: 'Garrulous', def: 'Talking too much about small things.', more: `<p class="say big">The <em>garrulous</em> driver told us his whole life story.</p><p class="you">You chose Taciturn</p>${like('Chatty', 'Talkative')}` },
      { word: 'Mendacious', def: 'Often telling lies.', more: `<p class="say big">Nobody believed the <em>mendacious</em> salesman.</p><p class="you">You chose Candid</p>${like('Untruthful', 'Dishonest')}` },
      { word: 'Laconic', def: 'Using very few words.', more: `<p class="say big">His <em>laconic</em> reply was a single “no”.</p><p class="you">You chose Verbose</p>${like('Terse', 'Brief')}` },
      { word: 'Limpid', def: 'Clear and easy to see through.', more: `<p class="say big">We could see the stones in the <em>limpid</em> water.</p><p class="you">You chose Turbid</p>${like('Clear', 'Lucid')}` }],
    homes: () => [[-3, 98, 298], [2.6, 278, 314], [2.4, 97, 468], [-2.4, 279, 484]].map(([l, x, y]) => small(x, y, 164, 154, l)),
    wall: () => `<div class="ttl" style="top:62px;font-size:26px;font-weight:800">Quiz done</div><div class="stats"><div><span>Right</span><b>6</b></div><div><span>Missed</span><b>4</b></div><div><span>Best run</span><b>3</b></div></div><div class="rows">${['Lucid', 'Stoic', 'Terse', 'Wry'].map(w => `<div><b>${w}</b>${ico('check', 26)}</div>`).join('')}</div>`,
    edges: () => '<div class="fade" style="top:700px;height:112px"></div>',
    demo(p) { p.demoTap(.6, 0); p.demoPull(2, 0, [200, 260], [226, 450], .5); p.demoTap(3.15, 1); p.demoPull(4.3, 1, [180, 330], [200, 470], .24); }
  },
  ask: {
    name: 'Ask AI answer', where: 'When you ask for a word', shade: .5,
    today: 'The words come as rows of names in the answer.',
    why: ['You compare a few close words, back and forth.', 'The question stays behind the card, so you compare against it.'],
    cost: ['Only for “find a word” questions. The other answers stay as text.'],
    cards: [
      { word: 'Garrulous', def: 'Talking too much about small things.', more: say('My *garrulous* aunt kept us at the door.') + '<p class="you">Sounds a little rude</p>' + like('Chatty', 'Talkative') },
      { word: 'Loquacious', def: 'Liking to talk, and doing it a lot.', more: say('He grew *loquacious* after dinner.') + '<p class="you">Sounds more polite</p>' + like('Chatty', 'Expansive') },
      { word: 'Voluble', def: 'Talking fast and easily.', more: say('She was *voluble* on the subject of trains.') + '<p class="you">About speed, not only amount</p>' + like('Fluent', 'Glib') }],
    homes: () => [small(130, 350, 212, 200, -3, { r: 20 }), small(278, 560, 164, 154, 2.6), small(98, 576, 164, 154, -2)],
    wall: () => `<div class="key x">${ico('x', 48)}</div><div class="q">A word for someone who never stops talking</div>`,
    edges: () => `<div class="cap" style="left:24px;top:716px;width:327px;justify-content:flex-start;padding-left:22px;color:var(--ink4)">Ask anything</div>`,
    demo(p) { p.demoTap(.6, 0); p.demoPull(2, 0, [200, 260], [190, 450], .5); p.demoTap(3.15, 1); p.demoPull(4.3, 1, [180, 330], [200, 470], .24); }
  },
  related: {
    name: 'Related words', foot: 340, where: 'Word page, a tap on a similar word', shade: 0,
    today: 'The tile opens the other word’s page with the iPhone’s own zoom.',
    why: ['The word itself grows from the tile into the title. Nothing is swapped.', 'You see which tile you came from when you go back.'],
    cost: ['There is no wall of cards here, only small tiles. You get the way in and out, not the look.', 'A tile, a page, then its tiles again: you can get lost.'],
    cards: [['Hopeful', 'Expecting good things.', 'We are *hopeful* that the rain will stop.'], ['Buoyant', 'Cheerful, and hard to bring down.', 'The team was in a *buoyant* mood.'], ['Optimistic', 'Expecting the best.', 'She is *optimistic* about the move.'], ['Assured', 'Calm and sure of yourself.', 'He gave an *assured* speech.'], ['Ruddy', 'Red and healthy in the face.', 'The *ruddy* farmer waved.'], ['Florid', 'Red in the face; also, too fancy.', 'His *florid* style tired the readers.'], ['Gloomy', 'Sad and without hope.', 'It was a *gloomy* morning.'], ['Pallid', 'Pale, as if ill.', 'Her face was *pallid*.']].map(([word, def, s], i) => ({ word, def, more: say(s) + like(...[['Trusting', 'Positive'], ['Cheerful', 'Upbeat', 'Lively'], ['Positive', 'Bright'], ['Confident', 'Poised'], ['Rosy', 'Flushed'], ['Ornate', 'Flowery'], ['Bleak', 'Dismal'], ['Wan', 'Ashen']][i]) })),
    homes(p) {
      const s = .45, W = p.F.cards.map(c => wide(c.word)), tile = w => w * s + 30, out = []; let x = 48, y = 278;
      W.forEach((w, i) => { if (i === 6) { x = 48; y = 598; } const b = tile(w); if (x + b > 330) { x = 48; y += 50; } out.push({ cx: x + b / 2, cy: y, s, l: 0, x0: 34 - 15 / s, x1: 34 + w + 15 / s, y0: 144 - 21 / s, y1: 144 + 21 / s, r: 14, g: 51 }); x += b + 8; }); return out;
    },
    wall: () => `<div class="key x">${ico('x', 48)}</div><div class="w" style="left:34px">Sanguine</div><div class="plate"><span style="top:30px">Similar</span><span style="top:350px">Opposite</span></div>`,
    demo(p) { p.demoTap(.6, 1); p.demoPull(2, 1, [200, 260], [190, 450], .5); p.demoTap(3.15, 3); p.demoPull(4.3, 3, [180, 330], [200, 470], .24); }
  },
  list: {
    name: 'Word list', where: 'Behind the cards key on the deck', open: DECK, most: 520, shade: .3,
    today: 'A list of plain names. A tap jumps the deck to that word.',
    why: ['You see the meaning too, not only the name.', 'The key shows cards, and now you get cards.'],
    cost: ['Fewer words on the screen than in the list of names.', 'You cannot pull a card back: on the deck a pull down saves the word. The cards key takes you back.', 'With 500 words it is a long way to scroll, so search has to stay.'],
    cards: [['Petrichor', 'The smell of rain on dry ground.'], ['Aplomb', 'Calm confidence under pressure.'], ['Limerence', 'A strong, helpless crush.'], ['Sonder', 'Strangers have full lives too.'], ['Halcyon', 'Calm, happy and long gone.'], ['Quixotic', 'Full of ideals, but not practical.'], ['Sanguine', 'Hopeful, even when things look bad.'], ['Laconic', 'Using very few words.'], ['Susurrus', 'A soft whispering sound.'], ['Ennui', 'A tired, empty boredom.'], ['Mellifluous', 'Sweet and smooth to hear.'], ['Obdurate', 'Refusing to change your mind.'], ['Ephemeral', 'Lasting a very short time.'], ['Gossamer', 'Very light and thin.'], ['Acumen', 'Quick, good judgement.'], ['Reverie', 'A pleasant daydream.'], ['Vestige', 'A last small trace.'], ['Lithe', 'Thin, strong and graceful.']].map(([word, def]) => ({ word, def })), bare: true,
    homes: p => p.F.cards.map((c, i) => small(i % 2 ? 275.5 : 99.5, 178 + (i >> 1) * 120 + (i % 2 ? 14 : 0), 164, 108, [-1.6, 1.4, 1.2, -1.5][i % 4])),
    wall: () => '', edges: () => `<div class="fade up" style="top:0;height:128px"></div><div class="fade" style="top:640px;height:172px"></div>`,
    over: () => `<div class="ttl">All words</div><div class="bar"><div class="round" style="left:24px;top:722px"><i class="g" style="width:56px;height:56px;--m:var(--i-x)"></i></div><div class="cap" style="left:92px;top:722px;width:259px;justify-content:flex-start;padding-left:14px;color:var(--ink4)">${ico('lens', 34)}&nbsp;Search 18 words</div></div><div class="deck"><i class="pic" style="left:44px;top:722px;width:56px;height:56px;background-image:var(--i-cards)"></i><i class="pic" style="left:123.5px;top:718px;width:128px;height:64px;background-image:var(--i-shuffle)"></i><div class="round" style="left:275px;top:722px">${ico('dumb', 42)}</div></div>`,
    leave: true, dress(p, o) { put(p.over.children[1], 'opacity', String(1 - sm(win(o, .1, .55)))); put(p.over.children[2], 'opacity', String(sm(win(o, .45, .95)))); },
    back: [44, 722, 56, 56],
    demo(p) { p.demoTap(.6, 5); p.tapAt(2.4, 72, 750); p.shut(2.4, 5); p.demoTap(3.3, 6); p.tapAt(4.6, 72, 750); p.shut(4.6, 6); }
  },
  first: {
    name: 'First words', where: 'The first start, when the app is empty', ticks: true, shade: .5,
    today: '“No words yet”, and a plus key that swells.',
    why: ['You start with words, not with an empty card.', 'It happens once, so the motion may take a little room.', 'You learn “tap opens, pull closes” before the lessons.'],
    cost: ['We must choose the six words.', 'You see it one time only, so it does little for daily use.'],
    cards: [['Petrichor', 'The smell of rain on dry ground.', 'The *petrichor* rose from the hot street.'], ['Aplomb', 'Calm confidence under pressure.', 'She handled it with *aplomb*.'], ['Limerence', 'A strong, helpless crush.', 'It was *limerence*, not love.'], ['Sonder', 'Strangers have full lives too.', '*Sonder* hit me on the night train.'], ['Halcyon', 'Calm, happy and long gone.', 'Those *halcyon* summers by the sea.'], ['Quixotic', 'Full of ideals, but not practical.', 'A *quixotic* plan to walk to Rome.']].map(([word, def, s], i) => ({ word, def, more: say(s) + like(...[['Earthiness'], ['Poise', 'Composure'], ['Infatuation', 'Crush'], ['Empathy', 'Wonder'], ['Peaceful', 'Golden'], ['Idealistic', 'Dreamy']][i]) })),
    homes: () => [[-3, 98, 258], [2.4, 278, 280], [2, 97, 420], [-2.6, 279, 442], [-2.2, 98, 582], [3, 278, 604]].map(([l, x, y]) => small(x, y, 164, 148, l)),
    wall: () => `<div class="ttl" style="top:92px;font-size:26px;font-weight:800">Pick your first words</div>`,
    edges: () => `<div class="round white" style="left:155.5px;top:722px;width:64px;height:64px">${ico('plus', 44)}</div>`,
    act: [24, 712, 327, 56],
    demo(p) { p.demoTap(.6, 0); p.tapAt(2.2, 200, 740); p.t[0].key.set(2.2, 1); p.shut(2.5, 0); p.demoTap(3.3, 3); p.demoPull(4.4, 3, [190, 330], [180, 470], .24); }
  }
};
