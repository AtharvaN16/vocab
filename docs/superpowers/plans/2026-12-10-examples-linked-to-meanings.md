# Examples Linked to Meanings Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Every example on a word with meanings is linked to the right meaning. AI-generated examples are linked when they are made, not guessed from a letter in the reply. Examples that ended up without a meaning are sorted once, quietly, and never left orphaned.

**Architecture:** The app decides which meanings get new examples ("slots"). It sends one request per slot and asks only for sentences, so the meaning link comes from the slot itself. `Curated` enforces a single rule: an example has no meaning only while the word has no meanings. When the app has to guess a meaning, it marks the link `guessed`. A background `MeaningSorter` later asks the AI which meaning each guessed example uses. It never moves rows on a screen the user is looking at.

**Tech Stack:** Swift 6 (main-actor default), SwiftUI, SwiftData, the existing `Explainer` streams (Groq / bring-your-own-key / Apple on-device). Logic is checked with standalone `swiftc` programs in `app/Tools/checks/`, as `CuratedCheck.swift` already is, so no simulator is needed.

**Spec:** this plan carries its own decisions (agreed with the user on 2026-12-10, after the option C edit-mode change). Task 6 records them as ADR 0023.

## Decisions

- **The meaning link comes from the slot.** The reply is never asked to carry a letter, and any letter it adds is stripped.
- **No provider-specific structured output.** Five cloud providers plus Apple would each need their own JSON mode. One request per slot needs none.
- **Slot picking for one Generate press (up to 2 sentences, as today):**
  - No meanings: 1 request for 2 sentences, saved with no meaning.
  - 1 meaning: 1 request for 2 sentences, both linked to it.
  - 2 or more meanings: the 2 meanings with the fewest examples (ties go to the earlier meaning), 1 sentence each. Requests run in parallel.
- **Guessed links:** when the word has 2 or more meanings, an example with no meaning, or a meaning that no longer exists, joins the first meaning with `guessed = true`. With exactly 1 meaning, every link is certain and `guessed` is cleared.
- **Sorting guessed links is a background sweep, never live:** it runs when the app becomes active and when a word page closes, skipping the word that is open. At most 10 AI requests per sweep. A failure leaves the word pending, with no toast.

## Global Constraints

- iOS 26.0, Swift 6.0, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`.
- **No comments anywhere under `app/`, including `app/Tools/checks/`** (ADR 0001). `python3 scripts/comment_ratchet.py` and `python3 scripts/design_check.py` must pass before each commit.
- AI copy rules (DESIGN.md): no first person. Failures use the existing toast `"Couldn’t generate. Try again."`. The sweep shows no UI at all.
- Files that are pure logic (`ExampleLinking.swift`, `Curated.swift`) import only `Foundation`, so `swiftc` can compile them alone.
- Check command, used by Tasks 1–3 (`$CHECK` is the check file):
  `swiftc -parse-as-library app/Vocab/Curated.swift app/Vocab/ExampleLinking.swift app/Tools/checks/$CHECK -o "$TMPDIR/chk" && "$TMPDIR/chk"`. It prints `PASS` and exits 0.
- The working tree holds other sessions' uncommitted edits (glow files, `Theme.swift`, ADRs, one line of `WordDetailView.swift`). Each commit stages only its task's files, or only its own hunks via a filtered patch and `git apply --cached`. Never use `git add -A` or `git add -p`. Commit messages end with `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- **Phone:** after each task that changes app code, build and install on the iPhone (UDID `00008030-001651521122802E`) with your own `-derivedDataPath` in the scratchpad. First check `pgrep -x xcodebuild` and `pgrep -x devicectl` are empty, and wait if they're not. Never use a simulator.

## Review Focus

