# 0062. Word page: the word stands in a grey light and goes into the header

- Status: Accepted, the feel on the phone is not judged yet
- Date: 2026-12-30
- Code: `WordHead.swift` (`HeadPlan`, `HeadPose`, `WordHead`, `WordLight`, `WordLamp`), `PileTrack.swift` (`PileEdge.Words`, `PileTrack.rise`, `headPose`, `over`, `headShown`, `voice`, `PilePose.dealt`), `WordPile.swift` (`WordsGo`, `PileShade`, `PileTouch`), `PageOpening.swift` (`wordPose`, `late`, `OpeningKey.Slot`, `PageKey`), `WordDetailView.swift` (`wordHead`, `pageKeys`), `Assets.xcassets/WordLight`, `app/Tools/word_light.py`
- Tests: `WordHeadTests`, `WordPileTests`

## Context

The user showed a reference with a word in the middle of a soft light and asked for a cleaner word page: the layout stays, the light is grey and not purple, and some buttons may go to the bottom. Five rounds followed (`docs/explorations/word-page-light.html` to `word-page-light-5.html`). The user picked 48 pt, Edit in the top right corner, AI at the bottom right and the speaker to the right of the word. About the scroll the user said: "I want the subsection cards to scroll over the glow and I want the word to become small and go into the header", "I don't want a harsh fade in the header", and "take the collections page for example, it has a top here but when you scroll you can still see items underneath it". `word-page-light-5.html` is the version that was approved.

It replaces the top of [0060](0060-cards-go-under-the-word.md) and the bottom fade of [0053](0053-pile-long-fade.md) on the page that the app shows (`WordPageStyle.pile`). The older styles in the DEBUG menu keep their header and their three keys at the top.

## Decisions

### The word and its speaker

- **The word is 48 pt and stands in the middle together with its speaker.** The two are one pair (`HeadPlan.beside`): the gap is 0.3 of the type size and the speaker keeps the proportion it had beside 40 pt. Below 28 pt of type the speaker stays at 0.7 of that size, so it can still be read.
- **A long word gets smaller, it does not scroll.** The old moving ticker is not used here. The type is as large as the pair fits with 24 pt at each side, and in the header with 76 pt at each side, clear of the keys.
- **The word goes up with the finger.** It leaves at the speed of the scroll and slows down as it arrives, 110 pt later, at 24 pt between ✕ and Edit (`HeadPlan.rise`). Nothing is timed, so it stops and turns with the finger.
- **A wide word gets small a little sooner than it rises** (`HeadPlan.size(at:)`), so it passes between the two keys and not through them.
- **An open card has the large word above it,** also when the page was scrolled. `rise` goes back to 0 with the lift of the card.
- **The word is drawn once, at its largest size, and scaled.** Only leaf modifiers (`WordRides`, `SpeakerRides`, `SpeakerShrinks`, `LineRides`) read the scroll.
- **The pronunciation is a line in the middle, under the word,** and follows it into the header. The text of the cards makes room for it only while it shows (`PileTrack.voice`).

### The cards

- **The cards stay solid and go on under the header, to the edge of the screen.** Nothing is laid over them at the top: no veil and no mask. They pass over the light.
- **Only their text gets faint there:** whole 64 pt above the top of the pile, gone 178 pt above it (`PileEdge.Words.rest`). While a card is lifted, and for the pronunciation, the text ends lower, so it never runs into the word.
- **A card that fades is one picture first** (`compositingGroup` in `PileAside` and `PileDeal`). Without it the card's text and the grey paint over it fade one by one, and the text shows through behind the word for some frames.
- **At the bottom there is a shade, not a fade.** `PileShade` is page grey at half strength from 138 pt above the end of the pile, and leaves over the last 110 pt of the scroll. Every card can be seen down to the edge of the screen.
- **The pile starts 14 pt under the word's room** (`PilePlan.drop`; 21 before), and the last card stops 88 pt above the end of the page's room, clear of the bottom keys (`PilePlan.foot`).

### The light

- **It is grey, faint, and does not move.** White at 7 percent behind the word, a cosine down to nothing, 130 pt up and 330 pt down. It is not the AI colour, so it means nothing and only lifts the word. The first build had 16 percent, and the user said "reduce the glow". Between 9 and 12 percent the light above the first card has the same grey as the card, and its top edge goes away. At 7 percent the card is lighter than everything around it.
- **It is a picture from the asset catalogue** (`app/Tools/word_light.py`), with grain of one 8-bit step, because a plain gradient this weak shows bands. The first build drew it at the first use. In a debug build that took 3 seconds on the Mac, on the main thread.
- **It comes in 0.9 s, slowly at both ends, after the page has started to open,** and leaves in 0.22 s when the page closes. It is away in edit mode.

### The keys

- **✕ and Edit at the top, Save and Ask AI at the bottom left and right.** The bottom keys are 56 pt like the deck's, solid, 20 pt from the sides and at the same height as the deck's keys.
- **Each key grows out of the deck's key in its place** (`PageKey`, `OpeningKey.Slot`): Save out of the cards key, Ask AI out of the key on the right (Collections since [ADR 0063](0063-word-cards.md)). A page opened from Study or from Search has no such keys, so they fade in.
- **The bottom keys are away in edit mode, while you type and while a card is being written,** and go into the fog while the voice plays.

### Opening and closing

- **The word flies between the deck card and its place on the page,** wherever that is at that moment: large, or small in the header. `PageOpening.wordPose` mixes the two on the curve of [0038](0038-word-page-opening.md); the times and springs there did not change.
- **On a close from a scrolled page the deck's text comes back only at the end** (`late`), after the word has passed. At the top of the page it rides on the card as before.
- **The page is ready to open when both the first card and the word are measured.** `WordHead` hands both over in the same layout pass. One pass later costs a frame before anything moves.

### Reduce Motion

- **The word fades between its two places when a card opens on a scrolled page** (`headShown`). It still follows the finger in a scroll.
- **The light stays behind the word** when the pile fades out for an open card (`PileDusk` carries it). The two fade without a `compositingGroup`: a light this faint gives the same picture, and the phone does not draw the whole screen twice in each frame.

## Consequences

- The clear round keys at the top ([0056](0056-clear-top-keys.md)) now have solid cards behind them, and faint text. That text is at most 17 percent of its strength at the middle of a key.
- With the light behind it, a clear key at the top is lighter than on the plain page.
- The graphics work on the phone is not measured. A card that leaves is drawn as one picture for about a third of a second, up to three cards at a time.
