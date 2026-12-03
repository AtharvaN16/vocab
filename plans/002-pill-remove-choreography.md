# 002 — Let a removed word pill leave before its neighbours close the gap

- **Status**: TODO
- **Commit**: `be05b07` (plus the uncommitted word-page work in the tree; line numbers below are from the tree on 2026-12-02)
- **Severity**: MEDIUM
- **Category**: Physicality & choreography (an element leaving while its siblings close the gap)
- **Estimated scope**: 1 file (`app/Vocab/WordDetailView.swift`), ~30 lines

## Problem

In edit mode on the word page, Synonyms, Antonyms and Origin's "Same root" list each pill with a ×. The user reports that tapping × "doesn't move properly: the label and the stroke don't move together".

What the code does today, in one transaction:

```swift
// app/Vocab/WordDetailView.swift:1060 — current
private func removablePill(_ text: String, saved: Bool, onRemove: @escaping () -> Void) -> some View {
    HStack(spacing: 8) {
        Text(text).lineLimit(1).minimumScaleFactor(0.7)
            .accessibilityHidden(true)
        Button { withAnimation(Self.change) { onRemove() } } label: {   // Self.change = .strongEaseOut(0.25)
            ...
        }
        ...
    }
    ...
    .background { if saved { Capsule().fill(Theme.cardControl) } }
    .overlay { if !saved { Capsule().strokeBorder(Theme.cardOutline, lineWidth: BigPill.stroke) } }
    .transition(swap)   // removal: .opacity.animation(.strongEaseOut(0.12)), in place, no scale
}
```

```swift
// app/Vocab/WordDetailView.swift:1136 (remove, .roots) and :1173 (synonyms/antonyms) — current
withAnimation(Self.change) { word.origin = o }
...
withAnimation(Self.change) {
    details = d
    namedByCache = namedBy
}
```

The pills sit in `FlowLayout` (`WordDetailView.swift:2392`). When one is removed:

- The removed pill fades out **where it stands** over 0.12 s, at full size.
- At the same instant the pills after it start sliding left (and up, across rows) over 0.25 s with a strong ease-out. That curve covers most of the distance in the first ~100 ms, so the next pill's **word slides straight across the removed pill's outline** while that outline is still visible.

Two pills' parts overlap for about a tenth of a second: one pill's label passes over another's stroke. That double exposure is the most likely cause of "the label and the stroke don't move together". It can't be confirmed from code alone, so Step 0 records it first.

## Target

Choreography: the leaving pill leads, and the gap closes just behind it.

| Element | Starts | Duration | Motion |
| --- | --- | --- | --- |
| Removed pill | 0 ms | 0.15 s `.strongEaseOut` | opacity 1→0, scale 1→0.9 (centre anchor), blur 0→2 pt |
| Pills after it (gap closing) | 60 ms | 0.25 s `.strongEaseOut` (`Self.change`) | slide to their new places |
| Same-root label / Add / Generate row below | 60 ms | same as the gap | move with the list (they already follow the layout) |

By 60 ms the removed pill is already well faded and shrinking toward its centre, so the neighbour's word arrives at an empty slot.

