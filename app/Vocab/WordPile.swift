import SwiftUI

extension EnvironmentValues {
    @Entry var pileCopy = false
}

struct WordPile: View {
    let cards: [WordCard]
    let track: PileTrack
    let onPick: (Int?) -> Void
    var opening: PageOpening? = nil
    var onPull: ((CGFloat) -> Void)? = nil
    var onPullEnd: (CGFloat) -> Void = { _ in }
    var onPlace: (CGRect) -> Void = { _ in }
    var pose: CardPose? = nil
    var keys: AnyView? = nil
    var light: GenerateLight? = nil
    var glow: CGRect = .zero
    var onOutside: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var way: Way?
    @State private var slack: CGFloat = 0
    @State private var movedAt: Double = 0
    @State private var ready = false
    @State private var busy = false
    @GestureState private var touching = false
    @GestureState private var catching = false

    private enum Way { case scroll, close, across, down, back, idle }

    private static let space = "word-pile"
    private static let around: CGFloat = 400
    private static let underHeader: CGFloat = -14

    var body: some View {
        GeometryReader { geo in
            let box = CGSize(width: max(1, geo.size.width - 2 * WordCards.margin),
                             height: max(1, geo.size.height - WordCards.gap - WordCards.tabHeight - WordCards.foot))
            let plan = PilePlan(page: geo.size, box: box, texts: cards.indices.map { track.texts[$0] ?? 0 })
            let above = geo.frame(in: .global).minY, screen = KeyWindow.metrics.size.height
            ZStack(alignment: .topLeading) {
                places(plan)
                pile(plan)
                    .modifier(BehindEntry(on: pose != nil))
                Color.clear
                    .contentShape(Rectangle().inset(by: -Self.around))
                    .onTapGesture {
                        guard pose == nil else { return onOutside() }
                        if !busy { shut() }
                    }
                    .allowsHitTesting(track.isOpen)
                    .accessibilityHidden(true)
                if let light {
                    LightBehindCard(light: light, card: glow, opening: opening, covered: pose != nil)
                        .modifier(LampPose(track: track))
                        .frame(width: geo.size.width, height: screen)
                        .offset(y: -above)
                }
                front(plan)
                PileFade(solid: max(0, above - PileFade.head - PileFade.soft), soft: PileFade.soft)
                    .offset(y: -above)
                    .opacity(pose == nil ? 1 : 0)
                    .modifier(OpeningKeyFades(opening: opening))
                PileFade(solid: 0, soft: PileFade.foot)
                    .scaleEffect(y: -1)
                    .offset(y: screen - above - PileFade.foot)
                    .modifier(LampRoom(track: track, light: light))
                    .opacity(pose == nil ? 1 : 0)
                    .modifier(OpeningKeyFades(opening: opening))
                if let keys {
                    keys
                        .modifier(KeysPose(on: pose != nil))
                        .frame(width: box.width)
                        .offset(x: WordCards.margin, y: PilePlan.drop + (pose?.top ?? 0) + (pose?.height ?? box.height) + EntryKeys.gap)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .coordinateSpace(.named(Self.space))
            .contentShape(Rectangle().inset(by: pose == nil ? 0 : -Self.around))
            .gesture(swipe, including: pose == nil && exclusive ? .all : .subviews)
            .simultaneousGesture(swipe, including: pose == nil && !exclusive ? .all : .subviews)
            .simultaneousGesture(catcher, including: track.rolling || catching ? .all : .subviews)
            .onChange(of: box.width, initial: true) { track.cards.step = box.width + WordCards.gap }
            .onChange(of: plan.reach, initial: true) { _, reach in track.fit(reach) }
            .onChange(of: track.cards.clicks) { track.follow(plan) }
            .accessibilityScrollAction { edge in scrolled(edge, by: geo.size.height * 0.7) }
        }
        .sensoryFeedback(.selection, trigger: track.cards.clicks)
        .sensoryFeedback(.impact(weight: .light), trigger: track.ticks)
        .onChange(of: cards.count, initial: true) { _, count in track.cards.fit(count: count, pages: 0) }
        .onChange(of: track.isOpen ? track.cards.section : nil) { _, now in onPick(now) }
        .onChange(of: track.isOpen) { AccessibilityNotification.ScreenChanged().post() }
        .onChange(of: opening?.stage == .page, initial: true) { _, landed in
            if opening == nil || landed { ready = true }
        }
        .onAppear { opening?.landing = { [track] in track.landing } }
        .onChange(of: track.rolling) { _, on in
            guard !on else { return }
            track.noteTop()
            track.cards.noteTop()
        }
        .onChange(of: catching) { _, now in
            guard !now else { return }
            track.cards.endCatch()
            rest()
        }
        .onChange(of: touching) { _, now in
            guard !now else { return }
            Task { @MainActor in
                guard !touching, way != nil else { return }
                finish(0)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAction(.escape) { if track.isOpen { shut() } }
    }

    private var exclusive: Bool { opening == nil && (track.isOpen || !track.atTop) }

    private func places(_ plan: PilePlan) -> some View {
        let first = plan.rest(0).middle, box = plan.box
        return ZStack(alignment: .topLeading) {
            Color.clear
                .frame(width: box.width, height: box.height)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                    track.first = $0
                    opening?.settle(PageOpening.Landing(card: $0, scale: PilePlan.small, lean: PilePlan.leans[0]))
                }
                .offset(x: first.x - box.width / 2, y: first.y - box.height / 2)
            Color.clear
                .frame(width: box.width, height: box.height)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: {
                    track.front = $0
                    onPlace($0)
                }
                .offset(x: plan.open.x - box.width / 2, y: plan.open.y - box.height / 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pile(_ plan: PilePlan) -> some View {
        ZStack(alignment: .topLeading) {
            small(0, plan)
            ZStack(alignment: .topLeading) {
                ForEach(cards.indices.dropFirst(), id: \.self) { i in small(i, plan) }
            }
            .compositingGroup()
            .modifier(PileArrives(open: opening?.calm == false ? opening?.open ?? 1 : 1))
        }
        .modifier(PileScroll(track: track))
        .modifier(StackPull(opening: opening))
        .modifier(PileVeil(track: track))
        .allowsHitTesting(!track.isOpen)
        .accessibilityHidden(track.isOpen)
    }

    private func small(_ i: Int, _ plan: PilePlan) -> some View {
        let carried = i == 0 && !track.isOpen, live = opening?.calm == false ? opening : nil
        return PileCopy(page: cards[i].pages[0], last: i == cards.count - 1, height: plan.box.height) { track.note($0, of: i) }
            .background {
                Theme.cardShape.fill(Theme.tabCard)
                    .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
                    .modifier(OpeningLanded(opening: opening, on: carried))
            }
            .frame(width: plan.box.width, height: plan.box.height)
            .modifier(PileKept(track: track, index: i))
            .modifier(PilePress(space: Self.space) { place in
                guard place.y > Self.underHeader, !busy, !track.isOpen else { return }
                open(i)
            })
            .modifier(PileDeal(open: live?.open ?? 1, grip: live?.grip ?? 0, index: i, rest: plan.rest(i), box: plan.box,
                               carried: carried, slide: live?.slide ?? 0, rise: live?.rise ?? 0, growth: live?.growth ?? 0))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(cards[i].spoken)
            .accessibilityHint("Opens the card")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(i) }
    }

    private func front(_ plan: PilePlan) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(cards.indices, id: \.self) { i in
                if ready || track.isOpen && i == track.cards.section { layer(i, plan) }
            }
        }
        .frame(width: plan.page.width, height: plan.page.height, alignment: .topLeading)
        .mask(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                Rectangle().padding(-Self.around)
                ForEach(cards.indices, id: \.self) { i in PileLid(track: track, plan: plan, index: i) }
            }
            .frame(width: plan.page.width, height: plan.page.height, alignment: .topLeading)
            .compositingGroup()
        }
        .modifier(StackPull(opening: opening))
    }

    private func layer(_ i: Int, _ plan: PilePlan) -> some View {
        let card = cards[i], on = i == track.cards.section && track.isOpen, pose = on ? pose : nil, box = plan.box
        var page = card.pages[0]
        if i < cards.count - 1 { page.foot = page.foot.map { AnyView($0.modifier(PileFoot(track: track, index: i))) } }
        return ZStack(alignment: .topLeading) {
            Theme.cardShape.fill(Theme.tabCard)
                .modifier(LitShadow(light: light))
                .modifier(OpeningLanded(opening: opening, on: on))
                .gesture(TapGesture(), including: pose == nil ? .subviews : .all)
                .frame(height: pose?.height ?? box.height)
                .offset(y: pose?.top ?? 0)
            LightOnEdge(light: light, index: i)
            CardPage(page: page, roll: CardTrack.Roll(section: i, page: 0), track: track.cards, height: box.height, pose: pose)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(card.title)
                .modifier(OpeningBody(opening: opening, on: on))
        }
        .frame(width: box.width, height: box.height)
        .coordinateSpace(.named(GenerateLight.card))
        .modifier(LightLift(light: light, index: i))
        .modifier(PileFront(track: track, plan: plan, index: i))
        .allowsHitTesting(on)
        .accessibilityHidden(!on)
        .accessibilityActions {
            if on {
                if i < cards.count - 1 { Button("Next card") { track.cards.pick(i + 1) } }
                if i > 0 { Button("Previous card") { track.cards.pick(i - 1) } }
                Button("Put the card back") { shut() }
            }
        }
    }

    private func open(_ i: Int) {
        opening?.finish()
        light?.leave()
        track.open(i)
    }

    private func shut() {
        light?.leave()
        track.close()
    }

    private func scrolled(_ edge: Edge, by step: CGFloat) {
        guard track.isOpen else {
            if edge == .top || edge == .bottom { track.turn(edge == .top ? -1 : 1, of: step) }
            return
        }
        switch edge {
        case .leading: track.cards.pick(track.cards.section - 1)
        case .trailing: track.cards.pick(track.cards.section + 1)
        case .top, .bottom: break
        }
    }

    private var catcher: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($catching) { _, on, _ in on = true }
            .onChanged { _ in
                guard track.rolling else { return }
                busy = true
                if track.isOpen { track.cards.catchRoll() } else { track.catchRoll() }
            }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { v in
                let across = v.translation.width, down = v.translation.height
                if way == nil {
                    way = begin(across: across, down: down)
                    slack = way == .across ? across : down
                }
                movedAt = CACurrentMediaTime()
                switch way {
                case .across: track.cards.drag(across - slack)
                case .down: track.cards.drag(down - slack)
                case .scroll: track.drag(down - slack)
                case .back: track.dragBack(down - slack)
                case .close: onPull?(down)
                case .idle, nil: break
                }
            }
            .onEnded { v in
                let fresh = CACurrentMediaTime() - movedAt < 0.09
                switch way {
                case .close: finish(v.velocity.height)
                case .across: finish(fresh ? v.velocity.width : 0)
                default: finish(fresh ? v.velocity.height : 0)
                }
            }
    }

    private func begin(across: CGFloat, down: CGFloat) -> Way {
        busy = true
        light?.leave()
        let sideways = abs(across) > abs(down)
        guard track.isOpen else {
            guard !sideways else { return .idle }
            if track.atTop && down > 0 || opening?.leaving == true { return onPull == nil ? .idle : .close }
            opening?.finish()
            track.grab()
            return .scroll
        }
        opening?.finish()
        if sideways {
            track.cards.grab(.across)
            return .across
        }
        if track.cards.atTop, down > 0 {
            track.cards.touch()
            return .back
        }
        track.cards.grab(.down)
        return .down
    }

    private func finish(_ speed: CGFloat) {
        let was = way
        way = nil
        rest()
        switch was {
        case .across, .down: track.cards.letGo(speed, calm: reduceMotion)
        case .scroll: track.letGo(speed, calm: reduceMotion)
        case .back:
            track.cards.endCatch()
            track.letBack(speed)
        case .close: onPullEnd(speed)
        case .idle, nil: break
        }
    }

    private func rest() {
        Task { @MainActor in if way == nil, !catching { busy = false } }
    }
}

private struct PileCopy: View {
    let page: WordCard.Page
    let last: Bool
    let height: CGFloat
    let onText: (CGFloat) -> Void
    @State private var tall: CGFloat = 0

