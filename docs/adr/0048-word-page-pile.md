# 0048. Word page: a pile of small cards

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-26
- Code: `WordPile.swift` (`WordPile`, `PileCopy`, `PileFront`, `PileDeal`, `PileTitle`, `PileInk`, `PileVeil`, `LampPose`), `PileExamples.swift`, `PileTrack.swift` (`PilePlan`, `PilePose`, `PileTrack`), `PageOpening.Landing`, `WordDetailView.cardPile`, `pileCards`, `pileIndex`, `WordTone.plain`, `GenerateLight.apart`, `CardPose.alone`, `WordPageStyle.pile`

## Context

The user showed a reference of leaning cards and liked the grey pile in the mock-up (`docs/explorations/word-deck.html`, opening "Lift"). Every coloured version and every soft light on the cards was turned down. It replaces the tabs of [0043](0043-word-page-cards-and-tabs.md) as the page the app shows. The DEBUG menu keeps Tabs, Row and Stack, and Tabs is not changed.

## Decisions

### Layout

- **All cards of a word lie in one pile that scrolls up and down.** A small card is the open card at 244 / 327 of its size, left and right in turn, with a lean of 2.5 to 3.5 degrees. It shows its text and 22 pt more, then the next card lies on it.
- **One card for each definition, with its own examples.** The examples show only when the card is open, because the next card would cut them in the pile. Same root on the last card is not covered, so it shows.
- **Synonyms and Antonyms are two cards again, in grey.** [0046](0046-related-words-card.md) put them on one card and used navy and clay to tell them apart. On two cards the titles do that, so the tiles are plain grey (`WordTone.plain`; since [0058](0058-plain-words-in-the-pile.md) only on the open card, plain text in the pile): bright text is saved, dim text with a plus is new. A hold fills the tile with a lighter grey. They are called Synonyms and Antonyms here and in edit mode; the older pages keep Similar and Opposite. The limits of 0046 stay.
- **No tabs and no dots.** The pile shows what there is.
- **Every card has a title** (`PileTitle`, 2026-12-27; before, only the two word lists had one). With more than one definition the title is "Definition" and "1 of 3" beside it in a dimmer ink (`ink4`).
- **20 pt between a title and what is under it** (`CardPose.titleGap`, 2026-12-28; 12 pt read as too close). The card that closes around "add" counts with the same gap. "Same root" is a label inside a card and keeps 12 pt.
- **The section motif is engraved beside the title, in its own colours** (`EngravedMark`). Each piece keeps the gradient it has in the full motif ([0020](0020-section-motifs.md)), so the two halves of Antonyms are red and pale pink. A shadow inside the upper edge and a thin light lip under the lower edge press it into the card. It does not move. Tried and turned down: a fill darker than the card (it read as black), mid grey, and one flat tone for the whole motif. Cards, titles and tiles stay grey.
- **The title is part of the card and scales with it,** 20 pt on the open card and about 15 pt in the pile. First it was kept at one size on the glass (`PileLabel`, removed 2026-12-27), so it shrank and slid against the text while the card grew, and the user saw it wander.
- **The label is brighter than the text, in the pile and on the open card** (`PileInk`, 0.74 and 0.56, 2026-12-28). The text can be long and would draw the eye away from the label. For a day the two changed places while a card opened; the user wants the same ink in both. It covers definitions, translations and the origin text. Word tiles, "1 of 3" and the motif keep their ink, and the older word pages keep theirs.
- **The word, the speaker and the pronunciation stay as they are.** The pile fades out under them. (Since [0062](0062-word-in-the-light.md) they stand in the middle, and go into the header in a scroll.)
- **The pronunciation line has its own room (2026-12-27).** The first card starts 28 pt under the line (`PilePlan.top`; before, 4 pt), and a card that scrolls up is gone before it reaches the line (30 pt soft, ends at the line; since [0053](0053-pile-long-fade.md) a long fade that ends 10 pt below it). With the old fade the card's text ran through the pronunciation. The room is there even when the line is not shown, so nothing moves when it arrives.

### Opening a card

*Since [0052](0052-pile-make-room.md) the pile does not stay behind the card: the other cards leave the page. `PileLid` and `PileVeil` are gone.*

- **The card lifts out of the pile and the pile stays behind it, soft and dark.** So you see where the card came from and where it returns to.
- **One number, `PileTrack.lift`, moves everything:** place, size, lean, the soft pile and the examples.
- **The open card is a second view on top of its small copy.** Both have the same content and the same transform when `lift` is almost 0, so the change from one to the other cannot be seen. While one shows, the other is hidden.
- **When a card returns, the cards that lie on it come back over it** (`PileLid`, holes in the mask of the open card). Without them it would jump under its neighbours in the last frame.
- **A pull down, a tap beside the card and ✕ put it back.** The row of the word counts as beside the card, except the speaker (`OpeningPull` takes touches only while a pull can close the page). ✕ closes the top layer first, so with an open card it takes two taps to leave the page.
- **Sideways goes to the next card,** with the distances and the spring of [0043](0043-word-page-cards-and-tabs.md). The pile scrolls along behind, so the card has a visible place to return to. Since 2026-12-29 both neighbours show at the edges and have their own distance ([0057](0057-pile-neighbours.md)).
- **`pileCopy` in the environment marks the small copy.** A copy has no zoom source and takes no keyboard focus; two sources with one ID would send the zoom to the wrong place.

### Examples

- **One example at a time, turned by an upright swipe** (`PileExamples`, `ExampleTrack`, 2026-12-27). Only with more than one example. The old sentence leaves with blur and fade while the next one follows the finger, on the spring and the limits of the cards (`CardTrack.landing`, `pulled`). It stops at both ends.
- **Dots stand to the right of the sentence,** upright because the swipe is, in the size and greys of the dots in 0043. More than nine dots move closer together.
- **The room is that of the longest example,** so nothing on the card moves on a turn. The sentence and the dots share one middle line.
- **A swipe up anywhere on the card turns to the next example,** unless the card itself is too long and must scroll. **A swipe down turns back only from the examples;** on the first example, or from the definition above, it puts the card back.
- **Opening a card starts at its first example.**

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
