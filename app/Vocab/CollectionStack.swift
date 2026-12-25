import SwiftUI
import SwiftData

enum StackLead: Hashable {
    case all
    case language(Language)
    case collection(PersistentIdentifier)
    case lessons

    init(_ scope: DeckScope?) {
        switch scope {
        case .language(let l): self = .language(l)
        case .collection(let c): self = .collection(c.persistentModelID)
        case .lessons: self = .lessons
        case .all, nil: self = .all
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

    var running: Bool { link != nil }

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
    var editing = false
    var rows: [CGFloat] = [0, 0, 0]
    var dealt: CGFloat = 0
    private(set) var pinching = false

    @ObservationIgnored let slots = StackSlots()
    @ObservationIgnored var card: CGRect = .zero
    @ObservationIgnored var leadSlot: CGRect = .zero
    @ObservationIgnored private var pinch: Pinch?
    @ObservationIgnored private var spring: Spring?
    @ObservationIgnored private var nudgeFrom: CGSize = .zero
    @ObservationIgnored private var nudgeStart: CFTimeInterval = 0
    @ObservationIgnored private var rowsVelocity: [CGFloat] = [0, 0, 0]
    @ObservationIgnored private var dealtVelocity: CGFloat = 0
    @ObservationIgnored private var followedAt: CFTimeInterval = 0
    @ObservationIgnored private var landing = false
    @ObservationIgnored private lazy var ticker = StackTicker { [weak self] in self?.tick() }

    static let pinchRange: CGFloat = 0.5
    static let chromeOut: ClosedRange<CGFloat> = 0...0.35
    static let faceOut: ClosedRange<CGFloat> = 0...0.3
    static let cardsIn: ClosedRange<CGFloat> = 0.05...0.5
    static let liftIn: ClosedRange<CGFloat> = 0...0.4
    static let titleIn: ClosedRange<CGFloat> = 0.35...0.7
    static let rowsPart: CGFloat = 140
    static let rowsCurve: CGFloat = 1.4
    static let barIn: ClosedRange<CGFloat> = 0.55...1
    static let rowsLag: [Double] = [0.22, 0.25, 0.27]
    static let rowsDamping: CGFloat = 0.75
    static let dealLag: Double = 0.3
    static let dealDamping: CGFloat = 0.72
    static let dealIn: ClosedRange<CGFloat> = 0.25...0.75
    static let squeezeDepth: CGFloat = 0.06
    static let squeezeReach: CGFloat = 0.07
    static let squeezeMost: CGFloat = 1.25
    static let squeezeTilt: Double = 0.12
    private static let followRest: CGFloat = 0.002
    private static let followQuiet: CGFloat = 0.0001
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
    var settlingToStack: Bool { active && pinch == nil && heading == 1 }
    private var heading: CGFloat? { spring?.target ?? (landing ? progress : nil) }

    func canOpen(_ tile: StackLead) -> Bool {
        guard !pinching else { return false }
        if !active { return progress >= 0.999 }
        return heading == 1 && progress > (tile == lead ? Self.cardsIn.upperBound : 0.9)
    }

    func finish() {
        guard active, pinch == nil, let target = heading else { return }
        stopSpring()
        set(target)
        land()
    }

    func prepare(lead: StackLead, card: CGRect, nudge: CGSize = .zero) {
        self.lead = lead
        self.card = card
        leadSlot = slots.frames[lead]
            ?? CGRect(x: card.minX, y: card.minY, width: card.width, height: StackMetrics.browseHeight)
        nudgeFrom = nudge
        nudgeStart = CACurrentMediaTime()
        setNudge(nudge)
        if nudge != .zero { ticker.start() }
    }

    func begin() {
        stopSpring()
        landing = false
        followedAt = CACurrentMediaTime()
        ticker.start()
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
        if active, pinch == nil, heading == target { return }
        let omega = 2 * Double.pi / Self.spring
        let remaining = target - progress
        let limit = CGFloat(omega * 0.9) * abs(remaining)
        let v = remaining * velocity > 0 ? max(-limit, min(limit, velocity)) : velocity
        active = true
        landing = false
        if !ticker.running { followedAt = CACurrentMediaTime() }
        spring = Spring(target: target, velocity: v, last: CACurrentMediaTime(), done: done)
        ticker.start()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        stepNudge(now)
        stepSpring(now)
        stepFollowers(now)
        if landing, followersRest {
            let done = landed
            land()
            done?()
        }
        if spring == nil, pinch == nil, !landing, nudge == .zero { ticker.stop() }
    }

    @ObservationIgnored private var landed: (() -> Void)?

    private func stepSpring(_ now: CFTimeInterval) {
        guard var s = spring else { return }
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
            if s.target > 0.5 {
                landing = true
                landed = s.done
            } else {
                land()
                s.done()
            }
            return
        }
        spring = s
        set(x)
    }

    private func stopSpring() {
        spring = nil
    }

    private func land() {
        landing = false
        landed = nil
        rowsVelocity = [0, 0, 0]
        dealtVelocity = 0
        setFollowers(Array(repeating: progress, count: 3), Self.window(Self.dealIn, clamped))
        active = false
    }

    private var followersRest: Bool {
        let goal = Self.window(Self.dealIn, clamped)
        let rest = Self.followRest
        return abs(dealt - goal) < rest && abs(dealtVelocity) < rest * 10
            && zip(rows, rowsVelocity).allSatisfy { abs($0 - progress) < rest && abs($1) < rest * 10 }
    }

    private func stepFollowers(_ now: CFTimeInterval) {
        let dt = min(0.05, max(0, now - followedAt))
        followedAt = now
        guard dt > 0 else { return }
        let steps = max(1, Int(ceil(dt / 0.004)))
        let h = CGFloat(dt) / CGFloat(steps)
        var r = rows, rv = rowsVelocity, d = dealt, dv = dealtVelocity
        let goal = progress
        let dealGoal = Self.window(Self.dealIn, clamped)
        let dw = CGFloat(2 * Double.pi / Self.dealLag)
        for _ in 0..<steps {
            for i in r.indices {
                let w = CGFloat(2 * Double.pi / Self.rowsLag[i])
                rv[i] += (-w * w * (r[i] - goal) - 2 * Self.rowsDamping * w * rv[i]) * h
                r[i] += rv[i] * h
            }
            dv += (-dw * dw * (d - dealGoal) - 2 * Self.dealDamping * dw * dv) * h
            d += dv * h
        }
        rowsVelocity = rv
        dealtVelocity = dv
        setFollowers(r, d)
    }

    private func setFollowers(_ r: [CGFloat], _ d: CGFloat) {
        let moved = abs(d - dealt) > Self.followQuiet || zip(r, rows).contains { abs($0 - $1) > Self.followQuiet }
        guard moved else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            rows = r
            dealt = d
        }
    }

