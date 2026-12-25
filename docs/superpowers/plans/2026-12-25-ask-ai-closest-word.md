# Ask AI for the closest word: plan

**Goal:** in translate mode, a word without a dictionary match gets "Ask AI", which opens a card with the closest word.

**Spec:** `docs/superpowers/specs/2026-12-25-ask-ai-closest-word-design.md`. The user said "ok build" on 2026-12-25; built in one session in the worktree `closest-word`.

**Constraints:** no comments in `app/` (ADR 0001), colours only from `Theme`, no real AI in tests, no window or simulator on the Mac, one build at a time.

## Tasks

- [x] **1. Suggestions to one entry.** `ClosestWord.swift`: `ClosestWordPrompt.instructions(for:foreign:example:)`, `.user(_:foreign:in:)`, `.parse(_:language:)`; `ClosestWord.find(_:foreign:in:ask:look:) -> ForeignEntry?`, `.hint(_:among:tags:)`, `.message(for:)`. Test: `ClosestWordTests`.
- [x] **2. Is there an AI?** `Engine.working(_:)` and `Engine.forClosestWord()`. Templates, an empty key and a phone without Apple Intelligence give nil.
- [x] **3. The pill.** `Keep.ask`, a lilac face in `AddPill`; `SearchView.translate` sets it with "No dictionary match", `SearchView.askClosest` opens `SearchPick(asked:)`.
- [x] **4. The card.** `SearchWordStage.loadClosest`, the title swap, "closest to …", no "Ask AI" on a card without a word.
- [x] **5. Records.** ADR 0036 and its count in the ADR README.

## Review focus

- The AI writes articles, numbers, bold marks, an English word, or the same word three times.
- The AI's meaning is a list ("mysterious, inexplicable"); the card must show the matching dictionary meaning, not the first one.
- Every suggestion is missing from the dictionary.
- The connection drops between the AI's answer and the dictionary.
- The user closes the card, or types again, while the AI is thinking.
