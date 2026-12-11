# Backup file and SchemaV1 (Stage A) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** People can back up all their words to a JSON file and restore it, duplicates merge by one set of rules, and the data model is iCloud-ready and frozen as `SchemaV1`. All of it runs on the current free team, with no new entitlements.

**Architecture:** A `Backup.swift` codec turns the SwiftData store into a versioned JSON document and back. A `WordStore.swift` holds find-or-insert and the merge rules, used by import now and by the sync merger in Stage B. `Models.swift` gains CloudKit-legal models (no unique, defaults, optional relationships behind computed wrappers that keep today's names), wrapped in `SchemaV1` with a migration plan, and `VocabStore.swift` builds the container.

**Tech Stack:** Swift 6 (main-actor default), SwiftUI, SwiftData, Swift Testing, XcodeGen.

**Spec:** `docs/superpowers/specs/2026-12-10-icloud-sync-and-backup-design.md` (Stage A = §6 steps 1–3, plus the §5 backup file, §3 merge rules and §1 model).

**Deviation from the spec:** the word page's "re-read before saving" guard (spec, anti-goals) moves to Stage B. With no sync in Stage A, nothing can change a word under an open page.

## Global Constraints

- iOS 26.0, Swift 6.0, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`. The project is generated from `app/project.yml`: edit it and run `cd app && xcodegen generate`, then commit the regenerated `.xcodeproj`.
- **No comments anywhere under `app/`, tests included** (ADR 0001). `python3 scripts/comment_ratchet.py` and `python3 scripts/design_check.py` must pass before each commit.
- **No iCloud, App Group or other new entitlements, and `DEVELOPMENT_TEAM` stays unchanged** (Stage B only). Every `ModelConfiguration` passes `cloudKitDatabase: .none` explicitly.
- UI follows `DESIGN.md`: outline SF Symbols, `Theme` tokens only, no dividers, no colour, today's `MenuRow` look.
- Backup file: name `Vocab-YYYY-MM-DD.json`, `"format": "vocab-backup"`, `"version": 1`, dates ISO 8601 **with fractional seconds** (UTC), Data blobs written as decoded JSON objects (not base64).
- Import merges, never wipes. Unknown `format` or `version > 1` → refuse, write nothing.
- Merge rules (spec §3): survivor = earliest `createdAt`; collections and links union, no self-links; FSRS fields (`stability`, `difficulty`, `due`, `lastReview`, `reps`, `lapses`) taken **all together** from the copy with the latest `lastReview` (nil = never studied, loses to any date); `curatedData`, `mnemonic`, `detailsData`, `originData`, `quizData` keep the survivor's if non-nil, else the first non-nil. Words match by `text`, case-insensitively. Favorites: one survivor (earliest `createdAt`, tie → smallest `persistentModelID` string), union words. Same-name user collections are never merged by the merger. Import matches collections by exact name (Favorites by `isFavorites`).
- The working tree holds the user's unrelated uncommitted edits (`SectionMotif.swift`, `WordDetailView.swift`, ADR 0020, explorations). Each commit stages **only the files its task lists**, with `git add <paths>`, never `git add -A`. Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Simulator:** unit tests run on a simulator named `Vocab Tests` (iPhone 17, iOS 26.3). Create it only after the user has OK'd it, and delete it (`xcrun simctl delete "Vocab Tests"`) plus its DerivedData when the plan is done.
- **Phone:** after app changes, install and launch on the user's iPhone (devicectl). First check no other session is building to the phone. Copy-paste test command used below:
  `xcodebuild test -project app/Vocab.xcodeproj -scheme Vocab -destination 'platform=iOS Simulator,name=Vocab Tests' -only-testing:VocabTests 2>&1 | tail -30`

## Review Focus

1. **Never-studied and built-in dates**: `Date.distantPast` (Favorites `createdAt`, new words' `due`) must survive the round trip unchanged. Test in Task 1.
2. **Restoring the same file twice**: second import adds 0, merges every word, and counts stay identical. Test in Task 3.
3. **Case-only differences** ("Lambent" stored, "lambent" in the file): merged into one word, not added. Test in Task 2.
4. **Dangling or self links** in a file (link to a word not in the file or the store, a word linked to itself): skipped, no crash. Test in Task 3.
5. **Wrong file** (not JSON, a JSON file of another kind, `version: 2`): refused with a message, store unchanged. Test in Task 3.

---

### Task 0: Ask for the simulator

- [ ] **Step 1:** Ask the user: "Unit tests need one simulator ('Vocab Tests', iPhone 17, iOS 26.3). OK to create it now and delete it when this plan is done?" Wait for a yes. If no, stop and report.
- [ ] **Step 2:** `xcrun simctl create "Vocab Tests" "iPhone 17" com.apple.CoreSimulator.SimRuntime.iOS-26-3`. Expected: prints a UDID.

### Task 1: Unit-test target and backup export codec

**Files:**
- Modify: `app/project.yml` (add `VocabTests` target and add it to the `Vocab` scheme's `test.targets`)
- Create: `app/Vocab/Backup.swift`
- Create: `app/VocabTests/BackupExportTests.swift`
- Create: `app/VocabTests/TestStore.swift`

**Interfaces:**
- Produces:
  - `struct VocabBackup: Codable, Equatable { var format: String; var version: Int; var exportedAt: Date; var allWords: AllWordsBackup; var collections: [CollectionBackup]; var words: [WordBackup] }`
  - `struct AllWordsBackup: Codable, Equatable { var sort: String; var order: [String] }`
  - `struct CollectionBackup: Codable, Equatable { var name: String; var isFavorites: Bool; var createdAt: Date; var order: Int; var colorKey: String; var sortKey: String; var wordOrder: [String]; var words: [String] }`
  - `struct WordBackup: Codable, Equatable { var text: String; var createdAt: Date; var senses: [Sense]; var details: WordDetails?; var curated: Curated?; var origin: WordOrigin?; var quiz: [QuizQuestion]?; var mnemonic: String?; var links: [String]; var study: StudyBackup }`
  - `struct StudyBackup: Codable, Equatable { var stability: Double; var difficulty: Double; var due: Date; var lastReview: Date?; var reps: Int; var lapses: Int }`
  - `enum BackupCodec { static let format = "vocab-backup"; static let version = 1; static func snapshot(_ context: ModelContext, allWords: AllWordsBackup, now: Date = .now) throws -> VocabBackup; static func encode(_ b: VocabBackup) throws -> Data; static func decode(_ data: Data) throws -> VocabBackup; static func fileName(for date: Date) -> String }`
  - `enum BackupError: LocalizedError { case notABackup, newerVersion(Int) }` with `errorDescription` "This file isn't a Vocab backup." / "This backup is from a newer version of Vocab. Update the app first."
  - Test helper `func makeTestContext() throws -> ModelContext` (in-memory `ModelContainer` for `Word`, `WordCollection`, `cloudKitDatabase: .none`).

- [ ] **Step 1: Add the target.** In `project.yml`, add target `VocabTests`: `type: bundle.unit-test`, `platform: iOS`, `sources: [VocabTests]`, `dependencies: [{target: Vocab}]`, `configFiles` like `VocabUITests`, settings `PRODUCT_BUNDLE_IDENTIFIER: com.atharvan16.vocab.tests`, `GENERATE_INFOPLIST_FILE: YES`, `TARGETED_DEVICE_FAMILY: "1"`. Add `- VocabTests` under `schemes.Vocab.test.targets`. Run `cd app && xcodegen generate`.

- [ ] **Step 2: Write the failing tests** in `BackupExportTests.swift` (`@MainActor @Suite`):
  - `exportCapturesEverything`: insert word `"lambent"` (one sense, `details.synonyms = ["luminous"]`, `curated` with one sense, `mnemonic = "lamp"`, `stability = 3.5`, `reps = 2`, `lastReview = Date(timeIntervalSince1970: 1_765_000_000.123)`), word `"luminous"` linked from it via `linksOut`, a Favorites collection containing `lambent`, and a user collection `"Literary"` with `wordOrder = ["luminous","lambent"]`. `snapshot(... allWords: .init(sort: "custom", order: ["luminous"]))`. Assert: 2 words, `lambent.links == ["luminous"]` and `luminous.links == []` (each pair once, on the `linksOut` side), study fields equal, `curated`/`details`/`mnemonic` equal, both collections present with their `words` and `wordOrder`, `allWords.order == ["luminous"]`.
  - `roundTripIsExact`: `decode(encode(b)) == b` for that backup, **plus** a word never studied (`due == .distantPast`, `lastReview == nil`) and Favorites with `createdAt == .distantPast` (Review Focus 1).
  - `jsonIsReadable`: the encoded data parsed with `JSONSerialization` has `format == "vocab-backup"`, `version == 1`, and `words[0]["details"]` is a dictionary (not a string).
  - `refusesOtherFiles`: `decode(Data("hello".utf8))` throws `notABackup`; `decode` of `{"format":"other","version":1}` throws `notABackup`; a valid backup re-encoded with `version: 2` throws `newerVersion(2)`.
  - `fileNameUsesDate`: `fileName(for: 2026-12-10 local)` == `"Vocab-2026-12-10.json"`.

- [ ] **Step 3: Run them to see them fail.** Run the test command. Expected: build fails, `VocabBackup` undefined.

- [ ] **Step 4: Implement `Backup.swift`.** `snapshot` reads `Word`s and `WordCollection`s via `FetchDescriptor`, decodes blobs through the existing `Word.senses`-style raw `sensesData` (use the raw decoded `[Sense]`, not the cleaned `senses`, so a restore stores exactly what was saved), `details`, `curated`, `origin`, `quiz` (empty array → `nil`). Words sorted by `createdAt`, collections by `WordCollection.userOrder`. `encode` uses `.prettyPrinted, .sortedKeys` and a custom date strategy with `Date.ISO8601FormatStyle(includingFractionalSeconds: true)` (UTC); `decode` mirrors it, then checks `format`, then `version`. Parse the format/version header before decoding the whole document so a newer version gives `newerVersion`, not a decoding error. Mark the new types `nonisolated` like `Curated`; if `Sense`/`FormOf` block that, mark them `nonisolated` too.

- [ ] **Step 5: Run the tests.** Expected: all `BackupExportTests` pass.

- [ ] **Step 6: Commit** `app/project.yml app/Vocab.xcodeproj app/Vocab/Backup.swift app/VocabTests` (and `app/Vocab/Models.swift` only if `Sense` changed): `"Backup: export all words to a versioned JSON document"`.

### Task 2: Find-or-insert and merge rules

**Files:**
- Create: `app/Vocab/WordStore.swift`
- Create: `app/VocabTests/WordStoreTests.swift`

**Interfaces:**
- Consumes: `makeTestContext()` (Task 1).
- Produces:
  - `WordMerge.take(_ incoming: WordBackup, into survivor: Word)`: the same field rules as `absorb`, applied from a backup value (used by Task 3).
  - `extension Word { static func find(_ text: String, in context: ModelContext) -> Word? }`: case-insensitive match on `text`, earliest `createdAt` if several.
  - `enum WordMerge { static func absorb(_ dup: Word, into survivor: Word, context: ModelContext); static func mergeDuplicateWords(in context: ModelContext, skipping: Set<String> = []) -> Int; static func mergeFavorites(in context: ModelContext) -> Int }`. `skipping` holds lowercased texts on screen. Return values are how many records were deleted. `absorb` applies the rules from Global Constraints, re-points links (never a self-link), and deletes `dup`. Neither function saves; callers save.

Until Task 5 removes `@Attribute(.unique)`, inserting a second word with exactly the same `text` replaces the first one, so duplicate fixtures in this task differ only in case (`"Tacit"` and `"tacit"`). Task 5 adds the exact-text case.

- [ ] **Step 1: Write the failing tests** (`@MainActor @Suite`):
  - `findIgnoresCase`: stored `"Lambent"`; `Word.find("lambent")` returns it (Review Focus 3); `find("lamb")` is nil.
  - `survivorIsOldest`: two `"tacit"` words, created 10 s apart; after `mergeDuplicateWords` one word remains, with the older `createdAt`; returns 1.
  - `studyStateMovesTogether`: older copy `lastReview = day 1, reps 5, stability 9`; newer copy `lastReview = day 3, reps 1, stability 2, due = day 4`. Survivor ends with `reps 1, stability 2, due day 4, lastReview day 3` (all six fields from the day-3 copy). Second case: survivor studied, dup `lastReview == nil` → survivor keeps its own.
  - `blobsPreferSurvivorThenFirstNonNil`: survivor `mnemonic = nil, curated = A`; dup `mnemonic = "m", curated = B` → `mnemonic == "m"`, `curated == A`.
  - `collectionsAndLinksUnion`: survivor in Favorites, linked to `x`; dup in Literary, linked to `y` and to the survivor. Result: in both collections, `linked` = {x, y}, no self-link, dup gone.
  - `skipsOnScreen`: duplicates of `"belie"` with `skipping: ["belie"]` → both remain, returns 0.
  - `favoritesMerge`: two `isFavorites` collections with `createdAt = .distantPast`, words {a} and {b}. After `mergeFavorites`, one remains holding {a, b}; returns 1. Run it twice and the same one survives (stable tie-break).

- [ ] **Step 2: Run to see them fail.** Expected: build fails, `WordMerge` undefined.
- [ ] **Step 3: Implement `WordStore.swift`.** Group words by `text.lowercased()`; within a group, sort by `createdAt` then `persistentModelID` string for a stable survivor.
- [ ] **Step 4: Run the tests.** Expected: Task 1 and Task 2 suites pass.
- [ ] **Step 5: Commit** `app/Vocab/WordStore.swift app/VocabTests/WordStoreTests.swift`: `"Word store: find words case-insensitively and merge duplicates"`.

### Task 3: Import (merge into the store)

**Files:**
- Modify: `app/Vocab/Backup.swift`
- Create: `app/VocabTests/BackupImportTests.swift`

**Interfaces:**
- Consumes: `VocabBackup`, `BackupCodec` (Task 1); `Word.find`, `WordMerge.absorb` (Task 2).
- Produces: `struct ImportResult: Equatable { var added: Int; var merged: Int; var allWords: AllWordsBackup? }` and `enum BackupImporter { static func apply(_ backup: VocabBackup, to context: ModelContext) -> ImportResult }`. `allWords` is non-nil only when the store had no words before the import; the caller applies it to `AllWordsOrder.shared`. Saves the context once at the end.

How `apply` works: for each `WordBackup`, if `Word.find` finds an existing word, `WordMerge.take(backup, into: existing)` (counts as merged); otherwise insert a new `Word` from it (counts as added). Never insert a second `Word` with the same text: `.unique` is still on until Task 5 and would replace the existing word, losing its study state. Collections in the incoming backup are unioned the same way. Links are wired in a second pass, by text, after all words exist; unknown targets and self-links are skipped. Collections are matched by exact name (Favorites by `isFavorites`, via `WordCollection.ensureDefaults` first), created if missing with the file's `order`/`colorKey`/`sortKey`/`wordOrder`, and the file's words are added to them. Existing collections keep their own `wordOrder`/`sortKey`. The importer never deletes anything that isn't a duplicate.

- [ ] **Step 1: Write the failing tests** (`@MainActor @Suite`):
  - `restoresIntoEmptyStore`: build a store like Task 1's fixture, `snapshot`, then `apply` to a fresh context. Then `snapshot` the new store; it must equal the original apart from `exportedAt` (compare with `exportedAt` normalised). `result == .init(added: 2, merged: 0, allWords: original.allWords)`.
  - `restoringTwiceChangesNothing`: `apply` the same backup twice. Second result `added 0, merged 2, allWords nil`; word, collection and Favorites counts unchanged (Review Focus 2).
  - `mergesIntoExistingWords`: store has `"lambent"` studied on day 5; file has `"lambent"` studied on day 2 with a mnemonic. Result: one `lambent`, study from day 5, mnemonic from the file.
  - `skipsBadLinks`: file word `"a"` with `links: ["a", "ghost"]` → `a.linked` is empty, no crash (Review Focus 4).
  - `oneFavorites`: store already has Favorites {x}; file Favorites {y} → exactly one `isFavorites` collection, holding {x, y}.
  - `refusedFileLeavesStoreAlone`: `BackupCodec.decode` of a `version: 2` file throws, and the store's word count is unchanged (Review Focus 5; import is only ever called with a decoded backup).
- [ ] **Step 2: Run to see them fail.** Expected: `BackupImporter` undefined.
- [ ] **Step 3: Implement `BackupImporter.apply`.**
- [ ] **Step 4: Run all `VocabTests`.** Expected: pass.
- [ ] **Step 5: Commit** `app/Vocab/Backup.swift app/VocabTests/BackupImportTests.swift`: `"Backup: restore merges a backup into the store"`.

### Task 4: "Your words" in Settings, then the user backs up their real words

**Files:**
- Modify: `app/Vocab/MenuView.swift` (new section above "Dictionary"; new `notify` parameter)
- Modify: `app/Vocab/DeckView.swift:180` (pass `notify: { toaster.show($0) }`)
- Create: `app/Vocab/BackupDocument.swift`

**Interfaces:**
- Consumes: `BackupCodec`, `BackupImporter`, `ImportResult` (Tasks 1, 3); `AllWordsOrder.shared`.
- Produces: `MenuView(selected:startOnCollections:notify:)` with `var notify: (String) -> Void = { _ in }`; `struct BackupDocument: FileDocument` (`readableContentTypes = [.json]`, wraps `Data`).

- [ ] **Step 1: Build the section.** `section("Your words", footer: "Saved as a file you can keep in Files or iCloud Drive.")` with two `MenuRow`s on `Theme.row` / `Self.rowShape`, `PressStyle(pressedScale: 0.97)`: "Back up words" (`square.and.arrow.up`) opens `.fileExporter` with a `BackupDocument` and `defaultFilename: BackupCodec.fileName(for: .now)`; "Restore from backup" (`square.and.arrow.down`) opens `.fileImporter(allowedContentTypes: [.json])`, reads the file inside `startAccessingSecurityScopedResource()`/`stop…`, decodes, applies, applies `result.allWords` to `AllWordsOrder.shared` if non-nil. Messages via `notify`: export success "Backed up \(n) words"; restore "Restored \(added) new, \(merged) updated" (if both 0, "Nothing new in this backup"); errors use `BackupError.errorDescription`, or "Couldn't read that file." for anything else. The iCloud sentence from the spec's footer waits for Stage B.
- [ ] **Step 2: Build and run the tests.** Run the test command. Expected: pass. Run `python3 scripts/comment_ratchet.py && python3 scripts/design_check.py`. Expected: both pass.
- [ ] **Step 3: Install on the phone and check.** Install and launch. Open Settings and check the section matches today's rows in light and dark mode. Tap "Back up words" and save to Files. Check that the toast shows above the sheet. **If the sheet hides the toast**, show the message as the section's footer for 3 s instead, and note it in the ADR (Task 6). Then "Restore from backup" with that same file: expected "Nothing new in this backup" (or 0 added), and the deck is unchanged.
- [ ] **Step 4: Stop for the user.** Ask the user to tap "Back up words" on their phone and keep the file (Files → iCloud Drive), and tell you the number of words and collections. Record those counts in the task notes. **Do not start Task 5 until the user confirms the file is saved.**
- [ ] **Step 5: Commit** `app/Vocab/MenuView.swift app/Vocab/DeckView.swift app/Vocab/BackupDocument.swift`: `"Settings: back up and restore your words"`. `MenuView.swift`/`DeckView.swift` must contain only this task's changes; check with `git diff --cached`.

### Task 5: SchemaV1, the container, and one way to insert words

**Files:**
- Modify: `app/Vocab/Models.swift` (CloudKit-legal models, `SchemaV1`, `VocabMigrationPlan`)
- Create: `app/Vocab/VocabStore.swift`
- Modify: `app/Vocab/VocabApp.swift` (use `VocabStore.container`)
- Modify: `app/Vocab/BreakUI.swift:48-51` (container via `VocabStore.inMemory()`)
- Modify: `app/Vocab/DeckView.swift` (`debugHooks`: remove `-restoreWords` and `DemoSeed.restore`; seeds use `Word.find`)
- Modify: `app/Vocab/WordSheet.swift:148-156, 275-285`, `app/Vocab/WordDetailView.swift:2184-2189` (use `Word.find` instead of scanning `saved`)
- Create: `app/VocabTests/SchemaTests.swift`

**Interfaces:**
- Consumes: `Word.find` (Task 2).
- Produces:
  - `Word`: `text: String = ""` (no `.unique`), `createdAt: Date = .now`, `sensesData: Data = Data()`; stored relationships renamed with `originalName` so the existing store migrates: `@Relationship(originalName: "collections") var storedCollections: [WordCollection]?`, `@Relationship(deleteRule: .nullify, originalName: "linksOut") var storedLinksOut: [Word]?`, `@Relationship(deleteRule: .nullify, inverse: \Word.storedLinksOut, originalName: "linksIn") var storedLinksIn: [Word]?`. Computed `collections`, `linksOut`, `linksIn: [T] { get { stored ?? [] } set { stored = newValue } }`, so every existing call site compiles unchanged.
  - `WordCollection`: `name: String = ""`, `createdAt: Date = .now`, `@Relationship(inverse: \Word.storedCollections, originalName: "words") var storedWords: [Word]?`, computed `words`.
  - `enum SchemaV1: VersionedSchema` (`versionIdentifier = Schema.Version(1, 0, 0)`, `models = [Word.self, WordCollection.self]`) and `enum VocabMigrationPlan: SchemaMigrationPlan` (`schemas = [SchemaV1.self]`, `stages = []`).
  - `enum VocabStore { static let container: ModelContainer; static func inMemory() -> ModelContainer }`. `container`: `-uiTestStore` → in-memory; DEBUG with `-seedDemo`, `-seedStress` or `-forgetDetails` → a file `debug.store` in Application Support; otherwise the default store URL (`ModelConfiguration().url`, so the existing file is reused). Always `Schema(versionedSchema: SchemaV1.self)`, `migrationPlan: VocabMigrationPlan.self`, `cloudKitDatabase: .none`. If opening the real store fails, `fatalError` with the error, so a failed migration never opens an empty replacement store over the user's file.

- [ ] **Step 1: Write the failing tests** (`@MainActor @Suite`):
  - `schemaIsCloudKitLegal`: `Schema(versionedSchema: SchemaV1.self)` has no entity with a unique constraint (`entity.uniquenessConstraints.isEmpty`), and every relationship of `Word` and `WordCollection` `isOptional` and has an inverse.
  - `wrappersReadAndWrite`: on an in-memory `VocabStore.inMemory()` context, `word.collections.append(c)` puts the word in `c.words`; `a.linksOut.append(b)` shows in `b.linksIn` and in both `linked`.
  - `exactDuplicatesMerge`: two words with `text == "tacit"` can now coexist; `WordMerge.mergeDuplicateWords` leaves one.
  - `noDuplicateOnSecondAdd`: inserting `"Tacit"` then calling the same find-or-insert path `WordSheet` uses for `"tacit"` leaves one word. Expose that path as `static func Word.findOrInsert(_ text: String, senses: [Sense], in: ModelContext) -> (word: Word, inserted: Bool)` in `WordStore.swift`.
- [ ] **Step 2: Run to see them fail.** Expected: `SchemaV1`, `VocabStore`, `findOrInsert` undefined.
- [ ] **Step 3: Implement the model changes, `VocabStore`, `findOrInsert`, and switch the call sites** (`VocabApp` → `.modelContainer(VocabStore.container)`; `BreakUI`; `WordSheet` ×2, `WordDetailView.commit`, `DemoSeed.run`, `StressSeed.run` → `Word.find`/`findOrInsert`). Delete `DemoSeed.restore` and the `-restoreWords` branch.
- [ ] **Step 4: Run all `VocabTests`, the comment ratchet and the design check.** Expected: all pass. Also `grep -rn "restoreWords" app/` → no matches.
- [ ] **Step 5: Upgrade on the phone.** Check nothing else is building to the phone, then install over the existing app (same team, same bundle ID) and launch. Expected: it opens with no crash, and the word and collection counts in Settings match the counts recorded in Task 4. Spot-check 3 words: a curated definition, a link, and a word's next study (Study shows the same due words as before). **If it crashes or counts differ:** stop, don't reinstall again, tell the user, and recover by deleting the app, installing, and "Restore from backup".
- [ ] **Step 6: Commit** `app/Vocab/Models.swift app/Vocab/VocabStore.swift app/Vocab/VocabApp.swift app/Vocab/BreakUI.swift app/Vocab/DeckView.swift app/Vocab/WordSheet.swift app/Vocab/WordDetailView.swift app/Vocab/WordStore.swift app/VocabTests/SchemaTests.swift`, checking `git diff --cached` holds only this task's hunks (`WordDetailView.swift` has unrelated user edits, so stage with `git add -p`): `"Data model: SchemaV1, ready for iCloud, words found case-insensitively"`.

### Task 6: Records, and cleanup

**Files:**
- Create: `docs/adr/0023-icloud-sync-and-backup.md` (format of existing ADRs; Status: Accepted for Stage A, Stage B "Planned")
- Modify: `docs/adr/0008-data-model.md`, `docs/adr/README.md` (index), `app/README.md` (debug flags: `-restoreWords` removed; `-seedDemo`/`-seedStress`/`-forgetDetails` use `debug.store`; unit tests and how to run them), `docs/pre-launch-checklist.md`

- [ ] **Step 1: Write ADR 0023.** Record: backup format and rules (merge-never-wipe, version refusal, readable blobs); merge rules; SchemaV1 and the wrapper names, and that every future model change adds a schema version and stage; `debug.store`; Stage B still to do: iCloud container and App Group on the launch team, CloudKit on, merger on remote changes, All-words order in iCloud key-value storage, word-page re-read before save, accepted sign-out behaviour, and the export → delete → install → import path for the team switch. Plus the toast-or-footer outcome from Task 4.
- [ ] **Step 2: Update ADR 0008.** `Word.text` is no longer unique in the store, and `Word.find`/`findOrInsert` keep it unique; the Favorites guarantee includes `WordMerge.mergeFavorites`; the relationship wrappers.
- [ ] **Step 3: Update the checklist.** Under section 1, note #27 done for Stage A and #26 backup done (sync pending). Under section 5, add "Deploy the CloudKit schema to Production in the CloudKit Console".
- [ ] **Step 4: Commit** those docs: `"Docs: record the backup file and SchemaV1"`.
- [ ] **Step 5: Clean up.** `xcrun simctl delete "Vocab Tests"`. Remove this run's DerivedData folder for `Vocab`. Delete any screenshots or test files made along the way.
