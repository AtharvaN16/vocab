import SwiftUI

struct WordCard: Identifiable {
    struct Page {
        var top: AnyView
        var foot: AnyView? = nil
        var padTop = WordCards.tilePad
        var padBottom = WordCards.tilePad
    }

    let id: String
    let title: String
    let mark: SectionMotif.Kind
    let pages: [Page]
    var spoken = ""
}

struct WordCards: View {
    let cards: [WordCard]
    let track: CardTrack
    let current: Int
    let onPick: (Int) -> Void
    var opening: PageOpening? = nil
    var onPull: ((CGFloat) -> Void)? = nil
    var onPullEnd: (CGFloat) -> Void = { _ in }
    var onPlace: (CGRect) -> Void = { _ in }
    var pose: CardPose? = nil
    var keys: AnyView? = nil
    var light: GenerateLight? = nil
    var onOutside: () -> Void = {}

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var way: Way?
    @State private var slack: CGFloat = 0
    @State private var movedAt: Double = 0
    @State private var ready = false
    @GestureState private var touching = false
    @GestureState private var catching = false

    private enum Way { case across, down, close, idle }

    static let margin: CGFloat = 24
    static let gap: CGFloat = 24
    static let tabHeight: CGFloat = 48
    static let foot: CGFloat = 16
    static let tilePad: CGFloat = 36
    static let meaningPad: CGFloat = 29
    static let notePad: CGFloat = 31
    static let sideLead: CGFloat = 24
    static let sideTrail: CGFloat = 12
    static let textTrail: CGFloat = 6
    static let readingWidth: CGFloat = 256
    static let pagedWidth: CGFloat = 279
    static let tileRoom: CGFloat = 291
    private static let reach: CGFloat = 400