    static func squeeze(_ x: CGFloat) -> CGFloat {
        1 - squeezeDepth * min(max(x - 1, 0) / squeezeReach, squeezeMost)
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

    static func window(_ range: ClosedRange<CGFloat>, _ x: CGFloat) -> CGFloat {
        window(range.lowerBound, range.upperBound, x)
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
            .blur(radius: reduceMotion || card ? 0 : StackBlur.radius(Backdrop.blur * away, shown: 1 - away))
    }
}

enum StackBlur {
    static let floor: CGFloat = 0.1

    static func radius(_ r: CGFloat, shown: CGFloat) -> CGFloat {
        shown <= 0 || r < floor ? 0 : r
    }
}

enum StackMetrics {
    static let titleTop: CGFloat = 22
    static let cardsTop: CGFloat = 72
    static let hiddenButTappable = 0.001
    static let cardsBottom: CGFloat = 34
    static let tray = Theme.stackTray
    static let holdToEdit = 0.4
    static let holdTapGuard = 0.6
    static let titleIconSize: CGFloat = 24
    static let guideGlyphSize: CGFloat = 18
    static var browseHeight: CGFloat { cardsTop + MiniFan.height + cardsBottom }
    static let tileGap: CGFloat = 10
    static let editRowHeight: CGFloat = 60
    static let editRowGap: CGFloat = 8
    static let editNameFont = Font.headline
    static let editRowShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    static let pickedFill = Theme.highlight
    static let pickedStroke = Color.ink3
    static let pickedStrokeWidth: CGFloat = 2
    static let listTop: CGFloat = 8 + IslandGeometry.headerHeight + 34
    static let nameFont = Font.system(size: 17, weight: .semibold)
    static let titleFont = Font.system(size: 20, weight: .semibold)
    static let countFont = Font.system(size: 17).monospacedDigit()
    static let keyboardClear: CGFloat = 360
    static let recolorDim = 0.3
    static let recolorGrow: CGFloat = 1.35
    static let iconSize: CGFloat = 24
    static let emptyOpacity = 0.4
    static let emptyTileOpacity = 0.65
}

struct StackTile: Identifiable, Equatable {
    enum Icon: Equatable {
        case motif(SectionMotif.Kind)
        case flag(Language)
        case mark(CollectionColor)
        case guide
    }