1. **A meaning is deleted or edited while Generate is running.** The sentence for the deleted meaning is dropped and the other one is kept. A sentence for an edited meaning stays linked by id. Test `assembleDropsGoneMeaning` in Task 1.
2. **The AI replies without the word, refuses, or pads** (for example "I can't help with that.", "Sure! Here are…:", or a "(b)" prefix). Nothing that lacks the headword is saved, and a letter prefix is stripped. Tests `parseRejectsRefusal` and `parseStripsLetter` in Task 1.
3. **A word goes from 0 to 2 meanings in one AI step while it already has examples.** All examples show under (a) marked guessed. They are sorted only after the page closes and never move on screen. Test `normalizeZeroToTwo` in Task 2, plus phone check 3 in Task 5.
4. **The sweep runs offline, with the Templates engine, or hits a rate limit.** Nothing changes, the word stays pending, there's no toast, and it retries on the next activation. Phone check 4 in Task 5.
5. **A sort answer names a meaning or example that no longer exists, or the user deleted the example in between.** The answer is ignored. Test `applySortIgnoresVanished` in Task 2.

---

### Task 0: Land the edit-mode change this plan builds on

- [ ] **Step 1:** Ask the user: "OK to commit the option C edit-mode change (examples under each meaning, a plus per meaning, no example grips) before starting?" Wait for a yes.
- [ ] **Step 2:** Commit only this session's hunks:
  - `app/Vocab/ReorderList.swift`, `app/Vocab/Curated.swift`, `app/Vocab/Models.swift`, `app/Vocab/Explainers.swift`, `app/Tools/checks/CuratedCheck.swift`: whole files.
  - `app/Vocab/WordDetailView.swift`: build a patch of `usageEditor`, `meaningHeader`, `startGroupAdd`, `groupAdd`, `hung`, `rowText`/`editRow`/`openRedo`/`RedoFocus` `sub`, `subEditFont`, and the `-demoRedoRow` block. Exclude the other session's one-line hunk, then run `git apply --cached`.
  - Message: `Examples edit mode: examples sit under their meaning, plus per meaning, no grips`.

### Task 1: Pure linking core

**Files:**
- Create: `app/Vocab/ExampleLinking.swift`
- Modify: `app/Vocab/Explainers.swift`: delete `enum ExamplePrompt` (it moves into the new file, rewritten)
- Modify: `app/Vocab/WordDetailView.swift`: make `highlighting(_:in:)` build its regex with `WordForms.regex(for:)`
- Test: `app/Tools/checks/ExampleLinkingCheck.swift`

**Interfaces:**
- Consumes: `Curated`, `CuratedSense`, `CuratedExample` (Curated.swift).
- Produces:
  - `enum WordForms { static func regex(for word: String) -> NSRegularExpression?; static func contains(_ word: String, in sentence: String) -> Bool }`. Moves the forms list that is in `highlighting` today, unchanged.
  - `struct ExampleSlot: Equatable { let senseID: UUID?; let count: Int }`
  - `enum ExampleSlots { static func pick(_ c: Curated, total: Int = 2) -> [ExampleSlot]; static func assemble(_ results: [(slot: ExampleSlot, sentences: [String])], into c: Curated) -> [CuratedExample] }`
  - `nonisolated enum ExamplePrompt { static let instructions: String; static func user(word: String, meaning: String?, otherMeanings: [String], existing: [String], count: Int) -> String; static func parse(_ text: String, word: String, existing: [String], count: Int) -> [String] }`
  - `nonisolated enum MeaningPrompt { static let instructions: String; static func user(word: String, meanings: [String], sentence: String) -> String; static func parse(_ text: String, meanings: Int) -> Int? }`

