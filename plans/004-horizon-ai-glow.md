# 004 — Replace the three-lobe AI glow with the Horizon band (quiz loading + Generate)

- **Status**: Built 2026-12-08 (shared checkout). Quiz band verified on the phone by recording; Generate glow and the text shimmer still need a device check.
- **Commit**: 6f3a1d6 (large uncommitted work on top; quiz files are untracked)
- **Severity**: HIGH
- **Category**: Cohesion & tokens, Physicality (look of an always-visible loading state)
- **Estimated scope**: 1 new `.metal` file, 1 new `.swift` file, 2 edited `.swift` files, 3 ADR files. About 250 lines changed.

## Problem

Both AI loading glows are drawn as three separate radial "lobes" (violet, rose, peach). On the phone they read as two blobs, not as one light. There are three causes, in order of impact:

1. **Each lobe has a flat core and a visible edge.** The gradient holds 82% strength out to half the radius, and there is no blur. The exploration the user approved had a 34px blur on top; the app dropped it (ADR 0022: "no shader and no blur filter"), so every lobe shows its outline.
2. **The lobes move independently.** In the quiz glow each lobe wanders ±42pt sideways and ±26pt vertically and swells ±12–16%, at different frequencies, so the top edge becomes humps that split and merge.
3. **Rose and peach are almost the same brightness**, so the two warm lobes merge into one mass beside the violet one.

```swift
// app/Vocab/QuizLoading.swift:84-95 — current (waiting branch of draw)
let lobes: [(Double, Double, Double, Double, Color, Double)] = [
    (67.5, 760, 200, 150, Self.deep, 1), (187.5, 770, 210, 140, Self.rose, 0.9), (307.5, 765, 190, 145, Self.peach, 0.9)
]
for (i, l) in lobes.enumerated() {
    let f = Double(i)
    let x = l.0 + sin(motion * (0.7 + f * 0.23) + f * 2) * 42
    let yy = l.1 + cos(motion * (0.9 + f * 0.17) + f) * 26 + sink + rise
    let rx = l.2 * (1 + 0.12 * sin(motion * 1.3 + f))
    let ry = l.3 * (1 + 0.16 * cos(motion * 1.1 + f * 1.7))
    blob(&gc, x * k, y(yy), rx * k, ry * k, l.4, a0 * l.5)
}
```

```swift
// app/Vocab/QuizLoading.swift:113-116 and app/Vocab/GenerateGlow.swift (blob) — current falloff, identical in both files
let g = Gradient(stops: [
    .init(color: c.opacity(a), location: 0), .init(color: c.opacity(a * 0.82), location: 0.5),
    .init(color: c.opacity(a * 0.32), location: 0.8), .init(color: c.opacity(0), location: 1)
])
```

`GenerateGlow` (`app/Vocab/GenerateGlow.swift`) uses the same three colours, the same `blob` function and three lobes along the bottom of the section card, swaying together (`sweep = sin(t * 1.05) * 70`).

## Target

One continuous band of light (**Horizon**), drawn per pixel by a Metal `colorEffect`, shared by both glows. Its outline never changes shape; only the colour moves inside it. A static grain removes banding. All timings, entries, exits, cancel and Reduce Motion behaviour stay exactly as today. Only the look changes, plus a text shimmer on "Generating quiz".

