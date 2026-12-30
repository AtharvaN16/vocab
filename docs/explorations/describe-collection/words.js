/* word, meaning, kind */
const KINDS = ['Feelings', 'Doing', 'People', 'Qualities', 'Things'];
const WORDS = [
  ['Gobsmacked', 'Very surprised.', 0], ['Faff', 'To waste time on small things.', 1], ['Chuffed', 'Very pleased.', 0], ['Mate', 'A friend.', 2], ['Knackered', 'Very tired.', 0],
  ['Dodgy', 'Not honest, or not safe.', 3], ['Natter', 'To chat about small things.', 1], ['Telly', 'A television.', 4], ['Numpty', 'A silly person.', 2], ['Gutted', 'Very disappointed.', 0],
  ['Skive', 'To avoid work or school.', 1], ['Naff', 'Lacking taste or style.', 3], ['Brolly', 'An umbrella.', 4], ['Blag', 'To get something by clever talk.', 1], ['Miffed', 'A little annoyed.', 0],
  ['Loo', 'A toilet.', 4], ['Waffle', 'To talk a lot and say little.', 1], ['Plonker', 'A foolish person.', 2], ['Peckish', 'A little hungry.', 0], ['Manky', 'Dirty and unpleasant.', 3],
  ['Leg it', 'To run away.', 1], ['Quid', 'One pound.', 4], ['Cracking', 'Very good.', 3], ['Whinge', 'To complain again and again.', 1], ['Toff', 'A rich, upper-class person.', 2],
  ['Kip', 'To sleep.', 1], ['Skint', 'Having no money.', 3], ['Bloke', 'A man.', 2], ['Wonky', 'Not straight, or not steady.', 3], ['Nosh', 'Food.', 4],
];
/* the ones the demo drops: words most people know already */
const KNOWN = [3, 7, 15, 21, 27];
