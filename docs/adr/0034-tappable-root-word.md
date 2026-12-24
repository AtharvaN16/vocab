# 0034. Tappable root word on the search card

- Status: Accepted
- Date: 2026-12-24
- Code: `RootWord.find`, `RootWord.isRoot`, `RootWord.url(for:)`, `RootWord.word(from:)`, `CardFace.linksRoot`, `CardFace.linked`, `SearchWordStage.rootPick`, `SearchWordStage.openRoot`, `SearchWordStage.shownRoot`

## Context

Searching "loamy" showed "Consisting of loam; partaking of the nature of loam; resembling loam." The user did not know "loam", so the meaning explained nothing (2026-12-19). Three fixes were offered: write the root's meaning in brackets, have the AI rewrite the meaning, or make the root word tappable. A test on 143 Wiktionary words (295 meanings) picked the tappable word (2026-12-23):

- The root word was found reliably. Writing its meaning in was the weak part: Wiktionary's first meaning of the root was wrong or too technical about one time in three (sanguinity → sanguine → "Having the colour of blood"; obfuscate → "To make dark").
- Tapping the root opens its own card, where `SenseRanker` already picks the meaning and "+N more" moves through the rest.

## Decisions

- **A root is a word in the meaning that starts with most of the headword.** `isRoot`: not the headword itself, at least 3 letters, and the shared start is at least `max(3, 70% of the word's length)`. Examples: loam/loamy, garrulous/garrulity, cogent/cogency.
- **Only meanings that are little more than the root get a link.** The meaning is split at `;` and `.`, and every part must hold a root (or a word that starts with the root found first, so "lucid; lucidness" passes). "Talkativeness; the quality of being loquacious" explains itself and gets no link.
- **Only the first root is linked.** Headwords under 4 letters or with spaces get none.
- **The plain text is checked, not Wiktionary's links.** This also covers "Garrulous talk.", which has no link, as well as saved words and AI-written meanings.
- **No common-word filter.** Easy roots (rocks in rocky, lead in leaden) are also linked. A tappable easy word costs little, and a bundled frequency list brings a licence question. Revisit if the links feel noisy.
- **Look:** the root word is `ink` (one step brighter than the `ink3` meaning) with a solid `ink4` underline, through an `AttributedString` link with the `rune-root` scheme. `SearchWordStage` handles it through `openURL`.
- **Tap:** a second `SearchWordStage` for the root comes up over the first through `pageOverlay`, without Ask AI. Closing it returns to the first card. The first card is not linked while it closes or after Add. VoiceOver gets a "Look up <root>" action.

## Consequences

The search card is the only place with links so far. The word page and the deck do not link roots (`CardFace.linksRoot` defaults to false).
