# 0058. Word page: small pills in the pile, tiles on the open card

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-29
- Code: `PileWords.swift` (`PileGrow`, `PileTiles`, `TileFlow`, `TileFit`, `PilePill`, `RootsPlace`, `MeaningRoom`, `MeaningFit`, `LiftHaptics`), `TitleFit.swift`, `PileTrack.swift` (`PilePose.grown`, `PileTrack.lifts`, `lands`, `rootsDrop`, `arrived`), `WordDetailView.swift` (`groupWords`, `sameRoot`, `sheetMeaning`, `GroupRoom`), `WordTile.swift` (`TileKey`, `KeyPress`, `tapAdd`), `CardEntry.swift` (`EntryTile`), `Theme.WordTone.key`, `CardSurface.Paper`, `PageOpening.swift` (`OpeningWord`)
- Tests: `PlainPileTests`, `TitleFitTests`, `MeaningFitTests`

## Context

The pile ([0048](0048-word-page-pile.md)) showed Synonyms, Antonyms and Same root as small tiles with a plus. A tile in the pile looks like a key, but a tap there opens the card, so up to a dozen keys on the page did nothing by themselves. They were also the smallest text on the page (about 11 pt on the glass) and the only boxes on it. On 2026-12-29 the user approved one rule and five finishing points.

## Decisions

### Read in the pile, act on the open card

- **In the pile each word of the three lists is a small grey pill without a plus** (`PilePill`): 32 pt high, 19 pt text, corner 10.5. The plus shows only on the open card, because only there it does something. An empty card keeps "Generate or add".
- **First the lists were a plain line of words** ("Hopeful, buoyant, optimistic"). Single words were hard to tell apart in it. The user compared it with other ways and picked "Rectangular pills, lower" on the same day. Turned down: round pills like the one for Latin, pills as high as the tiles (the page gets 39 pt longer), and the tiles themselves (11 pt text on the glass).
- **All words in the pile have the ink of a meaning (0.56),** also a word already in the deck. A brighter word was confusing, because nothing on the small card says what it means. The open card still shows it, where a new word has a plus.
- **While a card opens, each pill grows into its tile** (`PileGrow`, `TileFlow`): place, size and corner follow the card, the word keeps almost the same size on the glass (14.2 to 15 pt), the plus appears last. Nothing fades out and comes back, and nothing is blurred.
- **The two text sizes change at the halfway point in one frame.** Both are drawn at the same width there. A crossfade made the letters look double and bold.
- **A word stays in its row.** Both cards break their rows by the width of a tile with a plus (`CardPose.lines`, `TileFit.new`), also for a word already in the deck. Otherwise short words changed row on the way and slid over each other. It also keeps the rows still when a word is added. The price is that an open card with words from the deck can have one row more than before.
- **The pills are full tiles at 0.85 of the way,** and a pull on an open card never takes it below that (`PileTrack.hint`), so the tiles stay whole under a finger.
- **"Same root" travels.** It stands on the foot of the last card, and the tiles are higher than the pills, so its label has two places. The open card starts at the place in the pile and moves with the card (`rootsDrop`). Both places are measured inside `RollLayout.space`, which does not see the lean or the size.
- **The older word pages keep tiles only** (`track == nil`).

### Finishing

- **The cards have a paper grain.** The deck card had one and the page's cards were flat, so the card lost its paper when a word opened. It is the grain of the deck card made for the darker card (`PileGrain`, from `app/Tools/import_portfolio_grain.py`); the deck's own file would make the card lighter. It fades in on the card that flies from the deck.
- **Tiles on the open card stay 40 pt high with 15 pt text.** 50 and 20 were built with this record and turned down by the user the same day ("I don't like the bigger version"). A tile can be touched 4 pt past its edge on every side (`WordTile.reach`), so the touch area is 48 pt high.
- **A long headword shrinks first, down to 30 pt, and glides only if it still does not fit** (`TitleFit`). A word one letter too long moved for 14 seconds. Replaces "never shrinks" in [0017](0017-word-detail-page.md). The word that flies in from the deck lands at the fitted size.
- **A meaning is 28 pt, and 22 pt only when it and its example do not fit on the card together** (`MeaningFit`). Two sizes, no steps between them, so a size still means something. The foot counts as at least 65 pt, so an example that arrives later does not change the size of a meaning you are reading.
- **A tap that opens or closes a card is felt twice:** soft when the card lifts, firmer when it lands (at 0.95 of the way). It was silent. A pull keeps its light tick at the line and gets only the landing. A card that springs back from a short pull is silent.
- **The mark of Antonyms is drawn 1.15 times bigger.** Its shape is 17 pt wide in a frame of 22, the others 20 to 21, so it looked smaller and further in.

### Quick add: the plus is a key (2026-12-30)

A tap on a related word opens the sheet, and the user calls that "perfect". The quick add had no sign: the plus looked like a picture, a tap on it opened the sheet too, and only a hold of 1 s added the word. Explorations: `related-quick-add.html` (six ways, the user picked "Plus is a key"), then `related-plus-key.html` in real pictures.

- **On the open card the plus stands on its own key** (`TileKey`): 30 pt square, 5 pt in from the tile's edge, corners of 8 pt (the tile's 13 minus the inset), one grey step lighter than the tile (`WordTone.key`), plus in the tile's bright ink. A new tile is 13 pt wider (`WordTile.plusRoom` is 44). The field for a typed word shows the same key, so nothing moves when Return turns it into a tile.
- **A tap on the key adds, a tap on the word opens the sheet.** The key's touch area is the whole left part of the tile, 44 pt wide and 48 pt high with `WordTile.reach`. Hold to add still works on the rest of the tile, but a touch that starts on the key only does the tap add, so one touch never adds twice.
- **There is no fill for a tap.** The key presses to 0.88 (0.12 s down, 0.2 s up). When the finger lifts, the plus turns into a tick (`MorphGlyph`, spring 0.35 s with bounce 0.2, as on the hold-to-add key) and the word turns white with it. The first try waited 0.6 s on the tick and turned the word white only then; that read as three steps.
- **0.4 s later the key leaves and the tile shrinks to the size of a saved word,** in one spring of 0.3 s: the key gets small and blurred, the word moves in by 32 pt, and the words after it on the same row slide up to it. Rows are broken by the width of a new tile (see above), so no word changes row. Before, an added tile kept its wide size and the word sat in the middle with 21.5 pt on each side, wider than every other saved word. Hold to add and an add from the sheet end in the same size.
- **The older word pages keep the width after an add,** because their rows are broken by the real widths and a shrinking tile would move words to another row.
- **The quick add shows no message.** "Added to All words · Undo" and "Already in" are gone, on the user's word ("we don't need the square toast"); the tick is the answer. "Couldn't add" stays. To take a word back, open it and delete it.
- **Reduce Motion:** the plus fades into the tick, there is no press, no shrink of the key and no blur.

## Consequences

- `VStack`s inside the last card are measured twice, once in the pile and once on the open card. Both must use `RollLayout.space`.
- A pill still looks a little like a key, and a tap on it opens the card. Without the plus this was accepted.
- Pictures: `docs/explorations/word-page-plain-pile/`, `docs/explorations/related-plus-key/`.
- An open card with many new words can have one row more than before, because a new tile is 13 pt wider.
- The feel of the tap add was checked on the phone ("the motion is alright"); its frame rate was not measured.
