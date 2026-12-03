# 001 · Blast: the deleted card bursts into dust from the Delete button

Stamped at commit `8a8e8bd` (plus the uncommitted deck work in the tree). Status: BUILT, installed on the iPhone 2026-12-01; waiting for the on-device feel check and Hitches recording.
Source of the motion: `docs/explorations/dust-delete-picker.html`, option 6 "Blast", picked 2026-12-01.

## Gate (from /animate)

- **Frequency:** occasional. A word is deleted a few times in a session at most, never from the keyboard.
- **Purpose:** state indication with cause and effect. The card is gone, and the burst starts at the Delete button the finger is holding.
- **Not animated by this plan:** the hold itself (`HoldToDelete`, 1 s linear fill, 0.2 s drain) stays as it is. It is the deliberate phase. Blast is the system's answer, so it starts fast and slows down.

## Timeline (from /choreograph)

| Element | Role | Starts | Duration | Motion | Relationship |
| --- | --- | --- | --- | --- | --- |
| Card grains | Lead | 0 ms, a wave from the button at 1400 pt/s | each grain 0.5–0.8 s, whole card ≈ 1.25 s | radial burst with drag (`v/c·(1−e^(−cτ))`, c = 5), slight gravity (200·τ² pt), fade `1−k²`, shrink to 0.7 | — |
| Favorite and Delete row | Support | 0 ms | 0.22 s `strongEaseOut` | fade, blur 8, scale 0.94 (unchanged) | Together with the lead: the row belongs to the deleted card |
| Next card | Support | 200 ms | 0.18 s `strongEaseOut` | rise from 0.94, blur 4, veil (existing `.rise`) | Overlaps the lead. Before 0.2 s its text would sit under the word that is still breaking up |
| Heavy haptic | — | 0 ms | — | existing `.impact(weight: .heavy)` on completion | Lands with the burst |

Static: top and bottom chrome (already faded by the lift backdrop).

## Values

- Grain cell: **1.5 pt** square, colour read from the card snapshot at the cell centre. Grains with alpha under 0.03 (outside the rounded corners) are skipped.
- Burst centre: the Delete button's centre in the lifted card's coordinates: `x = cardWidth·3/4 + rowGap/4` (= W/2 + 6 + (W−12)/4), `y = cardHeight + liftGap + deleteHeight/2` (= H + 44).
- Per grain (random numbers r1…r4 come from an integer hash of the cell, so the mask and the grains agree):
  - leaves at `S = d/1400 + 0.03·r1`, where `d` is the distance from the burst centre in pt
  - life `L = 0.5 + 0.3·r2`, with `k = (t − S)/L`
  - direction: away from the centre, rotated by `(r4 − 0.5)·0.6` rad
  - speed `(350 + 490·r3)·(1.3 − 0.6·d/dmax)` pt/s. This is the picker's 500 + 700, lowered 30% so it reads as dust and not an explosion
  - alpha `1 − k²`, size `1 − 0.3k`
- Total length: `dmax/1400 + 0.03 + 0.8` s.

## Implementation (from /animation-performance)

The cause to avoid is CPU work per frame. About 70k grains drawn with SwiftUI `Canvas` would run on the main thread and miss the 8–16 ms frame budget. Instead:

1. `DustDelete.metal`: a full-card quad whose fragment shader discards cells that have left (the still part of the card stays at full resolution, not pixelated), and point sprites, one per cell. The vertex shader computes each grain's position from `t` alone, so the CPU only writes one uniform per frame.
2. `DustDelete.swift`: a shared engine (device, queue, two pipelines) that warms up off the main thread when the card lifts. It also renders the card snapshot (`ImageRenderer` of `CardFace(title:definition:)`, with the display scale and colour scheme) 0.35 s after the lift, so nothing heavy happens at the moment of delete. The view is a transparent `MTKView` overlay across the whole page with hit-testing off.
3. `DeckView.delete`: when the dust is ready and Reduce Motion is off, the current `vanishing` copy is shown with no transition until the Metal view has drawn its first frame, then removed. That avoids a blank frame. `riseDelay` is 0.2. On finish the overlay is removed.
4. Fallbacks to today's fade/blur `vanish`: Reduce Motion on, no Metal device, or snapshot failure.

## Verification

- Build to the iPhone. Lift a card, hold Delete: the burst must begin at the button and the next card must arrive at about 0.2 s.
- Check in light **and** dark mode that the still part of the card matches the real card exactly at the moment of release, with no flash, no colour shift and no jump.
- Let go at 0.9 s: there must be no dust and the fill drains (unchanged path).
- Delete twice quickly, as soon as the next card lifts: the second burst must not reuse the first card's snapshot.
- Hitches: `xctrace` Hitches template on the phone during three deletes. There should be no hitch at the moment of release.
- Reduce Motion on: today's fade.

## Revision 2026-12-02: the delay between the hold and the blast

Measured on the iPhone 11 Pro (presented-time handlers on each drawable, main-thread CPU per display-link tick):

- Before: the first dust frame reached the screen 147–215 ms after the hold completed (one delete took 365 ms). The MTKView was created at the moment of delete, drew from the main thread, and the main thread was busy for 85–365 ms: the deck re-layout for the next card (text sizing, font instancing, the "n/count" counter's localized `Text`, the Ask panel rebuilding for the next word) plus the SwiftData delete and save.
- Also found: on some screens `UIGraphicsImageRenderer` returned an extended-range image that `MTKTextureLoader` rejected ("Image decoding failed"), so the delete silently fell back to the fade. Fixed with `preferredRange = .standard`.

What changed:

1. `DustLayerView` (a CAMetalLayer) is mounted while the card is lifted. Each burst is drawn by `DustPlayer` on its own thread, paced by a display link there. Frames depend only on the time since the hold, so a late frame lands in the right place.
2. `delete` hands the burst straight to the mounted layer (no SwiftUI update before the first frame). `dustStarted`, on the first presented frame, hides the card and starts the row fade. 20 ms later the deck swaps to the next card, with `riseDelay` measured from the hold so it still arrives at about 0.2 s.
3. The word leaves the deck through an in-memory `deleting` set. The SwiftData delete and save run once the dust has finished (`commitDeletes`), or immediately if the app leaves the foreground.
4. The Ask panel keeps the deleted word until the dust has settled.

After: first dust frame drawn 5–7 ms after the hold and on screen at 63–68 ms. At most one frame is dropped while the deck re-lays out underneath. The commit costs 15–27 ms, 1.25 s later.
