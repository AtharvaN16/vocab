# Edit definitions and usage Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Let the word page's Edit remove, add, AI-write and reorder definitions, and remove and reorder usage examples.

**Architecture:** `Word` gains an optional curated list (definitions + examples, each with an id), nil until the first edit, which then becomes the only source for that word. One accessor gives every caller the definitions to show. The word page's Definitions and Usage pages swap to a reorderable list in edit mode.

**Tech Stack:** SwiftUI, SwiftData (iOS 26, Swift 6, MainActor default), FoundationModels/Groq via `Explainer`.

**Spec:** `docs/superpowers/specs/2026-11-24-edit-definitions-usage-design.md`

## Global Constraints

- No test target exists; each task is verified by `xcodebuild … build` succeeding, the whole by install + launch on the phone (devicectl), checking first that no other session is building.
- Remove × is grey (`Theme.control` circle, `.ink3` glyph), like Similar words' removable pills. No red.
- Motion: blur/opacity transitions, `.strongEaseOut(0.25)` / ~0.3s springs, no bounce on rows.
- Edit-mode row type ≈ 20 pt semibold; drag handle `line.3.horizontal` in `.ink4`.
- AI adds at most 2 definitions per tap, plain English, not duplicating listed ones.

## Review Focus

- A word that has never been edited must look exactly as before (ranked top three, first examples).
- Removing the last definition: the page shows "No definition yet." and the card shows the word alone; nothing crashes.
- Removing every example: the Usage page disappears; if you were on it in edit mode, the page moves to Definitions.
- Old Wiktionary data refetched by `loadDetails` must never overwrite a curated word.
- AI engine set to Templates (no AI) or unavailable: the AI row says it couldn't write one; nothing is added.

---

### Task 1: Curated list on `Word`

**Files:**
- Modify: `app/Vocab/Models.swift`
- Modify: `app/Vocab/Theme.swift` (CardFace), `app/Vocab/StudyCard.swift`, `app/Vocab/DeckView.swift:481`

**Interfaces:**
- Produces:
  - `struct CuratedSense: Codable, Hashable, Identifiable { var id: UUID; var partOfSpeech: String; var definition: String }`
  - `struct CuratedExample: Codable, Hashable, Identifiable { var id: UUID; var text: String; var senseID: UUID }`
  - `struct Curated: Codable, Hashable { var senses: [CuratedSense]; var examples: [CuratedExample] }`
  - `Word.curatedData: Data?` (stored), `Word.curated: Curated?` (get/set, JSON)
  - `Word.shownSenses(tags: [SenseTag]?) -> [Sense]` — curated senses (examples attached by senseID, in usage order) when curated, else `SenseRanker` primary + up to 2 others, exactly as `WordDetailView.chunks` builds them today
  - `Word.primaryDefinition: String?` — first of `shownSenses(tags: details?.senseTags)`
  - `Word.curate(tags: [SenseTag]?) -> Curated` — returns `curated` or a snapshot of `shownSenses` (each sense's first example only)
  - `Word.facts` uses `shownSenses` when curated

- [ ] **Step 1:** Add the types and members above. `curatedData` optional, so the SwiftData migration is lightweight.
- [ ] **Step 2:** Replace `SenseRanker.primary(word.senses, tags: word.details?.senseTags)?.definition` with `word.primaryDefinition` in CardFace, StudyCard (2 places if present) and DeckView's delete copy.
- [ ] **Step 3:** Build. Expected: BUILD SUCCEEDED.

### Task 2: Word page reads the curated list; editable Definitions and Usage

**Files:**
- Modify: `app/Vocab/WordDetailView.swift`

**Interfaces:**
- Consumes: Task 1's `shownSenses`, `curate`, `curated`.
- Produces: `private func mutate(_ change: (inout Curated) -> Void)` — snapshots on first edit, applies, writes `word.curated`, saves, inside `withAnimation(.strongEaseOut(0.25))`.

- [ ] **Step 1:** `chunks` builds Definitions from `word.shownSenses(tags:)`; Usage from the curated examples in their own order (letter = index of its sense) when curated, else as today.
- [ ] **Step 2:** `editable` returns true for `.definitions` and `.usage` too. In edit mode those pages render an edit list instead of the big text: a `List` with `.onMove`, `.environment(\.editMode, .constant(.active))`, `.deleteDisabled(true)`, plain style, hidden background, no separators; each row = grey × button (removes via `mutate`) + text (20 pt semibold, `.ink3`, examples in quotes with their letter). Removing a sense also removes its examples.
- [ ] **Step 3:** Definitions edit list ends with an outlined "Add a definition" row that becomes a multi-line `TextField` (axis vertical, return submits, reuses `fieldFocused`); submit appends a `CuratedSense(partOfSpeech: "")`.
- [ ] **Step 4:** If the current page id disappears from `chunks` (all examples removed), fall back to `Chunk.meaningID`.
- [ ] **Step 5:** Build. Expected: BUILD SUCCEEDED.

### Task 3: Write with AI

**Files:**
- Modify: `app/Vocab/WordDetailView.swift`
- Modify: `app/Vocab/Explainers.swift` (prompt only)

**Interfaces:**
- Consumes: `Engine.resolve(_:groqKey:groqModel:)`, `@AppStorage("engine"|"groqKey"|"groqModel")`, `Explainer.respond`.
- Produces: `enum DefinitionPrompt { static let instructions: String; static func user(word: String, existing: [String]) -> String; static func parse(_ text: String, existing: [String]) -> [String] }` — at most 2 lines, trimmed of bullets/numbers/quotes, case-insensitive dedupe against existing.

- [ ] **Step 1:** Add `DefinitionPrompt` (short plain-English definitions, one per line, no labels, no quotes, no preamble; differ from existing).
- [ ] **Step 2:** A "Write with AI" row (sparkle icon) last in the Definitions edit list. States: idle, working (label "Writing…", row dimmed, not tappable), failed ("Couldn't write one. Tap to try again."). Templates engine → failed. Results appended via `mutate`.
- [ ] **Step 3:** Build, install, launch on phone. Expected: BUILD SUCCEEDED, app launches.
- [ ] **Step 4:** Commit spec, plan and code on `dev`.
