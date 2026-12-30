# 0054. Collections: describe the words and get a whole set

- Status: Accepted
- Date: 2026-12-28, design changed 2026-12-30
- Code: `DescribeWords.swift`, `WordBatch.swift`, `DescribeLine.swift`, `DescribeLight.swift`, `DescribeGrid.swift`, `DescribeCards.swift`, `DescribeSession.swift`, `DescribePage.swift`, `DescribeSentence.swift`, `DescribeBottom.swift`, `DescribeFlow.swift`, `CollectionStack.swift` (`DescribeRow` in the list, `StackZoom.hang`, `arrive`)

## Context

A collection could only be filled one word at a time. The user wanted to describe a niche and get a whole set to choose from. A dictionary cannot answer that, so this needs an AI. The first design had a sparkle key, a sheet with 10, 20 or 30, and a pile of cards. After `docs/explorations/describe-entry-4.html` to `describe-entry-24.html` it became one sentence on the page: "Find words for" with an idea under it.

## Decisions

### The sentence

- **The sentence is the entry, not a key.** "Find words for" is `ink4`, the idea is bright, and a chevron after it says that you can tap it. A dashed line and dots were rejected: they read as a form.
- **24 ideas picked by the user, three for each visit, then it stops.** `DescribeIdeas.visits` is a fixed list, so nothing odd can appear. The next visit shows the next three. A visit counts only when the page was at rest with the sentence on it.
- **The same letters stay in the same place from the list to the page.** The row in the list hides while `DescribeSentence` draws the same text at the same baselines, so the tap does not move a letter. The first baseline is 20 pt and the second 60 pt under the top of the row.
- **Always 20 words.** The user chose this over a choice of 10, 20 or 30. "More options" adds 10.
- **An empty field uses the idea you see,** because the key is white and must do something.
- **No AI, no sentence.** `describes` is read before the page is shown and when the AI settings change. If it changed while the page opens, the lead tile would aim at an old place.

### Words

- **The AI only suggests. The dictionary checks every word and gives the text on the card.** A word that is not in the dictionary is left out without a message. To cover losses, the AI is asked for more words than the user gets.
- **The AI adds a short meaning to each word, and that text is never shown.** It only picks the right one among the meanings of the dictionary (`MeaningPick`: sentence distance, shared words, place in the list, and a cost for old or technical meanings).
- **Rude words are left out twice.** The instructions say so, and `RudeWords` reads the labels of the dictionary: a word goes when its first meaning, the chosen meaning, or three or more of its meanings are marked vulgar. "Mildly vulgar" stays. If the description asks for swear words, only slurs are left out.
- **Two requests for the whole set, not two for each word.** `WordBatch.pages` gets the text of up to 50 words in one request and `WordBatch.render` turns all the meanings into clean text in a second one. Origin, sound and related words come after the save, through the same background fill as other words.

### The wait

- **The light shows real progress.** It is the app's shimmer (2.4 s for each pass, the same greys), but letters behind it stay bright, and only as far as the share of words that were heard. When the answer is there, the last pass speeds up to 0.75 s.
- **The key counts at most 16 before the dictionary has checked the words,** then runs to the true number. A number that goes down would look like a loss.
- **One key from "Find words" to "Save 20".** It keeps its width of 187 pt, moves to the bottom, turns grey, counts, and turns white. The number stays on the screen when "Found" becomes "Save".

### The cards

- **A grid, not a pile.** Cards with 12 pt between them, so every word can be read. An X without a circle and a swipe both remove a card.
- **Only the column of the removed card moves up,** the nearest card first and the next ones 30, 50 and 60 ms later. Two equal columns would need cards to change sides, and that hid what had gone. A card changes sides only when one column is two cards longer.
- **Every change cancels all delayed starts** (`DescribeGrid.moves`). Without it, Undo within 60 ms let a late card move to its old goal. For the same reason delays are timers and not `Animation.delay`.
- **The first four cards grow out of the key above the bottom fade, the others under it.** On a short screen the second row ends inside the fade, so only two grow (`DescribeLayout.growing`).
- **One card moves almost halfway out and back,** once for each new set and never after a touch, together with "Swipe to remove from collection".
- **One scroll engine (`Glide`) and one touch layer instead of a `ScrollView` with a gesture on each card,** because one touch must decide between scroll and throw. Only cards near the screen are built.
- **Everything before a save can be undone** (remove, More options, Edit prompt): `Shelf` is a small value with the two columns, and Undo puts the last one back.
- **A failed search never loses anything.** The sentence comes back with the text and the keyboard. After Edit prompt, the X brings the old cards back.

### Saving

- **The page shrinks into its new tile,** the same move as a pinch on the deck. The other tiles hang on the edge of the page (`StackZoom.arrivalShift`), so list and page read as one sheet. Both springs start in the same turn, one frame after their first poses (`hang`, then `arrive` and `shrink`).
- **The four cards nearest to the screen shrink into the fan** and come first in the collection's own order, so the fan shows the same four cards. The real tile is hidden until they land (`StackZoom.incoming`).
- **A word the user already has is added as it is.** Its meaning and progress do not change.

## Consequences

- One AI request for each search. The free key allows 100 in a day.
- The chosen meaning was right for about 87% of 188 test words. A wrong one can be swiped away or edited later.
- The 24 ideas were judged by reading, not with a real AI run for each.
- Only English for now.