    var body: some View {
        Color.clear
            .overlay(alignment: .top) {
                RollLayout(least: height - page.padTop - page.padBottom, tops: []) {
                    page.top
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onText(page.padTop + $0) }
                    if last, let foot = page.foot { foot.frame(maxWidth: .infinity, alignment: .leading) }
                }
                .padding(.top, page.padTop)
                .padding(.bottom, page.padBottom)
                .padding(.leading, WordCards.sideLead)
                .padding(.trailing, WordCards.sideTrail)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
            }
            .modifier(PileCut(past: tall - height, height: height))
            .environment(\.pileCopy, true)
            .allowsHitTesting(false)
    }
}

private struct PileCut: ViewModifier {
    let past: CGFloat
    let height: CGFloat

    func body(content: Content) -> some View {
        if past > 1 {
            content
                .modifier(CardFade(above: 0, below: past, footer: 0, height: height))
                .clipShape(Theme.cardShape)
        } else {
            content
        }
    }
}

private struct PileArrives: ViewModifier, Animatable {
    var open: CGFloat

    nonisolated var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    func body(content: Content) -> some View { content.opacity(OpeningCurve.arrives(open)) }
}

private struct PileScroll: ViewModifier {
    let track: PileTrack

    func body(content: Content) -> some View { content.offset(y: -track.scroll.value) }
}

