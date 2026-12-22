import SwiftUI
import SwiftData

enum StackLead: Hashable {
    case all
    case collection(PersistentIdentifier)
    case lessons

    init(_ scope: DeckScope?) {
        switch scope {
        case .collection(let c): self = .collection(c.persistentModelID)
        case .lessons: self = .lessons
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
    var editing = false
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
    static let tileHeight: CGFloat = 100
    static let tileGap: CGFloat = 10
    static let listTop: CGFloat = 8 + IslandGeometry.headerHeight + 34
    static let nameFont = Font.system(size: 17, weight: .semibold)
    static let countFont = Font.system(size: 17).monospacedDigit()
    static let fieldFont = Font.system(size: 20, weight: .semibold)
    static let keyboardClear: CGFloat = 360
    static let recolorDim = 0.3
    static let recolorGrow: CGFloat = 1.35
    static let iconSize: CGFloat = 24
    static let emptyOpacity = 0.4
    static let offscreenMargin: CGFloat = 160
}

struct StackTile: Identifiable, Equatable {
    enum Icon: Equatable {
        case motif(SectionMotif.Kind)
        case mark(CollectionColor)
    }

    let lead: StackLead
    let name: String
    let count: Int
    let icon: Icon
    var collection: WordCollection?
    var empty: Bool { count == 0 }
    var id: StackLead { lead }

    static func == (a: StackTile, b: StackTile) -> Bool {
        a.lead == b.lead && a.name == b.name && a.count == b.count && a.icon == b.icon && a.collection === b.collection
    }
}

@MainActor
final class StackActions {
    var open: (StackLead) -> Void = { _ in }
}

extension StackZoom {
    var clamped: CGFloat { min(1, max(0, progress)) }

    func tileShift(_ lead: StackLead) -> CGFloat {
        guard let frame = slots.frames[lead] else { return 0 }
        let slot = leadSlot
        let m = StackMorph.geometry(progress: progress, zoom: self)
        return frame.minY < slot.minY ? m.minY - slot.minY : m.maxY - slot.maxY
    }

    func tileOnScreen(_ lead: StackLead) -> Bool {
        let page = slots.page
        guard page != .zero, let frame = slots.frames[lead] else { return true }
        let shifted = lead == self.lead ? frame : frame.offsetBy(dx: 0, dy: tileShift(lead))
        return shifted.intersects(page.insetBy(dx: 0, dy: -StackMetrics.offscreenMargin))
    }
}

struct StackPage<Face: View>: View {
    let zoom: StackZoom
    let current: StackLead
    let allCount: Int
    let layers: Int
    let open: (StackLead) -> Void
    let close: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    let pinch: StackPinch
    @ViewBuilder var face: () -> Face

    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]
    @State private var editor = StackEditor()
    @State private var actions = StackActions()

    private var tiles: [StackTile] {
        var list = [StackTile(lead: .all, name: "All words", count: allCount, icon: .motif(.allWords))]
        if let favorites = collections.first(where: \.isFavorites) {
            list.append(StackTile(lead: .collection(favorites.persistentModelID), name: favorites.name,
                                  count: favorites.words.count, icon: .motif(.favorites)))
        }
        let custom = zoom.editing && !editor.order.isEmpty ? editor.order : collections.filter { !$0.isFavorites }
        for c in custom where c.modelContext != nil {
            list.append(StackTile(lead: .collection(c.persistentModelID), name: c.name,
                                  count: c.words.count, icon: .mark(c.color), collection: c))
        }
        list.append(StackTile(lead: .lessons, name: DeckScope.lessons.title, count: LessonCards.words.count, icon: .mark(.sky)))
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-stackBigCounts") {
            list = list.map { StackTile(lead: $0.lead, name: $0.name, count: $0.count == 0 ? 0 : $0.count + 12_468, icon: $0.icon) }
        }
        #endif
        return list
    }

