# 0058. Word page: plain words in the pile, tiles on the open card

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-29
- Code: `PileWords.swift` (`PileSwap`, `PileWords`, `RootsPlace`, `MeaningRoom`, `MeaningFit`, `LiftHaptics`), `TitleFit.swift`, `PileTrack.swift` (`PilePose.words`, `tiles`, `PileTrack.lifts`, `lands`, `rootsDrop`, `arrived`), `WordDetailView.swift` (`groupWords`, `sameRoot`, `sheetMeaning`, `GroupRoom`), `WordTile.swift`, `CardSurface.Paper`, `PageOpening.swift` (`OpeningWord`)
- Tests: `PlainPileTests`, `TitleFitTests`, `MeaningFitTests`

## Context

The pile ([0048](0048-word-page-pile.md)) showed Synonyms, Antonyms and Same root as small tiles with a plus. A tile in the pile looks like a key, but a tap there opens the card, so up to a dozen keys on the page did nothing by themselves. They were also the smallest text on the page (about 11 pt on the glass) and the only boxes on it. On 2026-12-29 the user approved one rule and five finishing points.

## Decisions

### Read in the pile, act on the open card

- **In the pile the three lists are a line of words,** in the size and spacing of the origin text: "Hopeful, buoyant, optimistic". All words have the ink of a meaning (0.56). At first a word already in the deck was brighter (0.74); the user found that confusing the same day, because nothing on the small card says what it means. The open card still shows it, where a new word has a plus. The tiles and their plus show only on the open card. An empty card keeps "Generate or add".
- **A word longer than 18 letters may break at a syllable.** The line cannot shrink without looking like a different kind of text.
- **While a card opens, the line fades out and the tiles fade in at the same place** (`PileSwap`). The line is gone at 0.42 of the way and the tiles start at 0.34, so two different texts are never readable on top of each other. Only the card that opens is blurred; its neighbours only fade, because each blur costs a pass.
- **The tiles are complete at 0.84,** and a pull on an open card never takes it below 0.85 (`PileTrack.hint`), so the tiles stay whole under a finger.
- **"Same root" travels.** It stands on the foot of the last card, and the tiles are higher than the line, so its label has two places. The open card starts at the place in the pile and moves with the card (`rootsDrop`). Both places are measured inside `RollLayout.space`, which does not see the lean or the size.
- **The older word pages keep tiles only** (`track == nil`).

### Finishing

- **The cards have a paper grain.** The deck card had one and the page's cards were flat, so the card lost its paper when a word opened. It is the grain of the deck card made for the darker card (`PileGrain`, from `app/Tools/import_portfolio_grain.py`); the deck's own file would make the card lighter. It fades in on the card that flies from the deck.
- **Tiles on the open card stay 40 pt high with 15 pt text.** 50 and 20 were built with this record and turned down by the user the same day ("I don't like the bigger version"). A tile can be touched 4 pt past its edge on every side (`WordTile.reach`), so the touch area is 48 pt high.
- **A long headword shrinks first, down to 30 pt, and glides only if it still does not fit** (`TitleFit`). A word one letter too long moved for 14 seconds. Replaces "never shrinks" in [0017](0017-word-detail-page.md). The word that flies in from the deck lands at the fitted size.
- **A meaning is 28 pt, and 22 pt only when it and its example do not fit on the card together** (`MeaningFit`). Two sizes, no steps between them, so a size still means something. The foot counts as at least 65 pt, so an example that arrives later does not change the size of a meaning you are reading.
- **A tap that opens or closes a card is felt twice:** soft when the card lifts, firmer when it lands (at 0.95 of the way). It was silent. A pull keeps its light tick at the line and gets only the landing. A card that springs back from a short pull is silent.
- **The mark of Antonyms is drawn 1.15 times bigger.** Its shape is 17 pt wide in a frame of 22, the others 20 to 21, so it looked smaller and further in.

## Consequences

- `VStack`s inside the last card are measured twice, once in the pile and once on the open card. Both must use `RollLayout.space`.
- A change to the origin text style also changes the lines of words.
- Pictures: `docs/explorations/word-page-plain-pile/`.
