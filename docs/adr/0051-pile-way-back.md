# 0051. Word page: an open card goes back under its neighbours, with their shadows on it

- Status: Partly replaced by [0052](0052-pile-make-room.md) on the same day: the layer change, the holes and the shadow pictures (the first four decisions) are gone. The other decisions stay.
- Date: 2026-12-28
- Code: `PileTrack.swift` (`over`, `cover`, `PilePlan.rest`), `WordPile.swift` (`PileLid`, `PileShade`, `PileShadeRoom`, `PileRest`), `SoftPile.swift` (`SoftShape`, `SoftParked`)
- Tests: `WordPileTests` (`aPulledCardMovesExactlyAsFarAsTheFinger` and the three after it)

## Context

The user likes the motion of [0048](0048-word-page-pile.md), but "there is an issue with the drop shadow and the card not entering into the deck properly". The open card is drawn above the whole pile. The cards that lie on it came through only at the end, when it was almost home, and their shadows appeared all at once when the card was swapped for its copy in the pile, about half a second after the release.

## Decisions

- **Who lies on top has its own spring, `over`, apart from the travel, `lift`.** The card goes under its neighbours in the first moment of the way back (response 0.2 s) and comes over them in the first moment of the way up (0.1 s), while it moves fast. The travel itself did not change.
- **The neighbours cast their shadow on the card all the way.** Each shadow is a small picture drawn once, like the soft pictures of [0049](0049-soft-pictures.md), and only its opacity moves. No live shadow and no live blur came back.
- **No shadow lies under a neighbour.** Without the cut, four shadows added up there and the lower half went dark for about three frames. (`PileShadeRoom`)
- **The holes for the neighbours are as soft as the neighbours.** They use the same mix as `SoftBlend`, so no hard edge shows around a soft card.
- **A card rests on whole points from the left, and `lift` ends at 0.0001.** The edge was half way between two pixels, so the card jumped one pixel when it landed.
- **A pulled card moves exactly as far as the finger.** It still shrinks a little and leans towards its place, but that hint no longer moves it up or down: before, a pull of 110 pt moved it 98 to 122 pt, depending on where the card lies. (`PilePose.tug`)
- **A pull or a tap in the middle of the motion starts from where the card is.** A pull while the card still opened set it to almost open (65 pt in one frame, 0.17 s after the tap), and a tap on a card on its way back after a pull dropped the rest of the pull (33 pt). Now both springs go on from the current value. (`PileTrack.dragBack`, `PileTrack.open`)
- **A pull that the system stops leaves the card open,** also past the line. Only a finger that lifts can put the card back. (`PileTrack.stay`)
- **Nothing hidden follows the scroll.** The holes and shadows scroll as one group each (`PileScroll`), and a front card reads the scroll only when it is the open one. In the closed pile this was 32 of 34 view updates per frame, now 3 of 4.
- **`CardPage` puts `PileFoot` on the examples itself.** `WordPile.layer` wrapped them in a new `AnyView` each time, so every open and close built all definition cards again.
- **Reduce Motion is unchanged:** no shadows and no holes, only the fade.

## Measured

Pictures of the real page on the Mac: at the swap 2577 square points changed by more than 3 grey levels before, 28 now. The graphics work on the phone is not measured.

View updates, counted on the Mac with six cards: 34 per frame while the closed pile scrolls before, 4 now; 3 rebuilt cards per open or close before, 0 now.

## Rejected

- **One stack:** the pile opens around the card, up for the next card. "I am not buying one stack. It does not look any good." (`docs/explorations/pile-one-stack.html`)
