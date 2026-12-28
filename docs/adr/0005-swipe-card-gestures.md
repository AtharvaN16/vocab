# 0005. Swipe card gestures

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/SwipeCard.swift`, `app/Vocab/CardPile.swift`

## Context

The deck and study cards are driven by `SwipeCard`: four directions, a hold, and parking for Ask AI. Thresholds, haptics and the hand-off between drag and release are what make it feel native.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

- **SwipeCard tracks the finger 1:1, then hands off to a velocity-seeded spring.** Follows Emil Kowalski's gesture rules. A swipe commits on distance or a fast flick. `handOff` directions leave the throw to the parent. `park` directions slide the card that far and leave it (to open something underneath); the parent springs `offset` back when done. Other allowed directions call `onSwipe` and spring home; disallowed directions rubber-band. (`SwipeCard`)
- **SwipeCard drives a `CardDrag` box, read only by its placement modifier (2026-12-22).** The card writes `drag.offset` on every move and only `DragPlacement` (offset, probe, tilt) reads it, so the card's content is not rebuilt each frame. The box drops writes of an unchanged offset and keeps `moving` and `raised`, which flip only at the start and end of a drag. `suspended` is a closure, read in SwipeCard's own body and gesture, so the parent does not have to re-render when a pinch starts. Writes of an unchanged `dragging` or `pressed` are skipped. (`CardDrag`, `DragPlacement`, `SwipeCard.suspended`)
- **Deck swipes hand off instead of flying off.** For `handOff` directions SwipeCard passes the release velocity to `onHandOff`, so the parent animates the exit and the next card is interactive immediately rather than after the throw finishes. (`SwipeCard.handOff`, `SwipeCard.onHandOff`)
- **Armed swipes tap once mid-drag, and the release stays silent.** For `armHaptic` directions the haptic fires when the pull crosses the commit threshold (letting go now will go through); a committed release then does not tap again, so the user feels exactly one confirmation. (`SwipeCard.armHaptic`, `SwipeCard.setArmed(_:)`)
- **A sideways release is judged by where the card is heading (2026-12-23).** It turns when travel plus 0.099 × speed (the distance a scroll view would still glide at the fast deceleration rate) passes 35% of the card width, so a flick back past the line cancels; before, only distance counted there and the flick back was ignored. A forward flick over 700 pt/s still turns however short it is, and a release within 8 pt of the start never turns, so a fast swing back to the start cannot open the card on the other side. (`SwipeTurn.commits`, `SwipeCard.endTurn`)
- **Sideways swipes tap once, at the line, and the tap is light.** Crossing the line taps mid-drag and the release then stays silent; a flick that never crossed it taps on release. Light, not the medium of the pull haptics, because this happens on every card. (`SwipeCard.turnDrag`)
- **A sideways drag starts from zero.** The 8 pt slop is taken off, so the card does not jump 8 pt when the axis locks. (`SwipeCard.slop`)
- **A touch catches a card on its way back.** If it is still more than 8 pt out, touching it stops it at once; letting go without a drag sends it home and does not count as a tap or a hold. A caught card moves only sideways: a pull up or down used to drop its sideways offset in one frame. The base is stored in finger distance (`unbanded`), so a card caught in the resistance zone does not jump either. (`SwipeCard.catchReturning`, `SwipeCard.unbanded`)
- **A drag the system takes away sends the card home, in every direction (2026-12-27).** The gesture then ends without `onEnded`, which would leave the card where it was; before, only a sideways card went home. A parked card goes back to its park. If the card was lifted, nothing is added to a collection, even with a row lit: a lost touch is not a release. (`SwipeCard.loseTouch`, `DeckView.liftChanged`)
- **`onArmChange(false)` fires after `onSwipe`.** The disarm on touch end is deferred so a committed swipe handler can still read the armed state; reordering it breaks callers that branch on armed. (`SwipeCard.onArmChange`)
- **Tap and long-press live inside the drag gesture.** A touch that never moves past the 8 pt slop counts as a tap, and one held still for `holdDuration` (0.45 s) fires `onLongPress`; moving past the slop cancels the hold. Separate SwiftUI tap/long-press gestures alongside the `DragGesture` fight each other, so they are not used. (`SwipeCard.onTap`, `SwipeCard.onLongPress`)
- **Long press is part of the drag gesture, cancelled by movement past the slop.** Keeps hold and drag from competing as separate SwiftUI gestures. (`SwipeCard.onLongPress`, `SwipeCard.cancelHold()`)
- **Axis locks horizontal unless the drag is clearly vertical (|dy| > 1.5 |dx|, steeper than about 56 deg).** A fast thumb flick often starts on a slight downward arc; an even 45 deg split locked those flicks vertical. (`SwipeCard.drag`)
- **Arming has 15 pt of hysteresis.** It arms past the commit threshold and disarms only 15 pt short of it, so a shaking thumb on the line produces one haptic tap, not repeated ones. (`SwipeCard.drag`, `SwipeCard.setArmed(_:)`)
- **Unparking needs min(110 pt, half the park distance) or a 700 pt/s downward flick.** A short park such as the delete lift would otherwise need a pull longer than itself to come home. (`SwipeCard.drag`)
- **Parking swipes (Ask AI) are guarded harder than other swipes.** They commit at 170 pt travel or a 1200 pt/s flick, versus 110 pt / 700 pt/s for other vertical swipes, so Ask is not opened by accident. (`SwipeCard.parkThreshold`, `SwipeCard.parkFlick`)
- **Under pull resistance, hand off the card's speed, not the finger's.** The resisted card moves slower than the finger, so the release spring is seeded with velocity scaled by `resistedSlope`; using raw finger velocity makes the card jump on release. (`SwipeCard.resistedSlope(_:stop:)`)
- **A vertical swipe must still be mostly vertical when it ends.** A flick that curved sideways must not open the up/down action, so commit also requires |dy| > |dx| at release. (`SwipeCard.drag`)
- **Armed means ready, but a flick back cancels.** An armed pull commits on release, also inside the hysteresis band, because the haptic promised it would. A flick back the other way faster than 700 pt/s cancels it at any distance (2026-12-27; before, only inside the band, so a flick back from a long pull still opened the sheet), the same as a sideways swipe. A finger that has rested 0.1 s has no speed, because the gesture keeps reporting its last one. (`SwipePull.commits`, `SwipePullTests`)
- **Parking calls `onSwipe` before animating.** Whatever opens underneath (Ask) starts in the same frame and rises with the card; calling it on completion makes the panel lag the card. (`SwipeCard.drag`)
- **Spring initial velocity is converted to SwiftUI's relative units.** `interpolatingSpring(initialVelocity:)` takes velocity relative to the distance still to travel, so pt/s is divided by the remaining distance (0 when under 1 pt). (`SwipeCard.relative(_:from:to:)`)
- **Parking pull is heavy: friction 0.5, easing toward the stop without passing it.** Parking opens Ask, and a light pull made accidental swipe-ups easy. (`SwipeCard.parkFriction`, `SwipeCard.resisted(_:stop:)`)
- **Parking commits at 170 pt or 1200 pt/s; other swipes at 110 pt or 700 pt/s.** (`SwipeCard.parkThreshold`, `SwipeCard.parkFlick`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
