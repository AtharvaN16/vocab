import SwiftUI

extension EnvironmentValues {
    @Entry var pileCopy = false
    @Entry var onPile = false
    @Entry var cardRoom: CGFloat = 0
    @Entry var cardColumn: CGFloat = WordCards.readingWidth
}

struct PileInk: ViewModifier {
    let pile: CGFloat
    let page: CGFloat
    @Environment(\.onPile) private var onPile

    static let lead: CGFloat = 0.74
    static let quiet: CGFloat = 0.56
    static let link: CGFloat = 0.88
    static let plain: CGFloat = 0.65

    static func text(page: CGFloat = lead) -> PileInk { PileInk(pile: quiet, page: page) }

    func body(content: Content) -> some View { content.foregroundStyle(Theme.grey(onPile ? pile : page)) }
}

private struct SoftWait: Equatable {
    let ready: Bool
    let count: Int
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
    @State private var soft = SoftPile()
    @GestureState private var touching = false
    @GestureState private var catching = false

    private enum Way { case scroll, close, across, down, turn, back, idle }

    private static let space = "word-pile"
    private static let around: CGFloat = 400
    private static let underHeader: CGFloat = -14

    var body: some View {
        GeometryReader { geo in
            let box = CGSize(width: max(1, geo.size.width - 2 * WordCards.margin),
                             height: max(1, geo.size.height - WordCards.gap - WordCards.tabHeight - WordCards.foot))
            let plan = PilePlan(page: geo.size, box: box, texts: cards.indices.map { track.texts[$0] ?? 0 })
            let above = geo.frame(in: .global).minY, screen = KeyWindow.metrics.size.height
            let under = max(0, screen - above - geo.size.height), bar = PileEdge.bar(under: under)
            ZStack(alignment: .topLeading) {
                places(plan)
                Color.clear
                    .contentShape(Rectangle().inset(by: -Self.around))
                    .onTapGesture(coordinateSpace: .named(Self.space)) { place in
                        guard pose == nil else { return onOutside() }
                        guard !busy else { return }
                        guard let next = plan.beside(track.cards.section, at: place) else { return shut() }
                        light?.leave()
                        track.cards.pick(next)
                    }
                    .allowsHitTesting(track.isOpen)
                    .accessibilityHidden(true)
                if let light {
                    LightBehindCard(light: light, card: glow, opening: opening, covered: pose != nil)
                        .modifier(LampPose(track: track))
                        .frame(width: geo.size.width, height: screen)
                        .offset(y: -above)
                }
                pile(plan, above: above, screen: screen)
                TopVeil(solid: KeyWindow.metrics.insets.top, end: above + PileEdge.end)
                    .offset(y: -above)
                    .modifier(VeilLeaves(track: track))
                    .opacity(pose == nil ? 1 : 0)
                    .modifier(OpeningKeyFades(opening: opening))
                PileVeil(track: track, near: PileEdge.foot(under: under) - bar, solid: bar, reach: plan.reach)
                    .scaleEffect(y: -1)
                    .offset(y: screen - above - PileEdge.far - bar)
                    .modifier(VeilLeaves(track: track))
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
            .onChange(of: plan.step, initial: true) { _, step in track.cards.step = step }
            .onChange(of: plan.reach, initial: true) { _, reach in track.fit(reach) }
            .onChange(of: track.cards.clicks) { track.follow(plan) }
            .accessibilityScrollAction { edge in scrolled(edge, by: geo.size.height * 0.7) }
            .environment(\.cardRoom, box.height)
            .environment(\.cardColumn, MeaningFit.column(of: box.width))
        }
        .sensoryFeedback(.selection, trigger: track.cards.clicks)
        .sensoryFeedback(.impact(weight: .light), trigger: track.ticks)
        .modifier(LiftHaptics(track: track))
        .onChange(of: cards.count, initial: true) { _, count in track.cards.fit(count: count, pages: 0) }
        .onChange(of: track.isOpen ? track.cards.section : nil) { _, now in onPick(now) }
        .onChange(of: track.isOpen) { AccessibilityNotification.ScreenChanged().post() }
        .onChange(of: opening?.stage == .page, initial: true) { _, landed in
            if opening == nil || landed { ready = true }
        }
        .task(id: SoftWait(ready: ready && !reduceMotion && SoftPile.wanted, count: cards.count)) {
            guard ready, !reduceMotion, SoftPile.wanted else { return }
            await soft.draw(cards.count) { track.isOpen || track.lift.value != 0 || track.rolling || touching }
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
                finish(0, stopped: true)
            }
        }
        .environment(\.onPile, true)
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
                    opening?.settle(PageOpening.Landing(card: $0, scale: PilePlan.small, lean: PilePlan.leans[0], holds: true))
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

    private func pile(_ plan: PilePlan, above: CGFloat, screen: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            small(0, plan)
            ZStack(alignment: .topLeading) {
                ForEach(cards.indices.dropFirst(), id: \.self) { i in small(i, plan).zIndex(Double(i)) }
                front(plan, above: above, screen: screen)
                    .modifier(PileStays(track: track))
                    .zIndex(reduceMotion ? Double(cards.count) : Double(track.cards.section) + 0.5)
            }
            .compositingGroup()
            .modifier(PileArrives(open: opening?.calm == false && !track.isOpen ? opening?.open ?? 1 : 1))
        }
        .modifier(PileScroll(track: track))
        .modifier(StackPull(opening: opening))
    }