- [ ] **Step 1: Write `ExampleLinkingCheck.swift`.** Use the `check(_:_:)` helper style from `CuratedCheck.swift`, with these cases:
  - `pickNoMeanings`: `pick(Curated(examples: [x]))` returns `[ExampleSlot(senseID: nil, count: 2)]`.
  - `pickOneMeaning`: with senses `[a]`, the result is `[ExampleSlot(a, 2)]`.
  - `pickFewestFirst`:
    - Senses `[a, b, c]` with examples a×2, b×0, c×1 give `[b, c]`, each with count 1, returned in meaning order: `[ExampleSlot(b,1), ExampleSlot(c,1)]`.
    - With every count equal, the result is `[a, b]`.
  - `assembleDropsGoneMeaning`: results for slots `a` and `b`, with `b` removed from `c.senses`, give only the `a` sentence, linked to `a.id` with `guessed == nil`.
  - `assembleDedupes`: a sentence equal to an existing example (case and punctuation differ) is dropped. The same sentence returned for two slots is kept only once, in the first slot.
  - `parseStripsLetter`: `"(b) The gander hissed at the dog."` gives `["The gander hissed at the dog."]`.
  - `parseRejectsRefusal`: for `word: "gander"`, `"I can't help with that request today."` gives `[]`, and so does `"Sure! Here are two sentences:"`.
  - `parseKeepsInflection`: `"Both ganders hissed at the fox."` is kept.
  - `parseCapsCount`: three valid lines with `count: 1` keep the first only.
  - `meaningParse`: `parse("b", meanings: 3) == 1`, `parse("(c) because…", meanings: 3) == 2`, `parse("d", meanings: 3) == nil`, `parse("I am not sure", meanings: 3) == nil`.
- [ ] **Step 2:** Run with `CHECK=ExampleLinkingCheck.swift`. Expected: it fails to compile because `ExampleSlots` is undefined.
- [ ] **Step 3: Implement `ExampleLinking.swift`.** Exact copy:
  - `ExamplePrompt.instructions`: `"You write natural example sentences that show how a word is used, for a fluent, native English speaker. Each sentence is under 22 words, uses the word exactly once in the meaning you are given, and sounds like something a good writer would say. One sentence per line, no quotation marks, no letters or numbering, no preamble."`
  - `ExamplePrompt.user` builds these lines, leaving out any section that is empty:
    - `Word: <word>`
    - `Meaning to show: <meaning>`
    - `Do not use these other meanings:` followed by `- …` lines
    - `Examples it already has:` followed by `- …` lines
    - `Write <count> new example sentence(s), one per line.` (`sentence` when count is 1)
  - `ExamplePrompt.parse` keeps today's cleanup (bullets, numbering, quotes, `count > 8`, no trailing `:`, dedupe against existing). It also strips a leading `(x)` letter and requires `WordForms.contains(word, in:)`. It returns at most `count` sentences.
  - `MeaningPrompt.instructions`: `"You match an example sentence to the meaning of a word it uses. Reply with the letter of the meaning only."`
  - `MeaningPrompt.user` sends:
    - `Word: <word>`
    - `Meanings:` followed by lines like `(a) …`
    - `Sentence: <sentence>`
  - `MeaningPrompt.parse` takes the first `[a-z]` at the start of the trimmed reply, optionally in brackets, and returns it only if it is less than `meanings`.
  - Point `highlighting` at `WordForms.regex(for:)`.
- [ ] **Step 4:** Run the check again. Expected: `PASS`. Then build for the phone. Expected: `BUILD SUCCEEDED`. (Generate still uses the old call site until Task 3, so update its call to the new `ExamplePrompt.user(word:meaning:nil, otherMeanings:definitions, existing:count:2)` / `parse(_:word:existing:count:2)` to keep it compiling.)
- [ ] **Step 5:** Run the ratchets, then commit the files listed above. Message: `Example linking core: slots, per-meaning prompt, headword check, meaning classifier`.

### Task 2: The meaning rule in `Curated`

**Files:**
- Modify: `app/Vocab/Curated.swift`: add `guessed`; replace `adoptingLooseExamples` with `normalized`; add `applyingSort`
- Modify: `app/Vocab/Models.swift:67-70`: `curated` get **and** set pass through `.normalized`
- Test: `app/Tools/checks/CuratedCheck.swift`

**Interfaces:**
- Produces:
  - `CuratedExample.guessed: Bool?`. It must be optional, so old JSON without the key still decodes.
  - `Curated.normalized: Curated`, `Curated.guessedExamples: [CuratedExample]`, `func applyingSort(_ answers: [UUID: UUID]) -> Curated` (example id → sense id).

