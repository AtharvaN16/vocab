# 0029. Hold the counter for every word (Morph)

- Status: Accepted
- Date: 2026-12-13
- Code: `WordFan.swift` (`WordFanOverlay`, `WordFanTouch`, `WordFanHost`, `FanRow`, `FanTracker`, `CounterHoldLook`, `FanHidden`, `Emerge`, `LeadingCapsule`), `DeckView.counterDrag`, `openWordFan`, `pickWord`, `closeWordFan`

## Context

The deck had no way to see every word in a collection or jump to one. The user asked to hold the counter for a list, explored Fan, Sheet, Wheel and Morph in `docs/explorations/counter-word-list-picker.html` and picked Morph, then picked where the name and count go (`counter-morph-title-picker.html`, "Search") and how the counter comes back (`counter-return-picker.html`, "Emerge"), all on 2026-12-13.

## Decisions

- **Hold the counter for 0.35 s to open the list.** The counter shrinks to 0.94 over the hold (linear, so it shows time passing) and springs back with `strongEaseOut(0.12)` if released early or moved more than 10 pt. A medium haptic fires as the list opens.
- **The counter becomes a round X key and a search bar grows beside it** on the counter's row: the counter shrinks and blurs into the X's spot while the X grows from 0.9, then the bar is revealed from 48 pt to full width by an animated clip (`LeadingCapsule`), not a width animation. The search icon and placeholder ride inside the bar instead of fading in on their own (one entrance per container). The X is its own key, separate from the bar (user: "make the icon button separate from search"), and the bar carries no number (user: "no need for ticker").
- **The words rise above the bar like the Study fan:** 22 pt semibold, the current word bright and the rest `ink4`, each fading and unblurring from 12 pt below, nearest the bar first, with delays shrinking from 0.06 s to 0.18 s so the list is settled by about 0.47 s. The list starts 30 pt below the top bar's top and ends 32 pt above the bar.
- **Slide and let go on a word to jump there; let go without sliding and the list stays.** Then you can scroll, tap a word, tap the bar to type, or slide back onto the bar and let go. Sliding away and letting go on nothing closes it. Near the list's top or bottom edge it scrolls by itself, once per screen refresh (`TimelineView(.animation)`), and the finger's highlight follows without any added easing.
- **Haptics tick only when the finger moves onto a new word,** never while the list scrolls by itself (DESIGN.md: no haptics while scrolling), counted through `WordFanTouch.ticks`.
- **The collection name stays sharp in the header and the count lives in the placeholder** ("Search 34 words", grouped as "Search 2,000 words"). The deck's own title and counter are hidden while the list is open (`FanHidden`, `CounterHoldLook`), so nothing shows twice through the fog.
- **Typing lifts the bar and the X with the keyboard** on the keyboard's own spring (`interpolatingSpring(mass: 3, stiffness: 1000, damping: 500)`). Matches line up bottom-up just above the bar, words that start with the query first; Return jumps to the closest one.
- **Closing (Emerge):** the words fade together, the bar shrinks back into a small circle, and the bar and the X fade out together (0.12 s after 0.04 s; the X shrinks to 0.6 into its centre over 0.2 s), so the X is gone before the counter grows out of that same point from 0.5 with a 2 pt blur (`strongEaseOut(0.32)` after 0.12 s). Before 2026-12-20 the X faded only from 0.14 s and its glyph showed through the returning count on the phone recording. The emerging counter is the full `DeckCounter`, chevron included, so nothing pops in when the real counter takes over at 0.5 s, in the same place. Reduce Motion fades everything with no delays.
- **The stand-in starts at the size the hold left the counter.** A hold opens the list with `pressed`, so the stand-in starts at 0.94 like the held counter, with Reduce Motion too (it then only fades); the accessibility action opens it from 1. A hold that starts while the list is still closing shrinks the returning counter the same way, so the press shows and the reopen does not jump. (`WordFan.pressed`, `DeckView` demo `wordfanrehold`)
- **The Study pill is 48 pt tall, the same as the bar and the X** (user, 2026-12-13), in the deck's bottom bar and in the Study fan's stand-in.
- **The deck stays still while the list runs.** The list's open state, the finger and the hold live in `WordFanTouch`, an `@Observable` read only by small modifiers, so opening, closing and picking no longer rebuild `DeckView`; rows are `Equatable` (`FanRow`) and skip redrawing when unchanged; search results are computed once per query; geometry goes into a reference box (`FanGeometry`); and the text field is created 0.5 s after the list opens (a plain `Text` stands in until then, or until it's tapped).

## Consequences

Measured with `-hitchLog -demo wordfan` on the 11 Pro (Debug): opening costs one 61–72 ms frame and closing one 63–68 ms frame; the Study fan costs 44–62 ms and 36–58 ms (`-demo studyfanloop`), so most of it is the shared fog switching on and off (`pageCover`), not this list. Sliding runs at 12–15 ms per frame. With `-seedMany 2000` (a debug store with long, accented and Japanese words) the numbers don't change, since only visible rows are built. `-demo wordfaninterrupt` reopens the list mid-close and ends closed.
