# 0036. Words in other languages: Halves, one answer, language in the senses

- Status: Accepted
- Date: 2026-12-24
- Code: `Language`, `WordKey`, `Article`, `Translation`, `HalfAnswer`, `TranslationTable`, `Gloss`, `Wiktionary.answer(english:in:)`, `Wiktionary.answer(foreign:in:)`, `PageCache`, `Halves`, `HalfLayout`, `Halves.move`, `Halves.fillSeams`, `HealedModifier`, `SplitFade`, `UpperArrival`, `UpperPlace`, `LanguageList`, `AddPill`, `FlagMark`, `IslandMorph.keyBack`, `SearchView.toggleHalves`, `SearchView.translate`, `SearchView.lookUp`, `SearchView.add`, `ForeignEntry`, `Word.keep`, `Word.translations`, `Curated.translated`, `ExampleLines`, `WrittenExample`, `Gloss.label`, `Gloss.examples`, `WordDetails.narrowed`, `WordDetailView.translation`, `WordDetailView.loadTranslation`, `SearchWordStage.load`, `CardFace.language`, `Sense.marked`, `WordForms.regex(for:in:)`, `QuizMaker.target`, `GermanForms`, `Language.plain`, `Wiktionary.page`, `ClosestWord`, `ClosestWordPrompt`, `Engine.forClosestWord`, `SearchView.askClosest`, `SearchWordStage.loadClosest`

## Context

The user wants to revise vocabulary in French, Korean and Spanish (2026-12-23/24). The app does not teach a language: the app text stays English, a card has the foreign word in front and an English explanation as the answer, and the search box stays where it is. Of twelve mocks only "Halves" was kept: the search box splits into an English half and a half in the other language.

## Decisions

### Search box

- **あ breaks the box into three pieces: English, the other language, and the row with the keys** (2026-12-24). The row carries あ and the mic down (`HalfLayout.keyTop`) and closes up into "+ Add" (`HalfLayout.gather`), so no key slides over an edge of the box. Before, the bottom edge rose 29 pt while the keys dropped 47 pt, and "+ Add" came from behind the panel while the other two passed in front of it.
- **The gaps open wide and settle to 8 pt, and the one near the finger opens first** (`rowSeam` peaks at 14 pt, `seam` at 16 pt). Growing only from 0 to 8 pt, the split read as a line being drawn. While a gap is under 1 pt the pieces overlap (`HalfLayout.overlap`), so no hairline shows.
- **Opening is `islandOpen` (0.5 s, bounce 0.18), the spring the panel itself opens with.** Everything is drawn from one value (`IslandMorph.split`), so an interrupted split turns around from where it is.
- **Joining is not the opening backwards.** Played backwards, the gaps closed last, where the spring is slowest, and thin lines stayed until 0.22 s. `Halves.heal` runs 0 to 1 in 0.11 s when the box joins: it fills the gaps with the grey of the box and widens "+ Add" into the row sooner, so the box is solid at about 0.1 s and then settles on `.spring(0.34, bounce 0)`. `heal` is 0 for every opening. A tap during the join takes it back to 0 in 0.14 s, and it is reset, unseen, when the join is done.
- **`heal` has its own animated group (`Healed`, `HealedModifier`), and starts one step after the join (`Halves.fillSeams`).** SwiftUI gives a second animation to every value in the same animated group. With `split` and `heal` in one group, the box was joined after 0.1 s while the keys moved for 0.3 s.
- **The white of "+ Add" leaves with its label (`HalfLayout.addShown`), not on its own clock.** On its own 0.15 s fade the key was already as wide as the box, so a pale slab showed across the bottom.
- **あ and the language name stay loaded in both tabs** and only fade for Ask AI. Created again on the way back, they started at their final place: あ hung over the bottom edge and "Spanish" showed before its half existed. `-demoHalves` (DEBUG) opens and closes the split six times, and with `-hitchLog` it prints the main-thread time of each frame.
- **Closing builds `SearchView` once.** `Healed` and `HealedModifier` read `heal` themselves, so the seam fill does not rebuild the whole view, and `part` clears the old answer in the same step as the split (`forget`). Before, a second build came just after the box started to move and held it for 38–43 ms on the iPhone 11 Pro (debug build); now that frame takes 24–26 ms. The first frame after the tap (28–40 ms) is the build of `SearchView` itself; the tab switch has it too.
- **"English" uses the same fade in both directions (`UpperArrival`),** so a second tap on あ halfway fades it from where it is. With Reduce Motion the typed word fades between its two places (`UpperPlace`) and does not travel.
- **"Search a word" fades in its place; the typed word moves with the box.** The language names come in when their halves are nearly at rest (`SplitFade`), so they never cross the word.
- **あ is white with a black mark while the box is split,** the same as the mic while it listens. It changes at once on the tap, without a fade (DESIGN.md: toggle state is instant). It follows `Halves.split`, so it stays white while it fades out for Ask AI.
- **"+ Add" sits between the two keys and saves at once to the collection of that language (ADR 0039).** It replaced "Look up" the same day: the box already shows both words, so the card only repeated them and cost a second tap and 1.6 s. No chevrons here (the user). It is white when the word's entry is loaded; a tap before that is remembered (`wanted`). A word that is already saved shows "Saved".
- **After "Added" the box empties itself (1 s) and stays open for the next word.** Typing sooner starts the next word. The message with Undo comes when the box is empty, so it does not compete with "Added" on the key (as in ADR 0037).
- **A tap on the answer, or the keyboard's search key, still opens the card.** The card is where a collection is chosen.
- **The Ask AI tab is hidden while the box is split** (the user). Search keeps its place, and the tab returns when the box joins.
- **The language is chosen in the lower half.** Its label is the row that grows into the list, so the name never jumps; the list takes the whole box and the rest of the panel dims and blurs (`Hushed`). The list scrolls, so more languages fit.
- **Both halves can be typed in.** The half with the cursor is the question (`side`), the other shows the answer. The mic writes into the half with the cursor.
- **The lower half is mounted once the panel is at rest (`lowerReady`), or one turn before the first split.** Mounted in the same update as the split, it was drawn in its final place at once, over the suggestions (recorded 2026-12-24).
- **Suggestions are kept while the box is split, and come back 0.12 s into the join.** Cleared, the join flashed "No dictionary match"; without the wait they were drawn over the fading labels.

