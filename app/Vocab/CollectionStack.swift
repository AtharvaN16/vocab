import SwiftUI
import SwiftData

enum StackLead: Hashable {
    case all
    case collection(PersistentIdentifier)

    init(_ scope: DeckScope?) {
        switch scope {
        case .collection(let c): self = .collection(c.persistentModelID)
        default: self = .all
        }
    }
}

@MainActor
final class StackSlots {
    var frames: [StackLead: CGRect] = [:]
    var page: CGRect = .zero
}

@MainActor
final class StackTicker: NSObject {
    private let onTick: () -> Void
    private var link: CADisplayLink?

    init(_ onTick: @escaping () -> Void) {
        self.onTick = onTick
    }

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(fire))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func fire() { onTick() }
}

@MainActor @Observable
final class StackZoom {
    var progress: CGFloat = 0
    var active = false
    var arms = 0
    var lead: StackLead = .all
    var nudge: CGSize = .zero
    private(set) var pinching = false

    @ObservationIgnored let slots = StackSlots()
    @ObservationIgnored var card: CGRect = .zero
    @ObservationIgnored var leadSlot: CGRect = .zero
    @ObservationIgnored private var pinch: Pinch?
    @ObservationIgnored private var spring: Spring?
    @ObservationIgnored private var nudgeFrom: CGSize = .zero
    @ObservationIgnored private var nudgeStart: CFTimeInterval = 0
    @ObservationIgnored private lazy var ticker = StackTicker { [weak self] in self?.tick() }

    static let pinchRange: CGFloat = 0.5
    static let chromeOut: ClosedRange<CGFloat> = 0...0.35
    static let faceOut: ClosedRange<CGFloat> = 0...0.3
    static let cardsIn: ClosedRange<CGFloat> = 0.05...0.55
    static let contentIn: ClosedRange<CGFloat> = 0.25...0.65
    static let barIn: ClosedRange<CGFloat> = 0.55...1
    static let spring: Double = 0.34
    static let nudgeSpring: Double = 0.3
    private static let staleRelease: CFTimeInterval = 0.05
    private static let armAt: CGFloat = 0.3
    private static let disarmAt: CGFloat = 0.27
    private static let flick: CGFloat = 1.6
    private static let flickBack: CGFloat = 1

    private struct Spring {
        let target: CGFloat
        var velocity: CGFloat
        var last: CFTimeInterval
        let done: () -> Void
    }

    private struct Pinch {
        let start: CGFloat
        let fromStack: Bool
        var armed = false
        var samples: [(t: CFTimeInterval, p: CGFloat)]
    }

    var isPinching: Bool { pinch != nil }
    var shown: Bool { active || progress > 0.001 }
    var settledOnStack: Bool { !active && progress >= 0.999 }

    func canOpen(_ tile: StackLead) -> Bool {
        guard !pinching else { return false }
        if !active { return progress >= 0.999 }
        return spring?.target == 1 && progress > (tile == lead ? 0.8 : 0.9)
    }

    func finish() {
        guard active, pinch == nil, let s = spring else { return }
        stopSpring()
        set(s.target)
        active = false
    }

    func prepare(lead: StackLead, card: CGRect, nudge: CGSize = .zero) {
        self.lead = lead
        self.card = card
        leadSlot = slots.frames[lead]
            ?? CGRect(x: card.minX, y: card.minY, width: card.width, height: StackMetrics.tileHeight)
        nudgeFrom = nudge
        nudgeStart = CACurrentMediaTime()
        setNudge(nudge)
        if nudge != .zero { ticker.start() }
    }

    func begin() {
        stopSpring()
        let now = progress
        active = true
        pinch = Pinch(start: now, fromStack: now > 0.5, samples: [(CACurrentMediaTime(), now)])
        pinching = true
    }