    var body: some View {
        actions.open = open
        return StackPageBody(zoom: zoom, current: current, tiles: tiles, layers: layers, actions: actions,
                             close: close, deleted: deleted, editor: editor, face: face)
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

    private static var ghostID: String { "stack-new-collection" }

    var body: some View {
        let moving = zoom.active && !reduceMotion
        return ZStack(alignment: .top) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(spacing: StackMetrics.tileGap) {
                        ForEach(tiles) { tile in
                            StackTileRow(tile: tile, zoom: zoom, editor: editor, actions: actions, focus: $field)
                                .equatable()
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

            if moving {
                StackMorphLayer(zoom: zoom, layers: layers,
                                tile: leadTile ?? StackTile(lead: .all, name: "", count: 0, icon: .motif(.allWords)),
                                face: face)
            }

            if editor.recoloring != nil {
                Color.clear
                    .contentShape(Rectangle())
                    .ignoresSafeArea()
                    .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                        guard editor.recoloring != nil else { return }
                        editor.recoloring = nil
                    })
                    .accessibilityElement()
                    .accessibilityLabel("Close colours")
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { editor.recoloring = nil }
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
        .onChange(of: field) { _, f in
            guard f == nil else { return }
            if editor.renaming != nil { editor.commitRename(); try? context.save() }
            if editor.naming { editor.create(in: context) }
        }
        .sensoryFeedback(.selection, trigger: editor.recolors)
        .sensoryFeedback(.selection, trigger: editor.creates)
        .sensoryFeedback(.impact(weight: .light), trigger: editor.lifts)
        .sensoryFeedback(.selection, trigger: editor.picks)
        .sensoryFeedback(.selection, trigger: editor.dragTarget) { _, _ in editor.dragging != nil }
        .sensoryFeedback(.selection, trigger: editor.renames)
        .sensoryFeedback(.impact(weight: .light), trigger: editor.deletes)
        .sheetConfirm(isPresented: Binding(get: { !editor.pendingDelete.isEmpty },
                                           set: { if !$0 { editor.pendingDelete = [] } }),
                      title: editor.deleteTitle, message: editor.deleteMessage, confirm: "Delete") {
            deleted(editor.delete(in: context))
        }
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

    private func startNaming() {
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            zoom.editing = true
            editor.beginNaming()
        }
    }

    private func saveTyping() {
        withAnimation(.spring(duration: 0.3, bounce: 0)) {
            if editor.renaming != nil { editor.commitRename(); try? context.save() }
            if editor.naming { editor.create(in: context) }
        }
    }

    private func cancelTyping() {
        withAnimation(.spring(duration: 0.3, bounce: 0)) { editor.cancelTyping() }
    }

    private func toggleEditing() {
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
            Text("Collections")
                .font(.system(size: WordFanOverlay.titleSize, weight: .bold))
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .padding(.horizontal, 60)
                .accessibilityAddTraits(.isHeader)
            HStack {
                let typing = editor.typing
                ZStack(alignment: .leading) {
                    Button(action: close) {
                        CircleKey { PlusCloseGlyph(morph: 1) }
                    }
                    .buttonStyle(PressStyle())
                    .accessibilityLabel("Close")
                    .modifier(StackBarFace(shown: !zoom.editing))
                    Button(action: cancelTyping) {
                        StackBarPill(title: "Cancel")
                    }
                    .buttonStyle(PressStyle())
                    .modifier(StackBarFace(shown: typing))
                }
                Spacer()
                ZStack(alignment: .trailing) {
                    editKey.modifier(StackBarFace(shown: !typing))
                    Button(action: saveTyping) {
                        StackBarPill(title: "Save", primary: true)
                            .opacity(editor.naming && editor.newName.trimmingCharacters(in: .whitespaces).isEmpty ? 0.4 : 1)
                    }
                    .buttonStyle(PressStyle())
                    .modifier(StackBarFace(shown: typing))
                }
            }
            .animation(.strongEaseOut(0.2), value: zoom.editing)
            .animation(.strongEaseOut(0.2), value: editor.typing)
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
        let dimmed = editing ? custom == nil || quiet : tile.empty
        let tinted = editing && id != nil && editor.recoloring == id
        return ZStack(alignment: .leading) {
            Button { tap() } label: {
                ZStack {
                    if editing {
                        if let custom {
                            if !renamingThis {
                                editRow(custom)
                                    .opacity(tinted ? StackMetrics.recolorDim : 1)
                                    .animation(.strongEaseOut(0.2), value: tinted)
                                    .transition(.blurFade)
                            }
                        } else {
                            StackRowContent(tile: tile)
                        }
                    } else {
                        StackRowContent(tile: tile).transition(.blurFade)
                    }
                }
                .modifier(StackRowFade(zoom: zoom, lead: tile.lead))
                .frame(maxWidth: .infinity)
                .frame(height: StackMetrics.tileHeight)
                .background(Theme.card, in: Theme.cardShape)
                .contentShape(Theme.cardShape)
            }
            .buttonStyle(PressStyle(pressedScale: editing ? 0.99 : 0.97))
            .disabled(dimmed)
            .accessibilityAddTraits(editing && id.map { editor.selection.contains($0) } == true ? .isSelected : [])
            if editing, let custom {
                StackEditControls(collection: custom, editor: editor, focus: focus)
                    .transition(.blurFade)
                    .allowsHitTesting(!quiet)
            }
        }
        .opacity(dimmed ? StackMetrics.emptyOpacity : 1)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots, lead = tile.lead] in
            slots.frames[lead] = $0
        }
        .modifier(StackDragOffset(editor: editor, collection: editing ? custom : nil, lifted: lifted))
        .scaleEffect(lifted ? 1.02 : 1)
        .modifier(LiftShadow(alpha: lifted ? 0.3 : 0, radius: 16, y: 6))
        .zIndex(lifted ? 1 : 0)
        .modifier(StackTileZoom(zoom: zoom, lead: tile.lead))
        .accessibilityAction(named: "Move up") { if editing, let custom { editor.move(custom, by: -1) } }
        .accessibilityAction(named: "Move down") { if editing, let custom { editor.move(custom, by: 1) } }
    }