    let lead: StackLead
    let name: String
    let count: Int
    let icon: Icon
    var minis: [StackMini] = []
    var collection: WordCollection?
    var top = 0
    var fan = 0
    var opensEmpty = false
    var closed: Bool { count == 0 && !opensEmpty }
    var id: StackLead { lead }

    static func == (a: StackTile, b: StackTile) -> Bool {
        a.lead == b.lead && a.name == b.name && a.count == b.count && a.icon == b.icon && a.collection === b.collection
            && a.minis == b.minis && a.top == b.top && a.fan == b.fan && a.opensEmpty == b.opensEmpty
    }
}

@MainActor
final class StackActions {
    var open: (StackLead) -> Void = { _ in }
    var hold: () -> Void = {}
    var heldAt = Date.distantPast
}

extension StackZoom {
    var clamped: CGFloat { min(1, max(0, progress)) }

    func tileShift(_ lead: StackLead) -> CGFloat {
        guard let frame = slots.frames[lead] else { return 0 }
        let dy = frame.midY - leadSlot.midY
        let x = follower(dy)
        let pitch = StackMetrics.browseHeight + StackMetrics.tileGap
        let part = StackZoom.rowsPart / pitch * pow(1 - min(1, max(0, x)), StackZoom.rowsCurve)
        return dy * part + dy * (StackZoom.squeeze(x) - 1)
    }

    func tileScale(_ lead: StackLead) -> CGFloat {
        guard let frame = slots.frames[lead] else { return 1 }
        return StackZoom.squeeze(follower(frame.midY - leadSlot.midY))
    }

    private func follower(_ dy: CGFloat) -> CGFloat {
        let pitch = StackMetrics.browseHeight + StackMetrics.tileGap
        let ring = Int((abs(dy) / pitch).rounded())
        return rows[min(max(ring, 1), rows.count) - 1]
    }
}

struct StackPage<Face: View>: View {
    let zoom: StackZoom
    let current: StackLead
    let allWords: [Word]
    let deck: [Word]
    let index: Int
    let cardWidth: CGFloat
    let layers: Int
    let guide: Bool
    let open: (StackLead) -> Void
    let close: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    let pinch: StackPinch
    @ViewBuilder var face: () -> Face

    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]
    @State private var editor = StackEditor()
    @State private var actions = StackActions()

