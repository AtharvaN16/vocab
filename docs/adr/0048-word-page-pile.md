# 0048. Word page: a pile of small cards

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-26
- Code: `WordPile.swift` (`WordPile`, `PileCopy`, `PileFront`, `PileLid`, `PileDeal`, `PileVeil`, `PileTitle`, `PileLabel`, `LampPose`), `PileTrack.swift` (`PilePlan`, `PilePose`, `PileTrack`), `PageOpening.Landing`, `WordDetailView.cardPile`, `pileCards`, `pileIndex`, `WordTone.plain`, `GenerateLight.apart`, `CardPose.alone`, `WordPageStyle.pile`

## Context

The user showed a reference of leaning cards and liked the grey pile in the mock-up (`docs/explorations/word-deck.html`, opening "Lift"). Every coloured version and every soft light on the cards was turned down. It replaces the tabs of [0043](0043-word-page-cards-and-tabs.md) as the page the app shows. The DEBUG menu keeps Tabs, Row and Stack, and Tabs is not changed.

## Decisions

### Layout

- **All cards of a word lie in one pile that scrolls up and down.** A small card is the open card at 244 / 327 of its size, left and right in turn, with a lean of 2.5 to 3.5 degrees. It shows its text and 22 pt more, then the next card lies on it.
- **One card for each definition, with its own examples.** The examples show only when the card is open, because the next card would cut them in the pile. Same root on the last card is not covered, so it shows.
- **Synonyms and Antonyms are two cards again, in grey.** [0046](0046-related-words-card.md) put them on one card and used navy and clay to tell them apart. On two cards the titles do that, so the tiles are plain grey (`WordTone.plain`): bright text is saved, dim text with a plus is new. A hold fills the tile with a lighter grey. They are called Synonyms and Antonyms here and in edit mode; the older pages keep Similar and Opposite. The limits of 0046 stay.
- **No tabs and no dots.** The pile shows what there is.
- **Every card has a title** (`PileTitle`, 2026-12-27; before, only the two word lists had one). With more than one definition the title is "Definition" and "1 of 3" beside it in a dimmer ink (`ink4`).
- **The section motif is engraved beside the title, in its own colours** (`EngravedMark`). Each piece keeps the gradient it has in the full motif ([0020](0020-section-motifs.md)), so the two halves of Antonyms are red and pale pink. A shadow inside the upper edge and a thin light lip under the lower edge press it into the card. It does not move. Tried and turned down: a fill darker than the card (it read as black), mid grey, and one flat tone for the whole motif. Cards, titles and tiles stay grey.
- **The title of a small card is as large as on the open card** (`PileLabel`), because at 13 pt nobody could read it.
- **The word, the speaker and the pronunciation stay as they are.** The pile fades out under them.

### Opening a card

- **The card lifts out of the pile and the pile stays behind it, soft and dark.** So you see where the card came from and where it returns to.
- **One number, `PileTrack.lift`, moves everything:** place, size, lean, the soft pile, the examples and the title.
- **The open card is a second view on top of its small copy.** Both have the same content and the same transform when `lift` is almost 0, so the change from one to the other cannot be seen. While one shows, the other is hidden.
- **When a card returns, the cards that lie on it come back over it** (`PileLid`, holes in the mask of the open card). Without them it would jump under its neighbours in the last frame.
- **A pull down, a tap beside the card and ✕ put it back.** ✕ closes the top layer first, so with an open card it takes two taps to leave the page.
- **Sideways goes to the next card,** with the distances and the spring of [0043](0043-word-page-cards-and-tabs.md). The pile scrolls along behind, so the card has a visible place to return to.
- **`pileCopy` in the environment marks the small copy.** A copy has no zoom source and takes no keyboard focus; two sources with one ID would send the zoom to the wrong place.

### Opening the page

- **The deck card shrinks and leans into the first place of the pile** (`PageOpening.Landing`). The other cards rise from below and fade in as one group, so they never show through each other.
- **Closing goes to the card you see:** `PageOpening.landing` asks for it when the close starts, because the pile may have scrolled.

### Generate, and add your own

- **The Generate light of [0047](0047-generate-light.md) works on the open card only.** A leaning card cannot be lit. When the card goes back while the AI works, the light fades; when the answer arrives there, it appears without the light. The light is drawn between the pile and the open card.
- **Synonyms and Antonyms each ask for their own list.** The answer on Antonyms opens from the top of its card (`GenerateLight.apart`), not from the lower half.
- **"add" closes the open card around its one group** (`CardPose.alone`). The pile goes into the fog like the rest of the page.

### Speed

- **Only leaf modifiers read the moving values,** as in 0043. The copies have no mask unless their text is too long.
- **With Reduce Motion nothing travels:** the pile fades out and the open card fades in at its place.
