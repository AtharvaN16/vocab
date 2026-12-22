# 006 — Pinch followers: write only when a value changes

- Severity: MEDIUM (performance)
- Commit: 42f9aad plus the uncommitted `pinch-polish` worktree changes (run it in `.claude/worktrees/pinch-polish`)
- Files: `app/Vocab/CollectionStack.swift` only

## Problem

`StackZoom` is `@Observable`. Its `rows: [CGFloat]` and `dealt: CGFloat` are read by every collection row (`StackTileZoom`), the header bar (`barShown`) and the morph fan (`MiniFanView(gather: zoom.dealt)`).

The ticker now runs for the whole time the finger is down (`begin()` calls `ticker.start()`), and `stepFollowers` calls `setFollowers` every frame. `setFollowers` assigns both values every time:

```swift
private func setFollowers(_ r: [CGFloat], _ d: CGFloat) {
    var still = Transaction()
    still.disablesAnimations = true
    withTransaction(still) {
        rows = r
        dealt = d
    }
}
```

When the finger rests, or in the last frames of the landing tail, the values do not change by a visible amount, but every reader may still re-evaluate each frame (whether `@Observable` skips equal values depends on the Swift version; do not rely on it).

## Change

Replace `setFollowers` with:

```swift
private func setFollowers(_ r: [CGFloat], _ d: CGFloat) {
    let moved = abs(d - dealt) > Self.followQuiet || zip(r, rows).contains { abs($0 - $1) > Self.followQuiet }
    guard moved else { return }
    var still = Transaction()
    still.disablesAnimations = true
    withTransaction(still) {
        rows = r
        dealt = d
    }
}
```

Add next to `static let followRest: CGFloat = 0.002`:

```swift
static let followQuiet: CGFloat = 0.0001
```

Keep `rowsVelocity` / `dealtVelocity` updates in `stepFollowers` unchanged (they are `@ObservationIgnored` and must keep integrating even when nothing is written).

`land()` must still snap exactly: it calls `setFollowers` with the final values. The 0.0001 threshold is far below one point of motion (row pitch ≈ 200 pt → 0.02 pt), so the skipped write is invisible. Do not change any spring constant.

## Out of scope

No changes to `stepFollowers` maths, `rowsLag`, `dealLag`, damping, the squeeze, or any view.

## Verify

1. `python3 scripts/design_check.py` and `python3 scripts/comment_ratchet.py` pass (no comments in `app/`).
2. Build and install on the iPhone (see CLAUDE.md / memory for the devicectl commands).
3. Feel check on device: pinch out, hold the fingers still for 2 s, then release. The rows must not move or shimmer while held, and they must land with no final jump.
4. Optional measure: launch with `-hitchLog`, run `-demo stack` and `-demo interrupt`, and compare hitch counts with the build before this plan.
