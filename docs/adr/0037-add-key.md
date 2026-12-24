# 0037. Add key and definitions on the search card

- Status: Accepted
- Date: 2026-12-24
- Code: `AddKey`, `AddKeyFace`, `AddKeyRow`, `SearchWordStage.settlePage`, `SearchWordStage.turn(to:from:speed:)`, `SearchWordStage.stepBack`, `SearchWordStage.Fit`, `CardFace.definitions`, `SenseRanker.different`, `SlidingPage`, `PageTrack`

## Context

Search's forming card hid two things. "+N more" did not say that a tap changes the definition, and the collection list opened only on a long press of Add. The replacement was settled over eight prototype rounds (`docs/explorations/forming-sheet-sudoku.html`).

## Decisions

- **One card, and only its definition moves.** Three cards side by side read as three words, and every definition is saved with the word anyway. The definition on show is the one the deck card leads with (`curated`).
- **The title counts: "3 definitions".** It is also a button to the next one. It takes the size and place of "Searching" in `ink3`, so the label changes without a jump and the word on the card stays the loudest; 20 pt bold took too much attention. The sheet's content is pinned to its top: it was centred, which lifted "Searching" about 19 pt toward the grabber while the sheet was short. A word with one definition gets no title and no dots. The card keeps one size and the same gaps either way; a larger card for one definition was tried and dropped the same day (`Fit`).
- **At most three definitions, and only different ones.** "jump scare" gave four that said the same thing. `SenseRanker.different` starts from the ranked senses and drops one that refers back to another ("A fright caused by this", "such an institution"), is another part of speech built on the headword ("A lucid dream"), shares three or more key words, or is close by embedding distance (below 0.72, or 0.6 after credit for shared words). Tuned on 70 words and checked on 49 others. Distance alone does not work: the two meanings of "tacit" are closer (0.74) than two copies for "jump scare" (1.12). Copies in quite different words still pass ("cogent"). An AI check would catch those, but it was turned down (2026-12-24): not every user has AI, so a core flow must not lean on it. Only the search card uses it; the word page keeps `rank`.
- **The dots sit inside the card, bottom left, in line with the text,** at the card's scale (about 5 pt). They only show the place; a tap anywhere on the card goes on. "from X" moves to the right when there are dots.
- **The card is lighter than the sheet (0.22 on 0.13) and casts a shadow.** At 0.18 it nearly matched the sheet, and a shadow alone did not separate them. Two shadows: a tight one like the deck's and a soft one like the word page's. The definition goes to `inkBody`, "from X" to `ink3` and the resting dots to `ink4`, so they read as well as on the deck's darker card. The shadow arrives with the card's surface; the faint waiting card has none. The stroke stays for now; whether it is still needed is open. (`Theme.sheetCardGrey`, `CardFace.definitionInk`, `SectionDots.quiet`)
- **Slide.** Each definition is drawn at its distance from one `page` number: 60 pt of travel per page, a fade and up to 6 pt of blur. 130 pt of drag is one page. A drag picks up the presented page through `PageTrack`, so a touch during the move does not jump.
- **Release goes by movement, not by position.** Moving 0.3 of a page (with 0.18 s of velocity) goes one definition on. Less than that settles on the nearest. A touch late in a move (past 0.7) counts as already on the next definition, so two fast swipes go two on. The settle is a 0.3 s spring that starts at the finger's speed; a tap uses the drawer curve.
- **One gesture for the sheet.** The first move picks: sideways on the card pages, anything else pulls the sheet.
- **Add saves to All words at once; only the chevrons open the list.** Every word is in All words, so the list leaves it out. A pick saves at once, by tap or by pressing the chevrons and sliding to a name.
- **The white key itself grows into the list.** A blurred backdrop, an iOS menu and coloured discs were rejected. Names only, on white. The first collection sits nearest the key. Ask AI narrows, so both stay on one row.
- **The list opens in 0.3 s and closes in 0.22 s,** because a menu that closes slowly holds up the next thing. Its names are laid out once at full size and the key uncovers them; laying them out at every width cost a text layout per frame. (`AddKey.toggle`, `AddKeyFace`)
- **The message waits for the sheet to leave (0.5 s).** Earlier it competed with "Added" on the key.
- **Dimming is a `Theme.sheet` veil, not opacity.** On a flat sheet it looks the same, needs no compositing group, and catches the tap that closes the list. Fog, escape and a pull also close the list before the sheet.
- **More than six collections scroll.** The list stops at 6.5 rows, so a cut row shows there is more. Its rows are then buttons, because sliding would fight the scroll.
- **`keyWell` and `keyInk2`** are the first tones drawn on a white key: the chevrons' circle and quieter ink.
- **Reduce Motion:** the definition and the list fade, the key keeps its width, and the sheet opens at its full size.

## Consequences

The message says where the word went ("Added to Literary"). There is no animation of the word going into the deck: the sheet leaving and the message are enough (2026-12-24). The AI pick sheet (`WordSheet`) keeps its menu.
