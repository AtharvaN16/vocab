/* ---- the word, and answers that stand in for the AI ---- */
const DEFS = [
  ['Cheerfully hopeful, even when things look bad.', 'She stayed sanguine all through the trial.', 'He took a sanguine view of his debts.', 'Even the rain left her sanguine about the picnic.'],
  ['Of a deep blood red.', 'A sanguine light filled the hall at dusk.', 'The flag was a sanguine red, stitched with gold.'],
  ['Flushed with health; ruddy.', 'His sanguine face shone in the cold.'],
];
const LONG = ['', 'After three lost games and a letter from the bank, the coach was still oddly sanguine about the season.', 'She was sanguine about the exam, although she had read only one of the nine books.', 'Nobody on the boat was as sanguine as the captain, who had seen much worse storms.', 'He stayed sanguine about the old house, even when the second ceiling came down on him.'];
const SAY = [
  { d: { hard: ['Happy and hopeful, even in hard times.', 'Always thinking that things will go well.'], short: ['Hopeful in bad times.', 'Full of hope.'], more: ['Happy and full of hope, even when many things go wrong.', 'You feel sure that good things will come, even on a bad day.'], other: ['Calmly sure that things will work out.', 'Quietly hopeful, even in trouble.'] },
    e: { fresh: ['The coach was sanguine about their chances.', 'Few investors are still sanguine about the plan.', 'She is sanguine about the move.'], hard: ['She was sanguine about the test.', 'He felt sanguine.'], casual: ['Mum’s weirdly sanguine about the move.', 'The dentist was sanguine about my tooth. I was not.'], literary: ['He walked, sanguine, into the longest winter of his life.', 'Even as the tide took the pier, she stayed serenely sanguine.'], other: ['The dentist was sanguine about my tooth. I was not.'] } },
  { d: { other: ['Dark red.', 'Red like blood.', 'Red as the setting sun.'] }, e: { other: ['The curtains were a heavy, sanguine velvet.', 'The sky turned sanguine.', 'She chose the sanguine chair by the window.'] } },
  { d: { other: ['Pink and healthy.', 'Red-cheeked and full of health.', 'With cheeks as red as apples.'] }, e: { other: ['The skier was sanguine from the wind.', 'The baby has a sanguine face.', 'You look so sanguine after that run.'] } },
];
/* the names of the app today, what each one says while it works, and which answer it brings */
const NAMES = {
  d: [['reword', 'Rewrite in another way', 'Rewriting in another way…', 'other'], ['simpler', 'Make it simpler', 'Making it simpler…', 'hard'], ['shorter', 'Make it shorter', 'Making it shorter…', 'short'], ['longer', 'Add more detail', 'Adding more detail…', 'more']],
  e: [['reword', 'Try a new sentence', 'Trying a new sentence…', 'fresh'], ['simpler', 'Use simpler words', 'Using simpler words…', 'hard'], ['casual', 'Make it casual', 'Making it casual…', 'casual'], ['literary', 'Make it literary', 'Making it literary…', 'literary']],
};
const isName = id => ['reword', 'simpler', 'shorter', 'longer', 'casual', 'literary'].includes(id), ASK = 'What should change?';
