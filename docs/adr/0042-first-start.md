# 0042. First start: a word first, then the lessons

- Status: Accepted
- Date: 2026-12-24
- Code: `FirstStart` (`LessonPlan.swift`), `DeckView.startLessonsWhenQuiet`, `DeckView.startLessons`, `DeckView.endLessons`, `DeckView.keepPlace`, `StackPage.guide`, `GesturesPage`

## Context

A new user started inside six gesture lessons, with no words and no way back. The first word they saved was not in sight. The guide was in Collections and again in the menu. The user agreed to the change on 2026-12-24 (`docs/explorations/ia-flows.html`).

## Decisions

- **The app opens on All words, also the first time.** The empty card says "No words yet" and "Tap add ⊕ to search for a word." The sign is a small copy of the white plus key.
- **A halo swells behind the plus key while the app has no words.** The key stays still. A white disc grows from behind it to 1.6 times its size at 30% and goes back (2 s, one smooth wave), every 3.4 s after a 0.8 s lead, the rhythm of the lesson fingers. The user picked it from six pulses in `docs/explorations/plus-pulse.html` (Ripple, Double ripple, Breathe, Halo, Finger, Echo). It stops while anything else is open and ends with the first saved word. With Reduce Motion the halo keeps one size and only fades. (`TapInvite`)
- **The lessons start by themselves after the first word.** They wait until the save message is gone and the deck has been still for 1.5 s, so the reader sees the word and can use Undo. Search, a word page, a drag or any open sheet starts the 1.5 s again. (`FirstStart.passed(_:idle:)`)
- **They start once.** `lessonsSeen` is set when they start, as before. If the app closes before that, they start at the next launch.
- **A restored backup skips them.** More than one word arriving in an empty app means the person knows the app. (`FirstStart.wordsArrived(from:to:)`)
- **The lessons can be left at any time.** The back key returns to the deck they came from. This is the one exception to "Back from a collection opens Collections" ([ADR 0039](0039-language-collections.md)), because the guide is not a place in Collections.
- **There is one guide, in the menu: "Gesture guide".** The Collections page shows a guide tile only during the lessons, because the Pinch lesson opens that page and needs a card to return to. The tile stays until the page has closed, so it does not vanish while the page zooms.
- **If the first word is in another language, the deck opens that language.** All words would still say "No words yet".
- **No new motion.** Entering and leaving use the 0.3 s snappy change and card rise that Study uses.
- **`-firstStart` shows this in debug builds** with an empty store in memory, so the saved words are not touched. `-lessons` still opens the lessons directly.

## Consequences

The lessons cannot be replayed as cards. The menu guide shows the same six gestures as clips.