    func change(_ magnification: CGFloat) {
        guard var p = pinch else { return }
        let raw = p.start + log(max(magnification, 0.01)) / log(Self.pinchRange)
        let value = Self.rubber(raw)
        let t = CACurrentMediaTime()
        p.samples.append((t, value))
        while p.samples.count > 2, let first = p.samples.first, t - first.t > 0.1 { p.samples.removeFirst() }
        let armed = p.fromStack
            ? value < 1 - (p.armed ? Self.disarmAt : Self.armAt)
            : value > (p.armed ? Self.disarmAt : Self.armAt)
        if armed && !p.armed { arms += 1 }
        p.armed = armed
        pinch = p
        set(value)
    }

    func end() -> (target: CGFloat, velocity: CGFloat) {
        guard let p = pinch else { return (progress < 0.5 ? 0 : 1, 0) }
        pinch = nil
        pinching = false
        var velocity: CGFloat = 0
        if let a = p.samples.first, let b = p.samples.last, b.t - a.t > 0.008,
           CACurrentMediaTime() - b.t < Self.staleRelease {
            velocity = (b.p - a.p) / CGFloat(b.t - a.t)
        }
        let target: CGFloat
        if p.fromStack {
            target = (p.armed || velocity < -Self.flick) && velocity < Self.flickBack ? 0 : 1
        } else {
            target = (p.armed || velocity > Self.flick) && velocity > -Self.flickBack ? 1 : 0
        }
        return (target, max(-12, min(12, velocity)))
    }

    func settle(to target: CGFloat, velocity: CGFloat = 0, done: @escaping () -> Void = {}) {
        if active, pinch == nil, spring?.target == target { return }
        let omega = 2 * Double.pi / Self.spring
        let remaining = target - progress
        let limit = CGFloat(omega * 0.9) * abs(remaining)
        let v = remaining * velocity > 0 ? max(-limit, min(limit, velocity)) : velocity
        active = true
        spring = Spring(target: target, velocity: v, last: CACurrentMediaTime(), done: done)
        ticker.start()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        stepNudge(now)
        guard var s = spring else {
            if nudge == .zero { ticker.stop() }
            return
        }
        let dt = min(0.05, now - s.last)
        s.last = now
        let omega = CGFloat(2 * Double.pi / Self.spring)
        let steps = max(1, Int(ceil(dt / 0.004)))
        let h = CGFloat(dt) / CGFloat(steps)
        var x = progress
        for _ in 0..<steps {
            let a = -omega * omega * (x - s.target) - 2 * omega * s.velocity
            s.velocity += a * h
            x += s.velocity * h
        }
        if abs(x - s.target) < 0.0005 && abs(s.velocity) < 0.01 {
            stopSpring()
            set(s.target)
            active = false
            s.done()
            return
        }
        spring = s
        set(x)
    }

    private func stopSpring() {
        spring = nil
        if nudge == .zero { ticker.stop() }
    }

    private func stepNudge(_ now: CFTimeInterval) {
        guard nudge != .zero else { return }
        let omega = 2 * Double.pi / Self.nudgeSpring
        let t = now - nudgeStart
        let k = CGFloat((1 + omega * t) * exp(-omega * t))
        setNudge(k < 0.002 ? .zero : CGSize(width: nudgeFrom.width * k, height: nudgeFrom.height * k))
    }

    private func setNudge(_ value: CGSize) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { nudge = value }
    }

    private func set(_ value: CGFloat) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { progress = value }
    }

    private static func rubber(_ x: CGFloat) -> CGFloat {
        if x > 1 { let o = x - 1; return 1 + 0.5 * o / (1 + 4 * o) }
        if x < 0 { let o = -x; return -0.5 * o / (1 + 4 * o) }
        return x
    }

    static func window(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}

struct StackFadeHost: ViewModifier {
    let zoom: StackZoom
    var card = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        if card && !reduceMotion {
            content.opacity(zoom.shown ? 0 : 1)
        } else {
            content.modifier(StackFade(progress: zoom.progress, reduceMotion: reduceMotion, card: card))
        }
    }
}

private struct StackPageCatch: ViewModifier {
    let zoom: StackZoom

    func body(content: Content) -> some View {
        content.allowsHitTesting(zoom.pinching || zoom.progress >= 0.5)
    }
}

