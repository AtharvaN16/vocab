import SwiftData
import SwiftUI

struct StackScrollSpot: Equatable {
    var offset: CGFloat = 0
    var visible: CGFloat = 0
}

struct StackSpring {
    private(set) var x: CGFloat
    private var velocity: CGFloat = 0
    private(set) var goal: CGFloat
    private var omega: CGFloat = 1

    init(at x: CGFloat) {
        self.x = x
        goal = x
    }

    var resting: Bool { abs(x - goal) < 0.001 && abs(velocity) < 0.05 }

    mutating func aim(at goal: CGFloat, duration: Double) {
        self.goal = goal
        omega = CGFloat(2 * Double.pi / duration)
    }

    mutating func step(_ dt: Double) {
        let t = CGFloat(dt)
        let a = x - goal
        let b = velocity + omega * a
        let f = exp(-omega * t)
        x = goal + (a + b * t) * f
        velocity = (b - omega * (a + b * t)) * f
    }
}

struct StackEditSeat: Equatable {
    var editing = false
    var browseAt: CGFloat = 0
    var editAt: CGFloat = 0
    var heldAt: CGFloat = 0
    var reach: CGFloat = 0
    var calm = false
    var unseen: Set<StackLead> = []

    nonisolated var browseTop: CGFloat { heldAt - browseAt }
    nonisolated var editTop: CGFloat { heldAt - editAt }
    var goal: CGFloat { editing ? editAt : browseAt }
    var locked: Bool { goal != heldAt }

    nonisolated func height(browse: CGFloat, edit: CGFloat) -> CGFloat {
        max(heldAt - (editing ? editAt - edit : browseAt - browse), heldAt > 0 ? heldAt + reach : 0)
    }
}

enum StackEditMove {
    static let rise: CGFloat = 90
    static let barRise: CGFloat = 112
    static let fade: ClosedRange<CGFloat> = 0.15...0.8
    static let barIn: ClosedRange<CGFloat> = 0.45...1
    static let faintest: CGFloat = 0.002

    static func tiles(_ mix: CGFloat) -> CGFloat { StackZoom.window(fade, 1 - mix) }
    static func rows(_ mix: CGFloat) -> CGFloat { StackZoom.window(fade, mix) }
}

@MainActor @Observable
final class StackEditShift {
    private(set) var seat: StackEditSeat?
    private(set) var p: CGFloat = 0
    private(set) var mix: CGFloat = 0
    private(set) var ready: Set<PersistentIdentifier> = []
    var scroll = ScrollPosition()

    @ObservationIgnored private let slots: StackSlots
    @ObservationIgnored private var travel = StackSpring(at: 0)
    @ObservationIgnored private var swap = StackSpring(at: 0)
    @ObservationIgnored private var browseAt: CGFloat = 0
    @ObservationIgnored private var last: CFTimeInterval = 0
    @ObservationIgnored private lazy var ticker = StackTicker { [weak self] in self?.tick() }

    static let open = 0.4
    static let close = 0.34
    static let crossing = 0.24
    static let calmly = 0.3
    static let readyAfter = 0.15
    static let readyGap = 0.03
    private static let longestFrame = 1.0 / 30

    init(slots: StackSlots) {
        self.slots = slots
    }

    var moving: Bool { seat != nil }

    func begin(edit: Bool, tiles: [StackLead], calm: Bool) {
        var next = seat ?? sit(edit: edit, tiles: tiles, calm: calm)
        next.editing = edit
        travel.aim(at: edit ? 1 : 0, duration: next.calm ? Self.calmly : edit ? Self.open : Self.close)
        swap.aim(at: edit ? 1 : 0, duration: next.calm ? Self.calmly : Self.crossing)
        still {
            seat = next
            show()
        }
        last = CACurrentMediaTime()
        ticker.start()
    }

    private func sit(edit: Bool, tiles: [StackLead], calm: Bool) -> StackEditSeat {
        let spot = slots.scroll
        let pitch = StackMetrics.browseHeight + StackMetrics.tileGap
        let listTop = StackMetrics.listTop + slots.lead
        let longest = listTop + CGFloat(tiles.count) * pitch - StackMetrics.tileGap + StackMetrics.listBottom - spot.visible
        browseAt = min(max(0, edit ? spot.offset : browseAt), max(0, longest))
        travel = StackSpring(at: edit ? 0 : 1)
        swap = travel
        var next = StackEditSeat()
        next.browseAt = browseAt
        next.editAt = edit ? 0 : max(0, spot.offset)
        next.heldAt = edit ? next.browseAt : next.editAt
        next.reach = slots.page.height
        next.calm = calm
        for (i, lead) in tiles.enumerated() {
            let top = listTop + CGFloat(i) * pitch - browseAt
            if top + StackMetrics.browseHeight < -StackEditMove.rise || top - StackEditMove.rise > slots.page.height { next.unseen.insert(lead) }
        }
        return next
    }

    func prepare(_ ids: [PersistentIdentifier]) async {
        guard !Set(ids).isSubset(of: ready) else { return }
        try? await Task.sleep(for: .seconds(Self.readyAfter))
        for id in ids where !ready.contains(id) {
            guard !Task.isCancelled else { return }
            if !moving { ready.insert(id) }
            try? await Task.sleep(for: .seconds(Self.readyGap))
        }
    }

    func showAll() {
        guard seat?.unseen.isEmpty == false else { return }
        still { seat?.unseen = [] }
    }

    func advance(_ dt: Double) {
        guard moving else { return }
        travel.step(dt)
        swap.step(dt)
        if travel.resting, swap.resting { land() } else { still(show) }
    }

    private func show() {
        p = travel.x
        mix = swap.x
    }

