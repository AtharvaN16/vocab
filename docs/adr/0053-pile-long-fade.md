# 0053. Word page: a long fade under the word and at the bottom

- Status: Partly replaced by [0060](0060-cards-go-under-the-word.md) on 2026-12-30: at the top the cards now go under the word. The fade at the bottom went the same day, with [0062](0062-word-in-the-light.md). `PilePlan.follow` still holds.
- Date: 2026-12-28
- Code: `PileTrack.swift` (`PileEdge`, `PilePlan.follow`), `WordPile.swift` (`PileVeil`, `VeilGrows`, `VeilLeaves`), `EasedFade.stops(of:)`
- Tests: `WordPileTests` (`aCardThatWasSwipedToGoesBackBelowTheFade`, `theFadesLeaveOnlyWhenNoOtherCardIsUnderTheWord`, `theFadeAtTheBottomLeavesTheLastCardAndTheOpenCardClear`)

## Context

The cards of the pile go away under the word. Since 2026-12-27 a strip of 30 pt did that ([0048](0048-word-page-pile.md)), so text and card edges went from full to nothing within one line of text. The user called it harsh. Six ways to do it were drawn in `docs/explorations/pile-top-edge.html`; the user picked Long fade. The same day the user asked to fix the fade at the bottom of the screen too: 90 pt on a weaker curve, with words still readable beside the home bar.

## Decisions

- **The fade grows with the scroll:** 20 pt at rest, 130 pt after 110 pt of scroll (`PileEdge.near`, `far`, `grown`). A long fade at rest would dim the first card before anything moves.
- **The curve is `EasedFade.veil`,** the one of the other eased fades in the app.
- **The place of the pronunciation line stays empty at all times, with 10 pt of plain page below it** (`PileEdge.line`, `calm`), also while the line is hidden. The line must have room and contrast when it appears, and the fade must not move at that moment. An earlier idea, to start the fade higher while the line is hidden, was dropped for this reason.
- **The fade gets short again while a card opens** and is short before 70 percent of the lift. The top of the open card is inside the reach of the long fade. The small move of `lift` in a pull (`PileTrack.hint`) does not bring it back.
- **A card you swiped to goes home below the fade.** `PilePlan.follow` scrolls when the card would rest less than 60 pt from the top (`PileEdge.clear`; before, 24 pt above it). A card that you tapped goes back to where you tapped it.
- **The gradient has one size and is scaled** (`VeilGrows`). Only that modifier reads the scroll, and no layout runs in a scroll.

- **The bottom has the same fade, turned over** (`PileVeil` for both). The strip around the home bar stays plain page (`PileEdge.bar`, 60 percent of the bottom safe area, 20 pt on the iPhone 11 Pro), then 130 pt soft. Without that strip a longer fade alone changed little: text still ended at the screen edge.
- **The bottom fade counts what is left to scroll.** In the last 110 pt it gets short (`PileEdge.foot`), so the last card stands clear at the end. It gets short for an open card too.

- **Both fades leave completely for an open card** (`PileEdge.covers`, from 80 percent of the lift; added 2026-12-29). By then the other cards are gone, and the two neighbours ([0057](0057-pile-neighbours.md)) are at the side edges, so there is nothing left to hide. Before, the plain strip at the top stayed and cut the Generate glow ([0047](0047-generate-light.md)) off in a straight line 18 pt under the word. The bottom fade had an exception for the glow (`LampRoom`), which is gone too.

## Cost

The cards at the top and at the bottom are partly dim in a scroll. The graphics work on the phone is not measured. As before, it is one plain gradient at each end.

## Not used

- **Out of focus:** cards go soft before they go dark. Heavier in a scroll. The next step if an edge still shows.
- **Sinks back, Stacks up:** the card stops while the finger moves on.
- **Under the word:** there is always a faint card behind the word. Picked after all on 2026-12-30 ([0060](0060-cards-go-under-the-word.md)).
- **Word goes up:** the speaker and the pronunciation are gone in a scroll.