    private func small(_ i: Int, _ plan: PilePlan) -> some View {
        let carried = i == 0 && !track.isOpen, live = opening?.calm == false ? opening : nil
        let page = cards[i].pages[0], last = i == cards.count - 1
        return PileCopy(page: page, last: last, height: plan.box.height) { track.note($0, of: i) }
            .background {
                Theme.cardShape.fill(Theme.tabCard)
                    .modifier(PileShadow(soft: soft, track: track, index: i))
                    .overlay { CardSurface(paper: .pile).clipShape(Theme.cardShape) }
                    .modifier(OpeningLanded(opening: opening, on: carried))
            }
            .frame(width: plan.box.width, height: plan.box.height)
            .modifier(SoftSharp(soft: soft, track: track, index: i))
            .overlay {
                SoftCard(soft: soft, track: track, index: i, page: page, last: last, box: plan.box)
            }
            .overlay { SmallWordsGo(track: track, plan: plan, index: i) }
            .modifier(PilePress(space: Self.space) { place in
                guard place.y > Self.underHeader, !busy, !track.isOpen else { return }
                open(i, plan)
            })
            .modifier(PileDeal(open: live?.open ?? 1, grip: live?.grip ?? 0, index: i, rest: plan.rest(i), box: plan.box,
                               carried: carried, stays: live?.stays == true, slide: live?.slide ?? 0, rise: live?.rise ?? 0, growth: live?.growth ?? 0))
            .modifier(PileAside(track: track, soft: soft, plan: plan, index: i))
            .allowsHitTesting(!track.isOpen)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(cards[i].spoken)
            .accessibilityHint("Opens the card")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { open(i, plan) }
            .accessibilityHidden(track.isOpen)
    }

