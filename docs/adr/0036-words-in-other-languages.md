# 0036. Words in other languages: Halves, one answer, language in the senses

- Status: Accepted
- Date: 2026-12-24
- Code: `Language`, `WordKey`, `Article`, `Translation`, `HalfAnswer`, `TranslationTable`, `Gloss`, `Wiktionary.answer(english:in:)`, `Wiktionary.answer(foreign:in:)`, `PageCache`, `Halves`, `HalfLayout`, `LanguageList`, `AddPill`, `FlagMark`, `SearchView.toggleHalves`, `SearchView.translate`, `SearchView.lookUp`, `SearchView.add`, `ForeignEntry`, `Word.save`, `Gloss.meanings`, `Gloss.tidy`, `SearchWordStage.load`, `CardFace.language`, `Sense.marked`, `WordForms.regex(for:in:)`, `QuizMaker.target`

## Context

The user wants to revise vocabulary in French, Korean and Spanish (2026-12-23/24). The app does not teach a language: the app text stays English, a card has the foreign word in front and an English explanation as the answer, and the search box stays where it is. Of twelve mocks only "Halves" was kept: the search box splits into an English half and a half in the other language.

## Decisions

### Search box

- **あ in the box splits it; あ and the mic drop out under it together.** The split is one value (`IslandMorph.split`) for the seam, the two halves, the labels and the keys, so an interrupted split turns around from where it is. Opening is `.spring(0.34, bounce 0.14)`, joining has no bounce.
- **あ is white with a black mark while the box is split,** the same as the mic while it listens. It changes at once on the tap, without a fade (DESIGN.md: toggle state is instant). It follows the saved setting, so it stays white while it fades out for Ask AI.
- **"+ Add" sits between the two keys and saves at once to All words.** It replaced "Look up" the same day: the box already shows both words, so the card only repeated them and cost a second tap and 1.6 s. No chevrons here (the user). It is white when the word's entry is loaded; a tap before that is remembered (`wanted`). A word that is already saved shows "Saved".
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

### Definitions of a foreign word

- **All meanings stand on one page, lettered, without dots.** An English entry gives sentences, one per page. An entry for a foreign word gives lists of English words, so 빛 filled three pages with "light, gleam, glow", "gloss, glaze, lustre, sheen" and "color, hue, tint" (reported 2026-12-24).
- **A meaning shows at most two of its words** (`Gloss.tidy`): the first, and the one that was searched for or else the second. A long explanation after a short word is dropped ("water, a liquid that …"), a real sentence stays as it is.
- **Meanings that say nearly the same are left out** with the rule of the search card (`SenseRanker.different`), at most three. The full lists stay in the saved senses, and the AI still gets them.
- **Grammar notes are not meanings.** "third-person singular present indicative" under "casa" is skipped (`inflectionWording`).
- The words are shortened when they are read, so words saved before this change get the new page too. A word whose meanings were edited or chosen on the card keeps its text.

### Identity and storage

- **The language and article live in the senses JSON, not in a new model column.** `Sense.language` is nil for English, so English data is byte for byte what it was, no schema version changes and backups stay format 1. `WordKey.language(in:)` finds the marker without decoding, because it runs for every word when lists build (1.8 ms for 1000 words on a Mac). Move it to a column with the next schema version.
- **A word is known by its token**: the plain text for English, "es:luz" for the rest. Merging, links, collection order, the saved order of All words and backups all use it, so English "pan" and Spanish "pan" stay two words.

### Rest of the app

- **The flag is on the card, bottom left, as big as the heart.** It is drawn (`FlagMark`), because emoji flags are not round and do not match the greys.
- **The AI is told the word's language; the English instructions are unchanged.** Answers stay in English, with examples in the word's language.
- **The quiz mixes only words of one language**, and leaves out options with the same short meaning.
- **Voice and dictation use the word's language** (`Language.region`).
- **No respelling line for foreign words.** The respelling rules are English only.

## Consequences

- An older build shows a foreign word as an English one and would merge two words with the same spelling.
- If the dictionary has no translation, the box says "No dictionary match"; there is no AI answer yet.
- Not done: a line in Latin letters for Korean, an English line under each foreign example, choosing the phone's Korean keyboard by itself.
