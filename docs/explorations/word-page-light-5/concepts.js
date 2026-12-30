/* Round 5: one page. The light stays where it is and the cards go over it, solid, up to the edge of the screen, under the word and the keys. Only their text gets faint there.
   Keys: [middle x, middle y, width, height, what it was on the deck]. fall: the bottom gets a little darker, from this height on, by this share.
   dock: [baseline, size, room] of the word in the header: the size of the deck's own title. way: how far you scroll until it is there.
   fade: the text of a card is gone at the first height and whole at the second. */
const T = 44, B = 56, ROW = 74, LOW = 738;
const CON = {
  next: { name: 'Word page', line: 'Scroll: the cards go over the light and on under the header, like the rows on the Collections page. A card stays solid, only its text gets faint behind the word.', base: 160, size: 48, room: 327, pair: true, dock: [82.5, 24, 223], way: 110, fade: [30, 144], top: 208, open: 457, foot: 690, fall: [640, .5], line2: [194, 109], lamp: [187.5, 104, 450, 330, .16],
    keys: { x: [42, ROW, T, T, 'gear'], edit: [333, ROW, T, T, 'plus'], say: 'word', save: [48, LOW, B, B, 'cards'], ask: [327, LOW, B, B, 'quiz'] } },
};
