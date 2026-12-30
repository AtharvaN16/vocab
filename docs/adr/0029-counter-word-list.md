# 0029. The word list behind the cards key (Morph)

- Status: Accepted
- Date: 2026-12-13
- Code: `WordFan.swift` (`WordFanOverlay`, `WordFanTouch`, `WordFanHost`, `FanRow`, `FanTracker`, `ListKeyLook`, `FanHidden`), `DeckView.listDrag`, `openWordFan`, `pickWord`, `closeWordFan`

## Context

The deck had no way to see every word in a collection or jump to one. The user asked to hold the counter for a list, explored Fan, Sheet, Wheel and Morph in `docs/explorations/counter-word-list-picker.html` and picked Morph, then picked where the name and count go (`counter-morph-title-picker.html`, "Search") and how the counter comes back (`counter-return-picker.html`, "Emerge"), all on 2026-12-13.

## Decisions

- **Tap the cards key, or hold it for 0.35 s, to open the list.** A second view shows the words as small cards ([ADR 0063](0063-word-cards.md)). The key shrinks to 0.94 on touch and springs back if the finger moves more than 10 pt first. A medium haptic fires as the list opens. Until 2026-12-24 the count sat here and was held; the cards key replaced it ([ADR 0035](0035-deck-keys.md)).
- **The cards turn into the X and the shuffle pill grows into the search bar** (2026-12-24, [ADR 0035](0035-deck-keys.md)). The search icon and placeholder are laid out at the open size inside the bar. The X is its own key, separate from the bar (user: "make the icon button separate from search"), and the bar carries no number (user: "no need for ticker").
- **The words rise above the bar like the Study fan:** 22 pt semibold, the current word bright and the rest `ink4`, each fading and unblurring from 12 pt below, nearest the bar first, with delays shrinking from 0.06 s to 0.18 s so the list is settled by about 0.47 s. The list starts 30 pt below the top bar's top and ends 32 pt above the bar.
- **Slide and let go on a word to jump there; let go without sliding and the list stays.** Then you can scroll, tap a word, tap the bar to type, or slide back onto the bar and let go. Sliding away and letting go on nothing closes it. Near the list's top or bottom edge it scrolls by itself, once per screen refresh (`TimelineView(.animation)`), and the finger's highlight follows without any added easing.
- **Haptics tick only when the finger moves onto a new word,** never while the list scrolls by itself (DESIGN.md: no haptics while scrolling), counted through `WordFanTouch.ticks`.
- **The collection name stays sharp in the header and the count lives in the placeholder** ("Search 34 words", grouped as "Search 2,000 words"). The deck's own title and keys are hidden while the list is open (`FanHidden`, `FanKeyHidden`, `ListKeyLook`), so nothing shows twice through the fog.
- **Typing lifts the bar and the X with the keyboard** on the keyboard's own spring (`interpolatingSpring(mass: 3, stiffness: 1000, damping: 500)`). Matches line up bottom-up just above the bar, words that start with the query first; Return jumps to the closest one.
- **Closing runs the opening backwards.** The words fade together, the X turns back into the cards and the bar shrinks back into the shuffle pill, in 0.34 s. Reduce Motion fades everything with no delays.
- **Reopening while the list is still closing turns it around.** The closing list is shown again with the same id, so the key, the bar and the rows go back from where they are; a new id would rebuild the list and jump. The search text is cleared as it reopens. (`DeckView.openWordFan`, `WordFanOverlay.rewind`, demo `wordfaninterrupt`)
- **The X, the bar and the edit keys are 56 pt tall** (2026-12-24), the same as the deck's side keys.
- **The deck stays still while the list runs.** The list's open state, the finger and the hold live in `WordFanTouch`, an `@Observable` read only by small modifiers, so opening, closing and picking no longer rebuild `DeckView`; rows are `Equatable` (`FanRow`) and skip redrawing when unchanged; search results are computed once per query; geometry goes into a reference box (`FanGeometry`); and the text field is created 0.5 s after the list opens (a plain `Text` stands in until then, or until it's tapped).

- **Hover and auto-scroll redraw only the list** (perf pass, 2026-12-22). `FanList` reads the scroll position from `FanScroll`, so an edge auto-scroll frame re-runs `FanList`, not `WordFanOverlay`. Its rows are `FanListRows` (`Equatable`), which use `FanResults.slot` instead of `firstIndex` and `enumerated()`, and each `FanRowSlot` reads `hovered` itself, so moving onto a new word re-runs the visible slots only. Not yet measured on the phone.
- **The edit list's drag lives in `FanDrag`.** Only the lifted row's `FanDragOffset` reads the finger's offset and only the slot haptic (`FanDragHaptic`) reads the target, so a drag frame no longer re-runs `FanEditor`, whose change key filters and sorts every word. Rows shift by an index map built on lift (`reindex`).

## Consequences

Measured with `-hitchLog -demo wordfan` on the 11 Pro (Debug): opening costs one 61–72 ms frame and closing one 63–68 ms frame; the Study fan costs 44–62 ms and 36–58 ms (`-demo studyfanloop`), so most of it is the shared fog switching on and off (`pageCover`), not this list. Sliding runs at 12–15 ms per frame. With `-seedMany 2000` (a debug store with long, accented and Japanese words) the numbers don't change, since only visible rows are built. `-demo wordfaninterrupt` reopens the list mid-close and ends closed.