    var body: some View {
        GeometryReader { geo in
            let box = CGSize(width: max(1, geo.size.width - 2 * Self.margin),
                             height: max(1, geo.size.height - Self.gap - Self.tabHeight - Self.foot))
            ZStack(alignment: .topLeading) {
                Color.clear
                    .frame(width: box.width, height: box.height)
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { onPlace($0) }
                    .offset(x: Self.margin)
                Color.clear
                    .contentShape(Rectangle().inset(by: -Self.reach))
                    .onTapGesture(perform: onOutside)
                    .allowsHitTesting(pose != nil)
                    .accessibilityHidden(true)
                ZStack(alignment: .topLeading) {
                    ForEach(cards.indices, id: \.self) { i in
                        if i == track.section || ready { layer(i, box) }
                    }
                    CardDots(track: track, count: cards.first?.pages.count ?? 0)
                        .offset(x: Self.margin + box.width + CardDots.lead, y: CardDots.middle * box.height)
                        .modifier(OpeningKeyFades(opening: opening))
                        .modifier(BehindEntry(on: pose != nil))
                }
                .modifier(StackPull(opening: opening))
                CardTabs(titles: cards.map(\.title), marks: cards.map(\.mark), track: track, room: geo.size.width,
                         onTouch: { touched() }, onPick: { pick($0) })
                    .offset(y: box.height + Self.gap)
                    .modifier(OpeningKeyFades(opening: opening))
                    .modifier(BehindEntry(on: pose != nil))
                if let keys {
                    keys
                        .modifier(KeysPose(on: pose != nil))
                        .frame(width: box.width)
                        .offset(x: Self.margin, y: (pose?.top ?? 0) + (pose?.height ?? box.height) + EntryKeys.gap)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
            .contentShape(Rectangle().inset(by: pose == nil ? 0 : -Self.reach))
            .gesture(swipe(tabsAt: box.height + Self.gap, in: geo), including: pose == nil && exclusive ? .all : .subviews)
            .simultaneousGesture(swipe(tabsAt: box.height + Self.gap, in: geo), including: pose == nil && !exclusive ? .all : .subviews)
            .simultaneousGesture(catcher, including: track.rolling || catching ? .all : .none)
            .onChange(of: geo.size.width, initial: true) { track.step = box.width + Self.gap }
        }
        .sensoryFeedback(.selection, trigger: track.page)
        .onChange(of: cards.map(\.pages.count), initial: true) { fit() }
        .onChange(of: current) { _, now in if now != track.section { track.pick(now) } }
        .onChange(of: track.section) { _, now in if now != current { onPick(now) } }
        .onChange(of: opening?.stage == .page, initial: true) { _, landed in
            if opening == nil || landed { ready = true }
        }
        .onChange(of: track.rolling) { _, on in if !on { track.noteTop() } }
        .onChange(of: catching) { _, now in if !now { track.endCatch() } }
        .onChange(of: touching) { _, now in
            guard !now else { return }
            Task { @MainActor in
                guard !touching, way != nil else { return }
                finish(0)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            switch edge {
            case .leading: pick(track.section - 1)
            case .trailing: pick(track.section + 1)
            case .top: if track.section == 0 { track.turn(track.page - 1) }
            case .bottom: if track.section == 0 { track.turn(track.page + 1) }
            }
        }
    }

    private var exclusive: Bool { opening == nil && !track.atTop }

    private func touched() {
        opening?.finish()
        light?.leave()
    }

    private func fit() { track.fit(count: cards.count, pages: cards.first?.pages.count ?? 1) }

    private func pick(_ target: Int) {
        guard !track.busy, cards.indices.contains(target) else { return }
        touched()
        track.pick(target)
    }

    private func layer(_ i: Int, _ box: CGSize) -> some View {
        let card = cards[i], on = i == track.section, turns = i == 0 && card.pages.count > 1, pose = on ? pose : nil
        return ZStack(alignment: .topLeading) {
            Theme.cardShape.fill(Theme.tabCard)
                .modifier(LitShadow(light: light))
                .modifier(OpeningLanded(opening: opening, on: on))
                .gesture(TapGesture(), including: pose == nil ? .subviews : .all)
                .frame(height: pose?.height ?? box.height)
                .offset(y: pose?.top ?? 0)
            LightOnEdge(light: light, index: i)
            ZStack(alignment: .topLeading) {
                ForEach(card.pages.indices, id: \.self) { j in
                    CardPage(page: card.pages[j], roll: CardTrack.Roll(section: i, page: j), track: track, height: box.height,
                             pose: pose)
                        .allowsHitTesting(i > 0 || j == track.page)
                        .accessibilityElement(children: .contain)
                        .accessibilityLabel(turns ? "\(card.title) \(j + 1) of \(card.pages.count)" : card.title)
                        .accessibilityHidden(i == 0 && j != track.page)
                }
            }
            .modifier(OpeningBody(opening: opening, on: on))
        }
        .frame(width: box.width, height: box.height)
        .coordinateSpace(.named(GenerateLight.card))
        .modifier(LightLift(light: light, index: i))
        .modifier(CardShift(track: track, index: i))
        .offset(x: Self.margin)
        .allowsHitTesting(on)
        .accessibilityHidden(!on)
        .accessibilityActions {
            if on, turns {
                if track.page < card.pages.count - 1 { Button("Next definition") { track.turn(track.page + 1) } }
                if track.page > 0 { Button("Previous definition") { track.turn(track.page - 1) } }
            }
        }
    }

    private var catcher: some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($catching) { _, on, _ in on = true }
            .onChanged { _ in if track.rolling { track.catchRoll() } }
    }

    private func swipe(tabsAt tabs: CGFloat, in geo: GeometryProxy) -> some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { v in
                let across = v.translation.width, down = v.translation.height
                if way == nil {
                    let start = v.startLocation.y - geo.frame(in: .global).minY
                    way = begin(across: across, down: down, onTabs: start > tabs)
                    slack = way == .across ? across : down
                }
                movedAt = CACurrentMediaTime()
                switch way {
                case .across: track.drag(across - slack)
                case .down: track.drag(down - slack)
                case .close: onPull?(down)
                case .idle, nil: break
                }
            }
            .onEnded { v in
                let fresh = CACurrentMediaTime() - movedAt < 0.09
                switch way {
                case .across: finish(fresh ? v.velocity.width : 0)
                case .down: finish(fresh ? v.velocity.height : 0)
                default: finish(v.velocity.height)
                }
            }
    }

    private func begin(across: CGFloat, down: CGFloat, onTabs: Bool) -> Way {
        guard !onTabs else { return .idle }
        light?.leave()
        if abs(across) > abs(down) {
            opening?.finish()
            track.grab(.across)
            return .across
        }
        if track.atTop && down > 0 || opening?.leaving == true { return onPull == nil ? .idle : .close }
        opening?.finish()
        track.grab(.down)
        return .down
    }

    private func finish(_ speed: CGFloat) {
        let was = way
        way = nil
        switch was {
        case .across, .down: track.letGo(speed, calm: reduceMotion)
        case .close: onPullEnd(speed)
        case .idle, nil: break
        }
    }
}

struct KeysPose: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .offset(y: on || reduceMotion ? 0 : -8)
            .allowsHitTesting(on)
            .accessibilityHidden(!on)
            .animation(on ? .strongEaseOut(0.2).delay(0.12) : .strongEaseOut(0.16), value: on)
    }
}

private struct CardShift: ViewModifier {
    let track: CardTrack
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let p = track.offset(of: index)
        let away = abs(p ?? 1)
        content
            .scaleEffect(reduceMotion ? 1 : 1 - 0.04 * min(1, away))
            .offset(x: reduceMotion ? 0 : (p ?? 0) * track.step)
            .opacity(p == nil ? 0 : reduceMotion ? 1 - away : 1)
    }
}

