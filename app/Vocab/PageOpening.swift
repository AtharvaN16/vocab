import SwiftUI

@MainActor @Observable
final class PageOpening {
    enum Stage { case deck, waiting, flying, page }

    struct Origin {
        var card: CGRect = .zero
        var leadKey: CGPoint = .zero
        var trailKey: CGPoint = .zero
        var listKey: CGPoint = .zero
        var studyKey: CGPoint = .zero
        var leadsBack = false
        var titleSize: CGFloat?

        func key(_ slot: OpeningKey.Slot) -> CGPoint {
            switch slot {
            case .lead: leadKey
            case .trail: trailKey
            case .list: listKey
            case .study: studyKey
            }
        }
    }

    struct Landing: Equatable {
        var card: CGRect
        var scale: CGFloat = 1
        var lean: Double = 0
        var holds = false
        var head: HeadPose?
    }

    private(set) var stage = Stage.deck
    private(set) var open: CGFloat = 0
    private(set) var grip: CGFloat = 0
    private(set) var pull: CGFloat = 0
    private(set) var ticks = 0
    private(set) var calm = false
    private(set) var flies = false
    private(set) var stays = false
    private(set) var late = false
    private(set) var origin = Origin()
    private(set) var style = WordPageStyle.tabs
    private(set) var card: CGRect = .zero
    private(set) var word: CGRect = .zero
    private(set) var head: HeadPose?
    private(set) var scale: CGFloat = 1
    private(set) var lean: Double = 0

    @ObservationIgnored var landing: (() -> Landing?)?
    @ObservationIgnored private var sameText: (() -> Bool)?
    @ObservationIgnored private var holds = false

    @ObservationIgnored private var shown: CGFloat = 0
    @ObservationIgnored private var shownGrip: CGFloat = 0
    @ObservationIgnored private var shownPull: CGFloat = 0
    @ObservationIgnored private var run = 0
    @ObservationIgnored private var target: CGFloat = 1
    @ObservationIgnored private var nearEnough = PageOpening.landing
    @ObservationIgnored private var arriving = false
    @ObservationIgnored private var held = false
    @ObservationIgnored private var armed = false
    @ObservationIgnored private var leavingWhenHeld = false
    @ObservationIgnored private var reach: CGFloat = 0
    @ObservationIgnored private var slack: CGFloat = 0
    @ObservationIgnored private var movedAt: Double = 0
    @ObservationIgnored private var base: CGFloat = 0
    @ObservationIgnored private var landed: (() -> Void)?

