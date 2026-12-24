# 0033. Lessons: a collection that teaches the deck's gestures

- Status: Accepted
- Date: 2026-12-14
- Code: `LessonPlan.swift` (`DeckGesture`, `LessonPlan`), `LessonCards.swift`, `LessonFingers.swift`, `DeckScope.lessons`, `StackLead.lessons`, `DeckView.opensOnLessons`, `lessonDid`, `lessonHearts`, `lessonReturns`, `AskSource.lesson`, `AddToCollectionView.locked`, `LessonCollectPick`, `SheetLockedKey`, `FingerDot`

## Context

The deck has many gestures and no signifiers at rest. `docs/explorations/gesture-hints-picker.html` compared eight ways to teach them. The user picked Lessons for the first start (2026-12-14) and then reshaped it: "collection pinch and long press on the ticker should work but the ticker only has the lesson cards in it, the lessons can be a collection itself."

## Decisions

- **Lessons are a collection of their own (`DeckScope.lessons`).** Its six cards are `Word` objects made in memory and never inserted into the store (`LessonCards.words`). They are absent from All words, search, study, quiz, backup and Menu → Collections. They appear as the last row of the Stack page, "Gestures", with a sky `CollectionMark`.
- **On first start the deck opens on Lessons.** `@AppStorage("lessonsSeen")` is set at that moment, so later launches open on All words. The launch flag `-lessons` opens on Lessons every time.
- **The six lessons, in order:** Swipe ("Left or right for the next word."), Swipe up ("To ask AI about the word."), Pull down ("To keep it in a collection."), Hold ("To favorite or delete it."), Tap the cards ("To search through the collection."), Pinch ("To see your collections.").
- **Real gestures on Lessons:** sideways swipes, the pinch and the title hold (Stack page), and the cards key (the word list, which lists only the six lessons).
- **Practice runs on lesson cards (revised 2026-12-14):** the user asked for the real screens with their writes switched off.
  - Swipe up opens the real Ask view (`AskSource.lesson`). The suggested questions and the composer are faded out (opacity 0, no hit testing, hidden from VoiceOver), `ask()` refuses, and a heading says "Pull down to go back to the deck." The user asked for "swipe back up", but Ask closes by pulling down, so the copy names the real gesture.
  - Pull down opens the collect sheet as a play-through (`LessonCollectPick`): one "Gestures" row (sky mark, count 6) and no edit pencil. After the 0.8 s lead a finger dot taps the row (it ticks, selection haptic), Done arrives, the dot glides to Done (0.65 s strong ease-in-out), presses it, and the sheet closes. Nothing in it takes touches, and `SheetLockedKey` turns off the backdrop tap and the grabber drag.
  - Hold opens the real Favorite | Delete row. Favorite plays the burst and lands a heart that lives only in `lessonHearts`, which is cleared the next time the deck enters Lessons. Delete plays the dust with `delete(_:keep: true)`, and the same card rises back (`lessonReturns` changes its id), so nothing is deleted.
  - A tap does nothing, and `openDetail` still refuses lesson cards.
- **Why the writes stay off:** a SwiftData probe (2026-12-14) showed that linking an unsaved model to a saved collection inserts it. A real favorite or collection on a lesson card would save it as a real word.
- **No auto-advance.** The deck stays on a lesson until the user moves.
- **Progress:** doing a lesson's gesture adds it to `lessonsDone`. The Study progress bar (`progressBar`) sits 14 pt under the "Gestures" title and fills by lessons done. It resets with the hearts.
- **Finger hints (`LessonFingers.swift`):** a 44 pt white circle (0.16 alpha, 0.32 while pressed, no stroke) demonstrates the current card's gesture. It loops every 3.4 s after a 0.8 s lead: appear 0.25 s, press 0.15 s, travel 0.65 s on the strong ease-in-out, release 0.25 s, then rest. Pinch uses two circles on the top-right to bottom-left diagonal, the natural right-hand pinch, moving inwards. Hold presses in place on the card; Tap the cards taps the cards key (the dot lifts after 0.5 s). Hints play only while the deck is idle. Once a card's lesson is done, its hint switches to the sideways Swipe so the user knows to move on; the last card shows nothing once done. Reduce Motion swaps the travel for a fade between the start and end points.
- **While on Lessons:** the Study pill is hidden, and `openStudyFan`/`startStudy` refuse Lessons. The edit key gives way to search. VoiceOver gets "Next gesture" and "Favorite or delete" only on lesson cards. Back is hidden while there are no saved words, so a fresh install can't strand the user on an empty All words.
- **First start:** the deck's starting scope is set before the first frame (`opensOnLessons`). `-lessons` forces it in Debug builds.

## Consequences

`DeckScope` and `StackLead` gained a case, so any new exhaustive switch must handle Lessons. Any new action that writes to a `Word` must refuse lesson cards (`LessonCards.contains`), or a lesson card will be saved as a real word.

## Naming (2026-12-14)

The collection is shown as "Gestures". The user found "Lessons" too academic and turned down "Gesture tutorial" for the same reason. Code names (`DeckScope.lessons`, `LessonCards`, `LessonPlan`) stay as they are.

## Gestures page in the Menu (2026-12-14)

A "Gestures" row under Collections opens `GesturesPage`, so the gestures can be looked up again after the first start.

- **Layout:** the user picked "Pages" from the picker in `docs/explorations/gestures-page/`. There is one page per `LessonPlan.order` entry: a clip, the gesture's title and its line. The word-page `SectionDots` sit underneath. Pages swipe sideways with native paging.
- **Clips are real recordings, not faux UI.** They come from an iPhone 18 Pro simulator (`record.sh`, `-seedShowcase -showTouches`), framed in the device bezel by `frame.sh`, and bundled as `gesture-<DeckGesture rawValue>.mp4` (about 1.3 MB in all). The clip background matches `Theme.sheet`. The user rejected faux-UI previews because they looked different from the app.
- **Playback:** muted, looping (`AVPlayerLooper`). Only the current page plays, and it plays only while the app is active. A page restarts from its first frame when it comes back into view. Tapping a clip pauses it. If Auto-Play Video Previews is off, clips start paused. Each clip fades in once its first frame is ready.
- **Re-recording:** whenever a gesture's look changes, re-run `record.sh` and `frame.sh`, then copy the results into `app/Vocab/Gestures/`.
