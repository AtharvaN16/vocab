# Gesture Lessons and Gesture Stage Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** On first start, the home deck opens with six lesson cards that each teach one deck gesture by having the user do it. Menu gets a Gestures page where a small faux deck (a "stage") replays each gesture, so the lessons can be looked up again.

**Architecture:** Part A adds a pure `LessonProgress` state machine and a lesson mode to `DeckView`. It sits beside study mode: the card slot shows a lesson card, and each gesture plays its real feedback up to its commit point, then turns the card instead of running its action. Part B ports Stageshow's model (a stage with a design size, a script of beats, a finger instead of a cursor) to SwiftUI. A pure `StageScript` gives the pose at any time `t`. `GestureStage` draws that pose with the app's real parts (`CardFace`, `CollectMotif`, `AISparkle`, the counter), so nothing is a video file and nothing is redrawn in CSS.

**Tech Stack:** Swift 6 (main-actor default), SwiftUI, iOS 26. Pure logic is checked with standalone `swiftc` programs in `app/Tools/checks/`, as `CuratedCheck.swift` already is.

**Spec:** this plan carries its own decisions (below). Sources: `docs/explorations/gesture-hints-picker.html` (option 4 "Lessons" and option 8 "Guide"), the user's message on 2026-12-14 ("lessons can be shown for first start… stageshow to create faux UI to show preview videos in settings"), and https://benji.org/stageshow.

## Decisions

Revised with the user on 2026-12-14 ("collection pinch and long press on the ticker should work but the ticker only has the lesson cards in it, the lessons can be a collection itself").

- **Stageshow is a React agent skill that makes live web components; it does not export video** (its `film.mjs` makes contact sheets for checking). So Part B borrows its model, not its code: stage + script + finger + a jump check, drawn live in SwiftUI with the real components.
- **Lessons are a collection of their own: `DeckScope.lessons`, with `StackLead.lessons`.** Its six cards are `Word` objects that are made in memory and never inserted into the store (`LessonCards.words`). They are not in All words, search, study, quiz, backup, Menu → Collections or any "add to collection" list.
- **On first start the deck opens on Lessons.** `@AppStorage("lessonsSeen")` is set at that moment, so every later launch opens on All words as today. Lessons stay reachable as the last row of the Stack page (pinch), named "Lessons", count 6.
- **The lessons (exact copy, in order):**

  | # | Gesture | Title | Line |
  |---|---|---|---|
  | 1 | `.next` | Swipe | Left or right for the next word. |
  | 2 | `.ask` | Swipe up | To ask AI about the word. |
  | 3 | `.collect` | Pull down | To keep it in a collection. |
  | 4 | `.hold` | Hold | To favorite or delete it. |
  | 5 | `.count` | Hold the count | To see every word. |
  | 6 | `.collections` | Pinch | To see your collections. |

