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
    var tiles: [StackTile] = []
    var tile: StackTile? { tiles.first { $0.lead == current } }
    var current = StackLead.all
    var lead: CGFloat = 0
    var rows: [PersistentIdentifier: CGRect] = [:]
    var page: CGRect = .zero
    var scroll = StackScrollSpot()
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

enum StackOrigin {
    case deck, cards, list
}

@MainActor @Observable
final class StackZoom {
    var progress: CGFloat = 0
    var origin = StackOrigin.deck
    var active = false
    var arms = 0
    var lead: StackLead = .all
    var nudge: CGSize = .zero
    var editing = false
    var incoming: StackLead?
    var lifted: StackLead?
    var arrival: CGRect?
    var arrived: CGFloat = 1
    var barBack: Double = 1
    var rows: [CGFloat] = [0, 0, 0]
    var dealt: CGFloat = 0
    private(set) var pinching = false

    @ObservationIgnored let slots: StackSlots
    @ObservationIgnored let shift: StackEditShift
    @ObservationIgnored var card: CGRect = .zero
    @ObservationIgnored var leadSlot: CGRect = .zero
    @ObservationIgnored private var pinch: ZoomPinch?
    @ObservationIgnored private var spring: Spring?
    @ObservationIgnored private var nudgeFrom: CGSize = .zero
    @ObservationIgnored private var nudgeStart: CFTimeInterval = 0
    @ObservationIgnored private var rowsVelocity: [CGFloat] = [0, 0, 0]
    @ObservationIgnored private var dealtVelocity: CGFloat = 0
    @ObservationIgnored private var followedAt: CFTimeInterval = 0
    @ObservationIgnored private var landing = false
    @ObservationIgnored private lazy var ticker = StackTicker { [weak self] in self?.tick() }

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
    private static let turnedBack: CGFloat = 0.02
    private static let nearlyThere: CGFloat = 0.9

    private struct Spring {
        let target: CGFloat
        var velocity: CGFloat
        var last: CFTimeInterval
        var done: () -> Void
        var near: CGFloat = 0.0005
    }

    init() {
        slots = StackSlots()
        shift = StackEditShift(slots: slots)
    }

    var isPinching: Bool { pinch != nil }
    var shown: Bool { active || progress > 0.001 }
    var settledOnStack: Bool { !active && progress >= 0.999 }
    var settlingToStack: Bool { active && pinch == nil && heading == 1 }
    var takesTouches: Bool { settlingToStack && progress > Self.nearlyThere }
    private var heading: CGFloat? { spring?.target ?? (landing ? progress : nil) }

    func canOpen(_ tile: StackLead) -> Bool {
        guard !pinching else { return false }
        if !active { return progress >= 0.999 }
        return heading == 1 && progress > (tile == lead && origin == .deck ? Self.cardsIn.upperBound : Self.nearlyThere)
    }

    func finish() {
        guard active, pinch == nil, let target = heading else { return }
        stopSpring()
        set(target)
        land()
    }

    func prepare(lead: StackLead, card: CGRect, nudge: CGSize = .zero, from origin: StackOrigin = .deck) {
        shift.finish()
        self.origin = origin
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
        active = true
        pinch = ZoomPinch(at: progress)
        pinching = true
    }

    func change(_ magnification: CGFloat) {
        guard let next = pinch?.move(magnification) else { return }
        if next.arms { arms += 1 }
        set(next.value)
    }

    func end() -> (target: CGFloat, velocity: CGFloat) {
        guard let release = pinch?.end() else { return (progress < 0.5 ? 0 : 1, 0) }
        pinch = nil
        pinching = false
        return release
    }

    func drop() {
        guard pinch != nil else { return }
        pinch = nil
        pinching = false
        stopSpring()
        set(0)
        land()
    }

    func settle(to target: CGFloat, velocity: CGFloat = 0, done: @escaping () -> Void = {}) {
        if active, pinch == nil, heading == target { return }
        let v = ZoomPinch.calm(velocity, over: target - progress)
        active = true
        landing = false
        if !ticker.running { followedAt = CACurrentMediaTime() }
        spring = Spring(target: target, velocity: v, last: CACurrentMediaTime(), done: done)
        ticker.start()
    }