    private func front(_ plan: PilePlan, above: CGFloat, screen: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            if reduceMotion {
                PileDusk(track: track)
                    .frame(width: plan.page.width, height: screen)
                    .offset(y: -above)
            }
            ForEach(cards.indices, id: \.self) { i in
                if ready || track.isOpen && i == track.cards.section { layer(i, plan) }
            }
        }
        .frame(width: plan.page.width, height: plan.page.height, alignment: .topLeading)
    }

    private func layer(_ i: Int, _ plan: PilePlan) -> some View {
        let card = cards[i], on = i == track.cards.section && track.isOpen, box = plan.box
        let writing = pose != nil, pose = on ? pose : nil
        return ZStack(alignment: .topLeading) {
            Theme.cardShape.fill(Theme.tabCard)
                .modifier(LitShadow(light: light))
                .overlay { CardSurface(paper: .pile).clipShape(Theme.cardShape) }
                .modifier(OpeningLanded(opening: opening, on: on))
                .gesture(TapGesture(), including: pose == nil ? .subviews : .all)
                .frame(height: pose?.height ?? box.height)
                .offset(y: pose?.top ?? 0)
            LightOnEdge(light: light, index: i)
            CardPage(page: card.pages[0], roll: CardTrack.Roll(section: i, page: 0), track: track.cards, height: box.height, pose: pose,
                     pile: i < cards.count - 1 ? track : nil)
                .accessibilityElement(children: .contain)
                .accessibilityLabel(card.title)
                .modifier(OpeningBody(opening: opening, on: on))
            FrontWordsGo(track: track, plan: plan, index: i)
        }
        .frame(width: box.width, height: box.height)
        .coordinateSpace(.named(GenerateLight.card))
        .modifier(LightLift(light: light, index: i))
        .modifier(PileFront(track: track, plan: plan, index: i))
        .modifier(PileArrives(open: track.isOpen && !on && opening?.calm == false ? opening?.open ?? 1 : 1))
        .modifier(NeighbourRoom(track: track, light: light, index: i))
        .opacity(writing && !on ? 0 : 1)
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

    private func open(_ i: Int, _ plan: PilePlan) {
        opening?.finish()
        light?.leave()
        track.open(i, on: reduceMotion ? nil : plan)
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
        case .top: examples.turn(by: -1)
        case .bottom: examples.turn(by: 1)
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
                    way = begin(across: across, down: down, from: v.startLocation.y)
                    slack = way == .across ? across : down
                }
                movedAt = CACurrentMediaTime()
                switch way {
                case .across: track.cards.drag(across - slack)
                case .down: track.cards.drag(down - slack)
                case .turn: examples.drag(down - slack)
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

    private var examples: ExampleTrack { track.examples(of: track.cards.section) }

    private func begin(across: CGFloat, down: CGFloat, from start: CGFloat) -> Way {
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
        if examples.takes(down, from: start - track.front.minY, tall: track.cards.isTall) {
            track.cards.touch()
            examples.grab()
            return .turn
        }
        if track.cards.atTop, down > 0 {
            track.cards.touch()
            return .back
        }
        track.cards.grab(.down)
        return .down
    }

    private func finish(_ speed: CGFloat, stopped: Bool = false) {
        let was = way
        way = nil
        rest()
        switch was {
        case .across, .down: track.cards.letGo(speed, calm: reduceMotion)
        case .scroll: track.letGo(speed, calm: reduceMotion)
        case .turn:
            track.cards.endCatch()
            examples.letGo(speed)
        case .back:
            track.cards.endCatch()
            if stopped { track.stay() } else { track.letBack(speed) }
        case .close: onPullEnd(speed)
        case .idle, nil: break
        }
    }

    private func rest() {
        Task { @MainActor in if way == nil, !catching { busy = false } }
    }
}

struct PileCopy: View {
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
                .coordinateSpace(.named(RollLayout.space))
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

private struct PileStays: ViewModifier {
    let track: PileTrack

    func body(content: Content) -> some View {
        content.offset(y: track.isOpen || track.lift.value > 0 ? track.scroll.value : 0)
    }
}

private struct PileAside: ViewModifier {
    let track: PileTrack
    let soft: SoftPile
    let plan: PilePlan
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let rest = plan.rest(index), move = reduceMotion ? .still : track.move(index, lean: rest.lean)
        let shown = move.gone < 1 ? (1 - move.gone) * PilePose.kept(index, chosen: track.cards.section, lift: track.lift.value,
                                                                          calm: reduceMotion) : 0
        let middle = UnitPoint(x: rest.middle.x / plan.box.width, y: rest.middle.y / plan.box.height)
        content
            .blur(radius: reduceMotion || soft.ready ? 0 : SoftPile.blur * move.haze)
            .scaleEffect(1 + move.grow, anchor: middle)
            .rotationEffect(.degrees(move.lean), anchor: middle)
            .offset(x: move.across, y: move.down)
            .modifier(SoftParked(shown: shown))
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
    let stays: Bool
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
            .blur(radius: carried && !stays && back < 0.99 && back > 0 ? 3 * (1 - back) : 0)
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
        let pose = track.frontPose(index, on: plan, calm: reduceMotion)
        content
            .blur(radius: SoftPile.blur * track.left(of: index).haze)
            .scaleEffect(pose.scale)
            .rotationEffect(.degrees(pose.lean))
            .offset(x: pose.middle.x - plan.box.width / 2, y: pose.middle.y - plan.box.height / 2)
            .opacity(pose.shown)
    }
}

private struct WordsGo: View {
    let pose: PilePose?
    let box: CGSize
    var strength: CGFloat = 1

    private static let stops = EasedFade.stops(of: Theme.tabCard) { 1 - EasedFade.smooth($0) }

    var body: some View {
        let band = pose.map { PileEdge.band(on: $0, box: box) }
        Rectangle()
            .fill(LinearGradient(stops: Self.stops, startPoint: band?.start ?? .top, endPoint: band?.end ?? .bottom))
            .padding(PileEdge.inset)
            .opacity(band == nil ? 0 : strength)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct SmallWordsGo: View {
    let track: PileTrack
    let plan: PilePlan
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let pose = track.smallPose(index, on: plan, calm: reduceMotion)
        WordsGo(pose: PileEdge.reaches(pose, box: plan.box) ? pose : nil, box: plan.box)
    }
}

private struct FrontWordsGo: View {
    let track: PileTrack
    let plan: PilePlan
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let p = track.lift.value, strength = PileEdge.words(lift: p, beside: index != track.cards.section)
        WordsGo(pose: !reduceMotion && p > 0 && strength > 0 ? pose : nil, box: plan.box, strength: strength)
    }

    private var pose: PilePose? {
        let pose = track.frontPose(index, on: plan, calm: false)
        return pose.shown > 0 && PileEdge.reaches(pose, box: plan.box) ? pose : nil
    }
}

private struct NeighbourRoom: ViewModifier {
    let track: PileTrack
    let light: GenerateLight?
    let index: Int

    func body(content: Content) -> some View {
        let shade = light?.shade ?? 0
        content.opacity(shade > 0 ? 1 - shade * PilePose.room(index, at: track.cards.at, lift: track.lift.value) : 1)
    }
}

struct PileFoot: ViewModifier {
    let track: PileTrack?
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let near = track.map { PilePose.isNear(index, $0.cards.section) } ?? false, on = track?.cards.section == index
        let shown = if let track, near, !reduceMotion { PilePose.foot(index, chosen: track.cards.section, lift: track.lift.value) } else { CGFloat(1) }
        content
            .blur(radius: !on || shown > 0.99 || shown < 0.01 ? 0 : 8 * (1 - shown))
            .opacity(shown)
    }
}

