/* Every page has the same pile of cards. A page says where the word stands, where the pile begins, and where each key lies.
   Keys: [middle x, middle y, width, height, what it was on the deck]. */
const T = 44, B = 56, ROW = 74, LOW = 738;
const CON = {
  today: { name: 'Today', line: 'The word page as it is built now.', left: 34, base: 158.7, size: 40, room: 263, top: 220, open: 476, foot: 734, solid: 792, near: 52, far: 130, veil: 202,
    keys: { x: [42, ROW, T, T, 'gear'], ask: [229, ROW, T, T], save: [281, ROW, T, T], edit: [333, ROW, T, T, 'plus'], say: 'word' } },
  centred: { name: 'Centred', line: 'The smallest step. The word moves to the middle, at today’s size, in a soft grey light. X and Ask stay at the top, because both leave the page. Save, listen and edit go to the bottom, exactly where the deck has its three keys. So only the icons change when a word opens.', base: 158.7, size: 40, room: 327, top: 220, open: 457, foot: 690, solid: 708, near: 16, far: 100, veil: 202, line2: 189, lamp: [187.5, 96, 430, 290, .15],
    keys: { x: [42, ROW, T, T, 'gear'], ask: [333, ROW, T, T, 'plus'], save: [48, LOW, B, B, 'cards'], say: [187.5, LOW, 128, 64, 'shuffle'], edit: [327, LOW, B, B, 'quiz'] } },
  empty: { name: 'Empty top', line: 'No keys at the top, only the word, its speaker and the light. Today’s four keys lie at the bottom, in the same order. The cards begin 50 points higher, so you see more of them.', base: 107, size: 44, room: 327, top: 170, open: 440, foot: 690, solid: 708, near: 16, far: 100, veil: 152, line2: 145, lamp: [187.5, 50, 430, 300, .16],
    keys: { x: [48, LOW, B, B, 'cards'], ask: [141, LOW, B, B, 'out'], save: [234, LOW, B, B, 'out'], edit: [327, LOW, B, B, 'quiz'], say: 'word' } },
  big: { name: 'Big word', line: 'Closest to your reference. The word is as wide as the page allows, and the first card lies over its feet. When you scroll, the word gets small and goes up between X and the speaker, so you never lose it.', base: 176, size: 72, room: 327, top: 172, open: 457, foot: 690, solid: 708, near: 16, far: 100, veil: 112, dock: [81.6, 22], line2: 81, lamp: [187.5, 130, 470, 400, .17],
    keys: { x: [42, ROW, T, T, 'gear'], say: [333, ROW, T, T, 'plus'], save: [48, LOW, B, B, 'cards'], ask: [187.5, LOW, B, B, 'shuffle'], edit: [327, LOW, B, B, 'quiz'] } },
};
const ORDER = ['centred', 'empty', 'big'];