struct StackDeckGate: ViewModifier {
    let zoom: StackZoom

    func body(content: Content) -> some View {
        content.allowsHitTesting(!zoom.pinching && zoom.progress < 0.5)
    }
}

struct StackFade: ViewModifier, Animatable {
    var progress: CGFloat
    var reduceMotion: Bool
    var card = false

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let p = min(1, max(0, progress))
        let away = reduceMotion ? p
            : card ? (p > 0.001 ? 1 : 0)
            : StackZoom.window(StackZoom.chromeOut.lowerBound, StackZoom.chromeOut.upperBound, p)
        content
            .opacity(1 - away)
            .blur(radius: reduceMotion || card ? 0 : Backdrop.blur * away)
    }
}

enum StackMetrics {
    static let tileHeight: CGFloat = 100
    static let tileGap: CGFloat = 10
    static let listTop: CGFloat = 8 + IslandGeometry.headerHeight + 18
    static let nameFont = Font.system(size: 17, weight: .semibold)
    static let countFont = Font.system(size: 17).monospacedDigit()
    static let iconSize: CGFloat = 24
    static let emptyOpacity = 0.4
}

struct StackTile: Identifiable {
    enum Icon {
        case motif(SectionMotif.Kind)
        case mark(CollectionColor)
    }

    let lead: StackLead
    let name: String
    let count: Int
    let icon: Icon
    var empty: Bool { count == 0 }
    var id: StackLead { lead }
}

struct StackPage<Face: View>: View {
    let zoom: StackZoom
    let current: StackLead
    let allCount: Int
    let layers: Int
    let open: (StackLead) -> Void
    let close: () -> Void
    let edit: () -> Void
    let pinch: StackPinch
    @ViewBuilder var face: () -> Face

    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    private var tiles: [StackTile] {
        var list = [StackTile(lead: .all, name: "All words", count: allCount, icon: .motif(.allWords))]
        if let favorites = collections.first(where: \.isFavorites) {
            list.append(StackTile(lead: .collection(favorites.persistentModelID), name: favorites.name,
                                  count: favorites.words.count, icon: .motif(.favorites)))
        }
        for c in collections where !c.isFavorites {
            list.append(StackTile(lead: .collection(c.persistentModelID), name: c.name,
                                  count: c.words.count, icon: .mark(c.color)))
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-stackBigCounts") {
            list = list.map { StackTile(lead: $0.lead, name: $0.name, count: $0.count == 0 ? 0 : $0.count + 12_468, icon: $0.icon) }
        }
        #endif
        return list
    }

    var body: some View {
        StackPageBody(progress: zoom.progress, zoom: zoom, current: current, tiles: tiles, layers: layers, open: open,
                      close: close, edit: edit, face: face)
            .background {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .modifier(StackPageCatch(zoom: zoom))
            }
            .gesture(pinch)
    }
}

