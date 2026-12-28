# 0049. Word page: soft pictures instead of a live blur, and no page rebuild on a tap

- Status: Partly replaced by [0052](0052-pile-make-room.md) on the same day: the pile no longer goes dark behind the open card, so `PileVeil` is gone and `PileDusk` is used only with Reduce Motion. The pictures now make the other cards soft while they leave. The other decisions stay.
- Date: 2026-12-28
- Code: `SoftPile.swift` (`SoftBlend`, `SoftPile`, `SoftCard`, `SoftPicture`, `SoftShown`, `SoftSharp`, `PileShadow`, `PileDusk`), `PilePage.swift` (`PilePick`, `PagePull`, `CloseLabel`), `Info.plist`
- Tests: `SoftPileTests`

## Context

When a card opens from the pile ([0048](0048-word-page-pile.md)), the pile behind it goes soft (7 pt) and dark (45%). A live blur of the whole pile was drawn again on every frame and was about half of the graphics work. The user wanted the same look for less.

## Decisions

### The soft pictures

- **Each card has two soft pictures, 2.5 pt and 7 pt, and only their opacity moves.** The first covers the sharp card, then the second covers the first. With one picture the sharp letters stayed visible inside a glow halfway. (`SoftBlend`)
- **A picture is drawn at a fifth of the size.** A blurred card has no fine detail, so the difference does not show, and it has 1/25 of the pixels. (`SoftPicture.size`)
- **A picture is a live copy in a `drawingGroup`, not an image we store.** SwiftUI draws it again when the card's text changes, so it can never be out of date.
- **The sharp card leaves only after the first picture covers it completely.** Otherwise the card would turn see-through and the cards under it would show. (`SoftBlend.sharp`)
- **The shadow of the sharp card fades as the first picture comes in,** because the picture has its own shadow and two shadows would go darker for a moment. (`PileShadow`)
- **The dark is a page-coloured layer over the pile, not a fade of the pile.** On the plain page the result is the same, and a fade would need the pile flattened on every frame. (`PileDusk`)
- **The pictures are drawn one card at a time after the page has landed, and only while nothing moves.** Until all are there, the live blur stays in use, and the change-over waits until no card is open. (`SoftPile.draw`)
- **A hidden picture waits outside the screen instead of at opacity 0.** At 0 SwiftUI drops it and would draw it again on the first frame of the next open. A nearly invisible picture in place was tried and was not faster. (`SoftShown.parked`)
- **`SoftCard` gets the page as a value, not a closure.** With a closure all copies were built again on every open.
- **Reduce Motion keeps its plain fade** and draws no soft pictures.

### No page rebuild on a tap

- **The word page does not read whether a card is open.** It did in two places, the label of the X and the pull on the header, and that rebuilt the whole page on every open and close: about 35 ms in one frame, one or two late frames each time. Small modifiers ask now. (`PagePull`, `CloseLabel`)
- **The picked card is kept in `PilePick`, outside the page's state.** Only edit mode needs it, so it is copied into `currentID` when edit mode starts, and back when it ends.

### 120 Hz

- **`CADisableMinimumFrameDurationOnPhone` is on.** Without it, iPhones with a 120 Hz screen may limit motion on our own clock (`Glide`) to 60 Hz. Not tested, there was no such phone.

## Measured

The opening of 0048, before Make room (0052). iPhone 11 Pro, optimized build, six full cards, 11 to 14 opens and closes per run. "Before" has the live blur and the page rebuild.

| | Before | Now |
| --- | --- | --- |
| Graphics work per frame, average | 6.1 ms | 3.1 ms |
| Graphics work per frame, slowest | 14.2 ms | 7.3 ms |
| Late frames in the trace | 5 | 0 |
| App work in the first frame of a tap | about 35 ms | about 19 ms |
| Late frames in the frame log, 16 opens and closes | 25 | 0 to 4 |

Screenshots with the motion stopped at 25% and 45% differ by less than 1 of 255 grey levels on average.

The pictures cost about 2 ms more app work in the first frame than the live blur.

## Debug tools

- **`-pileRealBlur` brings the live blur back** for a comparison in the same build.
- **`-demo detail -demoPile` opens and closes the cards eight times,** and `-demoPileAt <0...1>` stops an open halfway for a screenshot. Use them with `-uiTestStore -seedStress -shortStress -demoWord loamy`: the long word's title scrolls by itself and adds frames.
