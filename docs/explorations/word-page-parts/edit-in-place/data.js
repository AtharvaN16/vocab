/* ---- the word, and answers that stand in for the AI ---- */
const DEFS = [
  ['Cheerfully hopeful, even when things look bad.', 'She stayed sanguine all through the trial.', 'He took a sanguine view of his debts.', 'Even the rain left her sanguine about the picnic.'],
  ['Of a deep blood red.', 'A sanguine light filled the hall at dusk.', 'The flag was a sanguine red, stitched with gold.'],
  ['Flushed with health; ruddy.', 'His sanguine face shone in the cold.'],
];
/* one word in another language, as the app shows it: no origin card, no AI for the translation */
const ES = { word: 'La brisa', said: '', defs: [['Breeze', 'La brisa del mar nos despertó.', 'Abre la ventana, que entre la brisa.']], words: { S: ['Aura', '*Céfiro'], A: ['Vendaval'], R: [] } };
const ORIGIN = 'From Latin sanguis, blood, which was once thought to make people cheerful.';
/* a star: the word is saved in the deck */
const WORDS = { S: ['*Hopeful', 'Buoyant', 'Optimistic', '*Ruddy', 'Rosy', '*Confident'], A: ['Despondent', 'Gloomy', 'Pallid', 'Wan'], R: ['*Sangfroid', 'Sangria', 'Consanguinity'] };
const FOUND = { S: ['Assured', 'Florid', 'Bullish', 'Upbeat'], A: ['Downcast', 'Ashen', 'Bleak'], R: ['Sanguinary', 'Exsanguinate'] };
const FIELD = { S: 'Add a synonym', A: 'Add an antonym', R: 'Add a word' }, CARDS = { S: ['Synonyms', 'syn'], A: ['Antonyms', 'ant'], O: ['Origin', 'org'], D: ['Definition', 'motif'] };
const O = { look: ['From Latin sanguineus, “of blood”, from sanguis, blood.'], other: ['From Latin sanguis, meaning blood. Red blood was the sign of a cheerful person.'], hard: ['From the Latin word for blood. People once believed that blood made you cheerful.'], short: ['From Latin sanguis, blood.'], more: ['From Latin sanguis, blood. Doctors of the Middle Ages thought that a person with much blood was warm, brave and cheerful.'] };
const SAY = [
  { d: { hard: ['Happy and hopeful, even in hard times.', 'Always thinking that things will go well.'], short: ['Hopeful in bad times.', 'Full of hope.'], more: ['Happy and full of hope, even when many things go wrong.'], other: ['Calmly sure that things will work out.', 'Quietly hopeful, even in trouble.'] },
    e: { fresh: ['The coach was sanguine about their chances.', 'Few investors are still sanguine about the plan.', 'She is sanguine about the move.'], hard: ['She was sanguine about the test.', 'He felt sanguine.'], casual: ['Mum’s weirdly sanguine about the move.', 'The dentist was sanguine about my tooth. I was not.'], literary: ['He walked, sanguine, into the longest winter of his life.', 'Even as the tide took the pier, she stayed serenely sanguine.'], other: ['The dentist was sanguine about my tooth. I was not.'] } },
  { d: { hard: ['Dark red.'], short: ['Blood red.'], more: ['Of a deep, dark red, like blood or old wine.'], other: ['Red like blood.', 'Red as the setting sun.'] }, e: { other: ['The curtains were a heavy, sanguine velvet.', 'The sky turned sanguine.', 'She chose the sanguine chair by the window.'] } },
  { d: { hard: ['Pink and healthy.'], short: ['Rosy with health.'], more: ['With red cheeks, warm and full of good health.'], other: ['Red-cheeked and full of health.', 'With cheeks as red as apples.'] }, e: { other: ['The skier was sanguine from the wind.', 'The baby has a sanguine face.', 'You look so sanguine after that run.'] } },
  { d: { fresh: ['Warm and lively by nature.', 'Eager for blood; cruel in battle.', 'A chalk of a red-brown colour.'], hard: ['Warm and full of life.'], short: ['Warm by nature.'], more: ['Warm, lively and quick to trust, as a part of your nature.'], other: ['Lively and warm-hearted.', 'Full of warmth and energy.'] }, e: { other: ['His sanguine nature won them over.', 'Her sanguine temper filled the room.'] } },
];
/* the names of the app today, what each one says while it works, and which answer it brings */
const MEAN = [['reword', 'Rewrite in another way', 'Rewriting in another way…', 'other'], ['simpler', 'Make it simpler', 'Making it simpler…', 'hard'], ['shorter', 'Make it shorter', 'Making it shorter…', 'short'], ['longer', 'Add more detail', 'Adding more detail…', 'more']];
const NAMES = { d: MEAN, o: MEAN, e: [['reword', 'Try a new sentence', 'Trying a new sentence…', 'fresh'], ['simpler', 'Use simpler words', 'Using simpler words…', 'hard'], ['casual', 'Make it casual', 'Making it casual…', 'casual'], ['literary', 'Make it literary', 'Making it literary…', 'literary']] };
/* what the first card says while a definition is in your hand */
const TAG = 'Shows in the deck';
/* the empty places say what the app says today */
const VOID = { vd: ['No definitions yet. Generate a definition or add your own', ['Generate', 'gen'], ['add', 'add']], ve: ['No examples yet. Generate an example or add your own', ['Generate', 'gen'], ['add', 'add']], vo: ['No origin added yet. Look up its origin', ['Look up', 'look']] };
const isName = id => ['reword', 'simpler', 'shorter', 'longer', 'casual', 'literary'].includes(id), ASK = 'What should change?', EMPTY = { d: 'Your definition', e: 'Your example', o: 'Where the word comes from', t: 'Your translation' };
