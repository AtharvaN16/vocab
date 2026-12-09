# 005 — Search's Ask drag-back: the card copy flies home above the fading backdrop, on one spring

- **Status**: Built, needs device check
- **Commit**: b7eea0c, plus the uncommitted `search-ask-match` worktree (`IslandSearch.swift` `returnToDeck`, `StripSwap`, `AskStage` dark task). Execute in `/Users/atharvanayak/Developer/Vocab_Model/.claude/worktrees/search-ask-match`.
- **Severity**: HIGH
- **Category**: Cohesion (one object, one clock) / Interruptibility
- **Estimated scope**: 3 Swift files (~60 lines changed), 1 ADR paragraph

## Problem

When the user drags Search's parked Ask card down (or flicks, or taps it), the release hands off to the deck. Today the hand-off swaps objects and clocks at the moment of release, and the card visibly dips dark and then catches up.

1. **The real deck card appears under Search's dimming.** At release, `returnToDeck` hides the whole Search stage (`handOff = true`), and `DeckView.returnFromSearch` places the real deck card at the strip's position. But the deck is drawn *under* Search's overlay: the dark-mode dim `Color.black.opacity(0.97 × progress)`, the fog (`Fogged`, 70% page + 2pt blur) and `Theme.page` at `opacity(park)`. At release `progress` is still 1, so a bright card becomes a ~3%-visible card in one frame, then fades back up as the overlay clears.

```swift
// app/Vocab/IslandSearch.swift:151 — current (overlay that covers the deck)
content
    .modifier(Fogged(p: PerfProbe.on("-perfNoFog") ? 0 : min(1, max(0, progress)), obscured: mounted,
                     steppedBlur: nil))
    ...
    .overlay {
        Color.black
            .opacity((scheme == .dark ? dim : 0) * Double(min(1, max(0, progress))))
```

```swift
// app/Vocab/IslandSearch.swift:274 — current
private func returnToDeck(_ vy: CGFloat) {
    guard let onReturn, let g = geometry, deckCard != .zero else {
        parked = false
        return
    }
    handOff = true
    onReturn(g.open.minY + g.parkedHeight + liftFor(g), vy)
}
```

```swift
// app/Vocab/DeckView.swift:378 — current
private func returnFromSearch(_ bottom: CGFloat, _ velocity: CGFloat) {
    let y = min(0, bottom - askRestBottom)
    var still = Transaction()
    still.disablesAnimations = true
    withTransaction(still) {
        askReturning = true
        askHintGone = true
        offset = CGSize(width: 0, height: y)
    }
    let v = abs(y) > 1 ? Double(velocity / -y) : 0
    withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: v)) { offset = .zero }
    searchClosesInstantly = false
    closeSearch()
}
```

2. **Two clocks for one gesture.** The card rides the deck's velocity-seeded 0.45s spring, while the backdrop, the Ask panel's slide and the fog ride `dismiss()`'s `.islandClose` (a 0.3s spring, `IslandSearch.swift:324`). Parts of one exit finish at different times, so it reads as two objects.

The darkening, glow, island and panel exits themselves are right and stay as they are: `AskStage` already lifts the shade over 0.45s on the strong ease-out, blurs the panel out over 0.2s, and fades the glow over 0.45s when `open` goes false.

## Target

Nothing swaps at release. The card copy that is already on screen (above the overlay, inside the Search stage) keeps going, flying from where the finger left it to the deck card's rest frame on the deck's own close spring. The backdrop (page fade, fog, dim) clears on that same spring. The real deck card stays hidden until the copy lands, then appears in the same frame the Search layer unmounts. The copy and the real card are pixel-identical at rest, so the landing is invisible.

Timeline (0 = release):

