# 0046. Word page: one Related card, in colour, and words added on it

- Status: Accepted; the pile of [0048](0048-word-page-pile.md) has two grey cards instead, this card stays on the Tabs page
- Date: 2026-12-26
- Code: `CardEntry.swift` (`CardPose`, `CardWriter`, `EntryTile`, `WordField`, `EntryKeys`, `FirstLetter`), `WordTile.swift`, `Theme.WordTone`, `RelatedList`, `WordCards.pose`, `WordDetailView.relatedGroup`, `openEntry`, `closeEntry`, `generateRelated`

## Context

On the page of [0043](0043-word-page-cards-and-tabs.md) synonyms and antonyms each had a tab. Most words have few or no antonyms, so that tab was often one line of text. The user went through five HTML rounds (`docs/explorations/word-page-antonyms.html`, `word-page-related.html`, `word-page-states.html`, `word-page-tone.html`, `word-page-colours.html`) and picked "Navy, clay with all words, add on the card".

## Decisions

### Layout

- **Three tabs: Definition, Related, Origin.** Foreign words have Translation and Related. Similar words stand at the top of the Related card, opposites at its foot, like a definition and its examples.
- **The words are "Similar" and "Opposite",** here and in edit mode, where each still has its own page. The stored lists keep the names `synonyms` and `antonyms`.
- **Labels are 18 pt bold in `ink3`,** 12 pt over the tiles (`Theme.sheetLabelFont`). "Same root" on Origin has the same label. A bigger label with a faded title was shown and turned down.
- **At most four opposites show.** Dictionary and AI share the four; words the user typed always show. A saved word whose own list names this word comes first in the four. Similar words keep their limit of eight.
- **The AI's share is limited when its words arrive** (`WordDetailView.room`), because AI words and typed words are stored in the same list (`userAdded`) and cannot be told apart later. Edit mode shows no Generate for opposites when the four are full.
- **An empty group keeps the height of two rows of tiles,** also after its first words arrive, so its label does not move while words come in.

### Colour

- **Similar words are navy, opposites clay, same-root words ochre** (`WordTone`). A saved word has the deep tile, a new word the dim one. The user asked for colour here; it is a named exception to the grey rule in DESIGN.md, and it carries meaning: which group, and saved or not.
- **The tones are quiet on purpose.** Lightness 0.37 and 0.42 in OKLCH with chroma under 0.07; the first pair, green and wine, was toned down by the user. Text reaches 6:1 on a deep tile and 5:1 on a dim one (`WordToneTests`). Navy and clay stay apart with red-green colour blindness; green and wine did not.
- **Hold to add fills the tile with its own deep tone,** which stays. Before, the fill was grey and a saved tile went back to the same grey as a new one.

### Words

- **"Generate", not "Find".** The empty line is "None yet. Generate or add your own", and "No related words yet. …" when both groups are empty. Then one Generate asks for both lists at the same time. The origin keeps "Look up".
- **While both lists arrive, the second group stays hidden until its first word,** otherwise "None yet" would flash between them (`expecting`).

### Adding on the card

- **"add" stays on the card.** Before, it opened edit mode. Now the card closes around the group and stands above the keyboard, the page goes into the fog, and Done and Cancel stand under it ("Card closes in", from the hold-to-edit study). A word that already has opposites is still changed in edit mode.
- **The field is a tile.** It has the size, place and plus of a new word, so nothing moves when Return turns it into one. Return adds and opens the next field; Return on an empty field closes. Backspace on an empty field takes the last typed word back. A tap outside counts as Done.
- **Words are saved when the card opens again,** so Cancel has nothing to undo.
- **A typed word is a new word,** not saved to the deck. It is stored as typed, but the field shows a capital first letter like every tile (`FirstLetter`). A capital the user typed stays.
- **The closed card is one value, `CardPose`,** calculated from the number of rows. `WordCards` only draws it: plate, mask, groups and keys move on one spring (0.42 s, no bounce). When the words do not fit above the keyboard, the card stops under the status bar and the open group stays in view.
- **What is typed lives in `CardWriter`,** and only the field and the keys read it, so a keystroke does not draw the page again.
- **The field is a `UITextField`.** The SwiftUI field closes the keyboard on Return and does not report Backspace when it is empty.
- **The card starts to move before the keyboard reports its height.** It uses the last height it has seen and corrects itself on the same spring. Without a report in 1.2 s (hardware keyboard) the card goes to the bottom of the screen.
- **The key row is its own view** (`EntryKeys`), because the keys for hold to edit are not decided.

## Consequences

- `Theme.tileFill` is gone.
- `-demoSection` takes `related` in reading mode; `synonyms` and `antonyms` still work on the older pages and in edit mode.
