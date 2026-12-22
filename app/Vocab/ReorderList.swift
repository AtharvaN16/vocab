import SwiftUI

struct ReorderList<Item: Identifiable, Row: View>: View where Item.ID: Hashable {
    let items: [Item]
    var spacing: CGFloat = 24
    var quiet = false
    var focus: Item.ID? = nil
    var grips = true
    @Binding var dragging: Bool
    let onMove: (_ from: Int, _ to: Int) -> Void
    @ViewBuilder let row: (Item) -> Row

    @State private var heights: [Item.ID: CGFloat] = [:]
    @State private var active: Item.ID?
    @State private var travel = ReorderTravel()
    @State private var target = 0
    @State private var pickups = 0
    @State private var settles = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.fogPace) private var pace

    private static var slide: Animation { .spring(duration: 0.3, bounce: 0) }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let lifted = active == item.id
                HStack(alignment: .top, spacing: 6) {
                    if grips { handle(item) }
                    row(item)
                }
                .contentShape(Rectangle())
                .gesture(hold(item))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[item.id] = $0 }
                .background {
                    RaisedPlate()
                        .opacity(lifted ? 1 : 0)
                }
                .fogged(quiet && (item.id != focus || pace == .slow), pace)
                .allowsHitTesting(!quiet || item.id == focus)
                .animation(pace.animation(quiet), value: quiet)
                .scaleEffect(lifted && !reduceMotion ? 1.02 : 1)
                .animation(.strongEaseOut(0.2), value: lifted)
                .modifier(ReorderOffset(travel: travel, lifted: lifted, rest: lifted ? 0 : make(way: i)))
                .animation(lifted ? nil : Self.slide, value: target)
                .zIndex(lifted || (quiet && item.id == focus) ? 1 : 0)
                .accessibilityElement(children: .contain)
                .accessibilityActions {
                    if grips {
                        Button("Move up") { if i > 0 { onMove(i, i - 1) } }
                        Button("Move down") { if i < items.count - 1 { onMove(i, i + 1) } }
                    }
                }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: pickups)
        .sensoryFeedback(.selection, trigger: target) { _, _ in active != nil }
    }

    private func handle(_ item: Item) -> some View {
        SmallGrip()
            .foregroundStyle(.ink4)
            .frame(width: 26, height: 44, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .top)
            .contentShape(GripArea())
            .accessibilityHidden(true)
    }

    private func hold(_ item: Item) -> RowHold {
        RowHold(enabled: grips && focus != item.id, onLift: { _ in lift(item) }, onChanged: { travel, _ in
            guard let from = items.firstIndex(where: { $0.id == item.id }) else { return }
            lift(item)
            guard active == item.id else { return }
            self.travel.dy = travel
            target = landing(from: from, dy: travel)
        }, onEnded: drop)
    }

    private func lift(_ item: Item) {
        guard active == nil || !dragging, let from = items.firstIndex(where: { $0.id == item.id }) else { return }
        settles += 1
        if active != nil {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { travel.dy = 0 }
        }
        active = item.id
        target = from
        travel.dy = 0
        dragging = true
        pickups += 1
    }

    private func make(way i: Int) -> CGFloat {
        guard let active, let a = items.firstIndex(where: { $0.id == active }) else { return 0 }
        let room = (heights[active] ?? 0) + spacing
        if a < target, i > a, i <= target { return -room }
        if target < a, i >= target, i < a { return room }
        return 0
    }

    private func landing(from a: Int, dy: CGFloat) -> Int {
        var t = a, travelled: CGFloat = 0
        if dy > 0 {
            for j in (a + 1)..<max(a + 1, items.count) {
                let h = (heights[items[j].id] ?? 0) + spacing
                guard dy > travelled + h / 2 else { break }
                t = j; travelled += h
            }
        } else if dy < 0 {
            for j in stride(from: a - 1, through: 0, by: -1) {
                let h = (heights[items[j].id] ?? 0) + spacing
                guard -dy > travelled + h / 2 else { break }
                t = j; travelled += h
            }
        }
        return t
    }

    private func drop() {
        guard let held = active, let a = items.firstIndex(where: { $0.id == held }) else { reset(); return }
        let t = target
        if t != a {
            let passed = (a < t ? Array((a + 1)...t) : Array(t..<a))
                .map { (heights[items[$0].id] ?? 0) + spacing }
                .reduce(0, +)
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                onMove(a, t)
                travel.dy -= a < t ? passed : -passed
            }
        }
        settles += 1
        let run = settles
        withAnimation(Self.slide) { travel.dy = 0 } completion: { if run == settles { reset() } }
        dragging = false
    }

    private func reset() {
        active = nil
        travel.dy = 0
        dragging = false
    }
}

@Observable @MainActor
private final class ReorderTravel {
    var dy: CGFloat = 0
}

private struct ReorderOffset: ViewModifier {
    let travel: ReorderTravel
    let lifted: Bool
    let rest: CGFloat

    func body(content: Content) -> some View {
        content.offset(y: lifted ? travel.dy : rest)
    }
}

struct RowHold: UIGestureRecognizerRepresentable {
    var enabled: Bool
    var onLift: (_ y: CGFloat) -> Void
    var onChanged: (_ travel: CGFloat, _ y: CGFloat) -> Void
    var onEnded: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = HoldToDrag.hold
        press.allowableMovement = 10
        return press
    }

    func updateUIGestureRecognizer(_ press: UILongPressGestureRecognizer, context: Context) {
        press.isEnabled = enabled
    }

    func handleUIGestureRecognizerAction(_ press: UILongPressGestureRecognizer, context: Context) {
        let y = press.location(in: nil).y
        switch press.state {
        case .began:
            context.coordinator.startY = y
            onLift(y)
        case .changed:
            onChanged(y - context.coordinator.startY, y)
        case .ended, .cancelled:
            onEnded()
        default:
            break
        }
    }

    final class Coordinator {
        var startY: CGFloat = 0
    }
}

nonisolated private struct GripArea: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - 30, y: rect.minY - 8, width: rect.width + 30, height: rect.height + 16))
    }
}

private struct SmallGrip: View {
    var body: some View {
        VStack(spacing: 2.5) {
            ForEach(0..<3, id: \.self) { _ in
                HStack(spacing: 2.5) {
                    Circle().frame(width: 3, height: 3)
                    Circle().frame(width: 3, height: 3)
                }
            }
        }
    }
}

struct RaisedPlate: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Theme.cardControl)
            .padding(.horizontal, -14)
            .padding(.vertical, -6)
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}