    func finish() {
        guard let seat else { return }
        if !seat.editing, !seat.calm {
            for (lead, frame) in slots.frames { slots.frames[lead] = frame.offsetBy(dx: 0, dy: StackEditMove.rise * p) }
        }
        land()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = min(Self.longestFrame, now - last)
        last = now
        advance(dt)
    }

    private func land() {
        guard let seat else { return }
        ticker.stop()
        still {
            p = travel.goal
            mix = swap.goal
            self.seat = nil
            if seat.locked { scroll.scrollTo(y: max(0, seat.goal + slots.scroll.offset - seat.heldAt)) }
        }
    }

    private func still(_ change: () -> Void) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t, change)
    }
}

struct StackLists: Layout {
    let editing: Bool
    let seat: StackEditSeat?

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) -> CGSize {
        let sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: proposal.width, height: nil)) }
        guard sizes.count == 2 else { return .zero }
        let height = seat?.height(browse: sizes[0].height, edit: sizes[1].height) ?? sizes[editing ? 1 : 0].height
        return CGSize(width: proposal.width ?? sizes[0].width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Void) {
        let tops: [CGFloat] = [seat?.browseTop ?? 0, seat?.editTop ?? 0]
        for (view, top) in zip(subviews, tops) {
            view.place(at: CGPoint(x: bounds.minX, y: bounds.minY + top), anchor: .topLeading,
                       proposal: ProposedViewSize(width: bounds.width, height: nil))
        }
    }
}

struct StackListsHost<Tiles: View, Rows: View>: View {
    let zoom: StackZoom
    @ViewBuilder let tiles: Tiles
    @ViewBuilder let rows: Rows

    var body: some View {
        StackLists(editing: zoom.editing, seat: zoom.shift.seat) {
            VStack(spacing: StackMetrics.tileGap) { tiles }
                .modifier(StackListLook(zoom: zoom, part: .tiles))
            VStack(spacing: StackMetrics.editRowGap) { rows }
                .modifier(StackListLook(zoom: zoom, part: .rows))
        }
    }
}

struct StackListLook: ViewModifier {
    enum Part { case tiles, rows }

    let zoom: StackZoom
    let part: Part

    func body(content: Content) -> some View {
        let shown = zoom.editing == (part == .rows)
        content
            .opacity(opacity(shown))
            .offset(y: offset)
            .allowsHitTesting(shown)
            .accessibilityHidden(!shown)
    }

    private func opacity(_ shown: Bool) -> CGFloat {
        guard zoom.shift.moving else { return shown ? 1 : 0 }
        let mix = zoom.shift.mix
        return max(StackEditMove.faintest, part == .tiles ? StackEditMove.tiles(mix) : StackEditMove.rows(mix))
    }

    private var offset: CGFloat {
        guard let seat = zoom.shift.seat, !seat.calm else { return 0 }
        return StackEditMove.rise * ((part == .rows ? 1 : 0) - zoom.shift.p)
    }
}

struct StackTileSeen: ViewModifier {
    let zoom: StackZoom
    let lead: StackLead

    func body(content: Content) -> some View {
        content.opacity(zoom.shift.seat?.unseen.contains(lead) == true ? 0 : 1)
    }
}

struct StackEditRows: View {
    let own: [WordCollection]
    let zoom: StackZoom
    let editor: StackEditor
    let focus: FocusState<StackEditor.Field?>.Binding

    var body: some View {
        let ready = zoom.shift.ready
        let all = own.allSatisfy { ready.contains($0.persistentModelID) } || zoom.editing || zoom.shift.moving
        ForEach(all ? own : own.filter { ready.contains($0.persistentModelID) }, id: \.persistentModelID) { c in
            StackEditRow(collection: c, editor: editor, focus: focus)
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [slots = zoom.slots, id = c.persistentModelID] in
                    slots.rows[id] = $0
                }
                .transition(.blurFade)
        }
    }
}

struct StackEditorReset: ViewModifier {
    let zoom: StackZoom
    let editor: StackEditor

    func body(content: Content) -> some View {
        content.onChange(of: zoom.editing || zoom.shift.moving) { _, on in if !on { editor.reset() } }
    }
}

struct StackRowsReady: ViewModifier {
    let zoom: StackZoom
    let own: [WordCollection]

    func body(content: Content) -> some View {
        content.task(id: zoom.settledOnStack ? own.count : 0) {
            guard zoom.settledOnStack else { return }
            await zoom.shift.prepare(own.map(\.persistentModelID))
        }
    }
}

struct StackBarRise: ViewModifier {
    let zoom: StackZoom

    func body(content: Content) -> some View {
        let calm = zoom.shift.seat?.calm == true
        let p = zoom.shift.moving ? zoom.shift.p : 1
        let k = calm ? p : StackZoom.window(StackEditMove.barIn, p)
        content
            .offset(y: calm ? 0 : StackEditMove.barRise * (1 - k))
            .opacity(calm ? k : k > 0 ? 1 : 0)
    }
}

struct StackHeaderTitle: View {
    let editing: Bool

    var body: some View {
        ZStack {
            title("Collections", shown: !editing)
            title("Edit", shown: editing)
        }
        .animation(.strongEaseOut(0.2), value: editing)
    }

    private func title(_ text: String, shown: Bool) -> some View {
        Text(text)
            .font(.system(size: WordFanOverlay.titleSize, weight: .bold))
            .foregroundStyle(Color.ink)
            .lineLimit(1)
            .modifier(StackTitleLook(t: shown ? 1 : 0))
            .accessibilityHidden(!shown)
            .accessibilityAddTraits(.isHeader)
    }
}

private struct StackTitleLook: ViewModifier, Animatable {
    var t: CGFloat

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(StackZoom.window(0.4, 1, t))
    }
}