### One answer

- **A translation gives one word with one meaning.** No "+N more", no picker: a search for "light" asks for one word. Other meanings and synonyms are found later from the foreign word itself.
- **The answer comes from the translation tables in the English Wiktionary entry.** The table with the most languages is taken as the main sense; `checktrans` tables are skipped; a `/translations` subpage and a `trans-see` pointer are followed once; an inflected English word uses its base.
- **The card shows the foreign word's own entry** (`Wiktionary.resolve(_:in:)`), with the meaning that matches the English word (`Gloss.pick`). If the entry is missing, the English word is the meaning (`offerEnglish`).
- **Nouns carry their article in the title, never in the word.** `Word.text` is "luz", `Word.title` is "la luz". The article comes from the gender in the entry (`Article.of`), with el agua and l’homme / le héros handled. An unclear gender gives no article.

### The word page of a foreign word

Approved by the user on 2026-12-24. It replaces the page with all meanings on it: that was the page of an English word, filled with lists of English words.

- **A saved word means only the English word that was typed.** "light" gives 빛 with "Light", on the card and on the page. The dictionary's lists stay in the saved senses, for Ask AI (`Word.facts`). When the foreign word was typed, or a synonym was opened, the first word of its own first meaning is used (`Gloss.label`).
- **The page has four sections: Translation, Examples, Synonyms, Antonyms** (the last two share the Related card since [0046](0046-related-words-card.md)). No Origin (the user: few people care about it here).
- **A tap on the translation opens the English word.** It opens the card of the search, or the word's own page when it is saved. It has the underline of the root-word link. This does not link the two words as synonyms.
- **An example has the sentence, its Latin letters (Korean) and its English translation.** The sentence and the translation have the same size (18 pt on the word page since 2026-12-26, before that 22 pt), the Latin letters are small (17 pt). They come from `parsedExamples` in the dictionary's answer and are saved with the example (`ExampleLines`).
- **Examples come only from the meaning that was asked for,** at most three, and those with a translation win. When that meaning has none, the section is empty and says so. An example of another meaning would teach the wrong thing.
- **Synonyms and antonyms also belong to the meaning** (`SenseTag.synonyms`, `WordDetails.narrowed`). Before, 빛 listed 색, which is "color". A synonym that is opened from 빛 gets "light" as a hint, so 광 opens as "light" and not as "storeroom".
- **The AI writes the same lines**, separated by "|" (`ExamplePrompt.pattern`, `WrittenExample`). A missing line is left out, the sentence is kept. An example from Ask AI brings the English that stands in brackets after it.
- **Looking up a second meaning of a saved word adds it.** 눈 saved for "eye" and later found for "snow" shows "Eye, snow" on the card and two lines on the page. Undo takes only the new meaning away (`Word.keep`).
- **When the user changes a sentence by hand, its two extra lines go,** because they may no longer be true.
- **No AI for the translation on the word page:** no Generate, no Rewrite. The user can type another one. The search box asks the AI only when the dictionary has no match (see below).
- **Words saved before this change are changed when their page opens** (`Curated.translated`). They show one meaning at once and get their example lines when there is a connection. What the user typed is kept.

### Ask AI for the closest word (2026-12-25)

The user's idea: when the dictionary has no match, "+ Add" turns into "Ask AI". The gap is in literary words: of 20, Korean had no translation for 15, Spanish and German for 3, French for 2. All 20 common words had one.

