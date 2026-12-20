# 0032. Word page Stack + Edge (variant)

- Status: Proposed
- Date: 2026-12-20
- Code: `EdgePill.swift` (`EdgePill`, `PillBody`, `RollLabel`, `EdgeDent`), `WordCardStack.swift` (`CardStack`, `WordPageStyle`), `WordDetailView.cardStack`, `WordDetailView.pickStacked`, `MenuView` (DEBUG "Word page" switch)

## Context

The user explored word page layouts in `docs/explorations/word-page-sudoku.html` and asked to try "Stack + Edge" on the phone (2026-12-20): section cards stacked under the top card, and a vertical edge pill on the right edge for picking a section. It sits beside today's row of cards; the DEBUG menu switches between them (`wordPageStyle`, Stack + Edge by default on this branch).

## Decisions

- **Today's row stays untouched.** Stack + Edge is a separate path chosen by `WordPageStyle`; edit mode always uses the row, because editing was not designed for the stack.
- **The pill keeps the mock's numbers.** Rest: an 8 pt `ink3` dot 7 pt from the edge. Press: the pill grows out (spring 0.4 / 0.86) to 60 pt high and 38 pt from the edge, and the edge dents in 50 ms later (0.36 / 0.8). Release: the dent goes first (0.09 / 1), and the pill shrinks 50 ms later (0.3 / 0.95). The page blurs 8 pt and dims 30% with the same value (`edgeHold`), so blur, dim and pill never drift apart.
- **The pill is sized by a clip shape on a fixed 260 × 60 box**, not by frame changes, so growing it never runs layout.
- **The pill follows the finger 1:1** and rubber-bands at 0.2 past the first and last section; after release it springs back with the release speed.
- **The label rolls on a drum** (`rotation3DEffect` about an axis 30 pt behind, 0.19 s strong ease-out). The new label sets its own start pose on appear, and the old one gets its exit angle while it is still on screen, then is removed in the animation's completion.
- **Cards don't scroll inside the stack,** so a vertical swipe always moves the card. Up past 90 pt or 500 pt/s goes to the next section, down to the previous one. The cards behind move forward with the same drag. A cancelled swipe snaps back in 0.2 s; a card change uses the drawer curve at 0.24 s (opacity and blur 0.22 s strong ease-out).
- **Reduce Motion:** the pill fades in at full size with no dent and no page blur; cards change by opacity only.
