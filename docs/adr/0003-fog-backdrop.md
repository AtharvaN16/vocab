# 0003. Fog backdrop

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/Backdrop.swift`, `app/Vocab/PageBlur.swift`, `app/Vocab/BottomSheet.swift`, `app/Vocab/DeckView.swift`, `app/Vocab/FormingCard.swift`, `app/Vocab/WordDetailView.swift`, `app/Vocab/WordSheet.swift`
- Tests: `BackdropTests`

## Context

One backdrop is used app-wide behind sheets, confirmations and lifted cards: a 70% page-coloured fog with an 8pt blur and no shrink. Overlays hoist to the page so the whole page fogs, not just the view that presented them.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

- **Confirmations raised inside a sheet are hoisted to the page.** `sheetConfirm` presents through `pageOverlay(item:)` so the whole page fogs behind the card, not just the sheet that asked. Presenting it as a local overlay would fog only the sheet. (`SheetConfirm.body`)
- **Fog is the only backdrop in the app.** Whatever an overlay covers (a sheet, a forming card, a confirmation) fades toward the page colour and goes slightly soft. Nothing else darkens, frosts, shrinks or blurs what sits behind an overlay. The fog always applies to the whole page behind the overlay, never a single panel: sheets wrap the page they are presented from, and overlays that live deep in a view (a pill's card in Ask, a delete confirmation in a sheet) are hoisted to the page's `PageOverlayHost` with `pageOverlay(item:)`. (`Backdrop`, `Fogged`, `pageOverlay(item:content:)`)
- **One exception: the card pull (2026-12-30).** While a card is pulled to a collection, the page behind the panel is already empty, so there is no fog, also not when the panel closes ([ADR 0061](0061-card-pull-landing.md)). (`SheetFollow.fogNow`)
- **Fog is 70% page colour over an 8pt blur (2026-12-11).** `Backdrop.fog` = 0.7 lays the page colour (white in light mode, black in dark) over the page; `Backdrop.blur` = 8pt. The user picked "Hazy + Deep" in docs/explorations/dims-fades-blurs.html, so the one heavier fog that quiz loading used is now the fog everywhere: sheets, confirmations, passing cards and every per-view fade that reads `Backdrop.blur` (`backdropFaded`, `fogged(_:_:)`, Ask's focus fog, the parked card while typing, the deck chrome). It replaced a 2pt blur and a separate 8pt `hazy` depth. (`Backdrop.fog`, `Backdrop.blur`)
- **Two depths: standard and deep (2026-12-11).** `standard` (70% fog, 8pt blur) sits behind sheets, passing cards and quiz loading. `deep` is solid page colour with no blur, kept where the overlay is all there is to look at: Search (ADR 0010) and a word formed from Search, with its actions. Deep is the cheapest: nothing shows, so nothing is blurred. (`Backdrop.Depth`)
- **Fog is linear in the overlay's progress.** `Fogged` scales both the fog opacity and the blur radius linearly with `p` (0 at rest, 1 fully behind), so dragging, releasing and interrupting the overlay keep the fog in step. Nothing moves, so Reduce Motion needs no variant. (`Fogged`)
- **The fog is a full-screen layer beside the page, not an overlay on it.** The page's frame stops at the safe area; an overlay stretched to the screen by measuring it left the strip under the home indicator unfogged, with the bottom of an open sheet showing through brighter. A `ZStack` sibling with `.ignoresSafeArea()` covers it. (`Fogged.body`)
- **The page blur is the system's backdrop blur, not `.blur` on the page (2026-12-29).** `PageBlur` is a layer between the page and the fog. `.blur(radius:)` makes the phone flatten the whole page and blur it at full size on every frame, also while a list scrolls inside an open sheet. A `UIVisualEffectView` blurs what is already on the screen, and it always shows the page as it is now. (`PageBlur`, `Fogged.body`)
- **The strength is a held animation from no effect to `UIBlurEffect(style: .dark)`.** The system has no radius setting, so a paused `UIViewPropertyAnimator` holds it at radius / 20: 40% for the fog's 8pt. At seven steps of the fog on the deck it is on average 0.3 to 1.8 of 255 grey levels from the old blur. The `.dark` tint is part of that match, so another style needs a new comparison. (`BlurPaneView.fullRadius`)
- **The held animation starts again when the app comes back and when the view enters a window.** The system can drop a paused animation in the background, and then the effect jumps to full strength. (`BlurPaneView.start`)
- **UIKit animations are switched on while the held animation starts (2026-12-30).** SwiftUI adds the blur view with animations off. The held animation was then never made: the blur ran at the system's full 20pt, ignored every later radius, and on close it stayed until the end and vanished in one frame. The strength comparison of 2026-12-29 used a fixed fog with no animation, so it did not show this. (`BlurPaneView.hold`)
- **Under a radius of 0.15pt there is no blur view.** `PageBlur` removes it, with no transition of its own, so the page at rest costs what it did before. It leaves a little before 0 because the system draws the page at just under full size for any radius, and that kept the page soft for about 0.05 s longer than the old blur at the end of a close. (`PageBlur.least`)
- **With Reduce Transparency on, the old `.blur` stays.** The system then replaces its own blur with a solid fill. `-fogRealBlur` also brings the old blur back, for a comparison in the same build. (`Fogged.body`, `PageBlur.wanted`)
- **A stored picture of the page was tried and rejected.** `drawHierarchy` takes about 50 ms on an iPhone 11 Pro at any size, so a sheet would open late. `snapshotView` takes about 7 ms but only copies the whole screen, so the picture cannot be renewed under an open sheet and goes out of date when the page changes. It was also slower than the system blur (see Measured).
- **A page-coloured background fills behind the blurred page.** A blurred view only draws its own frame, so what the page painted past it (its background under the status bar and home indicator) would show the black window. `Fogged` puts `Theme.page.ignoresSafeArea()` behind it. (`Fogged.body`)
- **On the plain page, fade the view instead of fogging the screen.** For a view sitting straight on the plain page, when nothing else on the page would change, fading it toward page colour (`opacity(1 - fog * p)`) is exactly the fog over it, with the same blur. It is cheaper than a full-screen fog layer. (`View.backdropFaded(_:)`)
- **Page overlays report covering inside their own animation.** An overlay calls `pageCover(depth)` (nil when it stops covering) inside its own `withAnimation`, so the fog shares the overlay's curve; the host adds no curve of its own. When `pageCover` is nil the overlay is not hosted and must draw its own fog. (`EnvironmentValues.pageCover`, `PageOverlayHost`)
- **The host keeps the last depth through the fade out.** `PageOverlayHost.depth` is only updated when covering is non-nil, so when the last overlay stops covering, the fog fades out from the depth it was at instead of switching to standard mid-fade. (`PageOverlayHost.depth`)
- **The host fog has no curve of its own.** Each overlay reports covering inside its own animation, so the fog moves with whatever brings that overlay in. Adding `.animation` on the host would fight those curves. (`PageOverlayHost.body`)
- **Hoisted overlays resync on any change of the item.** `PageOverlayPresenter` calls `sync()` on every change of `item` (it is `Equatable`), not only on a new id: a forming card's definition arrives after it opens and must reach the hoisted copy. (`PageOverlayPresenter.body`)
- **Each full-screen cover hosts its own page overlays.** A `fullScreenCover` is a separate page, so the word page calls `.pageOverlayHost()` itself for its fog overlays to cover it. (`WordDetailView.body`)
- **Background motion pauses under fog.** The headword ticker stops where it is when the page is obscured (a glide under way finishes) and carries on once uncovered. (`TickerWord`)
- **`pageOverlayHost` is the outermost modifier on the deck.** Hoisted overlays (forming cards, confirmations, the counter word list) must sit above every bottom sheet and fog the whole page, sheets included; applied inside the sheets they would draw underneath them. (`DeckView.body`)
- **Views never read UIKit window geometry while SwiftUI builds them.** Reading `UIWindow.safeAreaInsets` in a view's `body` or in a `@State` initial value makes the hosting view re-enter the update, which closes an AttributeGraph cycle through the page's preferences (`=== AttributeGraph: cycle detected ===` in the console). SwiftUI breaks the cycle by leaving one attribute stale, and on 2026-12-22 that attribute was the overlay host's list: the counter word list never mounted, or mounted at 0 × 0, and only an unrelated overlay after the host hid it. Window size and safe area are measured once by SwiftUI at the app root (`measuresWindow()`, `onGeometryChange`) into the observable `WindowMetrics`; `KeyWindow.metrics` and `IslandGeometry.current` read that. Check a change by launching with `AG_PRINT_CYCLES=4`: the console must show no cycle. (`IslandSearch.swift`, `VocabApp.body`)
- **Buttons over the fog use the solid control grey.** Search's Ask AI button fills with `Theme.control`, not a see-through tint, which would let the fog show through. (`SearchWordStage.actions`)
- **A staying (Search) forming card fogs the page deep.** That card is all there is to look at while it is up, so the page goes fully behind it (`.deep`); a pill's passing card uses the standard fog. (`GenerateStage.body`)
- **A bottom sheet keeps the page obscured until its close finishes.** `Fogged` treats the page as obscured while `p > 0` unless `obscured` is passed. `BottomSheet` passes `mounted`, because its `p` is computed from the sheet's target position and drops to 0 the moment a close starts; deriving it from `p` would restart the page's idle motion under the still-fading fog. (`Fogged.obscured`, `BottomSheet.body`)
- **Idle loops pause while the page is fogged.** `Fogged` marks its content `pageObscured` while covered, because anything still moving under the blur makes the whole screen's blur redraw every frame. Leaving motifs or tickers running behind a sheet costs a full-screen blur per frame for motion nobody can see. (`Fogged.body`, `View.pageObscured(_:)`)
- **Idle loops honour `pageObscured`.** The flag is set whenever the page is behind something: fogged under an overlay or sheet, or under a full-screen cover such as the word page (`DeckView` sets it there). Idle loops (section motifs, the headword ticker, the card heart and tilt light) read it and pause, so nothing animates where nobody can see it. A new idle loop must read it too. An inner `pageObscured(_:)` ORs with any outer one, so an obscured ancestor still holds. (`EnvironmentValues.pageObscured`, `PageObscured`)
- **The blur animates with the fog (2026-12-11).** An 8pt blur stepping on or off would show, so the radius moves with the fog in both directions and the stepped 2pt blur (2026-12-08, `steppedBlur` / `blurOn`) is gone. Search no longer needed the step either: it uses `deep`, which has no blur. (`Fogged.body`)

## Measured

The word list, iPhone 11 Pro, optimized build, one recording of each kind on 2026-12-30, after the held animation was fixed and before the 0.15pt limit. A frame has 16.7 ms.

| | `.blur` | System blur |
| --- | --- | --- |
| Graphics work per frame, average | 11.9 ms | 6.2 ms |
| Graphics work per frame, slowest 5% start at | 30.3 ms | 13.1 ms |
| Frames over 16.7 ms | 62 of 363 | 3 of 330 |
| Late frames | 11 | 2 |

Filmed on the same day: on close the brightness of the card's title follows the old blur frame by frame, for the word list and the Study list.

The menu sheet on the deck, iPhone 11 Pro, optimized build, one recording on 2026-12-29 with three opens and closes for each kind. The system blur probably ran at full strength in this recording, so its column is not the cost of the blur we ship.

| | `.blur` | System blur | Stored picture | No blur |
| --- | --- | --- | --- | --- |
| Graphics work per frame, average | 17.7 ms | 6.9 ms | 11.2 ms | 4.8 ms |
| Graphics work per frame, slowest 5% start at | 32.7 ms | 14.7 ms | 28.6 ms | 5.2 ms |
| Frames over 16.7 ms | 52 of 176 | 0 of 144 | 4 of 71 | 0 of 145 |
| Late frames | 13 | 4 | 5 | 4 |

The late frames that are left also happen with no blur. They come from the app's own work when a sheet opens.

Not measured with the fixed system blur: the menu sheet, scrolling inside an open sheet, the word page, and 120 Hz. Not compared yet: the look over a page with strong colours, and a sheet that is open while the app goes to the background and comes back.

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