- **"+ Add" turns into a lilac "Ask AI" together with "No dictionary match"** (`Keep.ask`, the colours of the send key), in both halves. It never asks by itself, and the keyboard's search key does not ask. Without a working AI, or without a connection, the box stays as it was (`Engine.forClosestWord`).
- **The AI only suggests; the dictionary makes the card** (the user picked this over a card written by AI). Up to three words are looked up in order. A card made from the dictionary's own synonyms, without AI, was tried: 14 of 47 misses, several wrong ("ineffable" gave "taboo").
- **The first suggestion whose meaning the dictionary confirms wins** (`ClosestWord.find`). Then a word with its own page, then a word form. Taking simply the first one gave "éclater, to burst" for "ebullient"; now it is "enthousiaste".
- **The card shows the real meaning of the word, never the text of the AI** (the user's pick over the typed word), because the match is only close. If the dictionary lists the typed word as a meaning, that one is shown.
- **"closest to insouciant" stands beside the flag** at 20 pt. In the place of "from running" it ran under the flag and was about 11 pt on the smaller card.
- **While the AI thinks, the card carries the typed word, without a flag.** It fades out in 0.15 s, then the found word, its flag and its meaning arrive together with the landing (`titleIn`). The two words are never on the card at the same time.
- **The box keeps the typed word until a card is added,** so a cancelled or failed question can be repeated. "Ask AI" on the card clears it first; otherwise the box would send it as a question.
- **Only Apple's model gets an example line in the prompt.** Without it, it often wrote English words in the place of the foreign one. Each engine runs the prompt it was tested with.
- **Test, 25 questions each:** with the prompts used here Groq gpt-oss-20b gave 15 good, 6 loose, 1 wrong, 3 nothing; Apple on-device 6 good, 8 loose, 4 wrong, 7 nothing. Graded by Claude, before the rule about confirmed meanings.

### Identity and storage

- **The language and article live in the senses JSON, not in a new model column.** `Sense.language` is nil for English, so English data is byte for byte what it was, no schema version changes and backups stay format 1. `WordKey.language(in:)` finds the marker without decoding, because it runs for every word when lists build (1.8 ms for 1000 words on a Mac). Move it to a column with the next schema version.
- **A word is known by its token**: the plain text for English, "es:luz" for the rest. Merging, links, collection order, the saved order of All words and backups all use it, so English "pan" and Spanish "pan" stay two words.

### German (2026-12-25)

The user chose German after a count of 60 English words in 14 more languages: 40 of 40 common words had an entry with the right meaning, and 26 had an example with an English line (Spanish 26, French 18, Korean 28, Italian only 5).

- **German words keep their capitals in the identity (`Language.plain`, `Language.capitalsMatter`).** "essen" (to eat) and "Essen" (food) are two words. All other languages still ignore case. Backups, links and collections look words up with `WordKey.key(ofToken:)`.
- **A noun typed in small letters is found (`Wiktionary.page`).** The search box never sets capitals. The small spelling wins only when it has a meaning of its own (essen, weg, morgen). If its page has only grammar forms, the noun with a capital wins: "haus" is a form of "hausen", but opens "Haus".
- **ss finds ß.** "strasse" and "gross" are Swiss spellings in the dictionary; the card shows "Straße" and "groß" (`Wiktionary.headword`).
- **der, die, das come from the first gender in the entry;** a plural noun gets "die". Nouns made from adjectives (Angestellter, Fremder) get no article, because "der Angestellter" is wrong German. `Article.fromAdjective` covers the search box, and the "+" in the dictionary's noun template covers the card.
- **Word forms have their own file (`GermanForms`)**: vowel changes in plurals (Häuser), strong verbs from a list (schrieb, gegangen), split verbs ("Ich stehe um sechs auf"), comparatives (größte). A noun must have its capital, so "weg" is not marked for "Weg". Checked against 652 dictionary sentences: 646 found; most of the 6 others have a different word in bold.
- **The quiz and the AI prompts keep the capitals of nouns.**
- **Flags come from the circle-flags library (MIT)** with a white ring, for all languages.

### Rest of the app

- **The flag is on the card, bottom left, as big as the heart.** It comes from the circle-flags library, with a white ring ([0043](0043-word-page-cards-and-tabs.md)); emoji flags are not round and do not match the greys. (`FlagMark`)
- **The AI is told the word's language; the English instructions are unchanged.** Answers stay in English, with examples in the word's language and their English meaning after them.
- **The quiz mixes only words of one language**, and leaves out options with the same short meaning.
- **Voice and dictation use the word's language** (`Language.region`).
- **No respelling line for foreign words.** The respelling rules are English only.

## Consequences

- An older build shows a foreign word as an English one and would merge two words with the same spelling.
- Without an AI, a word that the dictionary cannot translate stays a dead end ("No dictionary match").
- Phrases often find nothing, because the dictionary has few of them ("deep breath", "old friend" in Korean).
- With Apple's on-device model about one answer in five is a wrong word. The card shows its real meaning before it is added.
- Some words have no example for their meaning (lumière), and some examples have no translation. Of 26 checked words, 20 have at least one example with an English line, in any meaning. Without AI the user has to write one.
- On the word page, related words are still compared without case, so with both "essen" and "Essen" saved, a related pill can open the other one.
- An English word with a capital ("German") finds no translation when a small word with the same spelling exists. This is so for all languages.
- Not done: Latin letters for a Korean sentence that the user types, editing the English line, choosing the phone's Korean keyboard by itself.