    static let line: CGFloat = 110
    static let hysteresis: CGFloat = 15
    static let flick: CGFloat = 700
    static let stopped: Double = 0.1
    static let hint: CGFloat = 0.15
    static let landing: CGFloat = 0.005
    static let earlyLanding: CGFloat = 0.03
    static let deckInset: CGFloat = 32
    static let opening = Animation.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: 12)
    static let closing = Animation.interpolatingSpring(duration: 0.28, bounce: 0, initialVelocity: 12)
    static let fade = Animation.strongEaseOut(0.16)

    var slide: CGFloat { card.isEmpty ? 0 : card.midX - origin.card.midX }
    var rise: CGFloat { card.isEmpty ? 0 : card.minY - origin.card.minY }
    var growth: CGFloat { card.isEmpty ? 0 : card.height - origin.card.height }
    private var knowsWord: Bool { style == .pile ? head != nil : !word.isEmpty }
    var inFlight: Bool { stage != .page && !calm }
    var deckCardGone: Bool { !calm && (stage == .flying || stage == .page) }
    var leaving: Bool { stage == .flying && target == 0 }
    var away: CGFloat { stage == .flying && !calm ? pull + rise * grip * (1 - open) : 0 }
    var chrome: CGFloat { calm || stage == .deck ? 0 : open }

    func prepare(from origin: Origin, calm: Bool, style: WordPageStyle) {
        run += 1
        self.origin = origin
        self.style = style
        self.calm = calm
        card = .zero
        word = .zero
        head = nil
        scale = 1
        lean = 0
        landing = nil
        sameText = nil
        holds = false
        stays = false
        late = false
        still {
            open = 0
            grip = 0
            pull = 0
            stage = .waiting
        }
        shown = 0
        shownGrip = 0
        shownPull = 0
        held = false
        landed = nil
        target = 1
    }

    func settle(card rest: CGRect) {
        if stage != .flying, rest != card { card = rest }
    }

    func settle(_ rest: Landing) {
        settle(card: rest.card)
        guard stage != .flying else { return }
        if scale != rest.scale { scale = rest.scale }
        if lean != rest.lean { lean = rest.lean }
        holds = rest.holds
        if let head = rest.head { settle(head: head) }
    }

    func settle(head rest: HeadPose) {
        if stage != .flying, rest != head { head = rest }
    }

    func wordPose(open: CGFloat, grip: CGFloat) -> HeadPose? {
        guard let head, let size = origin.titleSize else { return nil }
        let lead = OpeningCurve.lead(open), top = origin.card.minY + Self.deckInset + HeadPlan.ascent(at: size)
        var pose = HeadPose.mix(HeadPose(left: origin.card.minX + Self.deckInset, baseline: top, size: size), head, lead)
        pose.baseline += grip * rise * (1 - lead)
        return pose
    }

    private func settleText() {
        let same = flies && holds && sameText?() == true
        if stays != same { stays = same }
        let after = style == .pile && !holds
        if late != after { late = after }
    }

    func settle(word rest: CGRect) {
        if stage != .flying, rest != word { word = rest }
    }

    func takeOff(wordFits: Bool, sameText: @escaping () -> Bool = { false }) async {
        guard stage == .waiting else { return }
        self.sameText = sameText
        let token = run
        flies = wordFits && origin.titleSize != nil
        for _ in 0..<12 where card.isEmpty || (flies && !knowsWord) { await DisplayFrames.wait(1) }
        guard token == run, stage == .waiting else { return }
        if card.isEmpty { calm = true }
        if !knowsWord { flies = false }
        settleText()
        still { stage = .flying }
        CATransaction.flush()
        fly(to: 1, calm ? Self.fade : Self.opening)
    }

    func close(early: Bool = false, landed: @escaping () -> Void) {
        guard stage == .flying || stage == .page else { return }
        self.landed = landed
        guard target != 0 || stage == .page else { return }
        nearEnough = early ? Self.earlyLanding : Self.landing
        held = false
        leave(calm ? Self.fade : Self.closing)
    }

    func reset() {
        run += 1
        held = false
        landed = nil
        still {
            stage = .deck
            open = 0
            grip = 0
            pull = 0
        }
    }

    func finish() {
        guard stage == .flying, target == 1, !held else { return }
        arrive(run)
    }

    func drag(_ dy: CGFloat) {
        guard stage == .flying || stage == .page else { return }
        guard held else {
            grab(dy)
            return
        }
        movedAt = CACurrentMediaTime()
        let y = dy - slack
        reach = y + (leavingWhenHeld ? Self.line : 0)
        let over = reach > Self.line - (armed ? Self.hysteresis : 0)
        let crossed = over != armed
        armed = over
        if calm {
            if crossed, over { ticks += 1 }
            return
        }
        withAnimation(crossed ? .spring(duration: 0.3, bounce: 0) : .interactiveSpring(response: 0.1, dampingFraction: 1)) {
            if crossed, over { ticks += 1 }
            pull = base + follow(y)
            open = over ? 0 : 1 - Self.hint * min(1, max(0, reach / Self.line))
        }
    }

    func release(_ speed: CGFloat, landed: @escaping () -> Void) {
        guard held else { return }
        held = false
        let vy = CACurrentMediaTime() - movedAt < Self.stopped ? speed : 0
        let goes = armed ? vy > -300 : vy > Self.flick && reach > 24
        guard goes else {
            let back = -shownPull
            fly(to: 1, calm ? Self.fade : Self.thrown(vy, over: back, in: 0.25))
            return
        }
        self.landed = landed
        nearEnough = Self.landing
        if !armed { ticks += 1 }
        let back = -(rise * (shown + shownGrip * (1 - shown)) + shownPull)
        leave(calm ? Self.fade : Self.thrown(vy, over: back, in: 0.3))
    }

    func track(open: CGFloat, grip: CGFloat) {
        shown = open
        shownGrip = grip
        check()
    }

    func track(pull: CGFloat) {
        shownPull = pull
        check()
    }

    private func grab(_ dy: CGFloat) {
        run += 1
        if stage == .page, let rest = landing?() {
            settle(rest)
            settleText()
        }
        held = true
        slack = dy
        movedAt = CACurrentMediaTime()
        leavingWhenHeld = leaving
        armed = leavingWhenHeld
        reach = armed ? Self.line : 0
        guard !calm else { return }
        let settled = stage == .page
        base = settled ? 0 : rise * (shown + shownGrip * (1 - shown)) + shownPull - rise
        let now = settled ? 1 : shown
        still {
            stage = .flying
            open = now
            grip = 1
            pull = base
        }
    }

    private func follow(_ y: CGFloat) -> CGFloat {
        if y < 0 { return leavingWhenHeld ? y : 0 }
        let free: CGFloat = 160
        guard y > free else { return y }
        let limit: CGFloat = 180
        return free + (1 - 1 / ((y - free) / limit + 1)) * limit
    }

    private func leave(_ animation: Animation) {
        run += 1
        target = 0
        guard stage == .page else {
            fly(to: 0, animation)
            return
        }
        if let rest = landing?() {
            settle(rest)
            settleText()
        }
        still { stage = .flying }
        CATransaction.flush()
        fly(to: 0, animation)
    }

    private func fly(to target: CGFloat, _ animation: Animation) {
        run += 1
        let token = run
        self.target = target
        arriving = false
        withAnimation(animation, completionCriteria: .removed) {
            open = target
            grip = 0
            pull = 0
        } completion: { [weak self] in
            self?.arrive(token)
        }
    }

    private func check() {
        guard stage == .flying, !held, !arriving, !calm else { return }
        let near = target == 1 ? 1 - shown < 0.003 && abs(shownPull) < 0.3
            : shown < nearEnough && abs(shownPull + rise * shownGrip) < (nearEnough == Self.landing ? 0.3 : 3)
        guard near else { return }
        arriving = true
        let token = run
        Task { @MainActor in arrive(token) }
    }

    private func arrive(_ token: Int) {
        guard token == run, stage == .flying, !held else { return }
        run += 1
        if target == 1 {
            still {
                open = 1
                grip = 0
                pull = 0
                stage = .page
            }
            return
        }
        still { stage = .deck }
        let token = run
        Task { @MainActor in
            await DisplayFrames.wait(1)
            guard token == run else { return }
            let action = landed
            landed = nil
            action?()
        }
    }

    private func still(_ change: () -> Void) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx, change)
    }

    private static func thrown(_ vy: CGFloat, over distance: CGFloat, in duration: Double) -> Animation {
        let rel = abs(distance) < 4 ? 0 : min(20, max(-20, vy / distance))
        return .interpolatingSpring(duration: duration, bounce: 0, initialVelocity: rel)
    }
}