Signed off by the user on 2026-12-08 in `docs/explorations/quiz-band-explorer.html` (option a. Horizon, colour Pin 3, Horizon motion Flow at 1×, text shimmer Ink at 2.8s; Generate keeps today's sway and sweep). Open that file in a browser to compare the result against.

### The band (both screens)

All lengths below are points on a 375pt-wide screen. Multiply every length by `k = size.width / 375`, exactly as `QuizLoadingOverlay.draw` already does.

For a pixel at `(x, y)` in the glow's own coordinate space, of width `w`:

- `xn = (x - w/2) / (w/2)`
- `hgt = height * (1 - 0.2 * xn²)`, a gentle arch. `height` comes from Swift and already includes breath and growth.
- `dy = base - y`. `base` is the y of the light source.
- `v = dy >= 0 ? dy / hgt : -dy / (hgt * below)`
- `I = exp(-1.6 * v²)`, the band's intensity.
- The bright core edge (quiz only): `ve = dy >= 0 ? dy / (17k * edge) : -dy / (17k * edge * below)` and `E = exp(-ve²)`. When `edge == 0`, `E = 0`.
- Colour: `u = (x - sway) / w * 0.75 + flow`, then `ring(u)`. `ring` is a cyclic smoothstep blend through 4 equal stops: **deep → rose → peach → rose → (back to deep)**.
- Core mix: `m = clamp(E * 0.45 + core * 0.55, 0, 1)` and `rgb = mix(ring(u), coreColor, m)`.
- Grain: `h1 = hash(p)` and `h2 = hash(p + 19.19)` with `p = floor(position * 2)`. Then `rgb = mix(rgb, step(0.5, h1), grain * (0.16 + 0.84 * h2))`, with `grain = 0.07`. The grain is static: no time input.
- Alpha: `a = clamp(I * 0.92 * alpha, 0, 1)`. Output is premultiplied: `half4(rgb * a, a)`.

Colours are unchanged: deep `#6C34AE`, rose `#DD89BC`, peach `#E6A989`, core `#FBE3EE`.

### Quiz loading parameters (`QuizLoadingOverlay`), per frame

Here `t` = seconds since `started`, and `s` = seconds since `endedAt` (−1 while waiting). `strongEaseOut` is the existing `UnitCurve.strongEaseOut` (bezier .23, 1, .32, 1).

| | Waiting / cancelled / Reduce Motion | Filling (`phase == .filling`, not Reduce Motion) |
| --- | --- | --- |
| `entry` | `strongEaseOut((t - 0.12) / 0.5)` | same |
| `base` | `size.height + (sink + rise) * k`. `rise = reduceMotion ? 0 : (1 - entry) * 60`. `sink = (s < 0 \|\| reduceMotion) ? 0 : strongEaseOut(s / 0.35) * 60` | `size.height` |
| `alpha` | `entry * fade`, with `fade = s < 0 ? 1 : pow(1 - clamp(s / 0.35), 1.4)` | `pow(1 - clamp(s / 0.55), 1.5)` |
| `height` | `150k * breath`, with `breath = reduceMotion ? 1 : 1 + 0.05 * sin(2π t / 4.2)` | `150k * breath * grow`, with `grow = lerp(1, 7, g)` and `g = 1 - pow(1 - clamp(s / 0.5), 3)` |
| `flow` | `reduceMotion ? 0 : t * 0.045` | `t * 0.045` |
| `edge` | `1` | `grow` |
| `core` | `0` | `clamp(s / 0.1) * alpha` |
| `below` | `0.55` | `0.55` |
| `sway` | `0` | `0` |

These reproduce today's entry (60pt rise, 0.5s strong ease-out after 0.12s), cancel (60pt sink with a 0.35s fade), and fill exit (0.55s swell into a screen-wide wash), with `fillDuration = 0.55` unchanged.

### Generate parameters (`GenerateGlow`), per frame

Here `card` is the existing computed `card` rect, `t` = seconds since `run.started`, `s` = seconds since `run.ended`, and `k = canvas width / 375`.

- Always: `below = 1.45` (the light reaches down through the bottom safe area and home-indicator strip; the user confirmed this is required), `edge = 0`, `core = 0`, `flow = 0`, `height = 210k`.
- `entry = smoothstep(clamp((t - 0.05) / 1.1))`. This is today's slow-in, kept on purpose (ADR 0018).
- `sway = sin(t * 1.05) * 70 * k`. This is today's sway, applied to the colour coordinate only.
- **Waiting:** `base = card.maxY - 30 + (1 - entry) * 90`, `alpha = entry`.
- **Failed:** `fade = pow(1 - clamp(s / 0.35), 1.4)`, `sink = strongEaseOut(s / 0.35) * 60`, `base = card.maxY - 30 + (1 - entry) * 90 + sink`, `alpha = entry * fade`.
- **Succeeded:** `kk = strongEaseInOut(s / 0.55)` (the existing `UnitCurve.strongEaseInOut`, .77, 0, .175, 1). `base = lerp(card.maxY - 30, card.minY - 60, kk)`, `alpha = entry * pow(1 - clamp((s - 0.35) / 0.5), 1.4)`, `sway *= (1 - kk)`, `height *= 1 + 0.3 * sin(π * clamp(s / 0.55))`.
- **Reduce Motion** (`still`): `base = card.maxY - 30`, `sway = 0`, `alpha = 1`. The existing `shown` opacity animation (0.3s in, 0.25s out) keeps doing the fading.

### Text shimmer on "Generating quiz" (`QuizLoadingOverlay.status`)

- The text keeps its base style: 17pt bold, tracking −0.3, `.ink3`, with the same fade and 4pt blur in.
- A highlight band of `.ink` sweeps left to right across the glyphs. The band is `0.6 × textWidth` wide and fades linearly from transparent at each edge to `.ink` at its centre.
- Band centre: `cx = lerp(-0.5 * textWidth, 1.5 * textWidth, clamp(ph / 2.8))`, with `ph = (t - 0.2).truncatingRemainder(dividingBy: 3.5)`. That is a 2.8s linear sweep, then a 0.7s rest, starting 0.2s after the overlay appears (changed 2026-12-09 from 0.5s, with the wait floor raised to 3.0s, so one pass ends exactly at the floor). While `t < 0.2`, `ph` is negative, so the band sits off the left edge.
- Linear on purpose: constant motion uses linear easing.
- Reduce Motion: no shimmer at all, just the plain `.ink3` text.
- The shimmer keeps running while the status fades out (0.12s), so it never snaps off.

## Repo conventions to follow

- **Shaders:** stitchable functions in `app/Vocab/*.metal`, called through `ShaderLibrary.<name>(...)`. Exemplar: `app/Vocab/IslandPaper.metal` (the `paperHash` function and `[[ stitchable ]] half4 islandPaper(float2 position, half4 color, ...)`), applied in `app/Vocab/IslandSearch.swift:366` via `Rectangle().visualEffect { content, proxy in content.colorEffect(ShaderLibrary.islandPaper(.float2(proxy.size), ...)) }`.
- **Precompile:** `app/Vocab/FormingCard.swift:138-139` precompiles shaders with `try? await ShaderLibrary.x(...).compile(as: .colorEffect)`. Do the same for `horizonGlow` in a `.task` on each glow view, so the first frame doesn't hitch.
- **Curves:** `UnitCurve.strongEaseOut` and `UnitCurve.strongEaseInOut` are defined in `app/Vocab/AskView.swift:816-817`. Reuse them; don't define new curves.
- **The `Vocab/` folder is synced** (`app/project.yml`), so new files need no project regeneration.
- **No comments anywhere in `app/`**, including `.metal`. CI runs `scripts/comment_ratchet.py`, which covers `.swift` and `.metal`. Rationale goes into the ADRs instead (step 7).
- Colours are written as `Color(red: 0x6c / 255, green: 0x34 / 255, blue: 0xae / 255)`, as in `QuizLoading.swift:20-23`.

## Steps

1. **Create `app/Vocab/HorizonGlow.metal`**, with no comments:

   ```metal
   #include <metal_stdlib>
   #include <SwiftUI/SwiftUI_Metal.h>
   using namespace metal;

   static float horizonHash(float2 p) {
       float3 q = fract(float3(p.xyx) * float3(0.1031, 0.1030, 0.0973));
       q += dot(q, q.yzx + 33.33);
       return fract((q.x + q.y) * q.z);
   }

   static float3 horizonRing(float u, float3 a, float3 b, float3 c) {
       u = fract(u);
       float f = u * 4.0;
       float i = floor(f);
       float k = f - i;
       float s = k * k * (3.0 - 2.0 * k);
       float3 from = i < 1.0 ? a : (i < 2.0 ? b : (i < 3.0 ? c : b));
       float3 to = i < 1.0 ? b : (i < 2.0 ? c : (i < 3.0 ? b : a));
       return mix(from, to, s);
   }

   [[ stitchable ]] half4 horizonGlow(float2 position, half4 color, float2 size,
                                      float base, float height, float below,
                                      float flow, float sway, float alpha,
                                      float edge, float core, float scale,
                                      half4 deep, half4 rose, half4 peach, half4 coreColor) {
       float w = max(size.x, 1.0);
       float xn = (position.x - w * 0.5) / (w * 0.5);
       float hgt = max(height * (1.0 - 0.2 * xn * xn), 1.0);
       float dy = base - position.y;
       float v = dy >= 0.0 ? dy / hgt : -dy / (hgt * below);
       float intensity = exp(-1.6 * v * v);
       float e = 0.0;
       if (edge > 0.0) {
           float span = 17.0 * scale * edge;
           float ve = dy >= 0.0 ? dy / span : -dy / (span * below);
           e = exp(-ve * ve);
       }
       float3 ring = horizonRing((position.x - sway) / w * 0.75 + flow,
                                 float3(deep.rgb), float3(rose.rgb), float3(peach.rgb));
       float3 rgb = mix(ring, float3(coreColor.rgb), clamp(e * 0.45 + core * 0.55, 0.0, 1.0));
       float2 p = floor(position * 2.0);
       float h1 = horizonHash(p);
       float h2 = horizonHash(p + 19.19);
       rgb = mix(rgb, float3(step(0.5, h1)), 0.07 * (0.16 + 0.84 * h2));
       float a = clamp(intensity * 0.92 * alpha, 0.0, 1.0);
       return half4(half3(rgb * a), half(a));
   }
   ```

   `scale` is `k` (width / 375).

2. **Create `app/Vocab/HorizonGlow.swift`** with a value type that holds the per-frame parameters and builds the shader, so both views share one call site. No comments.

   ```swift
   import SwiftUI

   struct HorizonBand {
       var base: Double
       var height: Double
       var below: Double
       var flow = 0.0
       var sway = 0.0
       var alpha: Double
       var edge = 0.0
       var core = 0.0
       var scale: Double

       static let deep = Color(red: 0x6c / 255, green: 0x34 / 255, blue: 0xae / 255)
       static let rose = Color(red: 0xdd / 255, green: 0x89 / 255, blue: 0xbc / 255)
       static let peach = Color(red: 0xe6 / 255, green: 0xa9 / 255, blue: 0x89 / 255)
       static let core = Color(red: 0xfb / 255, green: 0xe3 / 255, blue: 0xee / 255)

       func shader(size: CGSize) -> Shader {
           ShaderLibrary.horizonGlow(
               .float2(size), .float(base), .float(height), .float(below),
               .float(flow), .float(sway), .float(alpha),
               .float(edge), .float(core), .float(scale),
               .color(Self.deep), .color(Self.rose), .color(Self.peach), .color(Self.core))
       }

       static func precompile() async {
           let band = HorizonBand(base: 0, height: 1, below: 1, alpha: 0, scale: 1)
           _ = try? await band.shader(size: CGSize(width: 1, height: 1)).compile(as: .colorEffect)
       }
   }

   struct HorizonGlowLayer: View {
       let band: (CGSize) -> HorizonBand

       var body: some View {
           Rectangle()
               .visualEffect { content, proxy in
                   content.colorEffect(band(proxy.size).shader(size: proxy.size))
               }
               .allowsHitTesting(false)
       }
   }
   ```

   If `visualEffect`'s `Sendable` closure requirement rejects capturing `band`, compute the `HorizonBand` outside (in the `TimelineView` closure, using a `GeometryReader` for the size) and pass the finished struct in. The struct is all `Double`s, so mark it `Sendable`.

3. **Rewrite `QuizLoadingOverlay`'s drawing** in `app/Vocab/QuizLoading.swift`:
   - Replace the `Canvas { gc, size in draw(...) }.drawingGroup()` inside the `TimelineView` with `HorizonGlowLayer { size in band(size: size, t: t, s: s) }`. Keep `.allowsHitTesting(false)`. Keep the `TimelineView(.animation(paused: reduceMotion && loading.phase == .waiting))` exactly as it is.
   - Add `private func band(size: CGSize, t: Double, s: Double) -> HorizonBand`, implementing the **Quiz loading parameters** table above exactly (with `k = size.width / 375`). Use the existing `clamp` and `lerp`.
   - Delete `draw(in:size:t:s:)`, `blob(...)` and the `deep`, `rose`, `peach` and `core` statics (use the `HorizonBand` ones). Keep `fillDuration`.
   - Add `.task { await HorizonBand.precompile() }` on the overlay's root `ZStack`.

4. **Add the text shimmer** to `QuizLoadingOverlay.status`:
   - Keep the `Text("Generating quiz")` with its current modifiers (font, tracking, `.ink3`, opacity, blur).
   - Add `.overlay { if !reduceMotion { shimmer } }`, where `shimmer` is a `TimelineView(.animation)` containing a `GeometryReader`. Inside it, draw a `LinearGradient(stops: [.init(color: .ink.opacity(0), location: 0), .init(color: .ink, location: 0.5), .init(color: .ink.opacity(0), location: 1)], startPoint: .leading, endPoint: .trailing)` with `.frame(width: geo.size.width * 0.6)`. Position its centre at `cx` from the **Text shimmer** spec, measuring `t` from the same `started` date. Then `.mask { Text("Generating quiz").font(.system(size: 17, weight: .bold)).tracking(-0.3) }`, so the highlight only shows inside the glyphs.
   - The overlay sits inside the `.opacity(statusShown ? 1 : 0)` and blur, so it fades and blurs with the text. If modifier order puts it outside, move `.opacity` and `.blur` after `.overlay`.

5. **Rewrite `GenerateGlow`'s drawing** in `app/Vocab/GenerateGlow.swift`:
   - Replace both `Canvas` bodies (the `still` one and the `TimelineView` one) with `HorizonGlowLayer`. Build the `HorizonBand` from the **Generate parameters** above, using the existing `card` computed property, `run.started`, `run.ended` and `run.failed`. Keep the `reduceMotion` branching and the `shown` opacity animation exactly as they are.
   - Keep `.drawingGroup()` off the shader layer. A `colorEffect` on a plain `Rectangle` doesn't need it. If the layer flickers on device, put it back on the `Group` and note why in ADR 0018.
   - Delete `lobes`, `still(in:)`, `draw(in:now:)`, `blob(...)` and the colour statics.
   - Add `.task { await HorizonBand.precompile() }`.

6. **Build and install on the phone** (from `app/`):
   - Find the UDID with `xcrun devicectl list devices` (the iPhone 11 Pro marked "available (paired)").
   - Build: `xcodebuild -project Vocab.xcodeproj -scheme Vocab -destination 'id=<UDID>' -derivedDataPath build -allowProvisioningUpdates build`.
   - Install: `xcrun devicectl device install app --device <UDID> build/Build/Products/Debug-iphoneos/Vocab.app`.
   - Launch: `xcrun devicectl device process launch --device <UDID> com.atharvan16.vocab -- -demo quizload`. The `-demo quizload` flag opens the study sheet and taps Quiz by itself.
   - Before building, check that no other session is building to the phone. If one is, wait. Never switch to a simulator without asking.

7. **Update the ADRs in the same commit.**
   - `docs/adr/0022-quiz.md`, section **Loading glow**:
     - Replace the bullet starting "**The glow is plain radial gradients in a `Canvas`.**" with a bullet describing the Horizon band. Say it is one continuous band drawn by the `horizonGlow` Metal colour effect (`HorizonGlow.metal`, `HorizonBand`), with a fixed outline: a Gaussian falloff from the bottom edge, a 20% arch, and a faint core edge. Its colour flows sideways (`flow = t × 0.045`) through deep → rose → peach → rose, with a 4% breath on a 4.2s period and a static 7% grain against banding. Say it replaced three radial lobes, which read as two blobs because of their flat cores, independent wander and near-identical rose and peach. Say the "no shader, no blur" choice was reversed on purpose. Chosen in `docs/explorations/quiz-band-explorer.html`.
     - In the first bullet of that section, replace "band shape, Wander movement" with "Horizon band, Flow movement".
     - Add a bullet: "**'Generating quiz' shimmers.** An `.ink` highlight 0.6× the text width sweeps left to right across the `.ink3` glyphs: 2.8s linear, then a 0.7s rest, starting 0.2s in. It is off under Reduce Motion. (`QuizLoadingOverlay.status`)".
   - `docs/adr/0018-word-page-edit-mode.md`, bullet "**Generating lights the section card from behind.**":
     - Replace "three lobes along the card's bottom swaying side to side" with "the Horizon band (shared with the quiz glow, `HorizonBand`) anchored 30pt above the card's bottom edge, its colours swaying ±70pt side to side".
     - Add that the light falls off more slowly below its anchor (`below = 1.45`), so it reaches through the home-indicator strip, which the user confirmed is wanted.
     - Keep every timing sentence as it is.
   - `docs/adr/README.md`: bump the decision count for 0022 by one (13 → 14).

## Boundaries

- Do NOT change any timing, delay, curve or phase logic in `DeckView.finishQuizLoading`, `cancelQuizLoading`, `failQuizLoadingIfEmpty`, `WordDetailView.trackGlow` or the `QuizLoading` and `GenerateGlowRun` types.
- Do NOT change the haze (`pageCover(.hazy)`), the status text's position (`geo.size.height * 0.72`), its font, or its fade timings.
- Do NOT touch `AskGlow.swift` (the Ask glow uses VoiceGlowKit and is out of scope).
- Do NOT add dependencies. Do NOT add comments to any file in `app/`.
- Do NOT make the band's outline move: no x/y wander, and no per-lobe scale. Only `flow` (quiz) or `sway` (Generate) moves the colour.
- If any quoted current code doesn't match what you find (the files have drifted since 6f3a1d6), STOP and report instead of improvising.

## Verification

- **Mechanical:** the `xcodebuild ... build` in step 6 succeeds with no new warnings in `HorizonGlow.swift` or `HorizonGlow.metal`. `python3 scripts/comment_ratchet.py` passes.
- **Feel check on the phone** (record the screen over USB, then step through it frame by frame; don't judge from memory):
  - Quiz (`-demo quizload`): the glow reads as **one** band with a smooth top edge. There are never humps, separate patches or a gap between colours, at any frame.
  - The colours drift slowly sideways. The band's height barely changes (±5% over 4.2s).
  - No banding steps in the dark gradient (grain visible only up close).
  - Entry: rises about 60pt while fading in, feeling quick at the start (strong ease-out), not slow.
  - Ready: the band swells into a screen-wide wash and fades in 0.55s, and the quiz is sharp exactly as the wash disappears (compare frame by frame with today's recording).
  - Tap during the wait: the band sinks about 60pt and fades in 0.35s.
  - "Generating quiz": a soft brighter band passes through the letters left to right about every 3.5s, never jumping back mid-word.
  - Generate (word page, edit mode, Write with AI on a section): light appears behind the card's lower half and around its sides, fades in slowly over about 1.1s, and its colours sway side to side. It reaches through the home-indicator strip at the bottom of the screen. When the result lands, it sweeps up behind the card and leaves over the top. On failure, it sinks.
  - Settings → Accessibility → Reduce Motion on: the quiz band holds still (no flow, no breath, no shimmer) and simply fades out when ready. Generate holds still and fades in over 0.3s and out over 0.25s.
  - Both light and dark mode.
- **Performance:** with the Hitches instrument (`xctrace`) during a 5s quiz wait and a Generate run, no new hitches compared with today. The shader runs once per pixel per frame on a full-screen layer; if it hitches on the 11 Pro, render the layer at half resolution (`.scaleEffect` trick or a smaller frame scaled up) and report.
- **Done when:** both glows render the Horizon band on the phone, every feel-check item above holds on the recording, the ratchet passes, and ADRs 0022, 0018 and the README are updated in the same change.
