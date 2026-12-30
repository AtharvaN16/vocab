# 0043. Word page: one card, tabs below

- Status: Accepted; the app shows the pile of [0048](0048-word-page-pile.md) since 2026-12-26, this page stays in the DEBUG menu
- Date: 2026-12-25
- Code: `WordCards.swift` (`WordCards`, `CardPage`, `RollLayout`, `CardDots`), `CardTabs.swift` ([0045](0045-tab-row-still-tile.md)), `CardTrack.swift`, `Glide.swift` (`Glide`, `GlidePath`), `WordTile.swift`, `RootLanguage.swift` (`RootLanguage`, `RootTiles`, `OriginText`), `FlagMark.swift` (`Flag`), `WordDetailView.tabbedCards`, `WordDetailView.wordCard`, `WordPageStyle.tabs`, `app/Tools/make_flags.py`

## Context

The user designed this page in the language of their Sudoku app (`docs/explorations/word-page-parts/p14.html`; the sizes are theirs, from Figma). It replaces the card stack ([0032](0032-word-page-stack-edge.md)) as the page the app shows. The DEBUG menu keeps Row and Stack for comparison.

## Decisions

### Layout

- **The word stands above one card, and the tabs sit below it.** Margins 24 pt outside the card, card padding 24 pt at the sides and 36 pt at top and bottom, measured to the letters. The word starts at x 34, in line with the ✕ glyph. The room for the pronunciation line is always kept.
- **A definition and its examples share a card:** definition at the top (28 pt), all its examples at the bottom (18 pt italic, only the word itself in full ink; 22 pt until 2026-12-26). The Examples section has no tab. Edit mode still has its own Examples card.
- **The definition and its examples are at most 256 pt wide** (since 2026-12-30 the definition takes the deck card's lines instead, 245.5 pt on a 375 pt screen, see [0038](0038-word-page-opening.md)), so they share one right edge (2026-12-26; before that they took the card's full text width, 285 pt on a 375 pt screen). At 28 pt this breaks most lines where the deck card does (263 pt at 30 pt), so the text rarely wraps anew when the page opens. The origin text keeps the full width.
- **Dots for the definitions stand outside the card on the right,** because definitions move up and down. They leave early in a sideways swipe.
- **Page, card and tile have their own greys** (`tabPageGrey`, `tabCardGrey`, `tileGrey`), the steps of the Sudoku sheet.
- **Up to eight synonyms show,** not four as on the older pages, because the card has the room. Since 2026-12-26 synonyms and antonyms share the Related card, with at most four opposites ([0046](0046-related-words-card.md)).
- **Foreign words use the same page** with Translation and Related.

### Movement

- **Sideways changes the card, up and down changes the definition.** Only the text moves when the definition changes; the card stays.
- **One number moves the cards and the tab names** ([0045](0045-tab-row-still-tile.md), 2026-12-26). Before that a far tab was moved next to the open one.
- **A long card scrolls first.** A drag that starts at the end turns to the next definition; a drag that only arrives at the end needs 90 pt more.
- **A pull down at the top of any card closes the page,** as before from the first card.
- **Every value is a spring in closed form, run by a display link** (`GlidePath`), not a SwiftUI animation, so a finger can catch any motion where it is and carry its speed on. The values are the mock's: response 0.32 s, no bounce.
- **Per-frame values live in `Glide` objects that only leaf modifiers read,** the rule from [0032](0032-word-page-stack-edge.md). Do not read them in `WordDetailView.body` or `WordCards.body`.

### Word tiles

- **A related word is a tile,** 40 pt high with 13 pt corners and a 15 pt word (48, 16 and 17 until 2026-12-26), with 4 pt of extra touch area on every side so the target stays 48 pt high: dim with a plus when it is new, bright when saved. A quick tap looks a new word up and opens a saved one.
- **Hold to add fills the tile from left to right** (1 s, grey at first, the deep tone of its group since [0046](0046-related-words-card.md)); then the plus folds away, the word moves to the middle, and the width stays. The user chose this over the orange ring and green tick, which stay on the older pages.

### Origin

- **The origin text is 22 pt semibold** (28 pt, like the definition, until 2026-12-26). The language tile inside it follows the same ratio: 26 pt high, flag 20 pt, name 19 pt, lines 32 pt apart so two tiles above each other keep 6 pt. "Same root" is 18 pt, bold since [0046](0046-related-words-card.md).
- **A root language is a tile inside the sentence: round flag and name in one shape.** It is a label, not a button. A name counts only next to its root ("from Latin", "Greek *ephēmeros*"), and only its first mention. A language without a flag of its own stays plain text; plain "English" never gets a tile.
- **Latin has the Vatican flag.** Stand-ins: England for Old and Middle English, India for Sanskrit, Greece for Ancient Greek.
- **The text keeps an almost empty image where the tile goes, and `RootTiles` draws the tile there.** A 32 pt image in the text, even with a baseline offset, made its line 6 pt taller than the others.

### Flags

- **All flags come from circle-flags** (MIT, licence in `Licenses/circle-flags.txt`, credit in the menu), also on cards, in search and on collections. Flags are never drawn by hand. `make_flags.py` changes only their colours, to fit the dark greys.
- **Every flag has a white ring,** 6.5% of its size. The user asked for it on 2026-12-25; it is an exception to the no-stroke rule in DESIGN.md.

### Opening

- **The motion of [0038](0038-word-page-opening.md) is unchanged.** The plate lands on this page's greys, and the deck's definition grows into the 28 pt one (`Lands`).

### Fixed on the way

- "Add your own" on an empty example list opened edit mode without a field when the word had definitions. The field now shows, and the example goes to the definition it was asked for.
- Generate on an empty example list writes for the definition on screen, not for all of them.

## Consequences

- `WordPageStyle` has a new storage key (`wordPage`), so a phone that had the stack saved shows the new page.
- The card stack and the row are now debug-only code. Remove them when the user has settled on this page.