nonisolated enum OpeningCurve {
    static func smooth(_ v: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
        let t = min(1, max(0, (v - from) / (to - from)))
        return t * t * (3 - 2 * t)
    }

    static func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    static func lead(_ open: CGFloat) -> CGFloat { 1 - pow(max(0, 1 - open), 1.29) }

    static func leaves(_ open: CGFloat) -> CGFloat { 1 - smooth(open, 0, 0.42) }

    static func arrives(_ open: CGFloat) -> CGFloat { smooth(open, 0.42, 0.92) }
}

struct OpeningFade: ViewModifier, Animatable {
    var open: CGFloat
    let from: CGFloat
    let to: CGFloat
    var out = false

    nonisolated var animatableData: CGFloat {
        get { open }
        set { open = newValue }
    }

    func body(content: Content) -> some View {
        let v = OpeningCurve.smooth(open, from, to)
        content.opacity(out ? 1 - v : v)
    }
}

struct DeckChromeLeaves: ViewModifier {
    let opening: PageOpening
    let until: CGFloat

    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .modifier(OpeningFade(open: opening.chrome, from: 0, to: until, out: true))
    }
}

struct DeckCardLent: ViewModifier {
    let opening: PageOpening

    func body(content: Content) -> some View {
        content.opacity(opening.deckCardGone ? 0 : 1)
    }
}

