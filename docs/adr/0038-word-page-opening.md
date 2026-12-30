# 0038. Opening the word page from the deck

- Status: Accepted
- Date: 2026-12-24
- Code: `app/Vocab/PageOpening.swift` (`stays`, `settleText`, `TextLent`, `LinesApart`), `MeaningFit` (`column`, `gap`, `sameLines`), `WordDetailView.deckTextMatches`, `DeckView.openDetail`, `DeckView.closeDetail`, `DeckView.askFromDetail`, `CardStack.swipe`
- Tests: `TextStaysTests`

## Context

A tap on a deck card zoomed the whole page out of the card, so for a moment two words and two definitions stood over each other, and the close was a different motion again (a shrinking snapshot for ✕, the system zoom for a drag down). About 60 concepts for a new word page were rejected; the page itself stays as it was. Only the way in and out changed, chosen as Today against one new version (`docs/explorations/word-page-parts/p9.html`).

This replaces the zoom in and the closes described in [0015](0015-deck.md) and [0017](0017-word-detail-page.md) for a page opened from a deck card.

## Decisions

- **One word, one card, all the way.** The word steps out of the deck card and becomes the page's title, the card settles lower and longer and becomes the first section's card. Nothing is shown twice. The deck's bars fade out while the page's keys fade in at the same places.
- **One number drives everything.** `PageOpening.open` goes from 0 (deck) to 1 (page), and every part reads its place from it, on both sides of the cover. Closing is the same number going back, so it can turn round at any point. Opening is a 0.3 s spring, closing 0.28 s, both without bounce, in the family of the app's other quick moves. The first build used 0.5 s and 0.42 s and felt slow and gentle on the phone (2026-12-24).
- **The cover has no transition and a clear background.** The deck and the page have to move together, so the system may not animate either. The page appears unanimated and takes off as soon as its places are measured (`settle(card:)`, `settle(word:)`). A write without animation and one with it in the same turn merge into one, so each hand-over is pushed out with `CATransaction.flush()` first.
- **The start decides whether it feels quick, not the length.** Shortening the spring from 0.5 s to 0.3 s did not help. Measured on an iPhone 11 Pro, the frames were on time (about 12 ms of work each), but nothing moved until about 188 ms after the tap: 95 ms to build the page, then two waits for display frames and a spring that starts from rest. Flushing instead of waiting, and springs that start at speed (`initialVelocity: 12`), brought it to about 130 to 170 ms, and to about 105 ms in an optimized build. The page build is what is left.
- **The word's size and place come from one curve,** `OpeningCurve.lead`, a little ahead of the card, so the word is out before the card's edge passes it. A word that takes two lines on the deck cannot shrink into one line without breaking; it fades instead (`takeOff(wordFits:)`).
- **Pull down closes, from the word or from the first card at its top.** The word and the card follow the finger 1:1 (with resistance after 160 pt). At 110 pt the word drops into the card with one tick, and letting go lands it on the pile. Going back 15 pt above the line undoes it. A release before the line returns to the page, unless it was a flick (700 pt/s, and more than 24 pt).
- **A finger that has stopped is not a flick.** The gesture keeps reporting its last speed after the finger rests, so a speed older than 0.1 s counts as zero.
- **The pull is kept apart from the opening.** One animated vector loses its running animation when any part of it is set without animation, so `pull` lives in its own modifier (`PulledBy`). The plate, the word, the header and the card stack all move by that same modifier, and the stack moves as a whole (`StackPull`); as a plain offset on each card, the text started back about 0.1 s after its card.
- **The stack's swipe reads the finger in global space,** because the stack itself moves during a pull.
- **The definition stays on the card (2026-12-30).** Before, the deck's definition faded out with a blur and the page's one faded in over it. Now the deck's text rides on the card all the way and lands as the text of the first small card, and closing is the same way back. The user picked it from the motions in `docs/explorations/card-entry-3.html`; `card-entry-4.html` shows it beside the old one.
  - **Both texts have to break into the same lines.** The first card's text column is the deck's column at the smaller type: (card width − 64) × 28 / 30, so 245.5 pt on a 375 pt screen, where it was 256 pt. With 256 pt, about 36 percent of 345 sample definitions broke in other places; with this column none did.
  - **The lines move apart on the way.** The page's 28 pt text has 2.6 pt line spacing and the deck's 30 pt text has none, so a plain scale lands the lines too close. `LinesApart` moves line n down by n times the missing part, computed from the fonts' line heights (`MeaningFit.gap`), because these are rounded on the Mac and may not be on the phone.
  - **The small copy hides its own text while the moving one is out** (`TextLent`), so nothing is shown twice.
  - **When the texts cannot match, the old fade stays.** That is so for a word in another language, a word on two lines, a definition too long for 28 pt, lines that break in other places (a long word makes the deck's definition smaller), a pile that is scrolled, a close while a card is open, an entry in progress, and Reduce Motion. `settleText` asks at take-off and again when a close starts.
  - **The next deck cards leave in the first 35 percent** (`DeckPileRides`; before, between 70 and 85 percent). The page's pile comes in over the same place, and the deck's cards showed under it.
- **The pile fades with distance.** The cards under the top card fade while the held card is far away and return as it lands; at full strength they looked like blank plates left behind.
- **Ask AI closes a little early.** The deck lifts the card into Ask as soon as it is nearly home (`earlyLanding`), so there is no stop between the two.
- **Other ways in keep the system zoom.** A page opened from Search or from a related word's pill has no deck card to come from. If the page has moved to a word the deck does not show, ✕ uses the older shrink (`closePageIntoCard`).
- **Reduce Motion:** the page fades in and out in 0.16 s, nothing travels, and a pull still closes it. The Row page style fades too, as its cards do not line up with the deck's.

## Consequences

- Moving the deck card, the page header or the first card's rest place needs no change here, because their frames are measured. A new element on the deck needs a decision: fade with the bars (`DeckChromeLeaves`) or stay.
- `CardFace` can be drawn in parts (`CardFacePart`), so a change to the card's text layout has to keep the parts apart.
