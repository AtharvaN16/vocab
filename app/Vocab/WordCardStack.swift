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
    @ViewBuilder let card: (Int) -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0
    @State private var height: CGFloat = 0

    static var peek: CGFloat { 28 }
    private static var step: CGFloat { 14 }
    private var exit: CGFloat { max(1, height * 0.7) }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(0..<count, id: \.self) { i in layer(i) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded() } action: { height = $0 }
        .padding(.bottom, Self.peek)
        .contentShape(Rectangle())
        .gesture(swipe)
    }

    private struct Pose {
        var level: CGFloat = 0
        var offset: CGFloat = 0
        var scale: CGFloat = 1
        var opacity: Double = 1
        var blur: CGFloat = 0
        var z: Double = 0
        var content = false

        static func at(_ l: CGFloat, z: Double, content: Bool = false) -> Pose {
            let l = max(0, l)
            return Pose(level: l, offset: CardStack.step * l, scale: 1 - 0.1 * l,
                        opacity: l > 2 ? max(0, 3 - Double(l)) : 1, z: z, content: content)
        }
    }

    private func pose(_ i: Int) -> Pose {
        let k = i - current
        let up = drag < 0 && current < count - 1
        let down = drag > 0 && current > 0
        let tUp = up ? min(1, -drag / exit) : 0
        let tDown = down ? min(1, drag / exit) : 0
        if k < 0 {
            if k == -1 && down {
                return Pose(offset: -exit + min(exit, drag), scale: 0.96 + 0.04 * tDown, opacity: tDown, blur: 8 * (1 - tDown), z: 25, content: true)
            }
            return Pose(offset: -exit, scale: 0.96, opacity: 0, blur: 8, z: Double(20 + k))
        }
        if k == 0 {
            if up { return Pose(offset: drag, scale: 1 - 0.04 * tUp, opacity: 1 - tUp, blur: 8 * tUp, z: 20, content: true) }
            if down { return .at(tDown, z: 20, content: true) }
            var rest = Pose.at(0, z: 20, content: true)
            rest.offset = drag * 0.2
            return rest
        }
        return .at(CGFloat(k) - tUp + tDown, z: Double(20 - k))
    }

    private func layer(_ i: Int) -> some View {
        let k = i - current
        let p = pose(i)
        return ZStack {
            Theme.cardShape.fill(fill(p.level))
            if k >= -1 && k <= 1 {
                card(i)
                    .opacity(p.content ? 1 : 0)
                    .animation(.strongEaseOut(0.18).delay(k == 0 ? 0.09 : 0), value: k == 0)
            }
        }
        .frame(height: height > 0 ? height : nil)
        .scaleEffect(p.scale, anchor: .bottom)
        .offset(y: p.offset)
        .animation(reduceMotion ? nil : .drawer(0.24), value: current)
        .opacity(p.opacity)
        .blur(radius: reduceMotion ? 0 : p.blur)
        .animation(.strongEaseOut(0.22), value: current)
        .zIndex(p.z)
        .allowsHitTesting(k == 0)
        .accessibilityHidden(k != 0)
        .onTapGesture { if k == 0, count > 1 { onPick((current + 1) % count) } }
    }

    private func fill(_ l: CGFloat) -> Color {
        let mix = l <= 1 ? 0.28 * l : 0.28 + 0.3 * min(1, l - 1)
        return Theme.editCard.mix(with: Theme.card, by: Double(mix), in: .device)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in drag = v.translation.height }
            .onEnded { v in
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
