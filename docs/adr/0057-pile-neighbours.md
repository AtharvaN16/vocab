# 0057. Word page: the next and the previous card wait at the edges

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-29
- Code: `PileTrack.swift` (`PilePlan.step`, `between`, `behind`, `beside`, `PilePose.front`, `isNear`, `early`, `foot`, `room`, `kept`, `PileMove.aside`, `PileTrack.carryOn`), `WordPile.swift` (`layer`, `PileFront`, `PileFoot`, `NeighbourRoom`)
- Tests: `WordPileTests` (`theNextAndThePreviousCardWaitAtTheEdges` and the tests with "neighbours", "waiting card" and "swipe" in their name)

## Context

With "Make room" ([0052](0052-pile-make-room.md)) an open card stood alone on the page. A swipe to the side still went to the next card, but nothing on the page said so. On 2026-12-29 the user asked for the next and the previous card at the two edges, with a thin part showing, and for a swipe that pulls that same card in.

## Decisions

- **5 pt of each neighbour show, 19 pt from the open card** (`between`; 12 and 12 until 2026-12-30). The user found 12 pt too visible: the edge only has to say that a swipe goes on. On the phone, 5 pt was enough for that. The open card keeps its 24 pt margins and its size, so nothing in it wraps anew. The first and the last card have one neighbour.
- **A neighbour is 4 percent smaller** (`behind`), and `step` counts with that. The gap is 19 pt at every point of a swipe.
- **The card at the edge is the card that comes in.** It follows the finger 1:1, at full strength. Before, the next card came from nothing, with fade and blur. That fade is gone from the swipe.
- **Past the first and the last card the finger gets 16 percent of its way** (`CardTrack.stretch`), as before.
- **A tap on a waiting card goes to it** (`beside`): the 24 pt beside the open card, over its height. Where no card waits, a tap closes, as before.

### Movement

- **The two neighbours go to the edges, all other cards still go up and down.** For the neighbours the big front layer is on from the first moment, and the small copy is hidden (`kept`), so no card is in two places.
- **One spring, `lift`, moves all three. No delay between them.** They are one gesture, and a delay would make the open card wait for its frame.
- **Sideways first, height last.** Across, a neighbour runs ahead of the lift (`early`), and in height it runs behind (`p * p`). With the same pace in both, the next card slid over the text of a card on its way back: up to 30 percent of it for 7 frames, now 14 percent for 3 frames.
- **A pull down moves only the open card.** The neighbours come loose with `lift` when the card goes back.
- **The example of a neighbour fades in without blur** between 70 and 96 percent of the lift. A blur on three cards at once buys nothing at the edge.
- **Reduce Motion:** nothing travels when a card opens, the neighbours fade in at the edges. A swipe now moves the row with the finger, because the finger moves it. Before, it was a crossfade in place.

### Where the neighbours step back

- **While the Generate light is on, they fade out** (`room`, `NeighbourRoom`). The light lies behind the open card, and the two strips cut into it at the edges. A card that a finger pulls in comes back into view on the way.
- **While you add your own words, they are gone.** Everything else on the page is in the fog then.

## Measured

Pictures of the real page on the Mac, six cards. When the open card is swapped for its small copy in the last frame, 38 to 77 square points change on four cards; on Synonyms 1523, a shift of half a point in the text of the next card. View updates per frame: 46 while a card opens or closes, 6 in a sideways swipe, as before. Touch and the graphics work on the phone are not measured.

## Not used

- **Dots, arrows or a counter for the cards:** they would say that there is more, but not where, and they add a part to the page.
- **The strips behind the glow:** they would have to change layer in the middle of a swipe.
