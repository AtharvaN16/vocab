# Word Page Revisions Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add pronunciation-on-tap with an American/British setting, an AI-written Origin section with same-root words, an Ask AI ending that lifts the page, a forming card for unsaved words, a downward loop, and the edit-mode fixes (undo, × only, tap-to-rewrite, grouped examples).

**Architecture:** The rules with real logic live in new Foundation-only files (`Respelling.swift`, `Curated.swift`, `Origin.swift`). Each is checked by a standalone `swiftc` check program under `app/Tools/checks/`, because the app has no test target. The UI changes extend `WordDetailView.swift` in place, reusing its existing pills, `aiButton`, `ReorderList` and motion constants. The deck's Ask host and Search's `SearchWordStage` are reused, not copied.

**Tech Stack:** SwiftUI, SwiftData, AVFoundation (iOS 26, Swift 6, MainActor default isolation), `Explainer` (FoundationModels/Groq).

**Spec:** `docs/superpowers/specs/2026-12-02-word-page-revisions-design.md` (prototype: `docs/explorations/word-detail-ux-review.html`)

## Global Constraints

- There is no test target. Pure logic is verified by check programs: `swiftc -parse-as-library <files> -o "$T/check" && "$T/check"` prints `PASS` and exits 0. `T` is the session scratchpad. Everything else is verified by a build that succeeds, from `app/`:
  `xcodebuild -project Vocab.xcodeproj -scheme Vocab -destination 'generic/platform=iOS' -derivedDataPath "$T/dd" build`. It must end with `** BUILD SUCCEEDED **`.
- Before any build or install, run `pgrep -fl "xcodebuild|devicectl"`. If another session is building to the phone, wait. Never fall back to a simulator.
- **No commits unless the user asks.** `WordDetailView.swift` and other files already hold other sessions' uncommitted work.
- Type is SF Pro only, monochrome. Colour is for destructive actions only, plus Write with AI's purple sparkle (`SmallAction.aiPurple`) and the motifs. Icons are outline strokes.
- Motion uses the page's three values: `move = .spring(duration: 0.3, bounce: 0)`, `change = .strongEaseOut(0.25)`, and `.strongEaseOut(0.2)` fades. Entrances blur in (`soft`/`SoftFocus`). With Reduce Motion, use opacity only.
- Exact copy: "No word origin yet.", "Same root", "If you are looking to use this word in a specific way,", "Ask AI", "Pronunciation", "American", "British", "Removed “‹x›”", "Undo".
- Ask lift values come from the deck: park spring `.spring(duration: 0.45, bounce: 0)`, peek 44 pt, gap 12 pt. Commit to close when the drag passes 110 pt with velocity above −300, or when the downward flick is over 700 pt/s. Rubber band limit is 60.

## Review Focus

- **A word with no IPA, or a heteronym with several Pronunciation sections ("read", "tear"):** the voice still plays. No line shows when there's no IPA, and only the first section is used. *Checks: Task 1 `noIPA`, `firstSectionOnly`.*
- **The AI answers in the wrong shape, or the engine is Templates:** nothing is saved and the error line shows. Relatives drop the word itself, duplicates, and phrases of more than 3 words. *Checks: Task 7 `garbageReturnsNil`, `relativesFiltered`.*
- **Undo after a later edit:** any further edit dismisses the pending Undo, so a snapshot can never wipe newer work. *Test in Task 5 step 4.*
- **Next tapped twice fast on the last section, or a manual scroll that rests on the loop copy:** the page always ends on the real first section, with one haptic tick. *Test in Task 11 step 3.*
- **While Ask is lifted, a drag down on the peeking page:** it lowers the page back to rest and never closes the whole word page. *Test in Task 9 step 4.*

---

### Task 1: Respelling and per-accent IPA (pure)

**Files:**
- Create: `app/Vocab/Respelling.swift`
- Create: `app/Tools/checks/RespellingCheck.swift`
- Modify: `app/Vocab/WordDetails.swift` (fields at :5-21, `structured` at :159-172)

