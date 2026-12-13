# 0028. Pinch to Collections (Stack)

- Status: Accepted
- Date: 2026-12-13
- Code: `CollectionStack.swift` (`StackZoom`, `StackPage`, `StackFade`), `DeckView.stackLayer`, `SwipeCard.suspended`

## Context

Collections sat behind Menu → Collections. The user wanted pinch as a shortcut, explored three directions in `docs/explorations/pinch-collections-picker.html` (Stack, Sheet, Grid) and picked Stack (2026-12-13). Two rounds on the phone the same day settled the motion: the card still shrinks into its row as in the prototype, but no title travels and only content blurs.

## Decisions

- **Pinch in on the deck to see your collections; tap a card to open its deck.** Pinch works one way only: the Collections page has no pinch-out (user, 2026-12-13: "pinch should not work in reverse, only tap"), and tapping plays the same zoom backwards. Menu → Collections stays as it was: pinch is a shortcut, never the only way in.
- **Each row is a card with the collection's mark, its name and a faint word count** (user picked "Lighter" in `docs/explorations/collection-rows-picker.html`, 2026-12-13): `CollectionMark` (or the All words / Favorites `SectionMotif`, held still) at 24 pt on the left, the name left-aligned at 17 pt semibold so it sits below the 20 pt bold header, and the count at 17 pt `ink4` on the right. Rows are 100 pt tall with 10 pt gaps, in the order of the Collections sheet: All words, Favorites, then the user's order. Empty collections are dimmed to 0.4 and can't be opened, as in the sheet. A centred 22 pt bold name alone was the first build.
- **The card shrinks into its row; the rows ride its edges.** The deck card becomes a stand-in (`StackPageBody.morph`, same `Theme.cardShape`) that moves and shrinks from the deck card's rest frame to its row's frame, and the rows above and below stay attached to its top and bottom edges, so they close in as it shrinks.
- **Only content blurs; nothing else moves.** The deck word blurs out (`Backdrop.blur`, 0–0.4). All the row contents (mark, name, count) fade and blur in together (0.05–0.55). The pinched card carries its own row content at its vertical centre, so the name rides the shrinking card and lands in the row; pinning it in place while the card slid under it looked detached (user, 2026-12-13: "why does it need to stay in place, it looks bad"). The row cards themselves only fade, in the same window, and never blur (user: "the stack cards should not blur, just the content in the cards"). The deck chrome blurs out over 0–0.35, and the page's bar blurs in over 0.55–1. Rejected the same day: the deck title sliding into the row, and a version with no movement where the whole deck and whole page just blurred across ("the motion is not right, you changed it a lot")
- **The pinch is a UIKit `UIPinchGestureRecognizer` (`StackPinch`) that recognises alongside everything.** SwiftUI's `MagnifyGesture` as a simultaneous gesture on the deck never fired on the phone, most likely because the card's own drag gesture took the touches.
- **The gesture tracks the fingers, then hands off to a spring.** Progress is `log(scale) / log(0.5)` from where the pinch started (halving the finger spread is the whole zoom), rubber-banded past either end. Release commits past 0.3 of the way or on a 1.6/s flick in that direction, and a 1/s flick back cancels. The settle is a 0.34 s critically damped spring seeded with the release velocity. One medium haptic fires when the pinch crosses the commit point; release is silent (same pattern as ADR 0005).
- **A new pinch catches the zoom mid-flight.** `StackPageBody` writes its animated progress into `StackZoom.probe` every frame, and `StackZoom.begin()` starts from that value instead of the model's target.
- **The card stays out of the pinch's way.** When a second finger starts a pinch, `SwipeCard.suspended` drops the swipe in progress and ignores the rest of that drag until every finger lifts, and the deck springs any offset back to zero.
- **Progress drives views through `Animatable` hosts.** `StackFadeHost` and `StackDeckGate` read `StackZoom` inside their own bodies, so a pinch frame re-renders those modifiers and the page, not all of `DeckView`. Row frames go into a reference box (`StackSlots`), not `@State`, so scrolling and offsets don't trigger renders.
- **Reduce Motion turns it into a plain crossfade** between the deck and the page, with no shrinking card and no blur.
- **The page's ··· opens the menu, and the pencil opens the menu straight on Edit collections** (`MenuView.startOnEditCollections`). Picking a collection from that menu while the page is showing opens it.
- **VoiceOver reaches the page through a "Collections" action on the deck card.**

## Consequences

The page lives inside `DeckView` as an overlay, so sheets, toasts and the island search still draw above it. `StackMetrics.listTop` copies the deck's top inset (`8 + headerHeight + 18`) so the first card starts where the deck card does; change both together.