struct DeckPileRides: ViewModifier {
    let opening: PageOpening

    func body(content: Content) -> some View {
        content
            .modifier(OpeningFade(open: opening.chrome, from: 0, to: 0.35, out: true))
            .modifier(NearCard(away: opening.away))
            .offset(y: opening.rise * opening.chrome)
    }

    private struct NearCard: ViewModifier, Animatable {
        var away: CGFloat

        nonisolated var animatableData: CGFloat {
            get { away }
            set { away = newValue }
        }

        func body(content: Content) -> some View {
            content.opacity(DeckStack.shown(lift: away))
        }
    }
}

struct DeckCovered: ViewModifier {
    let opening: PageOpening

    func body(content: Content) -> some View {
        content.opacity(opening.stage == .page ? 0 : 1)
    }
}

struct DeckObscured: ViewModifier {
    let opening: PageOpening
    let also: Bool

    func body(content: Content) -> some View {
        content.pageObscured(also || opening.stage == .page)
    }
}

struct DeckTint: View {
    let opening: PageOpening

    var body: some View {
        Theme.grey(opening.style.pageGrey).opacity(opening.chrome)
    }
}

struct OpeningPage: ViewModifier {
    let opening: PageOpening?

    func body(content: Content) -> some View {
        content.opacity(shown)
    }

    private var shown: CGFloat {
        guard let opening else { return 1 }
        if opening.stage == .waiting { return 0 }
        return opening.calm ? opening.open : 1
    }
}

struct OpeningTicks: ViewModifier {
    let opening: PageOpening?

    func body(content: Content) -> some View {
        content.sensoryFeedback(.impact(weight: .light), trigger: opening?.ticks ?? 0) { old, new in new > old }
    }
}

struct OpeningLanded: ViewModifier {
    let opening: PageOpening?
    var on = true

    func body(content: Content) -> some View {
        content.opacity(on && opening?.inFlight == true ? 0 : 1)
    }
}

struct TextLent: ViewModifier {
    let opening: PageOpening?
    @Environment(\.pileCopy) private var copy

    func body(content: Content) -> some View {
        content.opacity(copy && opening?.stays == true && opening?.inFlight == true ? 0 : 1)
    }
}

struct LinesApart: ViewModifier {
    @Environment(\.cardLineGap) private var gap

    func body(content: Content) -> some View {
        if let gap {
            content.textRenderer(Spread(gap: gap))
        } else {
            content
        }
    }

    private nonisolated struct Spread: TextRenderer {
        let gap: CGFloat

        var displayPadding: EdgeInsets { EdgeInsets(top: 0, leading: 0, bottom: 40, trailing: 0) }

        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            for (i, line) in layout.enumerated() {
                var c = context
                c.translateBy(x: 0, y: gap * CGFloat(i))
                c.draw(line)
            }
        }
    }
}

struct PulledBy: ViewModifier, Animatable {
    var pull: CGFloat
    var opening: PageOpening? = nil

    nonisolated var animatableData: CGFloat {
        get { pull }
        set { pull = newValue }
    }

    func body(content: Content) -> some View {
        opening?.track(pull: pull)
        return content.offset(y: pull)
    }
}

struct OpeningBody: ViewModifier {
    let opening: PageOpening?
    var on = true

    func body(content: Content) -> some View {
        let live = on ? opening : nil
        let flat = live.map { $0.calm } ?? true
        content
            .modifier(BodyPose(open: flat ? 1 : live?.open ?? 1, grip: live?.grip ?? 0, rise: live?.rise ?? 0))
    }

    private struct BodyPose: ViewModifier, Animatable {
        var open: CGFloat
        var grip: CGFloat
        let rise: CGFloat

        nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
            get { AnimatablePair(open, grip) }
            set { open = newValue.first; grip = newValue.second }
        }