    func turnBack(then: @escaping () -> Void) {
        guard active, pinch == nil else { return }
        if heading != 0 { settle(to: 0) }
        spring?.done = then
        spring?.near = Self.turnedBack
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
        if abs(x - s.target) < s.near && (abs(s.velocity) < 0.01 || s.near > 0.001) {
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
        StillWrite.all {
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
        StillWrite.all { nudge = value }
    }

    private func set(_ value: CGFloat) {
        StillWrite.all { progress = value }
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
        if card, !reduceMotion {
            content.opacity(seen)
        } else {
            let fades = !card || zoom.origin == .deck
            content
                .modifier(StackFade(progress: fades ? zoom.progress : 0, reduceMotion: reduceMotion, card: card))
                .opacity(fades ? 1 : seen)
        }
    }

    private var seen: CGFloat {
        guard zoom.shown else { return 1 }
        return zoom.origin == .deck ? 0 : 1 - StackZoom.window(StackZoom.chromeOut, zoom.clamped)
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
    static let listBottom: CGFloat = 32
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
    var studies: Bool { count > 0 && lead != .lessons }
    var id: StackLead { lead }

    static func == (a: StackTile, b: StackTile) -> Bool {
        a.lead == b.lead && a.name == b.name && a.count == b.count && a.icon == b.icon && a.collection === b.collection
            && a.minis == b.minis && a.top == b.top && a.fan == b.fan && a.opensEmpty == b.opensEmpty
    }
}

@MainActor
final class StackActions {
    var open: (StackLead) -> Void = { _ in }
    var study: (StackLead) -> Void = { _ in }
    var hold: () -> Void = {}
    var toggle: () -> Void = {}
    var heldAt = Date.distantPast
}

extension StackZoom {
    var clamped: CGFloat { min(1, max(0, progress)) }

    func arrivalShift(at frame: CGRect) -> CGFloat {
        guard let arrival, arrived < 1 else { return 0 }
        return (1 - arrived) * (frame.minY < arrival.minY ? -arrival.minY : slots.page.maxY - arrival.maxY)
    }

    func hang(on tile: CGRect) {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            arrival = tile
            arrived = 0
            barBack = 0
        }
    }

    func arrive() {
        withAnimation(DescribeSession.shrink) { arrived = 1 }
        withAnimation(.linear(duration: 0.25).delay(0.2)) { barBack = 1 }
    }

    func tileShift(_ lead: StackLead) -> CGFloat {
        slots.frames[lead].map(tileShift(at:)) ?? 0
    }

    func tileShift(at frame: CGRect) -> CGFloat {
        let dy = frame.midY - leadSlot.midY
        let x = follower(dy)
        let pitch = StackMetrics.browseHeight + StackMetrics.tileGap
        let part = StackZoom.rowsPart / pitch * pow(1 - min(1, max(0, x)), StackZoom.rowsCurve)
        return dy * part + dy * (StackZoom.squeeze(x) - 1)
    }

    func tileScale(_ lead: StackLead) -> CGFloat {
        slots.frames[lead].map(tileScale(at:)) ?? 1
    }

    func tileScale(at frame: CGRect) -> CGFloat {
        StackZoom.squeeze(follower(frame.midY - leadSlot.midY))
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
    let leaving: Set<PersistentIdentifier>
    let deck: [Word]
    let index: Int
    let cardWidth: CGFloat
    let layers: Int
    let guide: Bool
    let open: (StackLead) -> Void
    let study: (StackLead) -> Void
    let close: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    let described: () -> Void
    let pinch: StackPinch
    @ViewBuilder var face: () -> Face

    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]
    @State private var editor = StackEditor()
    @State private var actions = StackActions()
    @State private var memory = StackMiniMemory()

    private func staying(_ words: [Word]) -> [Word] {
        leaving.isEmpty ? words : words.filter { !leaving.contains($0.persistentModelID) }
    }

    private var tiles: [StackTile] {
        let allWords = staying(allWords)
        let shelves = Dictionary(grouping: allWords, by: \.language)
        let english = shelves[.english] ?? []
        var list = [StackTile(lead: .all, name: DeckScope.all.title, count: english.count, icon: .motif(.allWords),
                              minis: memory.first(of: .all, in: english), opensEmpty: !allWords.isEmpty)]
        for (i, language) in Language.foreign.enumerated() {
            guard let words = shelves[language] else { continue }
            list.append(StackTile(lead: .language(language), name: language.deckName, count: words.count,
                                  icon: .flag(language), minis: memory.first(of: .language(language), in: words),
                                  fan: 1 + i))
        }
        if let favorites = collections.first(where: \.isFavorites) {
            let words = staying(favorites.words)
            list.append(StackTile(lead: .collection(favorites.persistentModelID), name: favorites.name,
                                  count: words.count, icon: .motif(.favorites),
                                  minis: memory.first(of: .collection(favorites), in: words),
                                  fan: MiniFan.fan(for: favorites.createdAt)))
        }
        let custom = editor.order.isEmpty ? collections.filter { !$0.isFavorites } : editor.order
        for c in custom where c.modelContext != nil {
            let words = staying(c.words)
            list.append(StackTile(lead: .collection(c.persistentModelID), name: c.name, count: words.count,
                                  icon: .mark(c.color), minis: memory.first(of: .collection(c), in: words), collection: c,
                                  fan: MiniFan.fan(for: c.createdAt)))
        }
        if guide {
            list.append(StackTile(lead: .lessons, name: DeckScope.lessons.title, count: LessonCards.words.count,
                                  icon: .guide, minis: LessonCards.words.prefix(MiniFan.most).map(memory.mini), fan: 2))
        }
        if !deck.isEmpty, let at = list.firstIndex(where: { $0.lead == current }) {
            let i = min(max(index, 0), deck.count - 1)
            let start = min(i, max(0, deck.count - MiniFan.most))
            list[at].minis = deck[start...].prefix(MiniFan.most).map(memory.mini)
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
        actions.study = study
        return StackPageBody(zoom: zoom, current: current, tiles: tiles, layers: layers, actions: actions,
                             close: close, deleted: deleted, described: described, editor: editor, face: face)
            .environment(\.miniCardWidth, cardWidth > 0 ? cardWidth : MiniFan.fullCard.width)
            .onChange(of: collections.map(\.persistentModelID), initial: true) { editor.sync(collections) }
            .modifier(StackEditorReset(zoom: zoom, editor: editor))
            #if DEBUG
            .task {
                let args = ProcessInfo.processInfo.arguments
                if args.contains("-demoStackToggle") {
                    while !zoom.settledOnStack { try? await Task.sleep(for: .milliseconds(100)) }
                    for step in 0..<12 {
                        try? await Task.sleep(for: step < 8 ? .seconds(1.2) : .milliseconds(140))
                        if step == 4 {
                            let own = tiles.firstIndex { $0.collection != nil } ?? 0
                            zoom.shift.scroll.scrollTo(y: CGFloat(own) * (StackMetrics.browseHeight + StackMetrics.tileGap) + 51)
                            try? await Task.sleep(for: .seconds(1))
                        }
                        HitchMonitor.shared.trace(0.8)
                        actions.toggle()
                    }
                    return
                }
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
    let described: () -> Void
    let editor: StackEditor
    let face: () -> Face
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.modelContext) private var context
    @Environment(\.miniCardWidth) private var cardWidth
    @FocusState private var field: StackEditor.Field?
    @State private var holds = 0
    @State private var describing: DescribeSession?
    @State private var describes = false
    @State private var line = DescribeLine()
    @AppStorage("engine") private var engine = Engine.automatic.rawValue
    @AppStorage(AIConfig.revisionKey) private var revision = 0

    private static var ghostID: String { "stack-new-collection" }

    var body: some View {
        let moving = zoom.active && !reduceMotion && zoom.origin != .list
        zoom.slots.tiles = tiles
        zoom.slots.current = current
        actions.hold = { holdToEdit() }
        actions.toggle = { toggleEditing() }
        @Bindable var shift = zoom.shift
        let arrived = zoom.incoming.flatMap { lead in tiles.contains { $0.lead == lead } ? lead : nil }
        return ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    StackListsHost(zoom: zoom) {
                        if describes { DescribeRow(line: line, zoom: zoom, act: describe) }
                        ForEach(tiles) { tile in
                            StackTileRow(tile: tile, zoom: zoom, actions: actions)
                                .equatable()
                                .transition(.blurFade)
                        }
                    } rows: {
                        StackEditRows(own: own, zoom: zoom, editor: editor, focus: $field)
                        if editor.naming {
                            StackNamingTile(editor: editor, focus: $field, create: { editor.create(in: context) })
                                .id(Self.ghostID)
                                .transition(.blurFade)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, StackMetrics.listTop)
                    .padding(.bottom, editor.typing ? 380 : zoom.editing ? 104 : StackMetrics.listBottom)
                    .modifier(StackPageLook(zoom: zoom, part: .cards))
                }
                .task(id: current) {
                    await Task.yield()
                    reveal(current, with: proxy)
                }
                .onChange(of: arrived) { _, lead in
                    guard let lead else { return }
                    Task {
                        for _ in 0..<10 where zoom.slots.frames[lead] == nil { try? await Task.sleep(for: .milliseconds(16)) }
                        reveal(lead, with: proxy, arriving: true)
                    }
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
                            let page = zoom.slots.page
                            guard let frame = zoom.slots.rows[renaming],
                                  frame.maxY > page.maxY - StackMetrics.keyboardClear else { return }
                            withAnimation(.smooth(duration: 0.3)) { proxy.scrollTo(renaming, anchor: anchor) }
                        }
                    }
                }
            }
            .scrollIndicators(.hidden)
            .scrollPosition($shift.scroll)
            .onScrollGeometryChange(for: StackScrollSpot.self) {
                StackScrollSpot(offset: $0.contentOffset.y + $0.contentInsets.top,
                                visible: $0.containerSize.height - $0.contentInsets.top - $0.contentInsets.bottom)
            } action: { [slots = zoom.slots] _, spot in
                slots.scroll = spot
            }
            .modifier(StackScrollLock(zoom: zoom, editor: editor))
            .onScrollPhaseChange { _, phase in
                guard phase != .idle else { return }
                zoom.finish()
                zoom.shift.showAll()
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
            StackEditBar(editor: editor, editing: zoom.editing || zoom.shift.moving, newCollection: startNaming)
                .allowsHitTesting(zoom.editing)
                .modifier(StackBarRise(zoom: zoom))
                .modifier(StackPageLook(zoom: zoom, part: .editBar))
        }
        .modifier(StackEditSupport(editor: editor, focus: $field, deleted: deleted))
        .modifier(StackRowsReady(zoom: zoom, own: own))
        .onChange(of: editor.typing || editor.dragging != nil) { _, on in if on { zoom.shift.finish() } }
        .sensoryFeedback(.impact(weight: .medium), trigger: holds)
        .pageOverlay(item: describing) { DescribeFlow(session: $0, shelf: shelf) }
        .onChange(of: [engine, revision.formatted()], initial: true) { readyToDescribe() }
        .onChange(of: zoom.shown) { _, shown in
            guard !shown else { return }
            line.leave()
            readyToDescribe()
        }
        .modifier(StackPageGate(zoom: zoom))
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots] in
            slots.page = $0
        }
    }

    private func reveal(_ lead: StackLead, with proxy: ScrollViewProxy, arriving: Bool = false) {
        guard !zoom.active, arriving || zoom.progress < 0.5, let frame = zoom.slots.frames[lead] else { return }
        let page = zoom.slots.page
        guard frame.minY < page.minY + StackMetrics.listTop || frame.maxY > page.maxY - 24 else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { proxy.scrollTo(lead, anchor: .center) }
    }

    private var own: [WordCollection] { tiles.compactMap(\.collection) }

    private var leadTile: StackTile? {
        tiles.first { $0.lead == zoom.lead }
    }

    private var shelf: DescribeShelf {
        DescribeShelf(show: { zoom.incoming = .collection($0.persistentModelID) },
                      frame: { made in
                          zoom.slots.frames[.collection(made.persistentModelID)].flatMap { zoom.slots.page.contains($0) ? $0 : nil }
                      },
                      hang: zoom.hang,
                      arrive: zoom.arrive,
                      land: {
                          zoom.incoming = nil
                          zoom.arrival = nil
                          described()
                      },
                      done: { describing = nil })
    }

    private func readyToDescribe() {
        describes = Engine.forClosestWord() != nil
        zoom.slots.lead = describes ? DescribeType.height + StackMetrics.tileGap : 0
    }

    private func describe() {
        guard describing == nil, !zoom.editing, !zoom.pinching, !editor.typing else { return }
        zoom.finish()
        describing = DescribeSession(line: line, grid: DescribeGrid(layout: .current(cardWidth: cardWidth)))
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
        zoom.shift.begin(edit: !zoom.editing, tiles: tiles.map(\.lead), calm: reduceMotion)
        zoom.editing.toggle()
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
            StackHeaderTitle(editing: zoom.editing)
                .padding(.horizontal, 60)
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
    let actions: StackActions

    static func == (a: StackTileRow, b: StackTileRow) -> Bool {
        a.tile == b.tile && a.zoom === b.zoom && a.actions === b.actions
    }

    var body: some View {
        let custom = tile.collection != nil
        Button { tap() } label: {
            StackTileFace(tile: tile)
                .frame(maxWidth: .infinity)
                .frame(height: StackMetrics.browseHeight)
                .clipShape(Theme.cardShape)
                .modifier(StackRowSurface(editing: false, picked: false))
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(tile.closed)
        .compositingGroup()
        .opacity(tile.closed ? StackMetrics.emptyTileOpacity : 1)
        .overlay(alignment: .topTrailing) {
            if tile.studies {
                Button { study() } label: { StudyMark() }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Study \(tile.name)")
                    .padding(StudyMark.inset)
            }
        }
        .simultaneousGesture(LongPressGesture(minimumDuration: StackMetrics.holdToEdit).onEnded { _ in
            if custom { actions.hold() }
        })
        .accessibilityActions {
            if custom { Button("Edit collections") { actions.hold() } }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots, lead = tile.lead] in
            slots.frames[lead] = $0
        }
        .modifier(StackTileSeen(zoom: zoom, lead: tile.lead))
        .modifier(StackTileZoom(zoom: zoom, lead: tile.lead))
    }

    private func tap() {
        guard !zoom.editing, Date.now.timeIntervalSince(actions.heldAt) > StackMetrics.holdTapGuard else { return }
        if !tile.closed && zoom.canOpen(tile.lead) { actions.open(tile.lead) }
    }

    private func study() {
        guard !zoom.editing, zoom.settledOnStack else { return }
        actions.study(tile.lead)
    }
}

