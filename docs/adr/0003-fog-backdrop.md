# 0003. Fog backdrop

- Status: Accepted
- Date: 2026-12-02
- Code: `app/Vocab/Backdrop.swift`, `app/Vocab/BottomSheet.swift`, `app/Vocab/DeckView.swift`, `app/Vocab/FormingCard.swift`, `app/Vocab/WordDetailView.swift`, `app/Vocab/WordSheet.swift`

## Context

One backdrop is used app-wide behind sheets, confirmations and lifted cards: a 70% page-coloured fog with a 2pt blur and no shrink. Overlays hoist to the page so the whole page fogs, not just the view that presented them.

Recovered from source comments deleted under [ADR 0001](0001-no-comments-in-source.md).

## Decisions

- **Confirmations raised inside a sheet are hoisted to the page.** `sheetConfirm` presents through `pageOverlay(item:)` so the whole page fogs behind the card, not just the sheet that asked. Presenting it as a local overlay would fog only the sheet. (`SheetConfirm.body`)
- **Fog is the only backdrop in the app.** Whatever an overlay covers (a sheet, a forming card, a confirmation) fades toward the page colour and goes slightly soft. Nothing else darkens, frosts, shrinks or blurs what sits behind an overlay. The fog always applies to the whole page behind the overlay, never a single panel: sheets wrap the page they are presented from, and overlays that live deep in a view (a pill's card in Ask, a delete confirmation in a sheet) are hoisted to the page's `PageOverlayHost` with `pageOverlay(item:)`. (`Backdrop`, `Fogged`, `pageOverlay(item:content:)`)
- **Fog is 70% page colour over a 2pt blur.** `Backdrop.fog` = 0.7 lays the page colour (white in light mode, black in dark) over the page; `Backdrop.blur` = 2pt is just enough that the page's text stops competing with the overlay. (`Backdrop.fog`, `Backdrop.blur`)
- **Two depths: standard and deep.** `standard` (fog and blur) sits behind sheets and passing cards. `deep` is solid page colour with no blur, used where the overlay is all there is to look at (a word formed from Search, with its actions). Deep is the cheapest: nothing shows, so nothing is blurred. (`Backdrop.Depth`)
- **Fog is linear in the overlay's progress.** `Fogged` scales both the fog opacity and the blur radius linearly with `p` (0 at rest, 1 fully behind), so dragging, releasing and interrupting the overlay keep the fog in step. Nothing moves, so Reduce Motion needs no variant. (`Fogged`)
- **The fog is a full-screen layer beside the page, not an overlay on it.** The page's frame stops at the safe area; an overlay stretched to the screen by measuring it left the strip under the home indicator unfogged, with the bottom of an open sheet showing through brighter. A `ZStack` sibling with `.ignoresSafeArea()` covers it. (`Fogged.body`)
- **The blur is always applied; at radius 0 it is free.** `content.blur(radius: depth.blur * p)` is not wrapped in a conditional: SwiftUI drops a zero-radius blur, so at rest it costs nothing. (`Fogged.body`)
- **A page-coloured background fills behind the blurred page.** A blurred view only draws its own frame, so what the page painted past it (its background under the status bar and home indicator) would show the black window. `Fogged` puts `Theme.page.ignoresSafeArea()` behind it. (`Fogged.body`)
- **On the plain page, fade the view instead of fogging the screen.** For a view sitting straight on the plain page, when nothing else on the page would change, fading it toward page colour (`opacity(1 - fog * p)`) is exactly the fog over it, with the same blur. It is cheaper than a full-screen fog layer. (`View.backdropFaded(_:)`)
- **Page overlays report covering inside their own animation.** An overlay calls `pageCover(depth)` (nil when it stops covering) inside its own `withAnimation`, so the fog shares the overlay's curve; the host adds no curve of its own. When `pageCover` is nil the overlay is not hosted and must draw its own fog. (`EnvironmentValues.pageCover`, `PageOverlayHost`)
- **The host keeps the last depth through the fade out.** `PageOverlayHost.depth` is only updated when covering is non-nil, so when the last overlay stops covering, the fog fades out from the depth it was at instead of switching to standard mid-fade. (`PageOverlayHost.depth`)
- **The host fog has no curve of its own.** Each overlay reports covering inside its own animation, so the fog moves with whatever brings that overlay in. Adding `.animation` on the host would fight those curves. (`PageOverlayHost.body`)
- **Hoisted overlays resync on any change of the item.** `PageOverlayPresenter` calls `sync()` on every change of `item` (it is `Equatable`), not only on a new id: a forming card's definition arrives after it opens and must reach the hoisted copy. (`PageOverlayPresenter.body`)
- **Each full-screen cover hosts its own page overlays.** A `fullScreenCover` is a separate page, so the word page calls `.pageOverlayHost()` itself for its fog overlays to cover it. (`WordDetailView.body`)
- **Background motion pauses under fog.** The headword ticker stops where it is when the page is obscured (a glide under way finishes) and carries on once uncovered. (`TickerWord`)
- **`pageOverlayHost` is the outermost modifier on the deck.** Hoisted overlays (forming cards, confirmations) must sit above every bottom sheet and fog the whole page, sheets included; applied inside the sheets they would draw underneath them. (`DeckView.body`)
- **Buttons over the fog use the solid control grey.** Search's Ask AI button fills with `Theme.control`, not a see-through tint, which would let the fog show through. (`SearchWordStage.actions`)
- **A staying (Search) forming card fogs the page deep.** That card is all there is to look at while it is up, so the page goes fully behind it (`.deep`); a pill's passing card uses the standard fog. (`GenerateStage.body`)
- **A bottom sheet keeps the page obscured until its close finishes.** `Fogged` treats the page as obscured while `p > 0` unless `obscured` is passed. `BottomSheet` passes `mounted`, because its `p` is computed from the sheet's target position and drops to 0 the moment a close starts; deriving it from `p` would restart the page's idle motion under the still-fading fog. (`Fogged.obscured`, `BottomSheet.body`)
- **Idle loops pause while the page is fogged.** `Fogged` marks its content `pageObscured` while covered, because anything still moving under the blur makes the whole screen's blur redraw every frame. Leaving motifs or tickers running behind a sheet costs a full-screen blur per frame for motion nobody can see. (`Fogged.body`, `View.pageObscured(_:)`)
- **Idle loops honour `pageObscured`.** The flag is set whenever the page is behind something: fogged under an overlay or sheet, or under a full-screen cover such as the word page (`DeckView` sets it there). Idle loops (section motifs, the headword ticker, the card heart and tilt light) read it and pause, so nothing animates where nobody can see it. A new idle loop must read it too. An inner `pageObscured(_:)` ORs with any outer one, so an obscured ancestor still holds. (`EnvironmentValues.pageObscured`, `PageObscured`)
- **The 2 pt blur steps; only the fog animates (2026-12-08).** Animating the blur radius re-blurs the whole page every frame; on the iPhone 11 Pro the island search dropped about twice as many frames with it (41 vs 22). Page overlays and island search switch the 2 pt blur on the moment the fog starts rising and off once the fog has gone (450 ms after the last cover lifts, longer than any fog fade), so the step always happens under fog or against a still page. The hazy depth (8 pt, quiz loading) still animates its radius, because an 8 pt step would show. (`Fogged.steppedBlur`, `PageOverlayHost.blurOn`)

## Consequences

Change any of these only on purpose: each one was chosen over a simpler-looking alternative. When one changes, update this record in the same commit.