private struct PileVeil: ViewModifier {
    let track: PileTrack
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let fog: CGFloat = 0.45
    private static let blur: CGFloat = 7

    func body(content: Content) -> some View {
        let p = track.lift.value, soft = OpeningCurve.smooth(p, 0, 1)
        if reduceMotion {
            content.compositingGroup().opacity(1 - OpeningCurve.smooth(p, 0, 0.62))
        } else {
            content.blur(radius: Self.blur * soft).opacity(1 - Self.fog * soft)
        }
    }
}

private struct PileKept: ViewModifier {
    let track: PileTrack
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.opacity(PilePose.kept(index, lift: track.lift.value, at: track.cards.at, calm: reduceMotion))
    }
}

private struct PilePress: ViewModifier {
    let space: String
    let onTap: (CGPoint) -> Void
    @State private var pressed = false

    func body(content: Content) -> some View {
        content
            .scaleEffect(pressed ? 0.975 : 1)
            .animation(pressed ? .spring(duration: 0.14, bounce: 0).delay(0.05) : .spring(duration: 0.24, bounce: 0), value: pressed)
            .contentShape(Theme.cardShape)
            .onTapGesture(coordinateSpace: .named(space), perform: onTap)
            .onLongPressGesture(minimumDuration: 60, maximumDistance: 10) {} onPressingChanged: { pressed = $0 }
    }
}

