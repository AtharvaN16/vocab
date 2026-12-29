# 0052. Word page: the other cards make room for the open card

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-28
- Code: `PileTrack.swift` (`PileMove`, `PileTrack.move`, `left`, `settle`, `carryOn`), `WordPile.swift` (`WordPile.pile`, `PileStays`, `PileAside`), `SoftPile.swift` (`SoftPile.blur`, `blend`, `PileDusk`)
- Tests: `WordPileTests` (`theOtherCardsMakeRoomUpAndDownAndLeave` and the three after it), `SoftPileTests`

## Context

The mock-up of the pile (`docs/explorations/word-deck.html`) had three openings: Lift, Make room and Focus. [0048](0048-word-page-pile.md) was built with Lift: the pile stays behind the open card, soft and dark. On 2026-12-28 the user asked for the other two again and said "use make room".

## Decisions

- **The other cards leave the page.** (Since 2026-12-29 all but the next and the previous one, which wait at the edges: [0057](0057-pile-neighbours.md).) Those before the open card go up, those after it go down, 460 pt each. They lean 0.6 times more, go soft and fade between 20 and 80 percent of the way. The numbers are those of the mock-up. The place, the size and the springs of the open card did not change.
- **Nothing is dark behind the open card.** The cards are gone, so the page itself is the background.
- **One stack in one order, `zIndex`.** The open card lies half a step above its own small copy. A card that lay on it stays on it and slides off, and slides back on the way home, with its own shadow. This replaces the layer change, the holes and the shadow pictures of [0051](0051-pile-way-back.md) (`over`, `cover`, `PileLid`, `PileShade`, `PileShadeRoom`, `SoftShape`).
- **The page scroll does not move the open card** (`PileStays`), although it is in the same stack as the cards that scroll.
- **The pile jumps to the place of the next card while nobody can see it.** After a swipe to the side the scroll jumps when `lift` is above 0.82, where the other cards are gone. Below that it springs.
- **A tap on another card while one goes back starts from where every card is.** Each card keeps the rest of its move (`left`), and that rest fades out with its own spring, `settle`. Without it all cards jumped, because "before" and "after" are counted from another card.
- **The cards grow soft as fast as in the mock-up,** 10 pt over the whole way, but they stop at 7 pt. That is the softest picture of `SoftBlend`, and at that point a card is 83 percent faded.
- **The small copy of the open card is hidden from the first moment of the lift** (`PilePose.kept`), also in a sideways swipe. Since 0057 this holds for its two neighbours too. In Lift it came back while the card moved away, and the fog hid that. Here it was a second card on an empty page.
- **Reduce Motion is unchanged:** nothing travels, the pile fades out under `PileDusk` and the open card fades in above all cards.

## Measured

Pictures of the real page on the Mac, six cards. In the last frame, when the open card is swapped for its small copy, 18 to 59 square points change by more than 3 grey levels (four cards measured). View updates per frame: 1.7 while the closed pile scrolls (4 with 0051), 48 while a card opens or closes, 6 in a sideways swipe. The phone is not measured.

## Not used

- **Lift:** the pile stays behind the card, soft and dark. Built in 0048 and replaced here.
- **Focus:** the third opening of the mock-up. Not picked.