private struct StackTileZoom: ViewModifier {
    let zoom: StackZoom
    let lead: StackLead
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let moving = zoom.active && !reduceMotion
        let isLead = lead == zoom.lead && zoom.origin != .list
        let arrival = zoom.incoming == lead ? 0 : zoom.arrivalShift(at: zoom.slots.frames[lead] ?? .zero)
        content
            .scaleEffect(moving && !isLead ? zoom.tileScale(lead) : 1)
            .offset(y: moving ? (isLead ? 0 : zoom.tileShift(lead)) : arrival)
            .opacity(moving && isLead || zoom.incoming == lead || zoom.lifted == lead ? StackMetrics.hiddenButTappable : 1)
    }
}

private struct StackScrollLock: ViewModifier {
    let zoom: StackZoom
    let editor: StackEditor

    func body(content: Content) -> some View {
        content.scrollDisabled(zoom.pinching || (zoom.active && zoom.clamped < 0.9) || zoom.shift.seat?.locked == true || editor.dragging != nil || zoom.lifted != nil)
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
                .opacity(bar * zoom.barBack)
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
                        .frame(maxWidth: .infinity)
                        .overlay(alignment: .topTrailing) {
                            if tile.studies { StudyMark().padding(StudyMark.inset) }
                        }
                        .modifier(StackMorphTray(zoom: zoom, range: StackZoom.titleIn, origin: o))
                    if zoom.origin == .deck {
                        MiniFanView(minis: tile.minis, top: tile.top, fan: tile.fan, hidesTop: true, gather: zoom.dealt)
                            .padding(.top, StackMetrics.cardsTop)
                            .modifier(StackMorphTray(zoom: zoom, range: nil, origin: o))
                    }
                }

                if zoom.origin == .deck {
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

struct StackTilt: ViewModifier {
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