    private var tiles: [StackTile] {
        let editing = zoom.editing
        var list: [StackTile] = []
        if !editing {
            let shelves = Dictionary(grouping: allWords, by: \.language)
            let english = shelves[.english] ?? []
            list.append(StackTile(lead: .all, name: DeckScope.all.title, count: english.count, icon: .motif(.allWords),
                                  minis: StackMini.first(of: .all, in: english), opensEmpty: !allWords.isEmpty))
            for (i, language) in Language.foreign.enumerated() {
                guard let words = shelves[language] else { continue }
                list.append(StackTile(lead: .language(language), name: language.deckName, count: words.count,
                                      icon: .flag(language), minis: StackMini.first(of: .language(language), in: words),
                                      fan: 1 + i))
            }
            if let favorites = collections.first(where: \.isFavorites) {
                list.append(StackTile(lead: .collection(favorites.persistentModelID), name: favorites.name,
                                      count: favorites.words.count, icon: .motif(.favorites),
                                      minis: StackMini.first(of: .collection(favorites), in: favorites.words),
                                      fan: MiniFan.fan(for: favorites.createdAt)))
            }
        }
        let custom = editing && !editor.order.isEmpty ? editor.order : collections.filter { !$0.isFavorites }
        for c in custom where c.modelContext != nil {
            list.append(StackTile(lead: .collection(c.persistentModelID), name: c.name, count: c.words.count,
                                  icon: .mark(c.color), minis: editing ? [] : StackMini.first(of: .collection(c), in: c.words), collection: c,
                                  fan: MiniFan.fan(for: c.createdAt)))
        }
        if !editing, guide {
            list.append(StackTile(lead: .lessons, name: DeckScope.lessons.title, count: LessonCards.words.count,
                                  icon: .guide, minis: LessonCards.words.prefix(MiniFan.most).map(StackMini.init), fan: 2))
        }
        if !editing, !deck.isEmpty, let at = list.firstIndex(where: { $0.lead == current }) {
            let i = min(max(index, 0), deck.count - 1)
            let start = min(i, max(0, deck.count - MiniFan.most))
            list[at].minis = deck[start...].prefix(MiniFan.most).map(StackMini.init)
            list[at].top = i - start
        }
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-stackBigCounts") {
            list = list.map { StackTile(lead: $0.lead, name: $0.name, count: $0.count == 0 ? 0 : $0.count + 12_468,
                                        icon: $0.icon, minis: $0.minis, collection: $0.collection, top: $0.top, fan: $0.fan,
                                        opensEmpty: $0.opensEmpty) }
        }
        #endif
        return list
    }

    var body: some View {
        actions.open = open
        return StackPageBody(zoom: zoom, current: current, tiles: tiles, layers: layers, actions: actions,
                             close: close, deleted: deleted, editor: editor, face: face)
            .environment(\.miniCardWidth, cardWidth > 0 ? cardWidth : MiniFan.fullCard.width)
            .onChange(of: collections.map(\.persistentModelID), initial: true) { editor.sync(collections) }
            .onChange(of: zoom.editing) { _, on in if !on { editor.reset() } }
            #if DEBUG
            .task {
                let args = ProcessInfo.processInfo.arguments
                guard args.contains("-demoStackRename") || args.contains("-demoStackNew")
                    || args.contains("-demoStackColour") || args.contains("-demoStackSelect") else { return }
                while !zoom.editing { try? await Task.sleep(for: .milliseconds(100)) }
                try? await Task.sleep(for: .milliseconds(600))
                withAnimation(.spring(duration: 0.3, bounce: 0)) {
                    if args.contains("-demoStackNew") { editor.beginNaming() }
                    else if args.contains("-demoStackColour"), let c = editor.order.first { editor.toggleRecolor(c) }
                    else if args.contains("-demoStackSelect"), let c = editor.order.first { editor.toggle(c) }
                    else if let c = editor.order.first { editor.beginRename(c) }
                }
                guard args.contains("-demoStackGlide"), let c = editor.order.first else { return }
                let all = CollectionColor.allCases
                let i = all.firstIndex(of: c.color) ?? 0
                for step in [1, 5, 0] {
                    try? await Task.sleep(for: .seconds(1.2))
                    editor.recolor(c, to: all[(i + step) % all.count])
                }
            }
            #endif
            .background {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .modifier(StackPageCatch(zoom: zoom))
            }
            .gesture(pinch)
    }
}

private struct StackPageBody<Face: View>: View {
    let zoom: StackZoom
    let current: StackLead
    let tiles: [StackTile]
    let layers: Int
    let actions: StackActions
    let close: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    let editor: StackEditor
    let face: () -> Face
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var context
    @FocusState private var field: StackEditor.Field?
    @State private var holds = 0

    private static var ghostID: String { "stack-new-collection" }

