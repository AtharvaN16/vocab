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
    var scrub: CGFloat? = nil
    var onSwipeX: (CGFloat) -> Void = { _ in }
    var onSwipeXEnd: (CGFloat, CGFloat) -> Void = { _, _ in }
    var onTap: () -> Void = {}
    @ViewBuilder let card: (Int) -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var axis: Axis?

    private var below: CGFloat { max(1, height + 160) }
    private static var follow: Animation { .interactiveSpring(response: 0.1, dampingFraction: 1) }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(0..<count, id: \.self) { i in layer(i) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded() } action: { height = $0 }
        .contentShape(Rectangle())
        .gesture(swipe, including: current > 0 ? .all : .subviews)
        .simultaneousGesture(swipe, including: current == 0 ? .all : .subviews)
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

    private var position: CGFloat {
        if let scrub { return min(CGFloat(count - 1), max(0, scrub)) }
        if drag < 0 && current < count - 1 { return CGFloat(current) + min(1, -drag / below) }
        if drag > 0 && current > 0 { return CGFloat(current) - min(1, drag / below) }
        return CGFloat(current)
    }

    private func pose(_ i: Int) -> Pose {
        if reduceMotion { return Pose(opacity: i == current ? 1 : 0) }
        let p = position
        if scrub == nil, p == CGFloat(current), i == current { return Pose(offset: drag * 0.2) }
        let d = CGFloat(i) - p
        if d >= 2 { return Pose(offset: below, opacity: 0) }
        if d >= 1 { return Pose(offset: below) }
        if d > 0 { return Pose(offset: d * below) }
        if d > -1 { return .covered(1 + d) }
        return .covered(0)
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
        .blur(radius: scrub == nil ? p.blur : 0)
        .offset(y: p.offset)
        .opacity(p.opacity)
        .transaction(value: current) { t in
            guard t.animation == nil else { return }
            t.animation = reduceMotion ? .strongEaseOut(0.2) : (scrub == nil ? .drawer(0.32) : Self.follow)
        }
        .zIndex(Double(i))
        .allowsHitTesting(k == 0)
        .accessibilityHidden(k != 0)
        .onTapGesture { if k == 0, paged { onTap() } }
    }

    private func settle(from dy: CGFloat, velocity vy: CGFloat, to next: Int) -> Animation {
        if reduceMotion { return .strongEaseOut(0.2) }
        let edge = next == current && !((dy < 0 && current < count - 1) || (dy > 0 && current > 0))
        let remaining: CGFloat = if next > current { -(below + dy) }
            else if next < current { below - dy }
            else if edge { -dy * 0.2 }
            else { -dy }
        let speed = edge ? vy * 0.2 : vy
        let rel = abs(remaining) < 4 ? 0 : min(20, max(-20, speed / remaining))
        return .interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: rel)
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
                    let dy = current == 0 ? min(0, v.translation.height) : v.translation.height
                    withAnimation(Self.follow) { drag = dy }
                }
            }
            .onEnded { v in
                let was = axis
                axis = nil
                if was == .horizontal {
                    if paged { onSwipeXEnd(v.translation.width, v.velocity.width) }
                    return
                }
                let dy = reduceMotion ? v.translation.height : drag, vy = v.velocity.height
                let projected = dy + vy * 0.18
                var next = current
                if projected < -90 && current < count - 1 { next += 1 }
                else if projected > 90 && current > 0 { next -= 1 }
                withAnimation(settle(from: dy, velocity: vy, to: next)) {
                    drag = 0
                    if next != current { onPick(next) }
                }
            }
    }
}