**Interfaces:**
- Produces:
  - `nonisolated enum SpeechAccent: String, CaseIterable, Sendable { case american, british }` with `var language: String` (`"en-US"` / `"en-GB"`), `var title: String` ("American" / "British"), and `static var current: SpeechAccent`, read from `UserDefaults` key `"speechAccent"`, defaulting to `.american`.
  - `nonisolated struct Respelling: Equatable, Sendable { let syllables: [String]; let stressed: Int? }`, with `var text: String`: the syllables joined by "-", the stressed one uppercased.
  - `nonisolated enum Pronunciation { static func respell(_ ipa: String, accent: SpeechAccent) -> Respelling?; static func ipas(inSection body: String) -> (us: String?, uk: String?) }`
  - `WordDetails` gains `var ipaUS: String?`, `var ipaUK: String?`, `var pronunciationsChecked: Bool?`, and `func ipa(for: SpeechAccent) -> String?`. That returns the accent's own IPA, else the other accent's, else the legacy `ipa`.

- [ ] **Step 1: Write the check program** `RespellingCheck.swift` (`@main struct RespellingCheck`, a `check(_ name:, _ got:, _ want:)` helper that prints failures and exits 1, `PASS` at the end):
  - `respell("/loʊˈkweɪʃəs/", .american).text == "loh-KWAY-shuhs"`
  - `respell("/ləʊˈkweɪʃəs/", .british).text == "loh-KWAY-shuhs"`
  - `respell("/ˈwɔtəɹ/", .american).text == "WAW-ter"`; `respell("/ˈwɔːtə/", .british).text == "WAW-tuh"`
  - `respell("/ˈɡæɹələs/", .american)?.stressed == 0`
  - optional sounds dropped: `respell("/ˈɪntɹ(ə)stɪŋ/", .american)?.syllables.count == 3`
  - unknown symbols ignored, and empty or garbage input → `nil`: `respell("", .american) == nil`
  - `noIPA`: `ipas(inSection: "* {{audio|en|x.ogg}}")` → `(nil, nil)`
  - *loquacious* section (copy the wikitext from the spec's research: an RP line, then a US line with `enPR …|a=US` and an unlabelled IPA) → `us == "/loʊˈkweɪʃəs/"`, `uk == "/ləʊˈkweɪʃəs/"`
  - an unlabelled single IPA line fills both slots
  - `firstSectionOnly`: belongs to the `WordDetails` wiring and is checked in step 5.

- [ ] **Step 2: Run it and confirm it fails to compile** (`Pronunciation` isn't defined yet).
  `swiftc -parse-as-library app/Vocab/Respelling.swift app/Tools/checks/RespellingCheck.swift -o "$T/rc" && "$T/rc"`

- [ ] **Step 3: Implement `Respelling.swift`** (Foundation only). The algorithm:
  ```
  1. Take the first /…/ or […] span. Drop "(…)" optional groups, combining marks (U+0300–036F),
     tie bars and "ː"→ keep as length on the previous vowel.
  2. Tokenise greedily, longest first: diphthongs eɪ aɪ aʊ ɔɪ oʊ əʊ ɪə ɛə ʊə; r-coloured əɹ ɚ ɝ ɜɹ ɑɹ ɔɹ ɪɹ ɛɹ ʊɹ
     (US only: they absorb the following ɹ); long vowels iː uː ɑː ɔː ɜː; affricates tʃ dʒ; then single symbols.
  3. Syllables: ˈ ˌ and . are hard boundaries; ˈ marks the next syllable as stressed. Between two vowel
     tokens with no boundary, one consonant goes to the next syllable; with two or more, the last
     one goes to the next syllable, unless the last two are a legal onset (pl pr bl br tr dr kl kr gl gr
     fl fr θr ʃr sp st sk sm sn sl sw tw kw), in which case both do.
  4. Map tokens:
     vowels  æ a | ɑ ɑː ah | ɒ o | ɔ ɔː aw | ə ʌ uh | ɛ e e | ɪ i | i iː ee | ʊ uu | u uː oo
             eɪ ay | aɪ eye | aʊ ow | ɔɪ oy | oʊ əʊ oh | ɜː ɜ ɝ ɚ əɹ ur→"er" when unstressed | ɪə ɪɹ eer
             ɛə ɛɹ air | ʊə ʊɹ oor | ɑɹ ar | ɔɹ or
     consonants p b t d k ɡ/g f v s z h m n l w as is; j y; ɹ r → r; θ ð th; ʃ sh; ʒ zh; tʃ ch; dʒ j;
             ŋ ng; ɾ d; ʔ t; x kh; ɫ l; ç h
     A final unstressed ə in British stays "uh".
  ```

- [ ] **Step 4: Run the check program.** Expected: `PASS`.

- [ ] **Step 5: Wire up `WordDetails`.** Add the three fields and `ipa(for:)`. In `structured`, find the first section whose heading starts with "Pronunciation" and call `Pronunciation.ipas(inSection:)` on it. Set `ipaUS`, `ipaUK` and `pronunciationsChecked = true`, and keep setting the legacy `ipa` as today. Build: `** BUILD SUCCEEDED **`.

### Task 2: Voice follows the accent setting

**Files:**
- Modify: `app/Vocab/Theme.swift:299-307` (`Speaker`)
- Modify: `app/Vocab/MenuView.swift` (new section after Accent, around :68; picker modelled on `appearancePicker` :236)

**Interfaces:**
- Consumes: `SpeechAccent` (Task 1).
- Produces: `Speaker.say(_ text: String, onStart: (() -> Void)? = nil, onFinish: (() -> Void)? = nil)`. Existing callers keep compiling. A `final class SpeakerDelegate: NSObject, AVSpeechSynthesizerDelegate` forwards `didStart`/`didFinish`/`didCancel` (cancel counts as finish) to the latest callbacks.

- [ ] **Step 1: Pick the voice** in `Speaker.say`. Filter `AVSpeechSynthesisVoice.speechVoices()` to `language == SpeechAccent.current.language`. Take the highest `quality` (`.premium` > `.enhanced` > `.default`). Fall back to `AVSpeechSynthesisVoice(language:)`.
- [ ] **Step 2: Add the setting.** Add `@AppStorage("speechAccent") private var speechAccentRaw = SpeechAccent.american.rawValue`, then `section("Pronunciation") { speechAccentPicker }`. The picker has two pills on the same track as Appearance, with its own `matchedGeometryEffect` id. Picking a side plays the word "pronunciation" in the new voice, so you hear the change.
- [ ] **Step 3: Build.** Expected: `** BUILD SUCCEEDED **`.

### Task 3: Pronunciation line on the word page

**Files:**
- Create: `app/Vocab/PronunciationLine.swift`
- Modify: `app/Vocab/WordDetailView.swift` (`header` :367-395)

**Interfaces:**
- Consumes: `Respelling`, `WordDetails.ipa(for:)`, `Speaker.say(_:onStart:onFinish:)`.
- Produces: `struct PronunciationLine: View { let respelling: Respelling; let lit: Int?; let shown: Bool }`. `lit` is the syllable being spoken (nil means all at rest).

- [ ] **Step 1: Build `PronunciationLine`.** It sets the syllables joined by "-" at 17 pt medium, `.ink3`. The stressed syllable is uppercase and semibold in `.ink2`. While `lit` reaches a syllable, that syllable is `.ink`, crossfading on `.strongEaseOut(0.2)`. It enters with `SoftFocus(rise: -4)` on `change`.
- [ ] **Step 2: Wire up the header.** The word's button calls `Speaker.say(word.text, onStart:, onFinish:)`. On start, set `sayShown = true` (it stays true for the page's life) and step `lit` from 0 up every **0.16 s**; the last syllable holds until finish. On finish, `lit = nil`. Show the line in an `.overlay(alignment: .bottomLeading)` placed inside the header's existing 48 pt bottom gap, so it doesn't shift the layout. Hide it when `respell` is nil. The step timing replaces the spec's "even across the utterance": the length isn't known up front.
- [ ] **Step 3: Build**, then record on the phone: tap the word, step through the frames, and check the syllables light in time with the voice.

### Task 4: Refresh pronunciations for saved words (merge only)

**Files:**
- Modify: `app/Vocab/DeckView.swift` (after `backfillDetails` :1277)

**Interfaces:**
- Consumes: `Wiktionary.details(for:)`, `WordDetails.pronunciationsChecked`.

- [ ] **Step 1: Add `backfillPronunciations()`.** Call it from the same `.task`, after `backfillDetails()`, and honour `-noBackfill`. It loops over words where `details != nil && details?.pronunciationsChecked != true`. For each, fetch, then copy **only** `ipaUS`, `ipaUK` and `pronunciationsChecked = true` into the word's existing `details`. Save, then wait 300 ms between words. If the fetch fails, skip the word and leave it unmarked.
- [ ] **Step 2: Build**, then launch on the phone. After about 30 s, open an old word and tap it: the respelling matches the setting.

### Task 5: Undo toast, and remove only with ×

**Files:**
- Modify: `app/Vocab/Toast.swift`
- Modify: `app/Vocab/WordDetailView.swift` (`removablePill` :726, `remove` :791, the trash `onRemove` closures :974 and :998)

**Interfaces:**
- Produces: `Toaster.show(_ text: String, undo: (() -> Void)?)`. With `undo`, the toast holds **4 s** and shows a trailing "Undo" button; tapping it runs `undo` and dismisses. `Toaster.clearUndo()` drops a pending undo by dismissing an undo toast. `Toast.Equatable` compares by `id` and `text` only.
- Produces (WordDetailView): `private func removing(_ label: String, other: Word? = nil, _ change: () -> Void)`. It snapshots `word.detailsData`, `word.curatedData` and `other?.detailsData`, runs `change`, then shows `Removed “‹label›”` with an undo that restores them under `change` animation and saves. Task 8 adds `word.originData` to the snapshot.

- [ ] **Step 1: Extend `Toaster`/`ToastView`** with the Undo button: ink text, 0.7 opacity, a 44 pt touch area.
- [ ] **Step 2: Make × the only remove target.** `removablePill` becomes a non-button capsule with an × `Button` whose touch area is a 44 × 44 pt frame. The pill itself does nothing in edit mode.
- [ ] **Step 3: Route every removal through `removing`:** pills (pass the linked `other` word), definition trash and example trash. Task 8 adds origin text and relatives.
- [ ] **Step 4: Stop stale undos.** Call `toaster.clearUndo()` at the start of `mutate`, `addCustom`, `addEntry`, `saveRewrite`, reorder moves and `toggleEditing`. Build, then on the phone: remove A, remove B, Undo. B comes back and A stays removed. Remove A, add C, then confirm no Undo is still offered.

### Task 6: Edit rows are tap-to-rewrite; examples are grouped

**Files:**
- Create: `app/Vocab/Curated.swift` (move `CuratedSense`, `CuratedExample` and `Curated` out of `Models.swift:14-40` unchanged)
- Create: `app/Tools/checks/CuratedCheck.swift`
- Modify: `app/Vocab/WordDetailView.swift` (`editRow` :879-912, `usageEditor` :984-1003, `chunks` :452-457, `SidewaysSwipe` closure :165)

**Interfaces:**
- Produces, on `Curated`:
  - `func exampleGroups() -> [(senseID: UUID?, examples: [CuratedExample])]`: one group per sense in sense order (empty groups kept, so each can show its Add), then hand-added examples (`senseID == nil`) last.
  - `var examplesInSenseOrder: [CuratedExample]`, flattened from the groups.
  - `mutating func moveExample(_ id: UUID, toIndexInGroup: Int)`
  - `mutating func addExample(_ text: String, to senseID: UUID?)`

- [ ] **Step 1: Write `CuratedCheck.swift`:**
  - examples stored as [c1, a1, b1, a2] with senses a, b, c → groups `a:[a1,a2] b:[b1] c:[c1]`
  - moving sense c first → `examplesInSenseOrder == [c1, a1, a2, b1]`
  - a nil-sense example sits in the last group
  - `moveExample(a2, toIndexInGroup: 0)` → group a is `[a2, a1]`, other groups unchanged
- [ ] **Step 2: Run it and confirm it fails.** `swiftc -parse-as-library app/Vocab/Curated.swift app/Tools/checks/CuratedCheck.swift -o "$T/cc" && "$T/cc"`
- [ ] **Step 3: Implement**, then run again. Expected: `PASS`.
- [ ] **Step 4: Rebuild `editRow`.** Grip, then the sentence on a plate (`Theme.cardControl`, corner radius 12, 9 × 12 pt padding) that calls `startRewrite` on tap, then the trash on the same line. Remove the pencil. The rewrite field keeps today's `RaisedPlate`.
- [ ] **Step 5: Group `usageEditor` by `exampleGroups()`.** Each group gets a `ReorderList` that reorders within the group via `moveExample`, its letter shown once on the group's first row, and a faint "+ Add" (`SmallAction`-sized, `.ink4`). That Add opens the entry field, and `addEntry(.usage)` calls `addExample(text, to:)`. Keep one Write with AI at the foot. Reading mode (`chunks`) uses `examplesInSenseOrder`.
- [ ] **Step 6: Ignore the sideways swipe while typing.** Return early from the swipe closure when `typingEntry` is true, so it no longer cancels. Build, then on the phone with the keyboard up: type into an example, swipe sideways, and the text is still there.

### Task 7: Origin model and prompt (pure)

**Files:**
- Create: `app/Vocab/Origin.swift`
- Create: `app/Tools/checks/OriginCheck.swift`
- Modify: `app/Vocab/Models.swift` (`Word`: add `var originData: Data?` and computed `var origin: WordOrigin?`, encoded like `curated` at :86)

**Interfaces:**
- Produces:
  - `nonisolated struct WordOrigin: Codable, Hashable, Sendable { var text: String; var relatives: [String] }`. Root words in `text` are wrapped in `*…*`.
  - `nonisolated enum OriginPrompt { static let instructions: String; static func user(word: String, definitions: [String], etymology: String?) -> String; static func parse(_ text: String, word: String) -> WordOrigin? }`
  - The reply format the prompt asks for and the parser reads, as two lines: `ORIGIN: <one or two plain sentences, root words in *asterisks*>` then `SAME ROOT: <comma-separated English words>`.

- [ ] **Step 1: Write `OriginCheck.swift`:**
  - the well-formed *loquacious* reply → `text` starts with "From Latin *loquī*", and `relatives == ["eloquent", "colloquial", "soliloquy"]`
  - `relativesFiltered`: "loquacious" itself, a case-duplicate, and a 4-word phrase are dropped; at most 6 are kept; all lowercased
  - `garbageReturnsNil`: text with no `ORIGIN:` line → nil
  - an `ORIGIN:` line with no `SAME ROOT:` line → an origin with empty `relatives`
  - `user(...)` includes the etymology text when given, and the line "No dictionary history is available." when it's nil
- [ ] **Step 2: Run it and confirm it fails.** Step 3: implement. The instructions say to use the given history as the source of truth for the root and never invent a different one, and to name only real, common English words that share that root. Step 4: run again. Expected: `PASS`.
- [ ] **Step 5: Add the model fields, then build.** Expected: `** BUILD SUCCEEDED **` (an optional attribute migrates by itself).

### Task 8: Origin section, and Write with AI on empty sections

**Files:**
- Modify: `app/Vocab/WordDetailView.swift`: `Chunk.Kind` (:425), `chunks` (:442), `chunkView`, `Relation` (:422), `AITarget` (:92), `writeWithAI` (:1100), `pills`, `remove`, `commit` (:1598), `motif(for:)` (:1308), empty notes (:535, :705)

**Interfaces:**
- Consumes: `WordOrigin`, `OriginPrompt`, `removing` (Task 5).
- Produces: `Chunk.Kind.origin(WordOrigin?)` with id `"origin"` and title "Origin". `Relation.roots` and `AITarget.origin`. `private func keep(_ words: [String], in kind: Relation)` is factored out of `keepSuggestions`.

- [ ] **Step 1: Add the Origin chunk last.** When empty, it shows `emptySectionNote("No word origin yet.")`. When written, it shows the text in page type with `*…*` spans in `.ink` semibold, then "Same root" (15 pt, `.ink4`), then `pills(origin.relatives, kind: .roots)`. Motif: use `nil` until one is designed (no new motif in this plan).
- [ ] **Step 2: Handle `.roots` everywhere a `Relation` is switched on.** `remove` edits `word.origin.relatives` with no back-link. `commit` doesn't write a back-relation (`linksOut` only). In edit mode there's no Add pill for roots, just Write with AI.
- [ ] **Step 3: Write `.origin` in `writeWithAI`.** It calls `OriginPrompt` with `details?.etymology`. On a successful parse, `word.origin = …` under `change`. On nil, `fail()`.
- [ ] **Step 4: Edit mode for Origin.** Add `word.originData` to the `removing` snapshot. The text is an `editRow` (tap to rewrite, trash through `removing`). The relatives are removable pills. Write with AI writes the whole origin again.
- [ ] **Step 5: Write with AI on every empty section while reading.** Every empty reading-mode section (definitions, usage, synonyms, antonyms, origin) shows `aiButton(target, big: false)` under its empty note. In reading mode, relation words go straight in through `keep(_:in:)` instead of `dealIn`. Build, then on the phone: write an origin, hold-add a same-root word, and Undo-remove one in edit mode.

### Task 9: Ask lifts the page, and the page ends with Ask AI

**Files:**
- Modify: `app/Vocab/WordDetailView.swift` (`body` :140-214, the last chunk's footer)

**Interfaces:**
- Consumes: `AskPanel(word:opening:revealed:onPull:onPullEnd:onClose:)`.
- Produces: `@State askOpen`, `@State askOffset: CGFloat`, `@State askQuestion: String?`, and `private func openAsk(asking: String?)`.

- [ ] **Step 1: Host Ask under the page.** Wrap the body in a `ZStack(alignment: .top)`: `AskPanel` behind (`.padding(.top, 44 + 12)`, offset and opacity following progress, as in `DeckView.askPanel`), and the existing page in front with `.offset(y: askOffset)`. The park distance is the page height minus the safe top minus the 44 pt peek. `openAsk` sets `askQuestion` and `askOpen`, then animates `askOffset` to the park distance with `.spring(duration: 0.45, bounce: 0)`.
- [ ] **Step 2: Close it.** Port `pullAsk`/`releaseAsk`/`closeAsk`/`rubberBand` from `DeckView.swift:699-733` with the constants above. Tapping the peeking page calls `closeAsk`.
- [ ] **Step 3: Add the ending.** At the foot of the last chunk, reading mode only, add 56 pt of space, then the line "If you are looking to use this word in a specific way," in page type `.ink3`, then a `SmallAction(systemImage: "sparkle", title: "Ask AI", tint: SmallAction.aiPurple)` button that calls `openAsk(asking: nil)`.
- [ ] **Step 4: Guard the gestures.** Set `.interactiveDismissDisabled(editing || askOpen || askOffset != 0)`, and turn off the bottom bar, the sideways swipe and Edit while Ask is up. On the phone: open Ask and drag the peek down. The page returns and the word page stays open. Drag again from rest and the word page closes as today.

### Task 10: Unsaved words form their card

**Files:**
- Modify: `app/Vocab/WordSheet.swift` (`SearchWordStage` :158-289)
- Modify: `app/Vocab/WordDetailView.swift` (`HoldToAdd` :1916, `pills`, `commit` :1598)

**Interfaces:**
- Consumes: `openAsk(asking:)` (Task 9).
- Produces:
  - `SearchWordStage` gains `var onAdded: (Word) -> Void = { _ in }`, called after the insert and before the exit.
  - `HoldToAdd` gains `let onTap: () -> Void`.
  - In WordDetailView: `private func link(_ added: Word, kind: Relation?)`, the linking half of `commit`, now shared. `@State stagePick: SearchPick?` plus `stageKind: Relation?`.

- [ ] **Step 1: Add the tap to `HoldToAdd`.** Add `.onTapGesture { onTap() }` next to the long press. Check on the phone that a quick tap only taps and a 1 s hold only adds.
- [ ] **Step 2: Present the stage.** A tap sets `stagePick = SearchPick(text: w)` and `stageKind = kind`. Present it with `.pageOverlay(item: $stagePick) { SearchWordStage(pick:, onAsk:, onDone: { stagePick = nil }, onAdded: { link($0, kind: stageKind) }) }`. `onAsk` ignores Search's question and calls `openAsk(asking: "How is \(w) different from \(word.text)?")` on the same frame the stage starts its `.fade` exit.
- [ ] **Step 3: Build**, then record on the phone: tap a synonym, Add, and the pill turns filled. Tap another, then Ask AI: the card blur, the fog clearing and the page lift all start together.

### Task 11: The page loops downward

**Files:**
- Modify: `app/Vocab/WordDetailView.swift` (`pageStack` :1343-1386, `go` :1397-1415, `bottomBar` :1221, the `sensoryFeedback` on `currentID` :194)

**Interfaces:**
- Produces: `Chunk.loopID = "loop"`, a copy of the first chunk drawn after the last in reading mode only. It takes over the last chunk's tall minimum height.

- [ ] **Step 1: Loop forward from the last chunk.** `go(1)` on the last chunk scrolls to `loopID` with `move`. In the completion, it sets `currentID` to the first chunk's id inside a no-animation transaction. The bottom bar keeps the down chevron and the first chunk's title.
- [ ] **Step 2: Treat the copy as the first chunk.** An `onChange(of: currentID)` that sees `loopID` while no `go` is in flight jumps the same way, for a manual scroll that rests there. The haptic trigger skips the jump from `loopID` to the first chunk.
- [ ] **Step 3: Build**, then on the phone: tap Next three times fast on the last section, and it ends on Definitions with one tick. Scroll by hand to the copy, and it rests on Definitions.

### Task 12: Phone pass

- [ ] **Step 1:** Run `pgrep -fl "xcodebuild|devicectl"`, then build, install and launch on the iPhone (the commands are in memory, "Always build on phone").
- [ ] **Step 2: Record and step through frames for each motion:** pronunciation lighting, the Ask lift and pull-down, the forming card into Ask, the downward loop, and Undo. Check the edit rows and the origin rewrite with the keyboard up.
- [ ] **Step 3:** Try both Light and Dark, both accent settings, and a word with no etymology (Write with AI still writes from the definitions).
- [ ] **Step 4:** Delete recordings and derived data under `$T` when done.
