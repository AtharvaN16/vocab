# Animation plans

| # | Plan | Severity | Status |
| --- | --- | --- | --- |
| 001 | [Blast dust delete](001-blast-dust-delete.md) | Additive (new motion) | Built, needs device check |
| 002 | [Pill remove choreography](002-pill-remove-choreography.md) | MEDIUM | TODO |
| 003 | [Card tilt and glow: edge cases](003-card-tilt-glow-edge-cases.md) | HIGH | Built, needs device check |
| 004 | [Horizon AI glow (quiz loading + Generate)](004-horizon-ai-glow.md) | HIGH | Built, needs device check (Generate, shimmer) |
| 005 | [Search's Ask drag-back flies home on one spring](005-search-ask-drag-back-home.md) | HIGH | Built, needs device check |
| 006 | [Pinch followers: write only when a value changes](006-pinch-follower-quiet-writes.md) | MEDIUM | Built, needs device check |

Order: 001, 002, 003 and 004 are independent; any can go first. 004 touches `QuizLoading.swift` and `GenerateGlow.swift` only (plus new files), so it doesn't conflict with the others.

005 touches `IslandSearch.swift`, `DeckView.swift` and `AskStage.swift` (the Search ↔ deck Ask hand-off) and depends on the uncommitted `search-ask-match` worktree changes; run it there.

006 touches `CollectionStack.swift` only and depends on the uncommitted `pinch-polish` worktree changes; run it there.
