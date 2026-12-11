# 0004. Motion timings and choreography

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/Motion.swift`, `app/Vocab/AskView.swift`, `app/Vocab/Backdrop.swift`, `app/Vocab/DeckView.swift`, `app/Vocab/SearchView.swift`, `app/Vocab/SwipeCard.swift`, `app/Vocab/Theme.swift`, `app/Vocab/WordDetailView.swift`

## Context

Gesture motion is tuned for symmetric, snappy springs (about 0.3s) with blur and opacity transitions; moments of delight and AI arrivals get slower, gentler pacing. These values were picked by recording on device; they are not defaults.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

- **The asked question leaves with no transition.** By the time `asked` changes, the whole exchange has already faded and blurred out via `contentOut`, so the question's removal transition is `.identity`; adding a fade-out would play a second, invisible exit and delay the next question. (`AskView.body`)
- **A tapped suggestion stays pressed until it leaves.** `PressStyle(held:)` keeps the tapped preset (and tapped follow-up) in its pressed state through the exit wave instead of springing back first. (`AskView.presetList`, `FollowUps`)
- **Ask's opening questions start at 0.16, 0.23, 0.29 and 0.33s after the swipe commits.** The first lands as the card settles into its park (a 0.45s spring); the gaps tighten so the four read as one wave, all started by ~0.33s. Each row rises 14, 11, 9 then 8pt. (`AskView.arrivalStarts`, `AskView.arrivalRise`)
- **Presets step in on open, vanish silently on close.** Opening: each question gets its own 0.55s spring so later rows keep moving while earlier ones settle. Closing: nothing animates since the panel is already fading with the card; the rows are cleared without animation 0.5s later, once out of sight, so the next open starts from empty. Reopening mid-close cancels the clear. (`AskView.stagePresets(_:)`)
- **The suggestion exit wave starts where the finger was.** Rows nearest the tapped one leave first (delays 0, 0.08, 0.15, 0.20s), drifting ±14pt away from it; the tapped row leaves last (+0.16s), in place, with a slight 0.98 scale. A typed question has no tapped row, so the wave runs top to bottom with a -12pt drift. Reduce Motion: a plain 0.25s fade. (`AskView.exitMotion(for:)`)
- **Lists whose rows stagger in have an identity transition.** The candidate rows carry their own `ArriveOnce` entrance; the list itself uses `.transition(.identity)` so an outer fade doesn't play over the stagger. (`AskView.candidateList`)
- **Staggers use tightening gaps.** Find-a-word candidates start at 0, 0.05, 0.09, 0.12, 0.14, 0.15s so the list arrives as one wave rather than a queue; equal gaps read as items loading one by one. (`AskView.stagger(_:)`)
- **The answer never arrives with the question.** Words are scheduled no earlier than exit time + 0.65s, the duration of the question's rise-in spring, so the question settles before the first word shows. The thinking shimmer appears only if nothing has arrived by then. (`AskView.ask(_:fresh:)`)
- **Old answers are cleared without animation while invisible.** Between the exit and the new question's entrance, tokens, candidates, error and follow-ups are reset inside a `disablesAnimations` transaction, so nothing from the previous answer can ghost back in during the entrance. (`AskView.ask(_:fresh:)`)
- **Exits use a strong ease-out, cubic-bezier(0.23, 1, 0.32, 1).** It moves at once and settles long, so exits start without hesitation. (`Animation.strongEaseOut(_:)`)
- **Named curves live in one file, and the no-bounce 0.3s spring has one name (2026-12-11).** `Motion.swift` holds `strongEaseOut`, `strongEaseInOut`, the drawer curve (`drawer(_:)`, `drawerOpen`, `drawerClose`) and their `UnitCurve`s; code uses these names instead of typing out the bezier. `.smooth(duration: 0.3)` and `.spring(duration: 0.3, bounce: 0)` are the same spring, so the app writes the second everywhere; `.snappy` is different (it bounces) and stays. The island springs stay in `IslandSearch.swift` beside the toss they depend on. (`Motion.swift`)
- **The question rises 24pt with a slight bounce; focus doesn't bounce.** Movement is a 0.65s spring with bounce 0.18 (lands ~2-3pt high and eases back); opacity and blur run on a separate 0.45s strong ease-out so they can't overshoot. One shared spring would make the blur overshoot. (`RiseIn`)
- **Staggered entrances use a timer, not an animation delay.** A delayed animation started inside another transaction runs with that transaction, so `.animation(...).delay(...)` collapses the wave into one fade; `ArriveOnce` sleeps for its delay in `.task` and then animates. (`ArriveOnce`)
- **Everything that rises from the bottom uses the iOS drawer curve.** `drawerOpen` is `timingCurve(0.32, 0.72, 0, 1)` over 0.5s, the Ionic drawer curve as used by Vaul; `drawerClose` is the same curve over 0.4s, so exits run a little faster. Sheets, confirmations and the fog behind them all share it. (`Animation.drawerOpen`, `Animation.drawerClose`)
- **Hold deepens the press to about 0.96, linearly.** The hold scale (0.98) stacks on the press scale (0.98) for about 0.96 when the hold fires. It runs linear over `holdDuration` while the user is deciding, and springs back when the hold answers. (`SwipeCard.body`, `SwipeCard.holding`)
- **The hold release uses the delete lift's spring.** When a long press fires, the press releases on `.spring(duration: 0.3, bounce: 0)`, the same spring DeckView uses to lift the card for delete, so the two read as one move. Change them together. (`SwipeCard.drag`, `DeckView` delete lift)
- **Cancelled swipes bounce; committed ones settle with the sheet.** Release springs are seeded with the finger's velocity. A cancel snaps back in 0.4 s with 0.2 bounce ("not this time"). A commit opens a sheet, so the card returns in 0.45 s with no bounce, the sheet's unhurried family, rising with it as one move instead of wobbling under it. Reduce Motion drops the bounce. (`SwipeCard.drag`)
- **Under-cards recede behind a page-coloured veil, not by fading.** The pixels match a fade over the page, but the card stays solid and the veil is one plain layer; the veil also keeps the top card's edge visible since both cards share a fill. At `revealed` 0 the card is fully transparent so SwiftUI drops it from rendering: a covered card left blurred cost three blur passes a frame. `simple` (fast swiping) drops the blur, the one costly effect. (`View.underCard(_:simple:)`, `Veil`)
- **A fully covered card recedes by 0.4.** Enough to show the top card's edge, small enough that lifting it does not read as a flash. (`Veil.receded`)
- **The veil eases off squared.** It clears faster than the reveal, so most of it is gone while the finger is still dragging and little is left to lift when the top card is thrown. (`Veil.amount(revealed:)`)
- **Search mounts `FormingWarmup`.** It builds the forming card's GPU pipelines before the first word can be tapped, so the first forming animation does not hitch. (`SearchView.body`, `FormingWarmup`)
- **Suggestions support the term's glide.** They come in with it out of a light blur (4 pt) and a 6 pt rise over 0.26 s, and leave on a 0.12 s fade while the term is already moving. Reduce Motion keeps only the fade. (`AnyTransition.suggestion(reduceMotion:)`, `SuggestionIn`)
- **Hints only fade, and leave faster than they come (0.2 s in, 0.1 s out).** They are decoration, so they get no movement. (`AnyTransition.hint`)
- **The word page moves on three values.** `move` (spring 0.3s, no bounce) for anything that travels (scroll between sections, bar labels, a held word folding in); `change` (strong ease-out 0.25s) for the page rearranging (Edit/Done, rows and pills coming and going); and a 0.2s strong ease-out for plain fades (`Quieted`, the bottom bar, bar faces). (`WordDetailView.move`, `WordDetailView.change`)
- **Reduce Motion: fades only.** The page's `soft` transition is `.blurReplace` normally, plain opacity with Reduce Motion, because `blurReplace` also scales. (`WordDetailView.soft`)
- **Edit/Done swaps never show both versions.** The outgoing version (reading text vs edit rows, reading vs edit pills, the bar title) leaves at once with a 0.12s fade and drops out of layout; the incoming one comes into focus from a 2pt blur on `change`, with no scale (`SoftFocus`, because `blurReplace` scales). Only the new version moves. (`WordDetailView.swap`, `WordDetailView.swapOut`, `SoftFocus`)
- **Done hands the title back with a small drop.** The bar's "Edit" leaves at once and the word comes down 8pt into focus (`SoftFocus(rise: -8)`); Reduce Motion only fades. (`WordDetailView.wordPage`)
- **Done's page fade is opacity only.** A whole-page blur during the reading page's fade-in dropped frames on the iPhone 11 Pro (GPU-bound) during the very fade it was dressing. (`WordDetailView.wordPage`)
- **Bar faces use the bottom bar's 0.2s fade.** The top bar's face swaps animate on the same 0.2s strong ease-out as the bottom bar's fade, so both bars change together. (`WordDetailView.topBar`)
- **The next label blurs across.** Two flush-left words of different lengths smeared into each other in a plain crossfade, so the label swaps with `soft` (blurReplace). (`WordDetailView.bottomBar`)
- **Section travel uses `move`.** Next/back scroll on the 0.3s spring so it reads as travelling down the page without dragging on a button tapped many times a visit; with Reduce Motion the page jumps. The bar's label and back button animate on the same value. (`WordDetailView.go`, `WordDetailView.bottomBar`)
- **Slow where you decide, quick where the app answers.** The hold fills over the full second, but letting go drains the ring in 0.2s. (`HoldToAdd`)
- **Bar faces swap with a little blur and shrink.** The leaving face blurs 2pt and scales to 0.96 as it fades, so a circle turning into a wide pill (✕ to Cancel, Edit to Save) reads as one change rather than a flash; Reduce Motion only fades. (`BarFace`)
- **Wait for display frames, not time, after a heavy layout.** `DisplayFrames` counts CADisplayLink ticks so motion starts only once the layout has been drawn; a timed sleep would start it mid-stall and skip its first part. (`DisplayFrames`)
- **Spring initial velocity is converted to SwiftUI's relative unit.** SwiftUI's `initialVelocity` is relative to the distance still to travel, so finger speed in pt/s is divided by the remaining distance (0 when under 1 pt). (`DeckView.relative`, `DeckView.releaseAsk`)
- **Press feedback scales without bounce.** A tap applies no force, so `PressStyle` uses bounce-0 springs. (`PressStyle`)
- **Press scale is 0.94 for round controls and 0.97 for wide rows.** At 0.94 a wide row visibly narrows, so rows and wide text pass `pressedScale: 0.97`. (`PressStyle.pressedScale`)
- **Press in 0.12 s, release 0.2 s.** The fast press-in makes the touch land at once; the slower release lets letting go ease. (`PressStyle.makeBody(configuration:)`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
