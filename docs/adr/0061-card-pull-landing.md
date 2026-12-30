# 0061. Pull to save: the row takes the card

- Status: Accepted from `docs/explorations/card-drop-land-6.html`. The ending was changed twice after tries on the phone; the present ending is not judged yet
- Date: 2026-12-30
- Code: `LiftAim.swift` (`Flick`, `ListRoll`, `LiftTracker.aim`, `comeBack`, `showPile`, `RowTaken`, `RollingRows`), `CardSlide.swift` (constants, `CollectDrop.target`, `LiftTracker`, `LiftHidden`, `PileAway`), `Toast.swift` (`Toast.Form`, `Toast.pill`, `ToastPill`, `ToastDrop`), `BottomSheet.swift` (`SheetFollow.fit`, `height`, `below`, `fogNow`), `DeckView.swift` (`liftChanged`, `settleLift`, `takeLift`, `returnLift`, `dissolveLift`)
- Tests: `LiftAimTests`, `ToastTests`

## Context

A card pulled down onto a collection faded away, the sheet closed and a white toast said "Added to Nature". The save was told three times and the row itself did nothing. With more than four collections the last rows could not be reached. A quick throw back up still saved the word, because the speed was ignored when a row was lit.

## Decisions

- **While the finger is down, the card stays exactly under it.** A card that jumped into the row (a magnet) was tried in rounds 3 to 5 and removed: the user found it disorienting. No docked card.
- **The row answers, and nothing else does.** The row stays lit, gets its tick and gives to 0.95, then springs back. The haptic comes in the same frame. The row keeps its height: a row that grew to make room was compared with one that stays, and the user picked Stays.
- **One value holds the size of a row,** lit or taken (`CollectDrop.scale`). With the lit size in the button style and the taken size beside it, the row jumped from 0.97 to 0.95 in one frame at the drop.
- **The sign of a save is a small toast at the top,** "Added to Books" or "Already in Books": a white rounded box with a check, on one line (`Toast.pill`). It is the shape the app had before the white square, and only the card pull uses it; every other toast is still the square of [ADR 0012](0012-pills-buttons-icons.md). The square stands in the middle of the screen, on the card that has just come back. Before it, a bookmark with a check was tried, 40 pt in the space between the title and the card. The user did not see it.
- **No fog while a card is pulled, and none when the sheet closes after a drop** (`SheetFollow.fogNow`). The fog was there to hide the deck card that came home while its copy was still in the hand. With one card and an empty page there is nothing to hide: the title, the keys, the card and the pile have all faded before the panel is up. On the empty page the fog only showed at the end, as a slow clearing after the sheet had gone, and the user found the exit slow because of it. The fog still comes when the pull lesson opens the whole sheet over the page.
- **The end is one overlap, not a queue.** 0 s: haptic, tick, the held card fades in 0.12 s. 0.10 s: the row springs back. 0.15 s, when the held card is gone: the sheet, the title and the keys move on the drawer curve (0.4 s), the deck card comes back in 0.24 s and the toast drops in from above. In the first version the sheet waited until 0.30 s, and that felt slow.
- **The pile comes back a little after its card** (`LiftTracker.pileAway`, `showPile`): 0.08 s after a save, 0.15 s after a throw back. At the same moment, the plates show through the card while it is half faded. After a throw back they would stand alone on the page while the card is still small. The plates only fade, without the blur and the scale of the card, because only their lower edges show.
- **The ending is written in one transaction, and each view brings its own animation** (`LiftTracker.comeBack`, `LiftHidden`, `PileAway`). With one `withAnimation` for the sheet, one for the card and one for the plates, SwiftUI sometimes updated the views in the middle of a write: the view read the old value and was not updated again. The deck card or its plates then stayed hidden until the next pull, although the value was right. Seen on Mac Catalyst with the real deck: the card was missing after 2 of 5 saves. With one transaction, 28 of 28 endings were complete. A small program with the same writes did not show the fault, so the exact rule in SwiftUI is not known. Not checked on the phone.
- **The panel is as tall as its list, up to five and a half rows.** The half row shows that there is more. It never goes below 44 percent or above 60 percent of the screen (`SheetFollow.height`).
- **Once the panel is up, it stands still** until the finger is 32 pt above it. Before, each move of the finger also moved the rows, so the target moved away from the thumb.
- **At the lower edge the list scrolls under the card,** 330 pt a second, faster nearer the edge. It scrolls back near its top. The rows are moved by an offset and not by the scroll view, which has no touch of its own during the pull.
- **No haptics while the list scrolls.** The tick for a row comes 0.12 s after the list has stopped (`CardSlide.rollRest`).
- **A lit row holds 8 pt past its border,** so a trembling thumb does not switch rows.
- **A quick throw up goes home and saves nothing.** More than 500 pt a second, measured from the last move only. A finger that rested for 50 ms has no speed.
- **The row springs back with a bounce of 0.35.** That is more than the 0.3 used elsewhere, because the move is only 5 percent and a smaller bounce does not show.

## Consequences

- The card can cover the name of the row it is over. The toast says which collection it was.
- A long collection name ends in "…" in the toast, because the toast stays between the two round keys. On a 375 pt phone about nine letters of the name fit after "Added to".
- The app has two toast shapes until the user decides on one.
- The pull is the one place where something covers the page without fog ([ADR 0003](0003-fog-backdrop.md)).
- Under Reduce Motion the row does not move and the list does not grow with the finger. The toast only fades. The tick, the haptic and the fades stay.
- The display link runs only while a card is held.
