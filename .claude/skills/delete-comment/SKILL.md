---
name: delete-comment
description: Audit and remove code comments under the repo's comment ban. Classifies every comment in the given files (or the files with the most comments left in the ratchet baseline) as tautology, stale, excuse or decision record; deletes them all, files a GitHub issue per excuse, moves decision records into docs/adr/, and lowers the ratchet baseline. Use when asked to delete comments, clean up comments, shrink the comment baseline, or when the comment ratchet fails.
---

# /delete-comment

Source code under `app/` carries no comments (ADR 0001). Decisions live in `docs/adr/`.
Shortcuts that need fixing live in GitHub issues labelled `comment-excuse`. The ratchet in
`scripts/comment_ratchet.py` holds the files that still have comments to a count that can
only fall (`scripts/comment-baseline.json`).

## Input

- Paths given as arguments: process those files.
- No arguments: run `python3 scripts/comment_ratchet.py`; take the files it reports over their
  allowance, then any files listed in `scripts/comment-baseline.json`, most comments first.
- Skip files with uncommitted changes from someone else (`git status --short`); deleting comments
  under work in progress makes merge conflicts. If `dev` moves while you work, rebase, take
  `dev`'s side of each conflict and re-run these steps on that file.

## Steps

1. **Inventory.** `python3 scripts/comment_ratchet.py --list <files>` prints every comment
   with `path:line`. Read each comment *with the code around it*; the category depends on the
   code, not the wording.

2. **Classify each comment** (a run of adjacent `//` or `///` lines is one comment):

   | Category | Test | Action |
   | --- | --- | --- |
   | Tautology | A reader of the code alone (names, types, values, call sites) learns the same thing. Includes `// MARK:` headers, doc comments that restate a property or function name, and "what" narration. | Delete |
   | Stale | Names a symbol, value, file, behaviour or plan that no longer matches the code (`grep` it). | Delete |
   | Excuse | Explains away a shortcut: a workaround, magic delay, hard-coded value standing in for a measurement, duplicated logic, a "for now", a debug hook left in, a layout fudge, a known limitation. The code would be better if the thing the comment excuses were fixed. | Delete, file an issue |
   | Decision record | Records *why* the code is this way when the obvious alternative was rejected, a measured or tuned value with its reason, a platform constraint, or a design rule from the user. Losing it would let someone "simplify" the code into a bug or a regression of taste. | Delete, move into an ADR |

   When torn between tautology and decision record, ask: "Would a careful engineer, reading only
   the code, likely change this and break something or undo a choice?" Yes → decision record.
   When torn between excuse and decision record: if the comment admits the code is a workaround
   for its own design, it is an excuse; if it explains a constraint outside the code's control
   (a SwiftUI or UIKit behaviour, a measured device cost), it is a decision record.

3. **Delete.** Once every comment in a file is classified and recorded, run
   `python3 scripts/comment_ratchet.py --strip <files>`. It removes every comment (keeping code on
   lines that had a trailing one) and tidies the blank lines it leaves. Skim `git diff` for a
   blank line left directly after `{` or before `}` and fix it by hand. Change nothing else: no
   renames, no reformatting, no behaviour changes.

4. **Decision records → ADRs.** Group by subject, not by file: one ADR per component or
   cross-cutting rule (e.g. "Bottom sheet geometry", "Motion timings"). Append to an existing
   ADR on the same subject before starting a new one. Format: `docs/adr/NNNN-kebab-title.md`,
   next free number, using this template:

   ```markdown
   # NNNN. Title

   - Status: Accepted
   - Date: YYYY-MM-DD
   - Code: `TypeName`, `funcName(_:)` in `app/Vocab/File.swift`

   ## Context
   What forces were in play.

   ## Decisions
   - **Short rule.** Why, including the rejected alternative and any measured numbers.
     (`TypeName.member`)

   ## Consequences
   What a future change must keep in mind.
   ```

   Reference code by symbol name, never by line number. Add each new ADR to `docs/adr/README.md`.

5. **Excuses → issues.** One issue per distinct shortcut (merge duplicates across files):

   ```bash
   gh issue create --label comment-excuse \
     --title "<imperative fix, e.g. Replace the 0.4s exit delay in ConfirmModifier with a completion>" \
     --body "<what the code does, where (symbol + file), what the deleted comment said, the proper fix>"
   ```

   Create the label once if missing:
   `gh label create comment-excuse --color c5def5 --description "Shortcut a deleted comment used to excuse"`.

6. **Ratchet.** `python3 scripts/comment_ratchet.py --update` lowers the baseline. It refuses to
   raise a count; never edit the baseline upward by hand to make a check pass.

7. **Verify.** Build the app (`xcodebuild -project app/Vocab.xcodeproj -scheme Vocab
   -destination 'generic/platform=iOS' -quiet build CODE_SIGNING_ALLOWED=NO`), then
   `git diff --stat` and confirm only comment lines (and blank lines next to them) were removed:
   `git diff -U0 -- app | grep '^+' | grep -v '^+++'` should print only lines that lost a
   trailing comment, each identical to its `-` line minus the comment.
   For large batches, split files across parallel subagents (never two on one file); have each
   record its classifications as JSON and leave ADRs, issues and the baseline to you, so subjects
   and duplicate issues are merged in one place.

8. **Report.** Counts per category, ADRs created or extended, issues filed with links, comment
   lines removed, and lines left in the baseline.
