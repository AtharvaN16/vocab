/* [word, meaning]. British: 30 found first, then 20 for "10 more". Australian: what the changed description finds, 40. */
const SETS = {
  gb: [
    ['Gobsmacked', 'Very surprised.'], ['Faff', 'To waste time on small things.'], ['Chuffed', 'Very pleased.'], ['Mate', 'A friend.'], ['Knackered', 'Very tired.'],
    ['Dodgy', 'Not honest, or not safe.'], ['Natter', 'To chat about small things.'], ['Telly', 'A television.'], ['Numpty', 'A silly person.'], ['Gutted', 'Very disappointed.'],
    ['Skive', 'To avoid work or school.'], ['Naff', 'Lacking taste or style.'], ['Brolly', 'An umbrella.'], ['Blag', 'To get something by clever talk.'], ['Miffed', 'A little annoyed.'],
    ['Loo', 'A toilet.'], ['Waffle', 'To talk a lot and say little.'], ['Plonker', 'A foolish person.'], ['Peckish', 'A little hungry.'], ['Manky', 'Dirty and unpleasant.'],
    ['Leg it', 'To run away.'], ['Quid', 'One pound.'], ['Cracking', 'Very good.'], ['Whinge', 'To complain again and again.'], ['Toff', 'A rich, upper-class person.'],
    ['Kip', 'To sleep.'], ['Skint', 'Having no money.'], ['Bloke', 'A man.'], ['Wonky', 'Not straight, or not steady.'], ['Nosh', 'Food.'],
    ['Kerfuffle', 'A noisy fuss.'], ['Cheeky', 'Rude in a funny way.'], ['Codswallop', 'Nonsense.'], ['Jammy', 'Very lucky.'], ['Chinwag', 'A friendly chat.'],
    ['Nick', 'To steal.'], ['Bonkers', 'Crazy.'], ['Dosh', 'Money.'], ['Gaffer', 'A boss.'], ['Scrummy', 'Very tasty.'],
    ['Lurgy', 'A minor illness.'], ['Posh', 'Elegant and expensive.'], ['Wally', 'A silly person.'], ['Fiver', 'A five-pound note.'], ['Barmy', 'Crazy.'],
    ['Nippy', 'A little cold.'], ['Sprog', 'A child.'], ['Bog-standard', 'Ordinary, nothing special.'], ['Snog', 'To kiss.'], ['Tickety-boo', 'All fine.'],
  ],
  au: [
    ['Arvo', 'The afternoon.'], ['Larrikin', 'A playful person who breaks rules.'], ['Dunny', 'A toilet.'], ['Fair dinkum', 'Real and honest.'], ['Barbie', 'A barbecue.'],
    ['Stoked', 'Very pleased.'], ['Mozzie', 'A mosquito.'], ['Yakka', 'Hard work.'], ['Bogan', 'A rough, unstylish person.'], ['Ripper', 'Something really good.'],
    ['Esky', 'A box that keeps drinks cold.'], ['Drongo', 'A foolish person.'], ['Servo', 'A petrol station.'], ['Chockers', 'Completely full.'], ['Smoko', 'A short break from work.'],
    ['Sook', 'Someone who sulks or cries easily.'], ['Brekkie', 'Breakfast.'], ['Bludger', 'A lazy person.'], ['Chook', 'A chicken.'], ['Rort', 'A dishonest scheme.'],
    ['Billabong', 'A pool left behind by a river.'], ['Daks', 'Trousers.'], ['Strewth', 'A cry of surprise.'], ['Snag', 'A sausage.'], ['Tucker', 'Food.'],
    ['Woop Woop', 'A place far from anywhere.'], ['Galah', 'A silly person.'], ['Ute', 'A car with an open back.'], ['Sickie', 'A day off, pretending to be ill.'], ['Nipper', 'A young child.'],
    ['Togs', 'Swimming clothes.'], ['Spewing', 'Very angry.'], ['Swag', 'A bed roll for camping.'], ['Lollies', 'Sweets.'], ['Dag', 'A funny, uncool person.'],
    ['Thongs', 'Flip-flops.'], ['Grog', 'Alcohol.'], ['Bottle-o', 'A shop that sells alcohol.'], ['Cactus', 'Broken, no longer working.'], ['Stubby', 'A small bottle of beer.'],
  ],
};