private struct StackPageBody<Face: View>: View, Animatable {
    var progress: CGFloat
    let zoom: StackZoom
    let current: StackLead
    let tiles: [StackTile]
    let layers: Int
    let open: (StackLead) -> Void
    let close: () -> Void
    let edit: () -> Void
    let face: () -> Face
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let pc = min(1, max(0, progress))
        let moving = zoom.active && !reduceMotion
        let pageShown: CGFloat = reduceMotion ? pc : moving || pc > 0.5 ? 1 : 0
        let cards = moving ? StackZoom.window(StackZoom.cardsIn.lowerBound, StackZoom.cardsIn.upperBound, pc) : 1
        let names = moving ? StackZoom.window(StackZoom.contentIn.lowerBound, StackZoom.contentIn.upperBound, pc) : 1
        let bar = reduceMotion ? pc : StackZoom.window(StackZoom.barIn.lowerBound, StackZoom.barIn.upperBound, pc)
        return ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: StackMetrics.tileGap) {
                        ForEach(tiles) { tileView($0, moving: moving, cards: cards, names: names) }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, StackMetrics.listTop)
                    .padding(.bottom, 32)
                }
                .task(id: current) {
                    await Task.yield()
                    reveal(current, with: proxy)
                }
            }
            .scrollIndicators(.hidden)
            .scrollDisabled(zoom.pinching || (zoom.active && pc < 0.9))
            .onScrollPhaseChange { _, phase in
                if phase != .idle { zoom.finish() }
            }
            .opacity(pageShown)

            if moving { morph(pc: pc, names: names) }

            topFade
                .opacity(reduceMotion ? pc : StackZoom.window(0.05, 0.5, pc))
                .allowsHitTesting(false)
            self.bar
                .opacity(bar)
                .blur(radius: reduceMotion ? 0 : Backdrop.blur * (1 - bar))
        }
        .allowsHitTesting(pc > 0.5 && !zoom.pinching)
        .accessibilityHidden(pc < 0.999)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots] in
            slots.page = $0
        }
    }

    private func reveal(_ lead: StackLead, with proxy: ScrollViewProxy) {
        guard !zoom.active, zoom.progress < 0.5, let frame = zoom.slots.frames[lead] else { return }
        let page = zoom.slots.page
        guard frame.minY < page.minY + StackMetrics.listTop || frame.maxY > page.maxY - 24 else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { proxy.scrollTo(lead, anchor: .center) }
    }

    private var leadTile: StackTile? {
        tiles.first { $0.lead == zoom.lead }
    }

    private func rowContent(_ tile: StackTile) -> some View {
        HStack(spacing: 14) {
            Group {
                switch tile.icon {
                case .motif(let kind): SectionMotif(kind: kind, size: StackMetrics.iconSize, still: true, drawn: true)
                case .mark(let color): CollectionMark(color: color, size: StackMetrics.iconSize)
                }
            }
            .frame(width: StackMetrics.iconSize, height: StackMetrics.iconSize)
            Text(tile.name)
                .font(StackMetrics.nameFont)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
            Spacer(minLength: 8)
            Text(tile.count.formatted())
                .font(StackMetrics.countFont)
                .foregroundStyle(Color.ink4)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.horizontal, 24)
    }

    private func morph(pc: CGFloat, names: CGFloat) -> some View {
        let rect = StackMorph.geometry(progress: progress, zoom: zoom)
        let slot = zoom.leadSlot
        let grow = progress < 0 ? 1 - progress * 0.3 : 1
        let gone = StackZoom.window(StackZoom.faceOut.lowerBound, StackZoom.faceOut.upperBound, pc)
        return GeometryReader { geo in
            let o = geo.frame(in: .global).origin
            ZStack {
                ZStack {
                    if layers >= 2 { deckLayer(DeckStack.far, Theme.stackFar, rect: rect, tuck: gone) }
                    if layers >= 1 { deckLayer(DeckStack.near, Theme.stackNear, rect: rect, tuck: gone) }
                    ZStack(alignment: .top) {
                        Theme.card
                        face()
                            .frame(width: zoom.card.width, height: zoom.card.height)
                            .opacity(1 - gone)
                            .blur(radius: Backdrop.blur * gone)
                    }
                    .frame(width: rect.width, height: rect.height, alignment: .top)
                    .clipShape(Theme.cardShape)
                }
                .frame(width: rect.width, height: rect.height)
                .modifier(StackTilt(amount: 1 - pc))
                .scaleEffect(grow)
                .position(x: rect.midX - o.x, y: rect.midY - o.y)

                rowContent(leadTile ?? StackTile(lead: .all, name: "", count: 0, icon: .motif(.allWords)))
                    .opacity(names)
                    .blur(radius: Backdrop.blur * (1 - names))
                    .frame(width: rect.width, height: slot.height)
                    .position(x: rect.midX - o.x, y: rect.midY - o.y)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func deckLayer(_ g: (inset: CGFloat, drop: CGFloat), _ fill: Color, rect: CGRect, tuck: CGFloat) -> some View {
        Theme.cardShape
            .fill(fill)
            .frame(width: max(0, rect.width - 2 * g.inset), height: rect.height)
            .offset(y: g.drop * (1 - tuck))
            .opacity(1 - tuck)
    }

    private func tileView(_ tile: StackTile, moving: Bool, cards: CGFloat, names: CGFloat) -> some View {
        let isLead = tile.lead == zoom.lead
        return Button { if !tile.empty && zoom.canOpen(tile.lead) { open(tile.lead) } } label: {
            rowContent(tile)
                .opacity(names)
                .blur(radius: Backdrop.blur * (1 - names))
                .frame(maxWidth: .infinity)
                .frame(height: StackMetrics.tileHeight)
                .background(Theme.card, in: Theme.cardShape)
                .contentShape(Theme.cardShape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(tile.empty)
        .opacity(tile.empty ? StackMetrics.emptyOpacity : 1)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots] in
            slots.frames[tile.lead] = $0
        }
        .offset(y: moving && !isLead ? neighbourShift(for: tile.lead) : 0)
        .opacity(moving ? (isLead ? 0 : cards) : 1)
    }

    private func neighbourShift(for lead: StackLead) -> CGFloat {
        guard let frame = zoom.slots.frames[lead] else { return 0 }
        let slot = zoom.leadSlot
        let m = StackMorph.geometry(progress: progress, zoom: zoom)
        return frame.minY < slot.minY ? m.minY - slot.minY : m.maxY - slot.maxY
    }

    private var topFade: some View {
        Color.clear
            .frame(height: StackMetrics.listTop)
            .frame(maxWidth: .infinity)
            .background(alignment: .bottom) {
                Theme.page
                    .mask(LinearGradient(stops: EasedFade.fadeOut, startPoint: .top, endPoint: .bottom))
                    .ignoresSafeArea(edges: .top)
            }
    }

    private var bar: some View {
        ZStack {
            Text("Collections")
                .font(.system(size: 20, weight: .bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .padding(.horizontal, 60)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button(action: close) {
                    CircleKey { PlusCloseGlyph(morph: 1) }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Close")
                Spacer()
                Button(action: edit) {
                    CircleKey {
                        FilledIcon(glyph: EditIcon(), lineWidth: 2)
                            .frame(width: 18, height: 18)
                    }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Edit collections")
            }
        }
        .frame(height: IslandGeometry.headerHeight)
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }
}

struct StackPinch: UIGestureRecognizerRepresentable {
    var enabled: Bool
    var began: (CGPoint) -> Void
    var changed: (CGFloat) -> Void
    var ended: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPinchGestureRecognizer {
        let pinch = UIPinchGestureRecognizer()
        pinch.delegate = context.coordinator
        pinch.isEnabled = enabled
        return pinch
    }

    func updateUIGestureRecognizer(_ pinch: UIPinchGestureRecognizer, context: Context) {
        pinch.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ pinch: UIPinchGestureRecognizer, context: Context) {
        switch pinch.state {
        case .began:
            began(context.converter.location(in: .global))
            changed(pinch.scale)
        case .changed: changed(pinch.scale)
        case .ended, .cancelled, .failed: ended()
        default: break
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ g: UIGestureRecognizer,
                               shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool { true }
    }
}

enum StackMorph {
    static func geometry(progress p: CGFloat, zoom: StackZoom) -> CGRect {
        let card = zoom.card.offsetBy(dx: zoom.nudge.width, dy: zoom.nudge.height), slot = zoom.leadSlot
        guard p >= 0 else { return card }
        let p = min(p, 1)
        let y = card.minY + (slot.minY - card.minY) * p
        let h = max(card.height + (slot.height - card.height) * p, 60)
        let x = card.minX + (slot.minX - card.minX) * p
        let w = card.width + (slot.width - card.width) * p
        return CGRect(x: x, y: y, width: w, height: h)
    }
}

private struct StackTilt: ViewModifier {
    let amount: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let light = MotionLight.shared
        let k = reduceMotion ? 0 : amount * CardTilt.maxDegrees
        content
            .rotation3DEffect(.degrees(-light.x * k), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-light.y * k), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
    }
}