private struct PileDeal: ViewModifier, Animatable {
    var open: CGFloat
    var grip: CGFloat
    let index: Int
    let rest: PilePlan.Rest
    let box: CGSize
    let carried: Bool
    let slide: CGFloat
    let rise: CGFloat
    let growth: CGFloat

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(open, grip) }
        set { open = newValue.first; grip = newValue.second }
    }

    func body(content: Content) -> some View {
        let back = OpeningCurve.arrives(open), left = (1 - open) * (1 - grip)
        let scale = carried ? OpeningCurve.mix(1, PilePlan.small, open) : PilePlan.small
        let below = min(108, 24 + 28 * CGFloat(index)) * (1 - back)
        content
            .blur(radius: carried && back < 0.99 && back > 0 ? 3 * (1 - back) : 0)
            .opacity(index == 0 ? back : 1)
            .scaleEffect(scale)
            .rotationEffect(.degrees(carried ? rest.lean * Double(open) : rest.lean))
            .offset(x: rest.middle.x - box.width / 2 - (carried ? slide * left : 0),
                    y: rest.middle.y - box.height / 2 + (carried ? -rise * left - growth * (1 - open) / 2 * (1 - scale) : below))
    }
}

private struct PileFront: ViewModifier {
    let track: PileTrack
    let plan: PilePlan
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let pose = PilePose.front(index, of: plan, lift: track.lift.value, at: track.cards.at, chosen: track.cards.section,
                                  scroll: track.scroll.value, pull: track.pull.value, step: track.cards.step, calm: reduceMotion)
        content
            .blur(radius: pose.blur)
            .scaleEffect(pose.scale)
            .rotationEffect(.degrees(pose.lean))
            .offset(x: pose.middle.x - plan.box.width / 2, y: pose.middle.y - plan.box.height / 2)
            .opacity(pose.shown)
    }
}

