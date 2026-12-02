import SwiftUI

/// A column of rows reordered by holding a row, on its handle (a small six-dot grip, at the
/// leading edge) or anywhere on the row itself, then dragging it.
///
/// The lifted row follows the finger 1 : 1, raised a touch (scale 1.02, a soft shadow on a
/// control-grey plate with 16 pt corners that peeks past the page margin) and drawn over
/// the others. The rows it passes slide out of its way by
/// its height (spring 0.3s, no bounce), with a selection tick each time the slot changes.
/// On release the move is committed and the row glides from where it was let go into its
/// slot, so nothing jumps. While a row is held, `dragging` is true, so the page's scroll can
/// stand still under it. VoiceOver gets Move up / Move down actions instead.
struct ReorderList<Item: Identifiable, Row: View>: View where Item.ID: Hashable {
    let items: [Item]
    /// Between rows: roomy, like the 32 pt between definitions outside edit mode.
    var spacing: CGFloat = 24
    /// Something on the page is being typed: every row but `focus` fades back and stops
    /// taking touches, so only the entry being written stands out.
    var quiet = false
    var focus: Item.ID? = nil
    @Binding var dragging: Bool
    /// Moves the item at `from` so it ends up at index `to`. Apply it without animation:
    /// the list animates the row into place itself.
    let onMove: (_ from: Int, _ to: Int) -> Void
    @ViewBuilder let row: (Item) -> Row

    @State private var heights: [Item.ID: CGFloat] = [:]
    @State private var active: Item.ID?
    @State private var dy: CGFloat = 0
    /// Where the held row would land if let go now.
    @State private var target = 0
    @State private var pickups = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static var slide: Animation { .spring(duration: 0.3, bounce: 0) }

    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let lifted = active == item.id
                HStack(alignment: .top, spacing: 6) {
                    handle(item)
                    row(item)
                }
                // The whole row picks up on a hold, not just its grip. The row's own buttons
                // still take taps. Not while the row is being rewritten: a hold in its field
                // places the cursor.
                .contentShape(Rectangle())
                .gesture(hold(item))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[item.id] = $0 }
                .background {
                    // Wider than the row, so with the handle on the page margin the plate
                    // peeks out past it on both sides.
                    RaisedPlate()
                        .opacity(lifted ? 1 : 0)
                }
                .opacity(quiet && item.id != focus ? WordDetailView.dim : 1)
                .allowsHitTesting(!quiet || item.id == focus)
                .animation(.strongEaseOut(0.2), value: quiet)
                .scaleEffect(lifted && !reduceMotion ? 1.02 : 1)
                .animation(.strongEaseOut(0.2), value: lifted)
                .offset(y: lifted ? dy : make(way: i))
                .animation(lifted ? nil : Self.slide, value: target)
                .zIndex(lifted ? 1 : 0)
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: "Move up") { if i > 0 { onMove(i, i - 1) } }
                .accessibilityAction(named: "Move down") { if i < items.count - 1 { onMove(i, i + 1) } }
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: pickups)
        .sensoryFeedback(.selection, trigger: target) { _, _ in active != nil }
    }

    private func handle(_ item: Item) -> some View {
        // The grip sits on the row's leading edge (the page margin), as tall as the row. Its
        // touch area is far bigger than the dots: the row's full height and 8 pt more above
        // and below, and 30 pt out past the dots into the margin, almost to the card's edge,
        // so a thumb finds it without aiming. The row's own hold (in `body`) takes it.
        SmallGrip()
            .foregroundStyle(.ink4)
            .frame(width: 26, height: 44, alignment: .leading)
            .frame(maxHeight: .infinity, alignment: .top)
            .contentShape(GripArea())
            .accessibilityHidden(true)
    }

    /// Held first, so a brush of a row or a scroll that starts on it lifts nothing; the row
    /// lifts as the hold completes, then follows the finger.
    private func hold(_ item: Item) -> RowHold {
        RowHold(enabled: focus != item.id, onLift: { lift(item) }, onChanged: { travel in
            guard let from = items.firstIndex(where: { $0.id == item.id }) else { return }
            lift(item)
            guard active == item.id else { return }
            dy = travel
            target = landing(from: from, dy: dy)
        }, onEnded: drop)
    }

    private func lift(_ item: Item) {
        guard active == nil, let from = items.firstIndex(where: { $0.id == item.id }) else { return }
        active = item.id
        target = from
        dy = 0
        dragging = true
        pickups += 1
    }

    /// How far a row that isn't held moves to make room for the held one.
    private func make(way i: Int) -> CGFloat {
        guard let active, let a = items.firstIndex(where: { $0.id == active }) else { return 0 }
        let room = (heights[active] ?? 0) + spacing
        if a < target, i > a, i <= target { return -room }
        if target < a, i >= target, i < a { return room }
        return 0
    }

    /// The slot the held row is over: it takes a neighbour's place once it is past that
    /// neighbour's middle.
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
            // The rows passed over, which the held row's slot moves by.
            let passed = (a < t ? Array((a + 1)...t) : Array(t..<a))
                .map { (heights[items[$0].id] ?? 0) + spacing }
                .reduce(0, +)
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                onMove(a, t)
                // Same place on screen, measured from the new slot.
                dy -= a < t ? passed : -passed
            }
        }
        withAnimation(Self.slide) { dy = 0 } completion: { reset() }
        dragging = false
    }

    private func reset() {
        active = nil
        dy = 0
        dragging = false
    }
}

/// A row's hold-to-drag, as a UIKit long press. SwiftUI's hold-then-drag across a whole row
/// held up the page's scroll: a swipe that started on a sentence often didn't scroll. A long
/// press gives way at once instead: a finger that moves more than 10 pt before the hold
/// completes fails it, and the scroll takes the swipe. Once held, it follows the finger
/// (`onChanged` gets the vertical travel since the lift) until it lets go.
private struct RowHold: UIGestureRecognizerRepresentable {
    var enabled: Bool
    var onLift: () -> Void
    var onChanged: (CGFloat) -> Void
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
            onLift()
        case .changed:
            onChanged(y - context.coordinator.startY)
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

/// The grip's touch area: its column, reaching 30 pt out to the leading side and 8 pt past
/// the row above and below.
nonisolated private struct GripArea: Shape {
    func path(in rect: CGRect) -> Path {
        Path(CGRect(x: rect.minX - 30, y: rect.minY - 8, width: rect.width + 30, height: rect.height + 16))
    }
}

/// The collection rows' six-dot grip, smaller and lighter: 3 pt dots 2.5 pt apart, in the
/// faintest ink, so it sits quietly beside the text.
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

/// The plate under a lifted row, and under the field for a new definition or example: control
/// grey, 16 pt corners, a soft shadow, reaching 14 pt past the content on each side (so past
/// the page margin) and 6 pt above and below.
struct RaisedPlate: View {
    var body: some View {
        // On the word page's edit cards, so a step over the card in dark mode.
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(Theme.cardControl)
            .padding(.horizontal, -14)
            .padding(.vertical, -6)
            .shadow(color: .black.opacity(0.12), radius: 12, y: 4)
    }
}
