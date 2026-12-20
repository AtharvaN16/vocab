import SwiftUI

enum WordPageStyle: String {
    case row
    case stackEdge

    static let key = "wordPageStyle"
    static let standard = WordPageStyle.stackEdge.rawValue
}

struct CardStack<Card: View>: View {
    let count: Int
    let current: Int
    var onPick: (Int) -> Void
    var paged = false
    var onSwipeX: (CGFloat) -> Void = { _ in }
    var onSwipeXEnd: (CGFloat, CGFloat) -> Void = { _, _ in }
    var onTap: () -> Void = {}
    @ViewBuilder let card: (Int) -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var axis: Axis?

    private var below: CGFloat { max(1, height + 160) }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(0..<count, id: \.self) { i in layer(i) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded() } action: { height = $0 }
        .contentShape(Rectangle())
        .gesture(swipe)
    }

    private struct Pose {
        var offset: CGFloat = 0
        var scale: CGFloat = 1
        var opacity: Double = 1
        var blur: CGFloat = 0

        static func covered(_ t: CGFloat) -> Pose {
            let c = 1 - t
            return Pose(offset: -16 * c, scale: 1 - 0.08 * c, opacity: Double(t), blur: 4 * c)
        }
    }

    private func pose(_ i: Int) -> Pose {
        let k = i - current
        if reduceMotion { return Pose(opacity: k == 0 ? 1 : 0) }
        let up = drag < 0 && current < count - 1
        let down = drag > 0 && current > 0
        let tUp = up ? min(1, -drag / below) : 0
        let tDown = down ? min(1, drag / below) : 0
        switch k {
        case ..<(-1): return .covered(0)
        case -1: return .covered(tDown)
        case 0:
            if up { return .covered(1 - tUp) }
            if down { return Pose(offset: drag) }
            return Pose(offset: drag * 0.2)
        case 1: return Pose(offset: below + (up ? drag : 0))
        default: return Pose(offset: below, opacity: 0)
        }
    }

    private func layer(_ i: Int) -> some View {
        let k = i - current
        let p = pose(i)
        return ZStack {
            Theme.cardShape.fill(Theme.editCard)
            if k >= -1 && k <= 1 { card(i) }
        }
        .frame(height: height > 0 ? height : nil)
        .scaleEffect(p.scale)
        .blur(radius: p.blur)
        .offset(y: p.offset)
        .animation(.drawer(0.32), value: current)
        .opacity(p.opacity)
        .animation(.strongEaseOut(reduceMotion ? 0.2 : 0.28), value: current)
        .zIndex(Double(i))
        .allowsHitTesting(k == 0)
        .accessibilityHidden(k != 0)
        .onTapGesture { if k == 0, paged { onTap() } }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                if axis == nil {
                    axis = abs(v.translation.width) > abs(v.translation.height) ? .horizontal : .vertical
                }
                if axis == .horizontal {
                    if paged { onSwipeX(v.translation.width) }
                } else if !reduceMotion {
                    drag = v.translation.height
                }
            }
            .onEnded { v in
                let was = axis
                axis = nil
                if was == .horizontal {
                    if paged { onSwipeXEnd(v.translation.width, v.velocity.width) }
                    return
                }
                let dy = v.translation.height, vy = v.velocity.height
                var next = current
                if (dy < -90 || vy < -500) && current < count - 1 { next += 1 }
                else if (dy > 90 || vy > 500) && current > 0 { next -= 1 }
                if next == current {
                    withAnimation(.strongEaseOut(0.2)) { drag = 0 }
                } else {
                    drag = 0
                    onPick(next)
                }
            }
    }
}
