# The repair, first draft

Built on 2026-12-28 in another form: with soft pictures instead of live shadows and blur, see ADR 0051 (worktree `pile-repair`). The code below is the first draft and is not what runs in the app. Tried on a copy of the word-pile and speaker-tap work of 2026-12-28: the 11 tests of `WordPileTests` pass, and pictures of the real page show the shadows on the card from the first moment.

**Fault.** The open card is drawn above the whole pile. `PileLid` cuts holes in it for the cards on top, but only over lift 0.24 to 0 (0.14 to 0.53 s after the release), and the shadows of those cards never fall on it. They appear when the card is swapped for its copy in the pile.

**Change.**

`PileTrack`: a second value says who lies on top, apart from the travel.

```swift
let over = Glide()
static let layerUp: CGFloat = 0.1
static let layerDown: CGFloat = 0.2
// open:  over.go(to: 1, response: Self.layerUp, push: 4)
// close: over.go(to: 0, response: Self.layerDown, push: 4)
```

`WordPile.front`: `PileShade(track: track, plan: plan, count: cards.count)` after the `ForEach` of the layers, before the mask. `PileVeil.blur` must not be private any more.

```swift
private struct PileShade: View {
    let track: PileTrack
    let plan: PilePlan
    let count: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let section = track.cards.section, box = plan.box
        if track.lift.value > 0, track.over.value < 1, !reduceMotion {
            ZStack(alignment: .topLeading) {
                ForEach(min(section + 1, count)..<count, id: \.self) { i in
                    Theme.cardShape.fill(.black)
                        .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
                        .frame(width: box.width, height: box.height)
                        .modifier(PileRest(track: track, plan: plan, index: i))
                }
                ForEach(min(section + 1, count)..<count, id: \.self) { i in
                    Theme.cardShape
                        .frame(width: box.width, height: box.height)
                        .modifier(PileRest(track: track, plan: plan, index: i))
                        .blendMode(.destinationOut)
                }
            }
            .frame(width: plan.page.width, height: plan.page.height, alignment: .topLeading)
            .compositingGroup()
            .opacity(1 - track.over.value)
            .mask(alignment: .topLeading) {
                Theme.cardShape
                    .frame(width: box.width, height: box.height)
                    .modifier(PileFront(track: track, plan: plan, index: section))
            }
            .allowsHitTesting(false)
        }
    }
}

private struct PileRest: ViewModifier {
    let track: PileTrack
    let plan: PilePlan
    let index: Int

    func body(content: Content) -> some View {
        let rest = plan.rest(index)
        content
            .scaleEffect(PilePlan.small)
            .rotationEffect(.degrees(rest.lean))
            .offset(x: rest.middle.x - plan.box.width / 2, y: rest.middle.y - plan.box.height / 2 - track.scroll.value)
    }
}

private struct PileLid: View {
    let track: PileTrack
    let plan: PilePlan
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = track.lift.value, over = index > track.cards.section && !reduceMotion && p > 0 ? 1 - track.over.value : 0
        let rest = plan.rest(index)
        Theme.cardShape
            .frame(width: plan.box.width, height: plan.box.height)
            .scaleEffect(PilePlan.small)
            .rotationEffect(.degrees(rest.lean))
            .offset(x: rest.middle.x - plan.box.width / 2, y: rest.middle.y - plan.box.height / 2 - track.scroll.value)
            .blur(radius: PileVeil.blur * OpeningCurve.smooth(p, 0, 1))
            .opacity(over)
            .blendMode(.destinationOut)
    }
}
```

**Still to look at in the app:** the text moves a third of a point to the side when the card is swapped for its copy. It was there before the repair.
