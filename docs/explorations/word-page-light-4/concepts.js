/* Round 4: one page. The light stays where it is and the cards slide over it. The word and its speaker go up into the header as you scroll.
   Keys: [middle x, middle y, width, height, what it was on the deck]. fall: the bottom gets a little darker, from this height on, by this share.
   dock: [baseline, size, room] of the word in the header: the size of the deck's own title. way: how far you scroll until it is there.
   under, veil: no card shows above this height, with the word large and with the word in the header; cut: how softly the cards end there. */
const T = 44, B = 56, ROW = 74, LOW = 738;
const CON = {
  next: { name: 'Word page', line: 'Scroll: the cards slide over the light, and the word goes up into the header with its speaker. The word starts at the speed of your finger and slows down as it arrives.', base: 160, size: 48, room: 327, pair: true, dock: [82.5, 24, 223], way: 110, under: 174, veil: 96, cut: 48, top: 208, open: 457, foot: 690, fall: [640, .5], line2: [194, 109], lamp: [187.5, 104, 450, 330, .16],
    keys: { x: [42, ROW, T, T, 'gear'], edit: [333, ROW, T, T, 'plus'], say: 'word', save: [48, LOW, B, B, 'cards'], ask: [327, LOW, B, B, 'quiz'] } },
};