- **Real on lesson cards:** sideways swipes (it's a normal deck), the pinch and the title hold (open the Stack page), and the counter hold (opens the word list, which lists only the six lessons; picking one jumps there).
- **Dry runs on lesson cards:** swipe up, pull down and hold play their feedback up to the commit point (pull, hint glyph, armed pop, haptic), then spring home. Ask never opens, no collect sheet, no Favorite | Delete row. A tap does nothing, and the card has no heart. This is required, not taste: a probe on 2026-12-14 showed that linking an unsaved `Word` to a collection inserts it into the store, so favoriting or collecting a lesson card would save it as a real word.
- **Doing the current lesson's gesture moves to the next lesson** through the word list's existing jump (`withAnimation(.snappy(duration: 0.3)) { index = target }`), 0.35 s after the dry run settles. The count lesson moves on when its word list closes without a pick. The pinch lesson needs nothing more: the Stack page is the payoff.
- **While on Lessons** the Study pill is hidden and the edit pencil is disabled, because there is nothing to study or edit.
- **The Gestures page (Part B) shows the same six gestures** from the shared `DeckGesture` catalogue. Its layout is picked by the user in Task B1 before it is built.

## Global Constraints

- iOS 26.0, Swift 6.0, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`.
- **No comments anywhere under `app/`, including `app/Tools/checks/`** (ADR 0001). `python3 scripts/comment_ratchet.py` and `python3 scripts/design_check.py` must pass before each commit.
- DESIGN.md applies: outline icons, no strokes or shadows on new surfaces, capsule buttons, colour only for meaning (the lilac sparkle and the bookmark gradient come from their components), SF Pro only, no spinners, haptics only at commit points.
- Pure-logic files (`LessonPlan.swift`, `StageScript.swift`) import only `Foundation` and `CoreGraphics`, so `swiftc` compiles them alone.
- Check command (`$SRC` is the logic file, `$CHECK` the check file): `swiftc -parse-as-library app/Vocab/$SRC app/Tools/checks/$CHECK -o "$TMPDIR/chk" && "$TMPDIR/chk"`. It prints `PASS` and exits 0.
- Commits stage only the task's files (never `git add -A` or `-p`). Messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Phone:** after each task that changes app code, build and install on the iPhone (UDID `00008030-001651521122802E`) with your own `-derivedDataPath` in the scratchpad. First check that `pgrep -x xcodebuild` and `pgrep -x devicectl` are empty; wait if not. Never use a simulator. Motion is checked by recording the phone screen and reading a frame sheet before calling it done.
- Load `emil:choreograph` and `emil:write-swift` before Tasks A2, B3 and B4. After each of them, ask the user to run `/review-animations` (user-only).

## Review Focus

1. **A lesson card reaches a save path** (heart, collect, delete, word page, Ask, Search's "already saved" check, backup). Expected: nothing is ever inserted, and All words stays unchanged after every lesson gesture. Phone check 2 in Task A2.
2. **A fresh install with zero words.** Lessons show. Pinch → All words shows the empty card, and the Stack page lists All words, Favorites (dimmed) and Lessons. Phone check 3 in Task A2.
3. **Moving between Lessons and other collections through the Stack page** (pinch out and back, tap Lessons, tap All words). The zoom lands on the right row and the counter reads `n/6` only on Lessons. Phone check 4 in Task A2.
4. **The word list on Lessons.** Typing filters the six lessons, picking jumps, and closing without a pick turns to lesson 6 only when on lesson 5. Phone check 5 in Task A2.
5. **Reduce Motion and VoiceOver.** Lesson turns don't move, and the lesson card reads its title and line with a "Next lesson" action. Phone check 6 in Task A2.

---

## Part A: Lessons on first start

### Task A1: Lesson catalogue and progression

**Files:**
- Create: `app/Vocab/LessonPlan.swift` (Foundation only)
- Test: `app/Tools/checks/LessonsCheck.swift`

**Interfaces:**
- Produces: `enum DeckGesture: String, CaseIterable, Sendable { case next, ask, collect, hold, count, collections }` with `title`, `line` (exact copy above), `actionName` (`"Next word"`, `"Ask AI"`, `"Collect"`, `"Favorite or delete"`, `"Every word"`, `"Collections"`) and `gestureName` (`"Swipe"`, `"Swipe up"`, `"Pull down"`, `"Hold"`, `"Hold the count"`, `"Pinch"`). `enum LessonPlan { static let order: [DeckGesture]; static func advance(from index: Int, after gesture: DeckGesture) -> Int? }`, which returns `index + 1` when `order[index] == gesture` and `index` is before the last lesson, and `nil` otherwise.

- [ ] **Step 1: Write the failing check:** `copyIsExact` (titles in order, `.ask.line == "To ask AI about the word."`), `matchingGestureAdvances` (`advance(from: 1, after: .ask) == 2`, `advance(from: 4, after: .count) == 5`), `wrongGestureStays` (`advance(from: 1, after: .collect) == nil`), `lastLessonStays` (`advance(from: 5, after: .collections) == nil`), `outOfRangeStays` (`advance(from: 9, after: .ask) == nil`, `advance(from: -1, after: .next) == nil`).
- [ ] **Step 2: Run it and see it fail.** `SRC=LessonPlan.swift CHECK=LessonsCheck.swift`. Expected: compile error.
- [ ] **Step 3: Implement `LessonPlan.swift`.**
- [ ] **Step 4: Run it.** Expected: `PASS`.
- [ ] **Step 5: Commit:** "Lessons: catalogue and progression for the six gesture lessons".

### Task A2: Lessons as a collection on the deck

**Files:**
- Create: `app/Vocab/LessonCards.swift` (`@MainActor enum LessonCards { static let words: [Word]; static func gesture(for word: Word) -> DeckGesture?; static func contains(_ word: Word) -> Bool }`, matched by identity)
- Modify: `app/Vocab/Models.swift` (`DeckScope.lessons`, its `title` "Lessons", `words(from:)` returns `LessonCards.words`), `app/Vocab/CollectionStack.swift` (`StackLead.lessons`; a "Lessons" tile last in `StackPage.tiles`), `app/Vocab/DeckView.swift`, and every other exhaustive switch over `DeckScope` or `StackLead` that the compiler finds
- Create: `docs/adr/0031-gesture-lessons.md`, and add its README row

**Interfaces:**
- Consumes: `DeckGesture`, `LessonPlan` (Task A1).
- Produces: `@AppStorage("lessonsSeen")`; the launch flag `-lessons`, which opens on Lessons every launch.

- [ ] **Step 1: Scope.** Add the lessons scope and lead, the tile and the first-launch open. On Lessons, `face` uses `CardFace(title:definition:)`, `tapCard`, `longPress` and `handle(.up/.down)` take the dry-run paths, the Study pill is hidden and the pencil is disabled.
- [ ] **Step 2: Progress.** Dry-run completions and the word list closing call `LessonPlan.advance` and jump with the existing snappy index change, as set in Decisions.
- [ ] **Step 3: Checks.** `python3 scripts/comment_ratchet.py && python3 scripts/design_check.py`, and the app builds. Expected: both checks pass and the build succeeds.
- [ ] **Step 4: Phone** (install with `-lessons`, record):
  1. All six lessons can be done in order.
  2. All words' count is unchanged after every lesson gesture, including holding the card and pulling it down.
  3. A fresh install with no words.
  4. Pinch out, tap Lessons, tap All words, pinch back.
  5. Word list on Lessons: type, pick, close.
  6. Reduce Motion and VoiceOver.
- [ ] **Step 5: ADR 0031 and commit:** "Deck: Lessons collection on first start (ADR 0031)". Ask the user to run `/review-animations`.

---

## Part B: Gesture stage on a Gestures page

### Task B1: Pick the page layout (HTML, user decides)

**Files:**
- Create: `docs/explorations/gestures-page-picker.html` (built like `gesture-hints-picker.html`, with parts rendered from SwiftUI through `docs/explorations/gesture-hints/render-main.swift`)

- [ ] **Step 1:** Build three different layouts inside today's Menu sheet (`BottomSheet`, `SheetHeader`, `MenuRow`):
  - **Stage + list:** one large stage at the top, the six rows below it, and a tap on a row plays that gesture.
  - **Pages:** one gesture per page at card scale, swipe between them, with the stage filling the page.
  - **Rows:** every row has its own tiny looping stage that plays only while on screen.
- [ ] **Step 2:** Show it with `html_preview` and `html_render`, and ask the user to pick. **Stop here until they do.** Record the pick at the top of Task B4.

### Task B2: Stage scripts

**Files:**
- Create: `app/Vocab/StageScript.swift`
- Test: `app/Tools/checks/StageCheck.swift`

**Interfaces:**
- Consumes: `DeckGesture` (compile `LessonPlan.swift` alongside).
- Produces:
  - `struct StagePose: Equatable, Sendable { var cardOffset: CGSize; var cardScale: CGFloat; var counterPressed: Bool; var titlePressed: Bool; var fingers: [StageFinger]; static let rest }`
  - `struct StageFinger: Equatable, Sendable { var point: CGPoint; var down: Bool }`
  - `enum StageCurve: Sendable { case easeInOut, easeOut, spring(Double), hold }`, where easeInOut is `(0.77, 0, 0.175, 1)`, easeOut is `(0.23, 1, 0.32, 1)`, and the spring is critically damped with ω = 2π / duration.
  - `struct StageBeat: Sendable { let to: StagePose; let duration: Double; let curve: StageCurve }`
  - `struct StageScript: Sendable { let beats: [StageBeat]; var length: Double; func pose(at t: Double) -> StagePose; static func script(for: DeckGesture) -> StageScript }`. `t` wraps by `length`.
  - `enum StageMetrics { static let design = CGSize(width: 375, height: 812); static let card = CGRect(x: 24, y: 122, width: 327, height: 458) }`, so the stage is drawn at phone size and then scaled.

- [ ] **Step 1: Write the failing check** with:
  - `scriptsLoopAtRest`: for every `DeckGesture`, `pose(at: 0) == .rest` and `pose(at: length − 0.0001)` is within 0.5 pt / 0.005 of `.rest`.
  - `noFrameJumps`: sampled every 1/120 s, `cardOffset` never changes by more than 24 pt and `cardScale` by more than 0.02 between samples.
  - `lengthsAreCalm`: every `length` is between 2.4 and 4.0 s.
  - `askReachesCommit`: the `.ask` script's lowest `cardOffset.height` is ≤ −170. `collectReachesCommit`: the `.collect` script's highest is ≥ 110.
  - `pinchUsesTwoFingers`: the `.collections` script has two fingers while `cardScale < 1`.
- [ ] **Step 2: Run it and see it fail.** `SRC="LessonPlan.swift app/Vocab/StageScript.swift"`, `CHECK=StageCheck.swift`.
- [ ] **Step 3: Implement.** Port the six motions from the Coach steps in `gesture-hints/page.src.html` (`STEPS`): finger in, pull to past commit, hold 0.25–0.32 s, return, finger out, then rest so the loop has a pause.
- [ ] **Step 4: Run the check.** Expected: `PASS`.
- [ ] **Step 5: Commit**: "Stage: scripts that give a deck pose at any time".

### Task B3: GestureStage view

**Files:**
- Create: `app/Vocab/GestureStage.swift`
- Create: `app/Vocab/DeckHints.swift`, moving `collectHint` and `askHint` out of `DeckView.swift:963-1000` as `CollectHint(progress:armed:gone:)` and `AskHint(progress:armed:gone:)`, so the deck and the stage draw the same code
- Modify: `app/Vocab/DeckView.swift` to use the moved hints

**Interfaces:**
- Consumes: `StageScript`, `StagePose`, `StageMetrics`, `DeckGesture`.
- Produces: `struct GestureStage: View { init(gesture: DeckGesture, playing: Bool) }`.

- [ ] **Step 1: Move the hints** with no change in look. Install on the phone and compare a recorded pull down and pull up against `dev` frame by frame. Expected: identical.
- [ ] **Step 2: Build `GestureStage`.** It uses `TimelineView(.animation(paused: !playing))` and draws `pose(at:)` at `StageMetrics.design`, scaled to fit with `scaleEffect`. It uses the real `CardFace(title: "Halcyon", definition: "Calm, happy and peaceful.")`, `CollectHint`/`AskHint` driven from `cardOffset` (with the deck's own thresholds), the counter text "1/24" (34 pt bold, `ink3` total), the title "All words", the Study capsule, and a finger. The finger is a 44 pt circle filled with white at 0.18 alpha, or 0.34 while `down`, with no stroke. It is clipped to `Theme.cardShape`-style continuous corners on a `Theme.page` fill.
- [ ] **Step 3: Reduce Motion.** Show the script's key poses (beat ends) as stills, crossfading every 1.2 s, with no movement.
- [ ] **Step 4: Checks and commit**: "Stage: GestureStage draws scripts with the real deck parts".

### Task B4: Gestures page in Menu

**Files:**
- Modify: `app/Vocab/MenuView.swift` (`Page` enum `:19`, `menu` `:52`)
- Create: `docs/adr/0031-gesture-stage.md`, plus a README row

**Interfaces:**
- Consumes: `GestureStage`, `DeckGesture` (`actionName`, `gestureName`), `lessonsDone`.

- [ ] **Step 1:** Add `case gestures` to `Page`, and a "Gestures" `MenuRow` under the Collections row with a chevron (outline symbol `hand.draw`). The page header is `SheetHeader(leading: .back, title: "Gestures")`.
- [ ] **Step 2:** Build the layout picked in Task B1. Rows read `actionName` with `gestureName` in `ink4` on the right. A stage plays only while it is on screen and the sheet is open.
- [ ] **Step 3:** The last row is "Show lessons again". It sets `lessonsDone = false`, sets the deck scope to All words, and closes the menu, and the deck starts lesson 1.
- [ ] **Step 4: Phone.** Record and check:
  1. Each stage loops with no snap at the seam.
  2. Scrolling past a stage pauses it.
  3. With Reduce Motion on, the stills step between key poses.
  4. "Show lessons again" lands on lesson 1.
- [ ] **Step 5: ADR 0031.** Record why it uses Stageshow's model in SwiftUI and not videos (live parts, exact colours, no re-recording when the UI changes) and what the stage's rules are. Commit: "Menu: Gestures page with live gesture stages (ADR 0031)". Ask the user to run `/review-animations`.
