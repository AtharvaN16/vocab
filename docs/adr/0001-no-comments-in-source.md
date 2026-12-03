# 0001. No comments in source code

- Status: Accepted
- Date: 2026-12-03
- Code: `scripts/comment_ratchet.py`, `scripts/comment-baseline.json`, `.github/workflows/comments.yml`

## Context

By December 2026 about 16% of the lines under `app/` were comments (2,852 of 17,255). An audit of all 1,677 comments found that most said nothing the code
didn't (943 tautologies, 18 stale), some excused shortcuts that then spread (28, filed as 23
issues), and 686 recorded decisions worth keeping (two more were superseded by newer comments). Mixed together, the useful records were hard
to find and nothing stopped them going stale. Excuse comments let workarounds look finished; the
most common was a fixed sleep standing in for an animation's completion.

## Decisions

- **Source under `app/` (Swift, Metal, Python) has no comments**, including `///` docs and
  `// MARK:` headers. Python docstrings count as comments.
- **A non-obvious decision goes in an ADR** in this folder, grouped by subject and referring to
  code by symbol name, not line number.
- **A shortcut goes in a GitHub issue** labelled `comment-excuse`, not a comment that explains it away.
- **Everything else is deleted.** If code needs a comment to be understood, rename or restructure it.
- **Enforced by a ratchet.** `scripts/comment_ratchet.py` counts comment lines per file and fails
  when a file has more than `scripts/comment-baseline.json` allows (files not listed: zero). The
  baseline is empty today. `--update` lowers it and refuses to raise it, so if comments ever have
  to be let in temporarily (a large import, vendored code), they are listed there and can only
  shrink. CI runs the check on every push and pull request; `.githooks/pre-commit` runs it locally.

## Consequences

- To clear comments that slip in, or a file added to the baseline, run the `/delete-comment` skill
  (`.claude/skills/delete-comment/SKILL.md`).
- A failing check is fixed by moving the comment's content to an ADR or issue, never by raising the baseline.
- Xcode's jump bar loses `MARK` sections; use extensions and smaller files instead.
- Attribution for ported code (Bencho's "Generate" block, the trash icon) now lives in ADRs 0012
  and 0013; keep it there if the code moves.