private struct PileLid: View {
    let track: PileTrack
    let plan: PilePlan
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = track.lift.value, over = index > track.cards.section && !reduceMotion && p > 0 ? 1 - OpeningCurve.smooth(p, 0, 0.24) : 0
        let rest = plan.rest(index)
        Theme.cardShape
            .frame(width: plan.box.width, height: plan.box.height)
            .scaleEffect(PilePlan.small)
            .rotationEffect(.degrees(rest.lean))
            .offset(x: rest.middle.x - plan.box.width / 2, y: rest.middle.y - plan.box.height / 2 - track.scroll.value)
            .opacity(over)
            .blendMode(.destinationOut)
    }
}

private struct PileFoot: ViewModifier {
    let track: PileTrack
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shown = reduceMotion || track.cards.section != index ? 1 : OpeningCurve.smooth(track.lift.value, 0.4, 0.96)
        content
            .blur(radius: shown > 0.99 || shown < 0.01 ? 0 : 8 * (1 - shown))
            .opacity(shown)
    }
}

struct PileTitle: View {
    let text: String
    let mark: SectionMotif.Kind
    var count: String? = nil

    private static let mark: CGFloat = 20

    var body: some View {
        HStack(spacing: 8) {
            EngravedMark(kind: mark)
                .frame(width: Self.mark, height: Self.mark)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(text).foregroundStyle(.ink3)
                if let count { Text(count).monospacedDigit().foregroundStyle(.ink4) }
            }
            .font(Theme.sheetLabelFont)
            .tracking(Theme.definitionTracking)
        }
        .lineLimit(1)
        .fixedSize()
        .frame(height: CardPose.label)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct PileLabel: ViewModifier {
    let track: PileTrack?
    let index: Int
    @Environment(\.pileCopy) private var copy
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let raise: CGFloat = 9.5

    func body(content: Content) -> some View {
        let p = copy ? 0 : track.map { reduceMotion || $0.cards.section != index ? 1 : min(1, max(0, $0.lift.value)) } ?? 1
        content
            .scaleEffect(1 / OpeningCurve.mix(PilePlan.small, 1, p), anchor: .topLeading)
            .offset(y: -Self.raise * (1 - p))
    }
}

private struct LampPose: ViewModifier {
    let track: PileTrack

    func body(content: Content) -> some View {
        content.opacity(OpeningCurve.smooth(track.lift.value, 0.6, 1) * (1 - OpeningCurve.smooth(track.pull.value, 0, 70)))
    }
}

private struct LampRoom: ViewModifier {
    let track: PileTrack
    let light: GenerateLight?

    func body(content: Content) -> some View {
        content.opacity(1 - (light?.shade ?? 0) * OpeningCurve.smooth(track.lift.value, 0.6, 1))
    }
}

private struct PileFade: View {
    let solid: CGFloat
    let soft: CGFloat

    static let head: CGFloat = 6
    static let soft: CGFloat = 51
    static let foot: CGFloat = 90

    var body: some View {
        VStack(spacing: 0) {
            Theme.grey(Theme.tabPageGrey).frame(height: solid)
            LinearGradient(stops: (0...10).map { k in
                let t = CGFloat(k) / 10
                return Gradient.Stop(color: Theme.grey(Theme.tabPageGrey).opacity(1 - OpeningCurve.smooth(t, 0, 1)), location: t)
            }, startPoint: .top, endPoint: .bottom)
            .frame(height: soft)
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