struct CardPage: View {
    let page: WordCard.Page
    let roll: CardTrack.Roll
    let track: CardTrack
    let height: CGFloat
    let pose: CardPose?
    var pile: PileTrack? = nil
    @State private var tall: CGFloat = 0

    private var reach: CGFloat { max(0, (tall - height).rounded()) }

    var body: some View {
        Color.clear
            .overlay(alignment: .top) {
                RollLayout(least: height - page.padTop - page.padBottom,
                           tops: pose.map { $0.groups.map { $0.map { $0 - page.padTop + track.roll(roll).value } } } ?? []) {
                    page.top.modifier(PagePose(track: track, roll: roll, far: 76))
                    if let foot = page.foot {
                        foot
                            .modifier(PileFoot(track: pile, index: roll.section))
                            .modifier(PagePose(track: track, roll: roll, far: 48))
                    }
                }
                .coordinateSpace(.named(RollLayout.space))
                .padding(.top, page.padTop)
                .padding(.bottom, page.padBottom)
                .padding(.leading, WordCards.sideLead)
                .padding(.trailing, WordCards.sideTrail)
                .fixedSize(horizontal: false, vertical: true)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { tall = $0 }
                .modifier(RollOffset(glide: track.roll(roll)))
            }
            .modifier(RollFade(glide: track.roll(roll), reach: reach, height: height, pose: pose))
            .onChange(of: reach, initial: true) { track.setReach(reach, for: roll) }
    }
}

struct RollLayout: Layout {
    let least: CGFloat
    let tops: [CGFloat?]
    static let gap: CGFloat = 36
    static let space = "roll"

    private func heights(_ width: CGFloat?, _ subviews: Subviews) -> [CGFloat] {
        subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)).height }
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let all = heights(proposal.width, subviews)
        let sum = all.reduce(0, +) + Self.gap * CGFloat(max(0, all.count - 1))
        return CGSize(width: proposal.width ?? 0, height: max(least, sum))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let size = ProposedViewSize(width: bounds.width, height: nil), all = heights(bounds.width, subviews)
        for i in subviews.indices {
            let rest = i == 0 ? 0 : bounds.height - all[i]
            subviews[i].place(at: CGPoint(x: bounds.minX, y: bounds.minY + (tops.indices.contains(i) ? tops[i] ?? rest : rest)),
                              anchor: .topLeading, proposal: size)
        }
    }
}

private struct RollOffset: ViewModifier {
    let glide: Glide

    func body(content: Content) -> some View { content.offset(y: -glide.value) }
}

private struct RollFade: ViewModifier {
    let glide: Glide
    let reach: CGFloat
    let height: CGFloat
    let pose: CardPose?

    func body(content: Content) -> some View {
        content.modifier(CardFade(above: pose?.above ?? max(0, glide.value), below: pose?.below ?? max(0, reach - glide.value),
                                  footer: 0, top: pose?.top ?? 0, height: pose?.height ?? height))
    }
}

private struct PagePose: ViewModifier {
    let track: CardTrack
    let roll: CardTrack.Roll
    let far: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let away = roll.section == 0 ? CGFloat(roll.page) - track.down.value : 0
        let shown = 1 - OpeningCurve.smooth(abs(away), 0.06, 0.72)
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .blur(radius: reduceMotion || shown > 0.99 || shown < 0.004 ? 0 : 6 * (1 - shown))
            .opacity(shown < 0.004 ? 0 : shown)
            .offset(y: reduceMotion ? 0 : min(1, max(-1, away)) * far)
    }
}

private struct CardDots: View {
    let track: CardTrack
    let count: Int

    static let lead: CGFloat = 10
    static let middle: CGFloat = 195.0 / 470
    private static let size: CGFloat = 6
    private static let gap: CGFloat = 10

    var body: some View {
        let height = CGFloat(count) * (Self.size + Self.gap) - Self.gap
        VStack(spacing: Self.gap) {
            ForEach(0..<(count > 1 ? count : 0), id: \.self) { i in
                let near = 1 - min(1, abs(CGFloat(i) - track.down.value))
                Circle()
                    .fill(Theme.grey(OpeningCurve.mix(0.30, 0.88, near)))
                    .frame(width: Self.size, height: Self.size)
            }
        }
        .offset(y: -height / 2)
        .opacity(1 - Self.ramp(1 - track.share(of: 0), 0.03, 0.3))
        .opacity(count > 1 ? 1 : 0)
        .animation(.strongEaseOut(0.3), value: count > 1)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func ramp(_ x: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
        min(1, max(0, (x - from) / (to - from)))
    }
}
