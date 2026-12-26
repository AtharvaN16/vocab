# 0045. Word page: the tab names move under a still tile

- Status: Accepted
- Date: 2026-12-26
- Code: `CardTabs.swift` (`CardTabs`, `TabHand`, `TabRow`, `TabPlace`, `TabLamp`, `TabTile`), `CardTrack.swift` (`at`, `pickUp`, `slide`, `drop`), `Glide.knock`, `WordCards.begin`

## Context

The tabs of [0043](0043-word-page-cards-and-tabs.md) stood in a row that moved only as far as it had to, and the tile travelled along it. The user went from six motion ideas (`docs/explorations/word-page-parts/p18.html`) to one, `p20.html`: a tile that stays in the middle, names dragged through it, and the light of a lamp. The numbers here are that page's.

## Decisions

### Look

- **The open tab is always in the middle of the screen.** The tile stays and the names move through it. Only its width changes, from one name's width to the next.
- **The row has two ends, and so do the cards.** `p20.html` and the first build on the phone went round: after Origin came Definition. The user turned that down on 2026-12-26 ("Don't keep the endless loop"). On Definition the left side is empty, on Origin the right side.
- **The tile is a lamp.** A name is bright only where the tile covers it. The row is drawn twice, dim and bright, and the bright copy is clipped to the tile's shape (`TabLamp`). There is no colour fade per name.
- **A finger on the row picks the tile up:** 6 % larger and grey 0.20 to 0.267, on a 0.26 s spring, down again in 0.34 s. With Reduce Motion only the grey changes.

### Movement

- **One number moves the names and the cards** (`CardTrack.at`). A whole number is a section at rest.
- **`at` is `across` plus `nudge`.** `across` is where the finger or the spring has the row. `nudge` takes up the jump when a tab clicks in and springs to zero, so nothing the eye sees jumps while the finger keeps its place.
- **One tab costs 52 pt of finger, not its own width.** The names follow the finger nearly one to one (`lean`), and past halfway the next name clicks into the tile. A plain drag would need about 130 pt a tab and could not cross the row in one slide.
- **A click needs 3 pt more than halfway (`stick`),** in both directions, so a finger that rests on the line does not chatter. The mock did not have this; a mouse does not tremble.
- **At an end the names give 26 pt and then hold back.** The tile keeps its size, nothing clicks, and the row springs back when the finger leaves.
- **A flick under half a tab moves one tab** when it is faster than 200 pt/s and goes the way the finger has moved.
- **A tap on either side of the tile goes one tab that way,** counted from where the row is going, not from where it is. Quick taps on the same spot therefore add up.
- **A press that was held and not moved still counts as a tap.** The tile lifts after 0.16 s, and slow taps take longer than that. In the mock a held press did nothing.
- **Sections change when the finger leaves, clicks are felt at once.** A change of section draws the whole page again, so doing it at every click could drop frames in the middle of a slide. `clicks` counts what the hand should feel, and `WordDetailView` leaves the tick to it on this page, so one move never ticks twice.

### Structure

- **The row has one gesture and no buttons.** Tap, hold and slide are told apart in one place (`TabHand`, tested without a screen), so a slide cannot also press a tab. The page's own swipe ignores touches that start on the row. VoiceOver still reads each name as a button with the selected state.

## Consequences

- `CardTrack.places` is gone, and with it the rule that a far tab is one card away. Only the tabs next to the open one are on the screen, so only VoiceOver can ask for a far one, and then the cards between pass by.
- Definition to Origin is one slide of about 160 pt, or three taps.
