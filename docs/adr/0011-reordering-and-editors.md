# 0011. Reordering, menu and editors

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/AddToCollectionView.swift`, `app/Vocab/CollectionEditor.swift`, `app/Vocab/HoldToDrag.swift`, `app/Vocab/MenuView.swift`, `app/Vocab/ReorderList.swift`, `app/Vocab/WordsEditor.swift`

## Context

Collections and words are reordered and edited in sheets reached from the menu. SwiftUI's built-in hold-then-drag and `onMove` behaviour did not meet the feel the app needs, so reordering is custom.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

### Reorder list

- **Only the lifted row reads the finger's travel.** `dy` lives in `ReorderTravel`, read by that row's `ReorderOffset`, so a drag frame doesn't rebuild every row of the caller (perf pass, 2026-12-22). (`ReorderList`)
- **Rows in edit mode keep roomy 24 pt gaps.** The edit list's default row spacing echoes the 32 pt between definitions outside edit mode, so switching into edit mode doesn't visibly cram the senses together; don't tighten it to a list-style 8 pt. (`ReorderList.spacing`)
- **`onMove` is applied without animation by the caller.** The list rebases the held row's offset and glides it into its slot itself; if the caller wraps the move in `withAnimation`, the row animates twice and visibly jumps. VoiceOver's Move up / Move down call `onMove` directly, so callers must not animate there either. (`ReorderList.onMove`)
- **The whole row lifts on a hold, not just its grip, except while it is being rewritten.** A hold anywhere on the row picks it up while the row's own buttons still take taps. The hold is disabled for the row in `focus`, because a hold inside its text field must place the cursor instead of lifting the row. (`ReorderList.hold(_:)`, `RowHold.enabled`)
- **The grip's touch area is far larger than its dots.** It spans the row's full height plus 8 pt above and below, and reaches 30 pt out past the dots into the page margin almost to the card's edge, so a thumb finds it without aiming. The grip itself sits on the row's leading edge (the page margin). (`ReorderList.handle(_:)`, `GripArea`)
- **Rows are held before they drag.** A brush of a row, or a scroll that starts on one, lifts nothing; the row lifts as the hold completes and only then follows the finger. Don't replace it with a plain drag gesture. (`ReorderList.hold(_:)`)
- **The row hold is a UIKit long press, not a SwiftUI gesture.** SwiftUI's hold-then-drag across a whole row held up the page's scroll: a swipe that started on a sentence often didn't scroll. `UILongPressGestureRecognizer` gives way at once instead: a finger that moves more than 10 pt (`allowableMovement`) before the hold completes fails it and the scroll takes the swipe. Once held it reports the vertical travel since the lift until release. (`RowHold`)
- **The raised plate fills with `Theme.cardControl`.** It sits on the word page's edit cards, so it must be a step over the card in dark mode (cardControl 0.22 vs card 0.11); the plain `Theme.control` (0.16 dark) sits too close to the card. (`RaisedPlate`)
- **The words list never reorders mid-drag.** The lifted row follows the finger by offset and the others shift a slot by offset; the array is reordered only on release, in the same no-animation transaction that rebases the lifted row's offset, so nothing jumps. Only then is the order saved as Custom and the row settled into its slot. (`WordsEditor.rows`, `WordsEditor.drop()`)
- **On release, reorder and rebase in one frame.** `drop()` moves the row in the array and subtracts the slots travelled from its offset inside a single animations-disabled transaction, so the row stays exactly under the finger; only after that does it save the order as Custom and spring the offset to zero. Splitting these steps makes the row jump. (`WordsEditor.drop()`, `ReorderList.drop()`)
- **Collections reorder with a custom drag, not List's edit mode.** A custom drag lets the grip sit inside the full-width filled row (handle left, colour mark, name with dashed underline, trash right). (`CollectionEditor.editList`)
- **The array never changes mid-drag.** The lifted row follows the finger by offset and the others shift a slot by offset, so each row (title included) moves as one piece; the array reorders on release in the same frame the offsets reset. (`CollectionEditor.editList`)
- **The dragged row tracks the finger 1:1.** `dragY` is set in a transaction with animations disabled so no ambient animation lags it behind the finger; only the slot change (`dragTarget`) animates, over 0.2 s. (`CollectionEditor.dragHandle(for:)`)
- **The lifted row's shadow is dropped at rest.** `LiftShadow` fades its opacity as before and sets radius and offset to 0 once clear, so resting rows carry no shadow (perf pass, 2026-12-22). (`CollectionEditor.editList`)
- **On drop, reorder and rebase in one frame.** `drop` moves the array and subtracts the slots moved from `dragY` in one animation-free transaction, so nothing jumps, then springs the row into its slot (0.25 s) and lowers it (0.15 s). (`CollectionEditor.drop()`)

### Reordering

- **Rows are picked up by hold, then drag.** `HoldToDrag` sequences a 0.3s long press before the drag, so brushing the grip or a scroll that starts on it lifts nothing. The row lifts the moment the hold completes (`onLift`, before the finger moves), then follows the finger. Used by the words editor and Edit collections; `ReorderList` holds the same way through a UIKit long press (`RowHold`, sharing `HoldToDrag.hold`) so a whole row can be held without catching the scroll. (`HoldToDrag`, `RowHold`)

### Words editor

- **The editor draws the scope's words directly until `rows` is filled.** `rows` is filled by `onChange(initial:)`, which runs after the sheet's first frame; without the `synced` fallback the sheet would rise empty and then pop its rows in. (`WordsEditor.synced`, `WordsEditor.shown`)
- **Every change in the edit sheet rides one curve.** Selection, sort, the header's second line and the actions all animate with the same `.spring(duration: 0.3, bounce: 0)` transaction, so nothing runs on its own timing. New state changes in the sheet should use `WordsEditor.change`, not an ad-hoc animation. (`WordsEditor.change`)
- **The list fades out steeply above the actions.** The bottom fade is 140 pt tall and fully clear from 58% down (the bottom ~60 pt), so "Tap to select" and the action pills never sit over a row; the same 140 pt is the scroll content's bottom margin, so the last rows can scroll clear of the actions. (`WordsEditor.bottomFade`, `WordsEditor.bottomFadeStops`)
- **The list's mask fades the bottom only and ignores the safe area.** Its top is a solid rectangle that runs under the header, where `sheetEdgeFade` veils the rows like every other sheet; if the mask respected the safe area it would clip the rows before they reach the header. (`WordsEditor.list`)
- **Delete from the app is solid red with a white glyph.** Red is reserved for destructive actions (the app-wide colour rule); here the delete is meant to be as easy to spot as the ink Remove beside it, not a quiet grey control. (`WordsEditor.deleteFill`)

### Save to sheet

- **Only the Done bar eases in and out.** The `.animation` is attached to `doneBar` alone (0.3 s smooth, keyed on `isSaved`); the collection rows update instantly. Hoisting it to the stack would animate every row's check and count. (`AddToCollectionView.body`)
- **A collection's check swaps instantly, both ways.** `.contentTransition(.identity)` on the check: a selection should read the moment the finger lifts; the haptic and the row's press carry the feel. Don't add a symbol replace or fade. (`AddToCollectionView.grid`)
- **Strip the transaction's animation on the row content.** On release the button fires both the PressStyle spring and the toggle in the same update, so the press spring was easing the check and the word count. `.transaction { $0.animation = nil }` on the row content leaves only the row's scale animating. (`AddToCollectionView.grid`)

### Menu sheet

- **The menu is one sheet with two pages, and settings apply immediately.** The menu page holds Collections then the settings, all chosen in place with no Save step; Collections steps into its own page where picking All words or a collection opens it on the deck (which studies it). The deck stays home until then. Rows match Save to's filled rows. (`MenuView`)
- **Menu section labels and fine print line up with the row text.** They are inset 16 pt, the rows' own horizontal padding, so the label sits over the row's text rather than its edge. (`MenuView.section(_:footer:content:)`)
- **Menu checks appear without animation.** The row's transaction drops animation so the check reads the moment the finger lifts, as in Save to. (`MenuView.engineRow(_:)`)
- **Tap-and-hold rows use a custom `HoldButton`, not a Button.** A SwiftUI Button's tap still fires when a long press is released, so it can't carry both actions; `HoldButton` uses tap and long-press gestures (0.4 s, 12 pt slop) with the same 0.97 press scale and 0.2 s spring as `PressStyle`'s rows. (`HoldButton`)

### Collections editor

- **An in-place rename only commits explicitly once changed.** If the name is unchanged, losing focus just closes the field; a changed name waits for Done or Cancel in the bottom bar, so an accidental blur never discards or saves an edit. (`CollectionEditor.body`)
- **Typed text has limits:** collection names 60 characters, similar/opposite words 40, definitions and examples 500. Limits are applied as the user types. (`TextLimit`, `View.capped`)
- **Rows grow at accessibility text sizes.** Editor rows are 96 pt with two-line names (drag pitch follows), and collection rows stack the count under a name of up to three lines. (`CollectionEditor.rowHeight`, `WordsEditor.rowHeight`, `CountedName`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