Reduce Motion: removed pill fades only (0.12 s `.strongEaseOut`, today's value), and the gap closes immediately with `Self.change` (no delay, no scale, no blur).

## Repo conventions to follow

- Animations are `Animation.strongEaseOut(_:)` (defined in `app/Vocab/Theme.swift`); the page's shared move is `private static let change = Animation.strongEaseOut(0.25)` (`WordDetailView.swift:119`).
- Custom transitions are small `Transition` structs at the bottom of the file. Exemplar: `SoftFocus` (`WordDetailView.swift:3013`):

```swift
private struct SoftFocus: Transition {
    var rise: CGFloat = 0
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .blur(radius: phase.isIdentity ? 0 : 2)
            .offset(y: phase == .willAppear ? rise : 0)
    }
}
```

- Transitions that carry their own timing use `.animation(_:)` on the transition, as `swapOut` does (`WordDetailView.swift:132`): `.opacity.animation(.strongEaseOut(0.12))`. That timing is independent of the surrounding `withAnimation`, which is what lets the removal start at 0 ms while the gap waits 60 ms.
- Every comment in this file explains *why* in plain prose; keep that style.

## Steps

0. **Record before changing anything** (feel check of the current state). On the iPhone (or a simulator only if the user has OK'd one), open a word with 3+ synonyms in edit mode, remove the second pill, and record the screen. Step through the frames around the tap. Confirm that the next pill's word overlaps the removed pill's outline. If the defect is something else (for example a pill's text changing size, or the outline stretching while its word jumps), **STOP and report what the frames show** instead of continuing.

1. Add the leaving transition next to `SoftFocus` (after `WordDetailView.swift:3022`):

```swift
/// A removed word pill leaving: it shrinks a little toward its centre and blurs as it fades,
/// so it's mostly gone before its neighbours slide into its place (`closeGap`).
private struct PillLeave: Transition {
    func body(content: Content, phase: TransitionPhase) -> some View {
        content
            .opacity(phase.isIdentity ? 1 : 0)
            .scaleEffect(phase.isIdentity ? 1 : 0.9)
            .blur(radius: phase.isIdentity ? 0 : 2)
    }
}
```

2. Next to `swap` / `swapOut` (`WordDetailView.swift:129–132`), add:

```swift
/// An edit-mode word pill: comes in as everything else does (`swap`), and leaves at once
/// with `PillLeave` on its own 0.15 s, while the gap behind it closes 60 ms later.
private var pillSwap: AnyTransition {
    .asymmetric(insertion: reduceMotion ? .opacity : AnyTransition(SoftFocus()),
                removal: reduceMotion ? swapOut : AnyTransition(PillLeave()).animation(.strongEaseOut(0.15)))
}
/// Closing a removed pill's gap waits until the pill is mostly gone, so the next pill's
/// word never slides across its outline.
private var closeGap: Animation { reduceMotion ? Self.change : Self.change.delay(0.06) }
```

3. In `removablePill` (`WordDetailView.swift:1060`):
   - `Button { withAnimation(Self.change) { onRemove() } }` → `Button { withAnimation(closeGap) { onRemove() } }`
   - `.transition(swap)` (last modifier of the pill) → `.transition(pillSwap)`

4. In `remove(_:from:)` (`WordDetailView.swift:1136`), let the caller's transaction (`closeGap`) drive the change instead of starting a new undelayed one:
   - `.roots` branch: `withAnimation(Self.change) { word.origin = o }` → `word.origin = o`
   - end of the function: replace
     ```swift
     withAnimation(Self.change) {
         details = d
         namedByCache = namedBy
     }
     ```
     with
     ```swift
     details = d
     namedByCache = namedBy
     ```
   Check first that `remove(_:from:)` has exactly one caller, inside `removablePill`'s `onRemove` (`WordDetailView.swift:967`, wrapped in `removing(…)`). If there's another caller, STOP and report: it would lose its animation.

## Boundaries

- Do NOT touch the reading-mode pills (`HoldToAdd`, saved pills), `suggestedPill`, `newWordPill`, or the Undo path in `removing(…)` (the Undo restores with its own `withAnimation(Self.change)` and should stay undelayed).
- Do NOT change `FlowLayout`, `swap`, `swapOut`, `SoftFocus` or `Self.change`: other parts of the page use them.
- Do NOT change sizes, colours, fonts or the pill's structure.
- If the code at the cited lines doesn't match the excerpts (drift), STOP and report.

## Verification

- **Mechanical**: from `app/`, `xcodebuild -project Vocab.xcodeproj -scheme Vocab -destination 'id=<iPhone UDID>' -derivedDataPath <scratch>/dd -allowProvisioningUpdates build` succeeds. Check no other session is building or installing first (`pgrep -x xcodebuild`, `pgrep -x devicectl`).
- **Feel check** (on the iPhone, recorded, frames stepped through):
  - Remove a middle synonym: the pill shrinks slightly and blurs away in place; the next pill's word never passes over its outline.
  - Remove the last pill on a row when the next row's first pill moves up: it travels to the slot as one piece, outline and word together.
  - Remove a same-root word under Origin, including the last one: the Generate row below moves up with the gap, not before it.
  - Remove three pills quickly in a row: each tap responds at once; nothing waits for the previous removal to finish.
  - Tap Undo on the toast: the pill comes back with the usual soft focus, with no delay.
  - Reduce Motion on: the pill only fades; the rest moves at once, no blur or scale.
- **Done when**: frame-by-frame, no frame shows one pill's word over another pill's outline or fill, and the six checks above pass.
