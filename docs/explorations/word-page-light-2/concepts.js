/* Round 2. Every page has the same pile of cards. A page says where the word stands, where the pile begins, and where each key lies.
   Keys: [middle x, middle y, width, height, what it was on the deck]. fall: the bottom gets a little darker, from this height on, by this share. */
const T = 44, B = 56, ROW = 74, LOW = 738;
const CON = {
  today: { name: 'Today', line: 'The word page as it is built now.', left: 34, base: 158.7, size: 40, room: 263, top: 220, open: 476, foot: 734, solid: 792, near: 52, far: 130, veil: 202,
    keys: { x: [42, ROW, T, T, 'gear'], ask: [229, ROW, T, T], save: [281, ROW, T, T], edit: [333, ROW, T, T, 'plus'], say: 'word' } },
  centred: { name: 'Centred', line: 'The word at today’s size, and the cards where they are today. X and Ask are at the top. Save, listen and edit are at the bottom, three small keys, so they cover as little of the list as possible.', base: 158.7, size: 40, room: 327, top: 220, open: 457, foot: 690, fall: [640, .5], veil: 202, line2: 189, lamp: [187.5, 96, 430, 290, .15],
    keys: { x: [42, ROW, T, T, 'gear'], ask: [333, ROW, T, T, 'plus'], save: [48, LOW, B, B, 'cards'], say: [187.5, LOW, B, B, 'shuffle'], edit: [327, LOW, B, B, 'quiz'] } },
  big: { name: 'Big word', line: 'The word is as wide as the page allows, with a small gap before the first card. The cards go on behind the keys, down to the edge of the screen. When you scroll, the word gets small and goes up between X and the speaker.', base: 160, size: 72, room: 327, top: 192, open: 457, foot: 690, fall: [640, .5], under: 172, veil: 118, dock: [81.6, 22], line2: 81, lamp: [187.5, 118, 470, 390, .17],
    keys: { x: [42, ROW, T, T, 'gear'], say: [333, ROW, T, T, 'plus'], save: [48, LOW, B, B, 'cards'], ask: [187.5, LOW, B, B, 'shuffle'], edit: [327, LOW, B, B, 'quiz'] } },
};
const ORDER = ['centred', 'big'];
