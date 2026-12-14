# 0030. Lessons: a collection that teaches the deck's gestures

- Status: Accepted
- Date: 2026-12-14
- Code: `LessonPlan.swift` (`DeckGesture`, `LessonPlan`), `LessonCards.swift`, `DeckScope.lessons`, `StackLead.lessons`, `DeckView.openLessonsOnFirstLaunch`, `lessonDone`, `holdLesson`, `jump(to:)`

## Context

The deck has many gestures and no signifiers at rest. `docs/explorations/gesture-hints-picker.html` compared eight ways to teach them. The user picked Lessons for the first start (2026-12-14) and then reshaped it: "collection pinch and long press on the ticker should work but the ticker only has the lesson cards in it, the lessons can be a collection itself."

## Decisions

- **Lessons are a collection of their own (`DeckScope.lessons`).** Its six cards are `Word` objects made in memory and never inserted into the store (`LessonCards.words`). They are absent from All words, search, study, quiz, backup and Menu → Collections. They appear as the last row of the Stack page, "Lessons", with a sky `CollectionMark`.
- **On first start the deck opens on Lessons.** `@AppStorage("lessonsSeen")` is set at that moment, so later launches open on All words. The launch flag `-lessons` opens on Lessons every time.
- **The six lessons, in order:** Swipe ("Left or right for the next word."), Swipe up ("To ask AI about the word."), Pull down ("To keep it in a collection."), Hold ("To favorite or delete it."), Hold the count ("To see every word."), Pinch ("To see your collections.").
- **Real gestures on Lessons:** sideways swipes, the pinch and the title hold (Stack page), and the counter hold (the word list, which lists only the six lessons).
- **Dry runs on lesson cards:** swipe up parks like Ask and springs straight back with no Ask; pull down freezes and fades the bookmark with no collect sheet; hold gives a medium haptic with no Favorite | Delete row; a tap does nothing; the face is `CardFace(title:definition:restingLight: true)`, so there is no heart. `openDelete` and `openDetail` refuse lesson cards as a backstop.
- **Why dry runs are required:** a SwiftData probe (2026-12-14) showed that linking an unsaved model to a saved collection inserts it. Favoriting or collecting a lesson card would have saved it as a real word.
- **Doing the current lesson's gesture turns to the next lesson** through `jump(to:)`, the word list's existing snappy index change, which is now shared. It waits 0.65 s after swipe up and pull down, 0.5 s after a hold, and 0.65 s after the word list closes without a pick on lesson 5. It is cancelled if the user has moved, or if Ask, delete or the word list is open.
- **While on Lessons** the Study pill is hidden and the edit key gives way to search. VoiceOver gets a "Next lesson" action.

## Consequences

`DeckScope` and `StackLead` gained a case, so any new exhaustive switch must handle Lessons. Any new action that writes to a `Word` must refuse lesson cards (`LessonCards.contains`), or a lesson card will be saved as a real word.
