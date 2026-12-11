# 0002. Bottom sheet, header, edge fade and confirmation card

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/BottomSheet.swift`, `app/Vocab/CollectionEditor.swift`

## Context

Every secondary surface in the app is a custom floating bottom sheet (`BottomSheet.swift`) instead of the system sheet, so it can park above Ask AI, share the fog backdrop and keep its corners concentric with the display. Its geometry and drag hand-off were tuned on device.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Bottom sheet

- **Scrolling sheet content turns off the content pan.** A parkable sheet can be dragged from anywhere on it; content that scrolls (a long list, e.g. Search history) sets `SheetPanDisabledKey` so the list scroll and the sheet drag never move together. The grabber strip keeps its own drag, so the sheet can still be dismissed. (`SheetPanDisabledKey`)
- **Item sheets keep the last item through the exit.** `ItemBottomSheet` copies the bound item into `shown` and keeps it after the caller sets the binding to nil, replacing it only on the next open. Rendering straight from the binding would empty the sheet while it is still sliding out. (`ItemBottomSheet.shown`)
- **A parking or parked sheet ignores the keyboard.** `keyboardFree` switches the sheet to `.ignoresSafeArea(.keyboard)` and drops the keyboard cap on its height; otherwise focusing a field in the Ask panel under a parked sheet lifts the sheet off the top of the screen. (`BottomSheet.keyboardFree`)
- **A close freezes its distance and keyboard height.** `dismiss()` records `closing = (travel, keyboard)` before resigning first responder. The sheet keeps that height (`contentMaxHeight`) and the page push keeps that distance (`progress`) until the close ends; otherwise the keyboard leaving mid-close re-measured the sheet and the page jumped from pushed back to nearly full size. (`BottomSheet.closing`, `BottomSheet.dismiss()`)
- **A parked sheet peeks 44pt under the status bar, the deck card's peek.** Keep `BottomSheet.peek` equal to the deck card's parked peek so the two parked states look the same. (`BottomSheet.peek`)
- **Sheets float 8pt in with 32pt corners, concentric with the display.** The 8pt inset from the sides and bottom and the 32pt continuous radius together keep the sheet's corners concentric with the iPhone display corners. Changing one means changing the other; the confirmation card and the sheet header paddings use the same pair. (`BottomSheet.inset`, `BottomSheet.radius`)
- **The page push uses the close's own distance while closing.** `progress` divides by `closing?.travel ?? travel`: when the keyboard leaves during a close the sheet is re-measured, and dividing by the new travel made the page jump from pushed back to nearly full size. (`BottomSheet.progress`)
- **The presenting page keeps its own safe area.** Stripping the safe area and padding it back with `.safeAreaPadding` was rejected: it turned the keyboard into padding the deck could not ignore, so the deck card squashed whenever a field focused. The fog (`Fogged`) reaches the whole screen on its own instead, under the status bar too. (`BottomSheet.body`)
- **Insets and screen size come from the key window, not SwiftUI geometry.** Inside a sheet, SwiftUI geometry includes the keyboard and the padding an outer bottom sheet has already added, so nested sheets compounded the keyboard (188 -> 377 -> 565pt) and pushed the page off screen. `BottomSheet.window` reads the key window's safe area (which never includes the keyboard) and bounds; the geometry change is only a trigger to re-read them. (`BottomSheet.window`, `BottomSheet.body`)
- **A parked sheet turns the page plain behind its panel, as the deck does behind Ask.** The page colour fades in with park progress so the Ask panel sits on a plain page, matching the deck's Ask. (`BottomSheet.sheetLayer`)
- **The Ask panel fades in slightly behind the parking sheet.** Its opacity is `(parkProgress - 0.1) / 0.6`, clamped, so it starts after the sheet has begun to move and reads as revealed rather than pasted on. (`BottomSheet.panelLayer(_:)`)
- **The content pan is a UIKit pan recognizer.** `SheetPan` wraps a `UIPanGestureRecognizer` that recognizes simultaneously with the content's own gestures. A SwiftUI `DragGesture` on the sheet was rejected: it lost every touch to the scroll views and text fields inside. (`SheetPan`, `BottomSheet.sheetBody`)
- **The sheet background runs on behind the keyboard and carries a shadow.** The background ignores the keyboard safe area so the sheet never floats above the keyboard with a gap. The shadow (black 18%, radius 24, y 8) keeps the sheet's edge visible against the fog, which brings the page close to the sheet's own white in light mode; the confirmation card uses the same shadow. (`BottomSheet.sheetBody`)
- **Sheets riding the keyboard are capped to the room above it.** Tall (66%) and medium (50%) are fixed shares of the screen and small hugs its content up to 50%; while the keyboard is up (and the sheet is not parked), each is also capped to `screen - keyboard - top inset - 2 x inset` so it stops short of the status bar instead of sliding under it. (`BottomSheet.contentMaxHeight`)
- **Parking commits like a deck card's swipe up.** Swiping a parkable sheet up parks it past 110pt or on a flick faster than 600pt/s, the same commit distance and flick speed as `SwipeCard`'s swipe up. Change them together. (`BottomSheet.release(_:_:)`)
- **Unparking uses the deck's release rule.** A parked sheet comes back on a downward flick (> 700pt/s) or when pulled past 110pt unless the finger was heading back up (> 300pt/s up) on release, identical to the deck's parked-card rule in `DeckView`. The return spring inherits the finger's speed. (`BottomSheet.releasePark(_:_:)`)
- **Leaving the keyboard is compensated in the same frame.** When parking starts while the sheet rides the keyboard, `keyboardFree = true` drops its layout by the keyboard height, and `y -= keyboard` in the same non-animated transaction lifts it back, so nothing moves on screen before the park spring runs. (`BottomSheet.park()`)
- **Capture the close geometry before dismissing the keyboard.** `dismiss()` records `closing` before sending `resignFirstResponder`, so the sheet keeps the size it had with the keyboard up until the close ends. (`BottomSheet.dismiss()`)
- **Unmount on `.removed`, not `.logicallyComplete`.** The close animation's completion uses `completionCriteria: .removed`. With `.logicallyComplete` the completion fires while a flick's spring is still settling, and unmounting there snapped the last of the fog off. (`BottomSheet.dismiss()`)
- **Fall back to the first window when none is key.** At launch no window is key yet, so `BottomSheet.window` uses the first connected window; returning zero insets there would lay the first sheet out wrongly. (`BottomSheet.window`)
- **The sheet pan reads translation in window space.** `SheetPan` reads `translation(in: nil)` and `velocity(in: nil)` because the sheet itself moves under the finger; measuring in the sheet's own coordinates would feed its movement back into the drag. (`SheetPan`)
- **The sheet pan stands down while text is being selected.** It recognizes simultaneously with every other gesture except an active `UILongPressGestureRecognizer` (began or changed), since a long press in a text field is selecting text, not moving the sheet. (`SheetPan.Coordinator`)

### Sheet header

- **Sheets apply changes immediately; a text "Done" button is the exception.** `SheetTrailingButton` exists only for sheets that need an explicit commit. The default is no commit step: edits take effect as they are made, and the sheet closes with the leading X. (`SheetTrailingButton`)
- **Header controls sit concentric with the sheet corners.** The sheet has 32pt corners, so each 32pt control circle is centred 32pt in from the side and the top, 16pt from both edges. Horizontal padding 10 + the 6pt of extra touch area (44pt hit frame around a 32pt circle) = 16 from the side; the 24pt grabber strip minus 14 + 6 = 16 from the top. Changing the radius, the grabber strip or the circle size means recomputing these paddings. (`SheetHeader.body`, `View.sheetCircle()`)

### Sheet edge fade

- **Content scrolls under the header into an 82% eased veil, as in the reader app.** A sheet-coloured veil sits under the header so scrolled content stays faintly visible rather than hard-clipped, matching the t2s_reader sheets. The veil fades in over the first 24pt of scroll; at the bottom, content fades out into the controls only while there is more below. (`View.sheetEdgeFade(header:)`, `SheetEdgeFade`)
- **The veil peaks at 0.82, never solid.** Under a header the veil is almost opaque but not fully, so content scrolling beneath stays faintly visible. Without a header the peak is 1. (`SheetEdgeFade.veil`)
- **Rows thin out before the top edge.** With a header, the mask adds a 20pt clear-to-black fade (`edgeSoftening`) at the top of the scroll view so rows fade to nothing instead of being cut off in a hard line under the veil. Since 2026-12-11 it, and the 24pt bottom fade, use the same eased curve as the veil (`EasedFade`, smoothstep raised to 1.6, 17 stops) instead of a straight ramp, so no edge in the app fades linearly. (`SheetEdgeFade.body`, `EasedFade`)
- **The veil is one continuous eased ramp with no plateau.** The gradient is strongest at the top edge and eases (smoothstep raised to 1.6, 17 stops) to clear 48pt past the header, as in the reader app's `EdgeFade` with no solid band. A solid band then a ramp was rejected: the plateau ends in a visible line. Linear masks also read harsh. (`SheetEdgeFade.veil`)
- **The editor's header rides on its list.** The header is passed into the list's `sheetEdgeFade` rather than stacked above it, so rows scroll up under its veil. (`CollectionEditor.body`)

### Confirmation card

- **The confirmation keeps its content through the exit.** `SheetConfirm` holds a `ConfirmContent` copy (`hosted`) and only marks it `shown = false` when the caller clears `isPresented`, so the card still has its title and buttons while it slides out. (`SheetConfirm.hosted`)
- **The confirmation card is shaped and moved like a sheet.** It sits 8pt in from the display edges with 32pt continuous corners, so its corners stay concentric with the screen's, the same inset and radius as a bottom sheet. It rises and leaves by its own height on the drawer curves (`drawerOpen` / `drawerClose`), and reports covering the page inside the same animation so the fog moves on the same curve. Tapping around it cancels. (`ConfirmOverlay`)
- **Buttons are pills.** Cancel and Delete in the confirmation use `Capsule()`, as every button in the app does; do not switch them to rounded rectangles to match the card. (`ConfirmOverlay.buttonShape`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