    var body: some View {
        let moving = zoom.active && !reduceMotion
        actions.hold = { holdToEdit() }
        return ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: zoom.editing ? StackMetrics.editRowGap : StackMetrics.tileGap) {
                        ForEach(tiles) { tile in
                            StackTileRow(tile: tile, zoom: zoom, editor: editor, actions: actions, focus: $field)
                                .equatable()
                                .transition(.blurFade)
                        }
                        if editor.naming {
                            StackNamingTile(editor: editor, focus: $field, create: { editor.create(in: context) })
                                .id(Self.ghostID)
                                .transition(.blurFade)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, StackMetrics.listTop)
                    .padding(.bottom, editor.typing ? 380 : zoom.editing ? 104 : 32)
                    .modifier(StackPageLook(zoom: zoom, part: .cards))
                }
                .task(id: current) {
                    await Task.yield()
                    reveal(current, with: proxy)
                }
                .onChange(of: editor.field) { _, f in
                    field = f
                    guard let f else { return }
                    let renaming = editor.renaming
                    Task { @MainActor in
                        try? await Task.sleep(for: .milliseconds(80))
                        let anchor = UnitPoint(x: 0.5, y: 0.45)
                        if f == .name {
                            withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(Self.ghostID, anchor: anchor) }
                        } else if let renaming {
                            let lead = StackLead.collection(renaming)
                            let page = zoom.slots.page
                            guard let frame = zoom.slots.frames[lead],
                                  frame.maxY > page.maxY - StackMetrics.keyboardClear else { return }
                            withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(lead, anchor: anchor) }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .modifier(StackScrollLock(zoom: zoom, editor: editor))
            .onScrollPhaseChange { _, phase in
                if phase != .idle { zoom.finish() }
            }
            .modifier(StackPageLook(zoom: zoom, part: .list))

            StackMorphLayer(zoom: zoom, layers: layers, tile: leadTile, face: face)
                .opacity(moving ? 1 : 0)

            if editor.recoloring != nil {
                StackRecolorDismiss(editor: editor)
                    .ignoresSafeArea()
            }

            topFade
                .modifier(StackPageLook(zoom: zoom, part: .topFade))
                .allowsHitTesting(false)
            bar
                .modifier(StackPageLook(zoom: zoom, part: .bar))
        }
        .overlay(alignment: .bottom) {
            StackEditBar(editor: editor, editing: zoom.editing, newCollection: startNaming)
                .modifier(StackPageLook(zoom: zoom, part: .editBar))
        }
        .modifier(StackEditSupport(editor: editor, focus: $field, deleted: deleted))
        .sensoryFeedback(.impact(weight: .medium), trigger: holds)
        .modifier(StackPageGate(zoom: zoom))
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

    private func holdToEdit() {
        guard !zoom.editing, !zoom.pinching, zoom.settledOnStack, !editor.typing else { return }
        actions.heldAt = .now
        holds += 1
        toggleEditing()
    }

