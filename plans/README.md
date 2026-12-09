# Animation plans

| # | Plan | Severity | Status |
| --- | --- | --- | --- |
| 001 | [Blast dust delete](001-blast-dust-delete.md) | Additive (new motion) | Built, needs device check |
| 002 | [Pill remove choreography](002-pill-remove-choreography.md) | MEDIUM | TODO |
| 003 | [Card tilt and glow: edge cases](003-card-tilt-glow-edge-cases.md) | HIGH | Built, needs device check |
| 004 | [Horizon AI glow (quiz loading + Generate)](004-horizon-ai-glow.md) | HIGH | Built, needs device check (Generate, shimmer) |

Order: 001, 002, 003 and 004 are independent; any can go first. 004 touches `QuizLoading.swift` and `GenerateGlow.swift` only (plus new files), so it doesn't conflict with the others.