| Element | Role | Starts | Duration | Motion | Relationship |
| --- | --- | --- | --- | --- | --- |
| Card copy | Lead | 0 | `.interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: vy / distance)` | strip position → deck rest frame | — |
| Card darkening lifts | Support | 0 | 0.45s, `timingCurve(0.23, 1, 0.32, 1)` (existing in `AskStage`) | black overlay → 0 | Together with lead |
| Fog, dark dim, page fade | Support | 0 | the same spring as the lead (`progress → 0` inside the lead's `withAnimation`; `park → 0` on `.islandPark`, also 0.45s, no bounce) | opacity / blur only | Together: carried by the lead's clock |
| Ask panel | Support | 0 | 0.2s strong ease-out (existing `leaving`) | blur 6 + fade, rides `lift` down | Together, exits shorter |
| Glow, island | Decoration | 0 | existing close (0.45s strong ease-out) | fade | Together |
| Real deck card | Static | at landing | instant | `opacity 0 → 1` in the same frame the copy unmounts | Sequence: appears exactly when the copy lands |

Reduce Motion: the copy and the backdrop use `.easeOut(duration: 0.2)` (the host's existing reduce-motion curve), so it collapses to a short fade-and-settle.

## Repo conventions to follow

- No source comments anywhere in `app/` (CI fails on any comment). Record the reasoning in `docs/adr/0006-ask-ai-panel.md` instead.
- Instant state changes use `var still = Transaction(); still.disablesAnimations = true; withTransaction(still) { ... }`, as in `IslandSearch.swift` `present()`.
- Completion-driven unmounts use `withAnimation(_, completionCriteria: .logicallyComplete) { ... } completion: { ... }`, as in `IslandSearch.swift:324` `dismiss()`.
- The deck's own close spring is `.interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: v)` with `v = velocity / remainingDistance`, as in `DeckView.swift` `releaseAsk`.

## Steps

1. **`app/Vocab/IslandSearch.swift`: host state.** In `IslandSearchHost`, replace `@State private var handOff = false` with:
   ```swift
   @State private var homing = false
   @State private var homeFrom: CGFloat = 0
   @State private var homeT: CGFloat = 0
   ```
2. **`islandSearch(...)` signature.** Replace the parameter `onReturn: ((_ bottom: CGFloat, _ velocity: CGFloat) -> Void)? = nil` with `deckCardHidden: Binding<Bool> = .constant(false)`. Pass it through to `IslandSearchHost`, which stores it as `@Binding var deckCardHidden: Bool` in place of `let onReturn`.
3. **`returnToDeck` becomes the homing flight.** Replace the whole function with:
   ```swift
   private func returnToDeck(_ vy: CGFloat) {
       guard let g = geometry, deckCard != .zero else {
           parked = false
           return
       }
       let from = g.open.minY + g.parkedHeight + liftFor(g)
       var still = Transaction()
       still.disablesAnimations = true
       withTransaction(still) {
           homeFrom = from
           homeT = 0
           homing = true
           deckCardHidden = true
       }
       parked = false
       let v = Double(vy / max(1, deckCard.maxY - from))
       withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: v),
                     completionCriteria: .logicallyComplete) {
           homeT = 1
           progress = 0
       } completion: {
           deckCardHidden = false
           isPresented = false
       }
   }
   ```
4. **The copy follows the flight.** In `layer(_:)`, in the `card:` closure of `StripSwap`, compute the copy's bottom and add `.allowsHitTesting(!homing)` before `.position`:
   ```swift
   let rest = g.open.minY + g.parkedHeight + liftFor(g)
   let bottom = homing ? homeFrom + (deckCard.maxY - homeFrom) * homeT : rest
   ```
   Use `.position(x: deckCard.midX, y: bottom - deckCard.height / 2)`. Keep the existing tap and drag gestures; they are disabled while `homing`.
5. **Keep the copy shown during the flight.** Give `StripSwap` a `held: Bool` property and change `let swapped = hasCard && dark` to `let swapped = hasCard && (dark || held)`. Pass `held: homing` from `layer(_:)`. Delete the `.opacity(handOff ? 0 : 1)` after the stage content.
6. **Unmount without a second animation.** In `dismiss()`, change `if closesInstantly {` to `if closesInstantly || homing {`, and inside that branch's `withTransaction(still)` block also set `homing = false` and `homeT = 0`. In `present()`, replace `handOff = false` with `homing = false`.
7. **`app/Vocab/DeckView.swift`.** Add `@State private var searchCardOut = false`. In the `.islandSearch(...)` call replace `onReturn: returnFromSearch` with `deckCardHidden: $searchCardOut`. On the top `SwipeCard`, change `.opacity(dustHidden == words[i].persistentModelID ? 0 : 1)` to `.opacity(dustHidden == words[i].persistentModelID || searchCardOut ? 0 : 1)`. Delete `returnFromSearch(_:_:)`, `@State private var askReturning`, the `!askReturning` guard in the `.onChange(of: askProgress >= askCommit)` handler, the `askReturning = false` reset in `.onChange(of: offset)`, and the `quiet: askReturning` argument to `AskStage`.
8. **`app/Vocab/AskStage.swift`.** Remove the now-unused `quiet` parameter: its stored property, its `init` argument and assignment, and change `.opacity(quiet ? 0 : min(1, max(0, (progress - 0.1) / 0.6)))` back to `.opacity(min(1, max(0, (progress - 0.1) / 0.6)))`.
9. **ADR.** In `docs/adr/0006-ask-ai-panel.md`, replace the bullet that starts "**Dragging Search's Ask closed lands on the deck card, not the search box.**" with one saying the following. On release the card copy, which is drawn above Search's backdrop, flies to the deck card's rest frame on the deck's 0.45s velocity-seeded spring, while the fog, dim and page fade clear on the same spring. The real deck card is hidden (`searchCardOut`) until the copy lands, and appears in the frame the Search layer unmounts. Swapping to the real card at release put it under Search's 97% dim, so it dipped dark and then caught up. Cite (`IslandSearchHost.returnToDeck`, `DeckView.searchCardOut`).

## Boundaries

- Do NOT change any open (Go) motion, the darkening timings, `AskGlow`, `AskIsland`, `AskView` or the deck's own pull/release.
- Do NOT add comments to Swift files.
- Do NOT change tapping/dragging on the card copy except disabling it while `homing`.
- If any excerpt above doesn't match the file (drift), STOP and report instead of improvising.

## Verification

- **Mechanical** (from `app/`):
  - `xcodebuild -project Vocab.xcodeproj -scheme Vocab -destination 'id=00008030-001651521122802E' -derivedDataPath <scratchpad>/dd -allowProvisioningUpdates build` → `BUILD SUCCEEDED`.
  - From the repo root: `python3 scripts/comment_ratchet.py` → 0 comment lines, and `python3 scripts/design_check.py` → passed.
- **Install**: first check that no other session is building or installing (`pgrep -x xcodebuild`, `pgrep -x devicectl`), and that the worktree includes current `dev` (`git merge-base --is-ancestor dev HEAD`). Then `xcrun devicectl device install app ...` and `... process launch --terminate-existing ...`.
- **Feel check on the iPhone** (in Search → Ask AI → type a question → Go, wait for the answer):
  - Drag the dark card down slowly past ~110pt and let go. The card keeps moving from under your finger to its place in the deck without changing brightness at the moment of release. There's no dark dip, and nothing jumps when it lands.
  - Flick it down fast. It leaves at the finger's speed and settles without overshoot.
  - Let go after a short drag (< 110pt, slow). It springs back up to the strip and stays a card (no search box).
  - Tap the dark card. It flies home from the strip the same way.
  - The deck's header, bottom buttons and the fog clear together with the flight, finishing as the card lands, not before or after.
  - Light mode: same checks. The card lightens on the way home and matches the deck card exactly at landing.
  - Turn on Reduce Motion: the return is a short (0.2s) settle with no long travel.
  - Record the phone screen and step through the release frame and the landing frame. The card's brightness must be continuous across both.
- **Done when**: no frame shows the card darker than the frame before it during the return, and the landing frame shows no position or tilt jump.
