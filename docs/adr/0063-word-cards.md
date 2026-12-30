# 0063. The word list as small cards, and Collections two pinches away

- Status: Accepted. The feel on the phone is not judged yet
- Date: 2026-12-30
- Code: `WordZoom.swift` (`ZoomPinch`, `WordZoom`), `WordWall.swift` (`WordWall`, `WordHand`, `WordShelf`), `WordWallView.swift`, `WordMorph.swift`, `WordFan.swift` (`viewKey`, `turnView`, `WordFog`, `WordListSide`), `CollectionStack.swift` (`StackOrigin`, `StackSlots.tiles`, `StackZoom.lifted`), `StudyLift.swift` (`StudyLift`, `StudyLiftMotion`, `StudyLiftLayout`, `StudyLiftOverlay`), `DeckKeys.swift` (`CollectionsGlyph`, `StudyMark`, `WordViewGlyph`), `DeckView.swift` (`stackPinchBegan`, `wordPinchBegan`, `pinchChanged`, `pinchEnded`, `openStudyLift(on:)`, `enterStudy`, `leaveStackUnseen`)
- Tests: `WordCardsTests`

## Context

The word list was text only, and one pinch went straight from the deck to Collections. The user wanted a second view of the list, small cards in three columns, and went through three rounds in `docs/explorations/word-spread.html`, `word-spread-2.html` and `word-spread-3.html`. The first round opened the cards with a pinch out. The user pointed out that Photos goes to the grid of many with a pinch in, so the direction was turned around.

## Decisions

- **Pinch in goes from the deck to the small cards, and pinch in again goes to Collections.** One pinch is one step. Pinch out takes the same steps back. Everything has a key as well, so a pinch is never the only way in (ADR 0028).
- **The keys at the bottom are cards, shuffle, bookmark.** The left key opens the word list as before. The right key goes straight to Collections in one step, because one tap for one place is easier than two pinches. It took the place of Study (ADR 0035).
- **While the word list is open, the right key switches between the list and the cards.** The key shows the view it leads to. The left key opens the list and a pinch opens the cards. Fog, title, sort, pencil and search are the same in both.
- **A small card shows the word and up to four lines of the first meaning.** 15 pt bold and 11 pt medium; until the user asked for less text on 2026-12-30 it was six lines in 12 pt. The card has the 1.4 shape of the deck card, 10 pt between cards. The first row starts 56 pt under the title.
- **A long word or a phrase takes two lines on a small card, and the meaning gives up its last line.** A single word first shrinks to 0.7 of its size and only then breaks with a hyphen, so everyday words stay whole. A title on two lines does not travel between the list and the cards; it fades with its card.
- **A long collection name uses the free space on the left of its row.** Study stands on the right, so a name that does not fit in the middle starts at the edge. The search field drops "words" from 1,000 on.
- **A tap on a small card opens that card on the deck.** Holding one starts Select, as on a row of the list.
- **The pinch is one camera.** The wall of cards is laid out once, and the pinch only moves the camera, from one card as wide as the deck card to three columns. The neighbours come in from the edges with their words on them. In the first version they spread out of the pile; that was dropped because the pile's cards carry no words.
- **The words on the lead card grow in place, and only the words that change line fade.** The title and the first words of the meaning travel from their place on the large card to their place on the small one. From the first word that stands on another line, the rest fades out before it comes back in its new lines, so two texts never show at once. In the first build every word flew to its new line on its own; held in the middle of a slow pinch, that looked like broken text. (`WordMorph` reads the real layout of both faces through `Text.LayoutKey`, so a change of type needs no new numbers.)
- **On the way to Collections, four cards gather and open as the fan in the row.** They are the four words that the row's fan already shows. The other cards shrink with the camera and fade.
- **Between the list and the cards nothing is shown twice.** One view leaves in the first part of 0.26 s and the other comes in the rest. The title of the current word is the only thing that moves across.
- **Both zooms share one pinch.** `ZoomPinch` holds the commit point, the flick, the rubber band and the rule for a finger that rests before it lifts, so both steps feel the same. The numbers are those of ADR 0028.
- **`WordZoom.progress` is the only clock.** Fog, header, bar, keys and cards read windows of it, so a pinch can turn around at any point. The list opened with the key keeps its own animations (ADR 0029); it takes the shared clock only when a pinch or a switch starts.
- **Only the cards near the screen are built.** `WallEye.band` changes once per row, so a scroll does not rebuild the page.
- **Study sits on the title line of a collection as a small grey card with a question mark.** Rows without words and the gesture lessons have none. It is 34 pt in a 44 pt touch area.
- **The mark brings the row forward as the Study card.** The row itself leaves its place, grows to the size and place of the deck card, and its four small cards grow with it. The page behind goes into the fog of every overlay. "Study" stands large at the top with the collection's name small and grey under it, and Flashcards and Quiz are at the bottom. The user chose the motion from six (`docs/explorations/study-open.html`) and the title from seven (`study-open-2.html`) on 2026-12-30. It replaces the Study fan. The opening of round 3, in which the row's cards closed into a pile and a second card grew beside it, was turned down.
- **The name travels, "Study" does not.** The name of the row moves to its place under the title. The mark and the count fade in the first half, and "Study" fades in at the end, so the two never cross.
- **The white key is the mode used last.** The other one is grey.
- **After a choice the card's contents clear and the session fades in.** The card already has the size and place of the session's card, so nothing has to zoom. A tap on the fog puts the row back in its place.
- **The Collections key is the bookmark that the word page had for its collections, and on the word page the bookmark has a plus in it.** The plus is cut out of the solid shape, and it keeps "add to a collection" apart from "open Collections". The user decided this on 2026-12-30, after a temporary folder, a stack picked from 18 icons (`docs/explorations/collections-icon.html`), and the round collection mark. (`CollectionsGlyph`)
- **Each shadow behind the lead card has its own background.** With two views in one background, SwiftUI gives the flexible one the size of the larger one. `CardCast` is a solid card shape and `DescribeShadow` is 34 pt larger on each side, so a wide grey plate stood around the card at the start and the end of the pinch and disappeared in one frame at the landing. (`MorphShadow`)
- **A pinch may turn around between two steps, and then only one zoom stays alive.** From the small cards, fingers that come together drive Collections, and fingers that spread drive the way back to the deck. When they change direction, `StackZoom.drop()` takes Collections away at once. All writes of one finger step to both zooms share one transaction (`StillWrite`): with several, SwiftUI drew between them and the wall kept the old state for a step, beside a lead card that had already grown.
- **Collections takes touches from 0.9 of the way on**, while the end of the spring is still running, so a quick tap on a row is not lost.
- **Reduce Motion fades** between the deck, the cards and Collections, with no camera and no moving words. The Study card fades in at its place, and the row stays where it is.

## Consequences

Study costs one tap more than before: Collections, the mark, then Flashcards or Quiz.

The top card gets smaller while the fingers come together, and the pile's own order is what the wall shows, so the card you leave is always in the wall. If the current word is scrolled out of sight, the way back starts from the edge that is nearer to it.