        func body(content: Content) -> some View {
            let back = OpeningCurve.arrives(open)
            content
                .blur(radius: back < 0.99 && back > 0 ? 3 * (1 - back) : 0)
                .opacity(back)
                .offset(y: -rise * (1 - open) * (1 - grip))
        }
    }
}

struct StackPull: ViewModifier {
    let opening: PageOpening?

    func body(content: Content) -> some View {
        content.modifier(PulledBy(pull: opening?.pull ?? 0))
    }
}

struct OpeningFoot: ViewModifier {
    let opening: PageOpening?

    func body(content: Content) -> some View {
        content.offset(y: opening.map { $0.calm ? 0 : -$0.growth * (1 - $0.open) } ?? 0)
    }
}

struct OpeningHeaderText: ViewModifier {
    let opening: PageOpening?
    var isWord = false

    func body(content: Content) -> some View {
        let flight = opening?.inFlight == true
        content
            .modifier(OpeningFade(open: opening.map { $0.calm ? 1 : $0.open } ?? 1, from: 0.42, to: 0.92))
            .opacity(isWord && flight && opening?.flies == true ? 0 : 1)
            .modifier(PulledBy(pull: opening?.pull ?? 0))
    }
}

struct OpeningKeyFades: ViewModifier {
    let opening: PageOpening?

    func body(content: Content) -> some View {
        content.modifier(OpeningFade(open: opening.map { $0.calm ? 1 : $0.open } ?? 1, from: 0.4, to: 0.95))
    }
}

struct OpeningKey: ViewModifier {
    enum Slot { case lead, trail, list, study }

    let opening: PageOpening?
    let slot: Slot
    @State private var rest: CGPoint = .zero

    func body(content: Content) -> some View {
        content
            .modifier(KeyPose(open: opening.map { $0.calm ? 1 : $0.open } ?? 1, from: from,
                              size: slot == .lead || slot == .trail ? Theme.headerKey / Theme.headerButton : 1))
            .onGeometryChange(for: CGPoint.self) { g in
                let r = g.frame(in: .global)
                return CGPoint(x: r.midX, y: r.midY)
            } action: { rest = $0 }
    }

    private var from: CGSize {
        guard let opening, rest != .zero else { return .zero }
        let key = opening.origin.key(slot)
        return key == .zero ? .zero : CGSize(width: key.x - rest.x, height: key.y - rest.y)
    }

    private struct KeyPose: ViewModifier, Animatable {
        var open: CGFloat
        let from: CGSize
        let size: CGFloat

        nonisolated var animatableData: CGFloat {
            get { open }
            set { open = newValue }
        }

        func body(content: Content) -> some View {
            content
                .scaleEffect(OpeningCurve.mix(size, 1, open))
                .offset(x: from.width * (1 - open), y: from.height * (1 - open))
        }
    }
}

struct OpeningGlyph<Page: View, Deck: View>: View {
    let opening: PageOpening?
    var ink: CGFloat = 0.88
    var inked = false
    var film = Theme.keyFilm()
    @ViewBuilder let page: Page
    @ViewBuilder let deck: Deck

    var body: some View {
        Swap(open: opening.map { $0.calm ? 1 : $0.open } ?? 1, ink: ink, inked: inked, film: film,
             swaps: opening != nil, lent: opening.map { $0.stage != .deck || $0.calm } ?? true, page: page, deck: deck)
            .frame(width: Theme.headerButton, height: Theme.headerButton)
    }

    private struct Swap: View, Animatable {
        var open: CGFloat
        let ink: CGFloat
        let inked: Bool
        let film: CGFloat
        let swaps: Bool
        let lent: Bool
        let page: Page
        let deck: Deck

        nonisolated var animatableData: CGFloat {
            get { open }
            set { open = newValue }
        }