    private func startNaming() {
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            zoom.editing = true
            editor.beginNaming()
        }
    }

    private func saveTyping() {
        withAnimation(StackEditor.motion(reduce: reduceMotion)) { editor.finishTyping(in: context) }
    }

    private func cancelTyping() {
        withAnimation(StackEditor.motion(reduce: reduceMotion)) { editor.cancelTyping() }
    }

    private func toggleEditing() {
        zoom.finish()
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            if zoom.editing { editor.reset() }
            zoom.editing.toggle()
        }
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
            Text(zoom.editing ? "Edit" : "Collections")
                .font(.system(size: WordFanOverlay.titleSize, weight: .bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .contentTransition(.opacity)
                .animation(.strongEaseOut(0.2), value: zoom.editing)
                .padding(.horizontal, 60)
                .accessibilityAddTraits(.isHeader)
            StackTypingKeys(editor: editor, cancel: cancelTyping, save: saveTyping) {
                Button(action: close) {
                    CircleKey { PlusCloseGlyph(morph: 1) }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Close")
                .modifier(HeaderKeyFace(shown: !zoom.editing))
            } trailing: {
                editKey
            }
            .animation(.strongEaseOut(0.2), value: zoom.editing)
        }
        .frame(height: IslandGeometry.headerHeight)
        .padding(.horizontal, 24)
        .padding(.top, 8)
    }

    private var editKey: some View {
        Button(action: toggleEditing) {
            CircleKey(inked: zoom.editing ? 1 : 0) {
                ZStack {
                    FilledIcon(glyph: EditIcon(), lineWidth: 2)
                        .frame(width: 18, height: 18)
                        .modifier(GlyphSwap(on: !zoom.editing, reduce: reduceMotion))
                    Image(systemName: "checkmark")
                        .font(.system(size: 17, weight: Theme.glyphWeight))
                        .modifier(GlyphSwap(on: zoom.editing, reduce: reduceMotion))
                }
            }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(zoom.editing ? "Done" : "Edit collections")
    }
}

private struct StackTileRow: View, Equatable {
    let tile: StackTile
    let zoom: StackZoom
    let editor: StackEditor
    let actions: StackActions
    let focus: FocusState<StackEditor.Field?>.Binding

    static func == (a: StackTileRow, b: StackTileRow) -> Bool {
        a.tile == b.tile && a.zoom === b.zoom && a.editor === b.editor && a.actions === b.actions
    }

    var body: some View {
        let editing = zoom.editing
        let custom = tile.collection
        let id = custom?.persistentModelID
        let lifted = id != nil && editor.dragging == id
        let renamingThis = id != nil && editor.renaming == id
        let quiet = editor.typing && !renamingThis
        let dimmed = editing && quiet
        let tinted = editing && id != nil && editor.recoloring == id
        let picked = editing && id.map { editor.selection.contains($0) } == true
        return ZStack(alignment: .leading) {
            Button { tap() } label: {
                ZStack {
                    if editing, let custom {
                        if !renamingThis {
                            editRow(custom)
                                .opacity(tinted ? StackMetrics.recolorDim : 1)
                                .animation(.strongEaseOut(0.2), value: tinted)
                                .transition(.blurFade)
                        }
                    } else {
                        StackTileFace(tile: tile).transition(.blurFade)
                    }
                }
                .frame(maxWidth: .infinity)
                .frame(height: editing ? StackMetrics.editRowHeight : StackMetrics.browseHeight)
                .clipShape(editing ? StackMetrics.editRowShape : Theme.cardShape)
                .modifier(StackRowSurface(editing: editing, picked: picked))
            }
            .buttonStyle(PressStyle(pressedScale: editing ? 0.99 : 0.97))
            .disabled(dimmed || (!editing && tile.closed))
            .accessibilityAddTraits(picked ? .isSelected : [])
            if editing, let custom {
                StackEditControls(collection: custom, editor: editor, focus: focus)
                    .transition(.blurFade)
                    .allowsHitTesting(!quiet)
            }
        }
        .compositingGroup()
        .opacity(dimmed ? StackMetrics.emptyOpacity : !editing && tile.closed ? StackMetrics.emptyTileOpacity : 1)
        .simultaneousGesture(LongPressGesture(minimumDuration: StackMetrics.holdToEdit).onEnded { _ in
            if custom != nil { actions.hold() }
        })
        .accessibilityActions {
            if custom != nil && !editing { Button("Edit collections") { actions.hold() } }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots, lead = tile.lead] in
            slots.frames[lead] = $0
        }
        .modifier(StackDragOffset(editor: editor, collection: editing ? custom : nil, lifted: lifted))
        .scaleEffect(lifted ? 1.02 : 1)
        .modifier(LiftShadow(alpha: lifted ? 0.3 : 0, radius: 16, y: 6))
        .zIndex(lifted ? 1 : 0)
        .modifier(StackTileZoom(zoom: zoom, lead: tile.lead))
        .accessibilityAction(named: "Move up") { if editing, editor.selection.isEmpty, let custom { editor.move(custom, by: -1) } }
        .accessibilityAction(named: "Move down") { if editing, editor.selection.isEmpty, let custom { editor.move(custom, by: 1) } }
    }

    private func tap() {
        guard Date.now.timeIntervalSince(actions.heldAt) > StackMetrics.holdTapGuard else { return }
        if zoom.editing {
            if let c = tile.collection { editor.toggle(c) }
        } else if !tile.closed && zoom.canOpen(tile.lead) {
            actions.open(tile.lead)
        }
    }

    private func editRow(_ c: WordCollection) -> some View {
        let on = editor.selection.contains(c.persistentModelID)
        return StackEditMark(on: on)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(c.name)
    }
}

private struct StackDragOffset: ViewModifier {
    let editor: StackEditor
    let collection: WordCollection?
    let lifted: Bool

    func body(content: Content) -> some View {
        let y: CGFloat = if lifted {
            editor.dragY
        } else if let collection, editor.dragging != nil {
            editor.shift(for: editor.index(of: collection))
        } else {
            0
        }
        content.offset(y: y)
    }
}

private struct StackTileZoom: ViewModifier {
    let zoom: StackZoom
    let lead: StackLead
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let moving = zoom.active && !reduceMotion
        let isLead = lead == zoom.lead
        content
            .scaleEffect(moving && !isLead ? zoom.tileScale(lead) : 1)
            .offset(y: moving && !isLead ? zoom.tileShift(lead) : 0)
            .opacity(moving && isLead ? StackMetrics.hiddenButTappable : 1)
    }
}