    private func tap() {
        if zoom.editing {
            if let c = tile.collection { editor.toggle(c) }
        } else if !tile.empty && zoom.canOpen(tile.lead) {
            actions.open(tile.lead)
        }
    }

    private func editRow(_ c: WordCollection) -> some View {
        let on = editor.selection.contains(c.persistentModelID)
        return HStack {
            Spacer(minLength: 0)
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(on ? Color.ink : Color.ink5)
                .frame(width: 44, height: 44)
        }
        .padding(.trailing, 13)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(c.name)
    }
}

private struct StackRowContent: View {
    let tile: StackTile

    var body: some View {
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

private struct StackRowFade: ViewModifier {
    let zoom: StackZoom
    let lead: StackLead
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let moving = zoom.active && !reduceMotion
        let names = moving ? StackZoom.window(StackZoom.contentIn.lowerBound, StackZoom.contentIn.upperBound, zoom.clamped) : 1
        let seen = !moving || (lead != zoom.lead && zoom.tileOnScreen(lead))
        content
            .opacity(names)
            .blur(radius: seen ? StackBlur.radius(Backdrop.blur * (1 - names), shown: names) : 0)
    }
}

private struct StackTileZoom: ViewModifier {
    let zoom: StackZoom
    let lead: StackLead
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let moving = zoom.active && !reduceMotion
        let isLead = lead == zoom.lead
        let cards = moving ? StackZoom.window(StackZoom.cardsIn.lowerBound, StackZoom.cardsIn.upperBound, zoom.clamped) : 1
        content
            .offset(y: moving && !isLead ? zoom.tileShift(lead) : 0)
            .opacity(moving ? (isLead ? 0 : cards) : 1)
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
    enum Part { case list, topFade, bar, editBar }