        var body: some View {
            ZStack {
                if lent { Circle().fill(Theme.film(OpeningCurve.mix(Theme.keyFilm(), film, swaps ? open : 1))) }
                if inked, swaps {
                    Circle().fill(Color.ink).opacity(1 - OpeningCurve.smooth(open, 0, 0.6))
                }
                page
                    .foregroundStyle(Theme.grey(inked ? OpeningCurve.mix(0.06, ink, OpeningCurve.smooth(open, 0.35, 0.7)) : ink))
                    .opacity(OpeningCurve.smooth(open, 0.34, 0.85))
                if swaps {
                    deck
                        .scaleEffect(Theme.headerButton / Theme.headerKey)
                        .foregroundStyle(inked ? Theme.page : Color.ink)
                        .opacity(1 - OpeningCurve.smooth(open, 0, 0.5))
                }
            }
        }
    }
}

struct PageKey<Page: View, Deck: View>: View {
    let opening: PageOpening?
    let slot: OpeningKey.Slot
    @ViewBuilder let page: Page
    @ViewBuilder let deck: Deck

    var body: some View {
        let swaps = opening?.calm == false && opening?.origin.key(slot) != .zero
        Swap(open: swaps ? opening?.open ?? 1 : 1, swaps: swaps, page: page, deck: deck)
            .frame(width: DeckKeys.side, height: DeckKeys.side)
            .contentShape(Circle())
            .modifier(OpeningKeyFades(opening: swaps ? nil : opening))
    }

    private struct Swap: View, Animatable {
        var open: CGFloat
        let swaps: Bool
        let page: Page
        let deck: Deck

        nonisolated var animatableData: CGFloat {
            get { open }
            set { open = newValue }
        }

        var body: some View {
            ZStack {
                Circle()
                    .fill(Theme.grey(OpeningCurve.mix(Theme.controlGrey, Theme.tileGrey, open)))
                    .shadow(color: .black.opacity(0.28 * open), radius: 7, y: 3)
                page.opacity(OpeningCurve.smooth(open, 0.4, 0.95))
                if swaps { deck.compositingGroup().opacity(1 - OpeningCurve.smooth(open, 0, 0.45)) }
            }
            .foregroundStyle(.ink)
        }
    }
}

struct OpeningPlate: View {
    let opening: PageOpening
    let word: Word

    var body: some View {
        if opening.inFlight {
            Plate(open: opening.open, grip: opening.grip, opening: opening, word: word,
                  deck: opening.origin.card, rise: opening.rise, growth: opening.growth, flies: opening.flies, stays: opening.stays,
                  slide: opening.slide, scale: opening.scale, lean: opening.lean, cardGrey: opening.style.cardGrey, lands: Lands(style: opening.style, title: opening.origin.titleSize, stays: opening.stays))
                .modifier(PulledBy(pull: opening.pull, opening: opening))
                .modifier(OpeningLayer())
        }
    }

    private struct Lands {
        var scale: CGFloat = 22.0 / 30.0
        var shift = CGSize(width: 0, height: -23.5)
        var top = CardTitle.definitionTop
        var gap: CGFloat = 0

        init(style: WordPageStyle, title: CGFloat?, stays: Bool) {
            guard style.isSheet else { return }
            let size = max(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale,
                           Theme.cardDefinitionSize * (title ?? Theme.cardWordSize) / Theme.cardWordSize)
            scale = Theme.sheetMeaningSize / size
            shift = CGSize(width: WordCards.sideLead - 32, height: WordCards.meaningPad - CardTitle.definitionTop)
            guard stays else { return }
            top = CardTitle.definitionTop(under: title ?? Theme.cardWordSize)
            shift.height = WordCards.notePad + CardPose.label + CardPose.titleGap - top
            gap = MeaningFit.gap(from: size)
        }
    }

    private struct Plate: View, Animatable {
        var open: CGFloat
        var grip: CGFloat
        let opening: PageOpening
        let word: Word
        let deck: CGRect
        let rise: CGFloat
        let growth: CGFloat
        let flies: Bool
        let stays: Bool
        let slide: CGFloat
        let scale: CGFloat
        let lean: Double
        let cardGrey: CGFloat
        let lands: Lands

        nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
            get { AnimatablePair(open, grip) }
            set { open = newValue.first; grip = newValue.second }
        }