private struct StackScrollLock: ViewModifier {
    let zoom: StackZoom
    let editor: StackEditor

    func body(content: Content) -> some View {
        content.scrollDisabled(zoom.pinching || (zoom.active && zoom.clamped < 0.9) || editor.dragging != nil)
    }
}

private struct StackPageLook: ViewModifier {
    enum Part { case list, cards, topFade, bar, editBar }

    let zoom: StackZoom
    let part: Part
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let pc = zoom.clamped
        switch part {
        case .list:
            content.opacity(reduceMotion ? pc : zoom.active || pc > 0.5 ? 1 : 0)
        case .cards:
            let moving = zoom.active && !reduceMotion
            let cards = moving ? StackZoom.window(StackZoom.cardsIn, pc) : 1
            content
                .opacity(cards)
                .blur(radius: moving ? StackBlur.radius(Backdrop.blur * (1 - cards), shown: cards) : 0)
        case .topFade:
            content.opacity(reduceMotion ? pc : StackZoom.window(0.05, 0.5, pc))
        case .bar:
            let bar = barShown(pc)
            content
                .opacity(bar)
                .blur(radius: reduceMotion ? 0 : StackBlur.radius(Backdrop.blur * (1 - bar), shown: bar))
        case .editBar:
            content.opacity(barShown(pc))
        }
    }

    private func barShown(_ pc: CGFloat) -> CGFloat {
        let x = zoom.active ? min(1, max(0, zoom.rows[0])) : pc
        return reduceMotion ? pc : StackZoom.window(StackZoom.barIn.lowerBound, StackZoom.barIn.upperBound, x)
    }
}

private struct StackPageGate: ViewModifier {
    let zoom: StackZoom

    func body(content: Content) -> some View {
        let pc = zoom.clamped
        content
            .allowsHitTesting(pc > 0.5 && !zoom.pinching)
            .accessibilityHidden(pc < 0.999)
    }
}

private struct StackMorphLayer<Face: View>: View {
    let zoom: StackZoom
    let layers: Int
    let tile: StackTile?
    let face: () -> Face

