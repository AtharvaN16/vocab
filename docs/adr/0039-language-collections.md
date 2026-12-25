# 0039. Language collections, and Back to Collections

- Status: Accepted
- Date: 2026-12-24
- Code: `DeckScope.language`, `StackLead.language`, `Language.deckName`, `Word.knownLanguage`, `AllWordsOrder.of`, `VocabBackup.languages`, `StackPage.tiles`, `StackTile.closed`, `DeckView.openStack`, `DeckView.emptiedLanguage`, `DeckView.emptyFace`, `Halves.open(in:)`, `LanguageSeed`

## Context

Saved Spanish, French and Korean words sat among the English ones in All words, in the word list, in shuffle and in study. The user (2026-12-24): words in other languages have their own collection and are never part of All words. In the same audit (`docs/explorations/ia-flows.html`) the user took Collections out of the settings sheet, and chose a tap on the title to open Collections and Back to return there.

## Decisions

- **All words holds English words only; each other language has its own deck.** The deck shows in Collections after All words, with the round flag as its mark, from the first saved word until the last one is deleted. While collections are edited it is hidden, like All words, because it cannot be renamed, moved or deleted.
- **A language deck is a filter, not a stored collection.** Nothing in the store changes, words saved earlier move by themselves, and a word cannot be in the wrong language deck.
- **A foreign word can also be in Favorites or an own collection** (the user). Those decks may mix languages.
- **`Word` remembers its language after the first read.** The language sits in the senses JSON, and every deck now filters by it, so without this each redraw would search the data of every word. A word never changes its language.
- **Each language keeps its own sort and custom order**, in `UserDefaults` beside those of All words. The backup file carries them in an optional field, so format 1 and older files still work, and they are restored only into an empty store, as for All words.
- **The search box opens for the deck you are in.** In a language deck it opens split, in that language. Everywhere else it opens as one box with Ask AI. The split is no longer remembered between openings, because it hid Ask AI long after the last translation. あ still splits the box from any deck, and the last language is still remembered.
- **The message after a save names the deck the word went to** ("Added to Spanish"), because from All words the new word does not appear on the deck.
- **When the last word of a language is deleted, its deck closes to All words.** The deck no longer exists in Collections.
- **A tap on the title opens Collections; hold and pinch still work.** A tap while a card is still moving waits for it, up to about half a second (`openStack`), so the tap is not lost.
- **Back from any collection goes to Collections,** the gesture guide too. The app still always starts in All words.
- **Collections opens from an empty deck too.** A user with only Spanish words has an empty All words, and Collections is no longer in the menu. For the same reason the All words tile can be opened while it is empty, unless there are no words at all.

## Consequences

- An older build shows all languages in All words again; nothing is lost.
- The language decks have no place of their own in the order: they follow All words, sorted by language name.