        var body: some View {
            opening.track(open: open, grip: grip)
            let out = stays ? 1 : opening.late ? 1 - OpeningCurve.smooth(open, 0.02, 0.1) : OpeningCurve.leaves(open), away = open + grip * (1 - open)
            let middle = UnitPoint(x: 0.5, y: (deck.height + growth * open) / 2 / max(1, deck.height))
            return ZStack(alignment: .topLeading) {
                surface
                CardFace(word: word, surface: false)
                    .environment(\.cardFacePart, flies ? .meaning : .text)
                    .scaleEffect(OpeningCurve.mix(1, lands.scale, flies ? open : 0),
                                 anchor: UnitPoint(x: 32 / max(1, deck.width), y: lands.top / max(1, deck.height)))
                    .environment(\.cardLineGap, lands.gap * open)
                    .offset(x: flies ? lands.shift.width * open : 0, y: flies ? lands.shift.height * open : 0)
                    .blur(radius: out < 0.99 && out > 0 ? 3 * (1 - out) : 0)
                    .opacity(out)
                CardFace(word: word, surface: false)
                    .environment(\.cardFacePart, .marks)
                    .opacity(1 - OpeningCurve.smooth(open, 0, 0.4))
            }
            .frame(width: deck.width, height: deck.height, alignment: .topLeading)
            .modifier(OpeningLean(open: open))
            .scaleEffect(OpeningCurve.mix(1, scale, open), anchor: middle)
            .rotationEffect(.degrees(lean * Double(open)), anchor: middle)
            .offset(x: deck.minX + slide * away, y: deck.minY + rise * away)
        }

        private var surface: some View {
            ZStack {
                Theme.cardShape.fill(Theme.grey(OpeningCurve.mix(Theme.cardGrey, cardGrey, open)))
                    .shadow(color: .black.opacity(0.35 * open), radius: 20, y: 10)
                Theme.cardShape.fill(Theme.card).modifier(PileCast()).opacity(1 - open)
                ZStack {
                    CardSurface()
                    CardLightPool()
                }
                .clipShape(Theme.cardShape)
                .opacity(1 - open)
                if opening.style == .pile { CardSurface(paper: .pile).clipShape(Theme.cardShape).opacity(open) }
            }
            .frame(width: deck.width, height: max(1, deck.height + growth * open))
        }
    }
}

struct OpeningWord: View {
    let opening: PageOpening
    let text: String
    let size: CGFloat
    let plan: HeadPlan

    var body: some View {
        if opening.inFlight, opening.flies, opening.style == .pile {
            HeadFlight(open: opening.open, grip: opening.grip, opening: opening, text: text, plan: plan)
                .modifier(PulledBy(pull: opening.pull))
                .modifier(OpeningLayer())
        } else if opening.inFlight, opening.flies, let from = opening.origin.titleSize {
            Flight(open: opening.open, grip: opening.grip, text: text, from: from, to: size, deck: opening.origin.card,
                   rest: opening.word, rise: opening.rise)
                .modifier(PulledBy(pull: opening.pull))
                .modifier(OpeningLayer())
        }
    }

    private struct HeadFlight: View, Animatable {
        var open: CGFloat
        var grip: CGFloat
        let opening: PageOpening
        let text: String
        let plan: HeadPlan

        nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
            get { AnimatablePair(open, grip) }
            set { open = newValue.first; grip = newValue.second }
        }