    let zoom: StackZoom
    let part: Part
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let pc = zoom.clamped
        switch part {
        case .list:
            content.opacity(reduceMotion ? pc : zoom.active || pc > 0.5 ? 1 : 0)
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
        reduceMotion ? pc : StackZoom.window(StackZoom.barIn.lowerBound, StackZoom.barIn.upperBound, pc)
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
    let tile: StackTile
    let face: () -> Face

    var body: some View {
        GeometryReader { geo in
            let o = geo.frame(in: .global).origin
            ZStack {
                ZStack {
                    if layers >= 2 {
                        Theme.cardShape.fill(Theme.stackFar).modifier(StackDeckTuck(zoom: zoom, g: DeckStack.far))
                    }
                    if layers >= 1 {
                        Theme.cardShape.fill(Theme.stackNear).modifier(StackDeckTuck(zoom: zoom, g: DeckStack.near))
                    }
                    ZStack(alignment: .top) {
                        Theme.card
                        face().modifier(StackFaceFade(zoom: zoom))
                    }
                    .modifier(StackMorphFrame(zoom: zoom, alignment: .top))
                    .clipShape(Theme.cardShape)
                }
                .modifier(StackMorphPlace(zoom: zoom, origin: o))

                StackRowContent(tile: tile)
                    .modifier(StackMorphName(zoom: zoom, origin: o))
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private extension StackZoom {
    var morphRect: CGRect { StackMorph.geometry(progress: progress, zoom: self) }
    var faceGone: CGFloat { StackZoom.window(StackZoom.faceOut.lowerBound, StackZoom.faceOut.upperBound, clamped) }
}

private struct StackDeckTuck: ViewModifier {
    let zoom: StackZoom
    let g: (inset: CGFloat, drop: CGFloat)

    func body(content: Content) -> some View {
        let rect = zoom.morphRect
        let tuck = zoom.faceGone
        content
            .frame(width: max(0, rect.width - 2 * g.inset), height: rect.height)
            .offset(y: g.drop * (1 - tuck))
            .opacity(1 - tuck)
    }
}

private struct StackFaceFade: ViewModifier {
    let zoom: StackZoom

    func body(content: Content) -> some View {
        let gone = zoom.faceGone
        content
            .frame(width: zoom.card.width, height: zoom.card.height)
            .opacity(1 - gone)
            .blur(radius: StackBlur.radius(Backdrop.blur * gone, shown: 1 - gone))
    }
}

private struct StackMorphFrame: ViewModifier {
    let zoom: StackZoom
    let alignment: Alignment

    func body(content: Content) -> some View {
        let rect = zoom.morphRect
        content.frame(width: rect.width, height: rect.height, alignment: alignment)
    }
}

private struct StackMorphPlace: ViewModifier {
    let zoom: StackZoom
    let origin: CGPoint

    func body(content: Content) -> some View {
        let p = zoom.progress
        let rect = zoom.morphRect
        let grow = p < 0 ? 1 - p * 0.3 : 1
        content
            .frame(width: rect.width, height: rect.height)
            .modifier(StackTilt(amount: 1 - zoom.clamped))
            .scaleEffect(grow)
            .position(x: rect.midX - origin.x, y: rect.midY - origin.y)
    }
}

private struct StackMorphName: ViewModifier {
    let zoom: StackZoom
    let origin: CGPoint

    func body(content: Content) -> some View {
        let rect = zoom.morphRect
        let names = StackZoom.window(StackZoom.contentIn.lowerBound, StackZoom.contentIn.upperBound, zoom.clamped)
        content
            .opacity(names)
            .blur(radius: StackBlur.radius(Backdrop.blur * (1 - names), shown: names))
            .frame(width: rect.width, height: zoom.leadSlot.height)
            .position(x: rect.midX - origin.x, y: rect.midY - origin.y)
    }
}

private struct StackBarFace: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(StackBarFaceLook(t: shown ? 1 : 0, reduce: reduceMotion))
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
    }
}

private struct StackBarFaceLook: ViewModifier, Animatable {
    var t: CGFloat
    let reduce: Bool

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        content
            .opacity(t)
            .blur(radius: reduce ? 0 : StackBlur.radius(2 * (1 - t), shown: t))
            .scaleEffect(reduce ? 1 : 0.96 + 0.04 * t)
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