- [ ] **Step 1: Add these cases to `CuratedCheck.swift`, replacing the two `adoptingLooseExamples` cases:**
  - `normalizeNoMeanings`: examples stay with no meaning, and `guessed` stays nil.
  - `normalizeOneMeaning`: an example with no meaning and an example with a stale meaning both get `a.id`. Every `guessed` becomes nil, including one that was `true` before.
  - `normalizeZeroToTwo`: senses `[a, b]` with three examples that have no meaning: all get `a.id` with `guessed == true`. Examples that are already linked are unchanged.
  - `applySort`: an answer for a guessed example moves it to `b.id` and sets `guessed` to nil.
  - `applySortIgnoresVanished`: these answers each leave the data unchanged:
    - one for an example id that isn't in the data
    - one naming a sense id that isn't in the data
    - one for an example whose `guessed` is nil
  - `decodesOldJSON`: `{"senses":[],"examples":[{"id":"<uuid>","text":"t"}]}` decodes.
- [ ] **Step 2:** Run with `CHECK=CuratedCheck.swift`. Expected: it fails to compile because `normalized` is undefined.
- [ ] **Step 3:** Implement the three members following the Decisions section. Apply `.normalized` in `Word.curated`'s getter and setter.
- [ ] **Step 4:** Run the check (expected `PASS`), then build for the phone.
- [ ] **Step 5:** Run the ratchets, then commit. Message: `Curated: examples always have a meaning once the word has one; guessed links are marked`.

### Task 3: Generate fills meaning slots

**Files:**
- Modify: `app/Vocab/WordDetailView.swift`, in `writeWithAI(_:)` (around line 1663). `.usage` leaves the shared single-request path and goes through `generateExamples(with:)`.

**Interfaces:**
- Consumes: `ExampleSlots.pick/assemble`, `ExamplePrompt` (Task 1); `Curated.normalized` (Task 2).
- Produces: `private func generateExamples(with explainer: any Explainer)`.

- [ ] **Step 1: Implement `generateExamples`:**
  - Build the slots with `ExampleSlots.pick(editList)`.
  - Run one request per slot in a `withTaskGroup`. Each request reads its stream to the end and parses with that slot's meaning and the other meanings. A request that throws gives an empty result.
  - Keep `AIPacing.holdMinimum(since:)`.
  - At insert time, call `ExampleSlots.assemble(results, into: editList)`. This must use the list as it is now, not the snapshot taken at the start.
  - If the result is empty, call `fail()`. Otherwise use one `writeIn` with all rows in slot order, then `mutate { $0.examples += new }`.
  - Retry, the cloud switch, the Templates guard and `aiSpent` behave as today.
- [ ] **Step 2:** Build, install and launch on the phone. On a word with 2 or more meanings and one meaning without examples, check each of these:
  - Press Generate in the reading view. The empty meaning gets a sentence, and its letter is right in the reading view.
  - Press Generate in edit mode. Each new sentence appears under its meaning in option C.
  - On a word with 1 meaning, both sentences land under it.
  - Delete a meaning during the glow. No sentence appears for it.
  - Put the phone in airplane mode and press Generate. You get the toast `Couldn’t generate. Try again.`.
- [ ] **Step 3:** Run the ratchets, then commit `WordDetailView.swift` hunks only. Message: `Generate writes each example for a chosen meaning`.

### Task 4: Background meaning sort

**Files:**
- Create: `app/Vocab/MeaningSorter.swift`
- Modify: `app/Vocab/DeckView.swift`: on `scenePhase == .active` (it already reads `scenePhase` at line 76) and in `.task`, call `MeaningSorter.sweep`
- Modify: `app/Vocab/WordDetailView.swift`: `.onDisappear`. If `editList.guessedExamples` is not empty, `enqueue(word.text)` and start a sweep.

**Interfaces:**
- Consumes: `MeaningPrompt` (Task 1), `Curated.guessedExamples/applyingSort` (Task 2), `Engine.resolve`.
- Produces: `@MainActor enum MeaningSorter { static func enqueue(_ text: String); static func sweep(_ context: ModelContext, skipping open: String? = nil) async }`.