        var body: some View {
            let deck = opening.origin.card, lead = OpeningCurve.lead(open), top = opening.rise * (open + grip * (1 - open))
            var pose = opening.wordPose(open: open, grip: grip) ?? plan.pose(rise: 0)
            pose.left -= deck.minX
            pose.baseline -= deck.minY + top
            return ZStack(alignment: .topLeading) {
                HeadText(text: text, plan: plan)
                    .foregroundStyle(Color.primary.mix(with: .ink, by: Double(lead)))
                    .modifier(HeadPlaced(pose: pose, plan: plan))
                HeadSpeaker(plan: plan)
                    .modifier(SpeakerZoomed(size: pose.size, plan: plan))
                    .modifier(SpeakerPlaced(pose: pose, plan: plan))
                    .opacity(OpeningCurve.smooth(lead, 0.55, 1))
            }
            .frame(width: deck.width, height: deck.height, alignment: .topLeading)
            .modifier(OpeningLean(open: open))
            .offset(x: deck.minX, y: deck.minY + top)
        }
    }

    private struct Flight: View, Animatable {
        var open: CGFloat
        var grip: CGFloat
        let text: String
        let from: CGFloat
        let to: CGFloat
        let deck: CGRect
        let rest: CGRect
        let rise: CGFloat

        nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
            get { AnimatablePair(open, grip) }
            set { open = newValue.first; grip = newValue.second }
        }

        var body: some View {
            let w = OpeningCurve.lead(open)
            let size = OpeningCurve.mix(from, to, w)
            let part = OpeningCurve.mix(from / Theme.detailWordSize, 1, w)
            let top = rise * (open + grip * (1 - open))
            let x = OpeningCurve.mix(32, rest.minX - deck.minX, w)
            let y = OpeningCurve.mix(32, rest.minY - deck.minY, w) + grip * rise * (1 - w) - top
            HStack(alignment: .firstTextBaseline, spacing: WordDetailView.speakerGap * part) {
                Text(text).lineLimit(1)
                Image(systemName: "speaker.wave.2.fill")
                    .font(.system(size: WordDetailView.speakerSize * part, weight: .semibold))
                    .foregroundStyle(.ink3)
                    .offset(y: -WordDetailView.speakerLift(beside: size, part: part))
                    .opacity(OpeningCurve.smooth(w, 0.55, 1))
            }
            .font(.system(size: size, weight: Theme.titleWeight))
            .tracking(OpeningCurve.mix(Theme.wordTracking * from / Theme.cardWordSize, Theme.wordTracking * to / Theme.detailWordSize, w))
            .foregroundStyle(Color.primary.mix(with: .ink, by: Double(w)))
            .fixedSize()
            .offset(x: x, y: y)
            .frame(width: deck.width, height: deck.height, alignment: .topLeading)
            .modifier(OpeningLean(open: open))
            .offset(x: deck.minX, y: deck.minY + top)
        }
    }
}

private struct OpeningLayer: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

private struct OpeningLean: ViewModifier {
    let open: CGFloat

    func body(content: Content) -> some View {
        let light = MotionLight.shared
        let most = CardTilt.maxDegrees * Double(1 - min(1, max(0, open)))
        content
            .rotation3DEffect(.degrees(-light.x * most), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-light.y * most), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
    }
}

struct OpeningPull: ViewModifier {
    let opening: PageOpening?
    let enabled: Bool
    let landed: () -> Void
    @State private var pulling: Bool?
    @GestureState private var touching = false

    func body(content: Content) -> some View {
        let on = opening != nil && enabled
        return content
            .background {
                Color.clear
                    .contentShape(Rectangle())
                    .allowsHitTesting(on)
                    .accessibilityHidden(true)
            }
            .highPriorityGesture(drag, including: on ? .all : .subviews)
            .onChange(of: touching) { _, now in
                guard !now else { return }
                Task { @MainActor in
                    guard pulling == true else { return }
                    pulling = nil
                    opening?.release(0, landed: landed)
                }
            }
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { v in
                if pulling == nil {
                    pulling = v.translation.height > 0 && v.translation.height > abs(v.translation.width)
                }
                if pulling == true { opening?.drag(v.translation.height) }
            }
            .onEnded { v in
                let was = pulling
                pulling = nil
                if was == true { opening?.release(v.velocity.height, landed: landed) }
            }
    }
}

enum CardFacePart {
    case whole, text, meaning, marks, blank

    var title: Double { self == .whole || self == .text ? 1 : 0 }
    var meaning: Double { self == .marks || self == .blank ? 0 : 1 }
    var marks: Double { self == .whole || self == .marks ? 1 : 0 }
}

extension EnvironmentValues {
    @Entry var cardFacePart = CardFacePart.whole
    @Entry var cardTitleHint: CGFloat = 0
    @Entry var cardLineGap: CGFloat?
}