    var body: some View {
        GeometryReader { geo in
            let o = geo.frame(in: .global).origin
            ZStack {
                if let tile {
                    Theme.cardShape
                        .fill(StackMetrics.tray)
                        .modifier(StackMorphTray(zoom: zoom, range: StackZoom.cardsIn, origin: o))
                    StackTileTitle(tile: tile)
                        .modifier(StackMorphTray(zoom: zoom, range: StackZoom.titleIn, origin: o))
                    MiniFanView(minis: tile.minis, top: tile.top, fan: tile.fan, hidesTop: true, gather: zoom.dealt)
                        .padding(.top, StackMetrics.cardsTop)
                        .modifier(StackMorphTray(zoom: zoom, range: nil, origin: o))
                }

                ZStack {
                    if layers >= 2 {
                        StackDeckPlate(zoom: zoom, g: DeckStack.far, near: 0)
                    }
                    if layers >= 1 {
                        StackDeckPlate(zoom: zoom, g: DeckStack.near, near: 1)
                    }
                    face()
                        .modifier(StackFaceLift(zoom: zoom))
                        .clipShape(Theme.cardShape)
                        .background { if layers >= 1 { StackFaceCast(zoom: zoom) } }
                }
                .modifier(StackMorphFlight(zoom: zoom, tile: tile, origin: o))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct StackMorphTray: ViewModifier {
    let zoom: StackZoom
    let range: ClosedRange<CGFloat>?
    let origin: CGPoint

    func body(content: Content) -> some View {
        let t = range.map { StackZoom.window($0, zoom.clamped) } ?? 1
        let slot = zoom.leadSlot
        content
            .opacity(t)
            .blur(radius: StackBlur.radius(Backdrop.blur * (1 - t), shown: t))
            .frame(width: slot.width, height: slot.height, alignment: .top)
            .scaleEffect(StackZoom.squeeze(zoom.progress))
            .position(x: slot.midX - origin.x, y: slot.midY - origin.y)
    }
}

private struct StackFaceCast: View {
    let zoom: StackZoom

    var body: some View {
        CardCast().opacity(1 - StackZoom.window(StackZoom.faceOut, zoom.clamped))
    }
}

private struct StackDeckPlate: View {
    let zoom: StackZoom
    let g: (inset: CGFloat, drop: CGFloat)
    let near: Double

    var body: some View {
        let tuck = StackZoom.window(StackZoom.faceOut, zoom.clamped)
        PilePlate(place: (g.inset, g.drop * (1 - tuck)), width: zoom.card.width, near: near, tilts: false)
            .frame(width: zoom.card.width, height: zoom.card.height)
            .opacity(1 - tuck)
    }
}

private struct StackFaceLift: ViewModifier {
    let zoom: StackZoom

    func body(content: Content) -> some View {
        let lift = StackZoom.window(StackZoom.liftIn, zoom.clamped)
        content
            .frame(width: zoom.card.width, height: zoom.card.height)
            .overlay(Color.white.opacity(MiniFan.lift * lift))
            .environment(\.cardLightShown, Double(1 - lift))
    }
}

private struct StackMorphFlight: ViewModifier {
    let zoom: StackZoom
    let tile: StackTile?
    let origin: CGPoint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let p = zoom.progress
        let pc = zoom.clamped
        let moving = zoom.active && !reduceMotion
        let lift = StackZoom.window(StackZoom.liftIn, pc)
        let grow = p < 0 ? 1 - p * 0.3 : 1
        let card = zoom.card.offsetBy(dx: zoom.nudge.width, dy: zoom.nudge.height)
        let flight = StackMorph.flight(progress: pc, card: card, rect: zoom.leadSlot, tile: tile)
        let k = moving ? StackZoom.squeeze(p) : 1
        let past = moving ? min(max(p - 1, 0) / StackZoom.squeezeReach, StackZoom.squeezeMost) : 0
        let slot = CGPoint(x: zoom.leadSlot.midX, y: zoom.leadSlot.midY)
        let center = CGPoint(x: slot.x + (flight.center.x - slot.x) * k, y: slot.y + (flight.center.y - slot.y) * k)
        content
            .frame(width: zoom.card.width, height: zoom.card.height)
            .compositingGroup()
            .scaleEffect(x: flight.scale.width * k, y: flight.scale.height * k)
            .modifier(LiftShadow(alpha: 0.35 * lift, radius: 1, y: 0.5))
            .modifier(LiftShadow(alpha: 0.5 * lift, radius: 7, y: 4))
            .rotationEffect(.degrees(flight.angle * (1 + StackZoom.squeezeTilt * Double(past))))
            .modifier(StackTilt(amount: moving ? 1 - pc : 0))
            .scaleEffect(grow)
            .position(x: center.x - origin.x, y: center.y - origin.y)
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
    static let shrinkCurve: CGFloat = 2.2
    static let tiltIn: ClosedRange<CGFloat> = 0.4...1

    static func flight(progress p: CGFloat, card: CGRect, rect: CGRect, tile: StackTile?)
        -> (center: CGPoint, scale: CGSize, angle: Double) {
        let home = CGPoint(x: card.midX, y: card.midY)
        guard let tile, !tile.minis.isEmpty, card.width > 0, card.height > 0 else { return (home, CGSize(width: 1, height: 1), 0) }
        let n = tile.minis.count
        let i = min(max(tile.top, 0), n - 1)
        let q = 1 - pow(1 - min(max(p, 0), 1), shrinkCurve)
        let slot = MiniFan.center(of: i, count: n, fan: tile.fan)
        let target = CGPoint(x: rect.minX + (rect.width - MiniFan.fanWidth(n)) / 2 + slot.x,
                             y: rect.minY + StackMetrics.cardsTop + slot.y)
        let center = CGPoint(x: home.x + (target.x - home.x) * q, y: home.y + (target.y - home.y) * q)
        let k = 1 + (MiniFan.width / card.width - 1) * q
        let scale = CGSize(width: k, height: k)
        return (center, scale, MiniFan.tilt(i, of: n, fan: tile.fan) * Double(StackZoom.window(tiltIn, p)))
    }
}

private struct StackTilt: ViewModifier {
    let amount: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let light = MotionLight.shared
        let k = reduceMotion ? 0 : amount * CardTilt.maxDegrees
        let x = k == 0 ? 0 : -light.x * k
        let y = k == 0 ? 0 : -light.y * k
        content
            .rotation3DEffect(.degrees(x), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .rotation3DEffect(.degrees(y), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
    }
}