struct PileTitle: View {
    let text: String
    let mark: SectionMotif.Kind
    var count: String? = nil

    private static let mark: CGFloat = 22

    private var face: CGFloat { mark == .antonyms ? 1.15 * Self.mark : Self.mark }

    var body: some View {
        HStack(spacing: 8) {
            EngravedMark(kind: mark)
                .frame(width: face, height: face)
                .frame(width: Self.mark, height: Self.mark)
                .accessibilityHidden(true)
            HStack(alignment: .firstTextBaseline, spacing: 7) {
                Text(text).foregroundStyle(Theme.grey(PileInk.lead))
                if let count { Text(count).monospacedDigit().foregroundStyle(.ink4) }
            }
            .font(Theme.pileTitleFont)
            .tracking(Theme.definitionTracking)
        }
        .lineLimit(1)
        .fixedSize()
        .frame(height: CardPose.label)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

private struct LampPose: ViewModifier {
    let track: PileTrack

    func body(content: Content) -> some View {
        content.opacity(OpeningCurve.smooth(track.lift.value, 0.6, 1) * (1 - OpeningCurve.smooth(track.pull.value, 0, 70)))
    }
}

private struct VeilLeaves: ViewModifier {
    let track: PileTrack

    func body(content: Content) -> some View {
        content.opacity(PileEdge.covers(lift: track.lift.value))
    }
}

private struct TopVeil: View {
    let solid: CGFloat
    let end: CGFloat

    private static let stops = EasedFade.stops(of: Theme.grey(Theme.tabPageGrey)) { pow(1 - EasedFade.smooth($0), 0.85) }

    var body: some View {
        VStack(spacing: 0) {
            Theme.grey(Theme.tabPageGrey).frame(height: solid)
            LinearGradient(stops: Self.stops, startPoint: .top, endPoint: .bottom)
                .frame(height: max(0, end - solid))
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PileVeil: View {
    let track: PileTrack
    let near: CGFloat
    let solid: CGFloat
    let reach: CGFloat

    private static let stops = EasedFade.stops(of: Theme.grey(Theme.tabPageGrey)) { EasedFade.veil($0) }

    var body: some View {
        VStack(spacing: 0) {
            Theme.grey(Theme.tabPageGrey).frame(height: solid)
            LinearGradient(stops: Self.stops, startPoint: .top, endPoint: .bottom)
                .frame(height: PileEdge.far)
                .modifier(VeilGrows(track: track, near: near, reach: reach))
        }
        .frame(maxWidth: .infinity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct VeilGrows: ViewModifier {
    let track: PileTrack
    let near: CGFloat
    let reach: CGFloat

    func body(content: Content) -> some View {
        content.scaleEffect(y: PileEdge.soft(near: near, hidden: reach - track.scroll.value, lift: track.lift.value) / PileEdge.far, anchor: .top)
    }
}