- [ ] **Step 1: Implement `MeaningSorter`.**
  - **Storage:**
    - The pending word texts, lowercased, go in `UserDefaults` key `meaningSort.pending`.
    - On the first sweep, while `meaningSort.scanned.v1` is false, fetch all words and enqueue any whose `curated?.guessedExamples` is not empty. Then set the flag. This picks up today's orphans, including the user's "perspicuous".
  - **Guards:**
    - A static `running` flag stops two sweeps from overlapping.
    - A static per-launch `tried: Set<UUID>` of example ids stops repeated requests for the same example.
    - `Engine.resolve` must not return `TemplateExplainer`.
  - **Per pending word** (skip `open`; stop after 10 requests in total):
    - Ask `MeaningPrompt` for each guessed example that isn't in `tried` yet, one request at a time.
    - Re-fetch the word, then write `word.curated = word.curated?.applyingSort(answers)` and save.
    - Remove the word from pending when it has no guessed examples left.
    - A thrown error or unparsed reply leaves the example guessed and the word pending.
- [ ] **Step 2:** Build, install and launch on the phone. Check these:
  - "perspicuous" opens with both examples under (a). Close it, return to the deck, and reopen. Each example now sits under the meaning it uses.
  - Rows never move while the page is open.
- [ ] **Step 3:** Run the ratchets, then commit the three files (only `WordDetailView.swift`'s `onDisappear` hunk). Message: `Guessed example meanings are sorted in the background`.

### Task 5: Edge-case pass on the phone

- [ ] **Step 1:** Run each of these on the phone and note the result:
  1. On a word with no meanings, type an example, then add 1 definition by hand. The example sits under it, with no sort request made.
  2. Same start, but press Generate on Definitions (adds 2). The example shows under (a). After closing and reopening the page, it is under the right meaning.
  3. Do check 2 while staying on the page. Nothing moves until you leave it.
  4. Do check 2 in airplane mode. Nothing changes and no toast appears. With the network back, the next return to the deck sorts it.
  5. Delete a guessed example before the sweep runs. There's no crash and the word leaves pending.
  6. Undo a removed definition (toast Undo). Its examples come back under it.
- [ ] **Step 2:** Fix anything that fails in the task that owns it, then re-run that task's check.

### Task 6: Benchmark and decision record

**Files:**
- Create: `app/Tools/checks/ExampleLinkBench.swift`
- Create: `docs/research/results/2026-12-10-example-meaning-links.md`
- Create: `docs/adr/0023-examples-linked-to-meanings.md` (add it to `docs/adr/README.md`)

- [ ] **Step 1: Write the benchmark.** It compiles with `Curated.swift` and `ExampleLinking.swift`.
  - **Words:** a fixed list of 20 words with 2–3 written-out meanings, including gander, perspicuous, sanguine, cleave, sanction, temper, bank, fast, quail, mercurial and 10 more.
  - **Groq calls:** non-streaming `POST https://api.groq.com/openai/v1/chat/completions` with `GROQ_API_KEY` from the environment (`set -a; . app/.env; set +a`). Never print the key. Sleep 0.5 s between calls.
  - **New path:** one slot per meaning with the generator `openai/gpt-oss-20b`, then judge each sentence with `MeaningPrompt` on `llama-3.3-70b-versatile`.
  - **Old path:** today's letter prompt, copied into the bench file. Record whether a valid letter came back, then judge.
  - **Output:** a per-word table plus totals:
    - linked % (new should be 100)
    - headword present %
    - judge agrees with slot %
    - refusals
  - **Pass bar:** new linked = 100%, judge agreement ≥ 90%.
- [ ] **Step 2:** Run it and write the numbers and three sample failures into the results doc. If the pass bar is missed, stop and report to the user before going on.
- [ ] **Step 3:** Write ADR 0023 from the Decisions section above, linking the results doc.
- [ ] **Step 4:** Run the ratchets, then commit the three files. Message: `Benchmark and ADR: examples linked to meanings`.
