import SwiftUI

enum WordPageStyle: String {
    case row
    case stackEdge

    static let key = "wordPageStyle"
    static let standard = WordPageStyle.stackEdge.rawValue
}

@Observable final class StackPeek {
    var value: CGFloat = 0
}

@MainActor
final class CardCoast: NSObject {
    private var link: CADisplayLink?
    private var x: CGFloat = 0
    private var v: CGFloat = 0
    private var top: CGFloat = 0
    private var bounce = true
    private var last: CFTimeInterval = 0
    private var apply: (CGFloat) -> Void = { _ in }
    private static let rate: CGFloat = 0.998
    private static let omega: CGFloat = 2 * .pi / 0.4
    var running: Bool { link != nil }

    func start(from x: CGFloat, velocity: CGFloat, top: CGFloat, bounce: Bool, apply: @escaping (CGFloat) -> Void) {
        stop()
        self.x = x
        self.v = velocity
        self.top = top
        self.bounce = bounce
        self.apply = apply
        last = CACurrentMediaTime()
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        let now = link.timestamp
        let dt = CGFloat(min(0.05, max(0, now - last)))
        last = now
        let h = dt / 4
        for _ in 0..<4 {
            let edge = x < 0 ? 0 : (x > top ? top : x)
            if edge == x {
                v *= pow(Self.rate, h * 1000)
            } else if !bounce {
                x = edge
                v = 0
                break
            } else {
                v += (-Self.omega * Self.omega * (x - edge) - 2 * Self.omega * v) * h
            }
            x += v * h
        }
        let edge = min(max(x, 0), top)
        let done = edge == x ? abs(v) < 6 : abs(x - edge) < 0.5 && abs(v) < 6
        if done {
            x = edge
            stop()
        }
        apply(x)
    }
}

struct CardScrollLimit: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = max(value, nextValue()) }
}

struct CardStack<Card: View>: View {
    let count: Int
    let current: Int
    var onPick: (Int) -> Void
    var paged = false
    var scrub: CGFloat? = nil
    var peek: StackPeek? = nil
    var onSwipeX: (CGFloat) -> Void = { _ in }
    var onSwipeXEnd: (CGFloat, CGFloat) -> Void = { _, _ in }
    var onTap: () -> Void = {}
    @ViewBuilder let card: (Int, CGFloat) -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var drag: CGFloat = 0
    @State private var height: CGFloat = 0
    @State private var axis: Axis?
    @State private var offsets: [Int: CGFloat] = [:]
    @State private var limits: [Int: CGFloat] = [:]
    @State private var rubber: CGFloat = 0
    @State private var scroll: Scroll?
    @State private var commits = 0
    @State private var coast = CardCoast()
    @State private var coasting = false
    @State private var caught = false

    private struct Scroll {
        var start: CGFloat
        var over: CGFloat = 0
        var direction = 0
        var armed = false
    }

    private var below: CGFloat { max(1, height + 160) }
    private static var follow: Animation { .interactiveSpring(response: 0.1, dampingFraction: 1) }
    private static var commit: CGFloat { 90 }
    private static var project: CGFloat { 0.18 }

    private func offset(_ i: Int) -> CGFloat { offsets[i] ?? 0 }
    private func limit(_ i: Int) -> CGFloat { (limits[i] ?? 0) > 1 ? limits[i] ?? 0 : 0 }
    private var exclusive: Bool { current > 0 || offset(0) > 0.5 }

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(0..<count, id: \.self) { i in layer(i) }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onGeometryChange(for: CGFloat.self) { $0.size.height.rounded() } action: { height = $0 }
        .contentShape(Rectangle())
        .gesture(swipe, including: exclusive ? .all : .subviews)
        .simultaneousGesture(swipe, including: exclusive ? .subviews : .all)
        .simultaneousGesture(catcher, including: coasting || caught ? .all : .none)
        .sensoryFeedback(.impact(weight: .light), trigger: commits)
        .onChange(of: current) { halt() }
        .onChange(of: scrub != nil) { if scrub != nil { halt() } }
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
            if k >= -1 && k <= 1 {
                card(i, -offset(i) + (k == 0 ? rubber : 0))
                    .onPreferenceChange(CardScrollLimit.self) { value in
                        limits[i] = value
                        if offset(i) > value { offsets[i] = max(0, value) }
                    }
            }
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
        .onTapGesture {
            if caught {
                caught = false
                return
            }
            if k == 0, paged { onTap() }
        }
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

    private func stretch(_ over: CGFloat) -> CGFloat {
        let h = max(1, height)
        return (1 - 1 / (over * 0.55 / h + 1)) * h
    }

    private func pull(_ s: inout Scroll, dy: CGFloat) {
        let top = limit(current)
        let raw = s.start - dy
        var over: CGFloat = 0
        var direction = 0
        if raw < 0, current > 0 || s.start > 0.5 {
            over = -raw
            direction = -1
        } else if raw > top {
            over = raw - top
            direction = 1
        }
        let target = current + direction
        let reaches = direction != 0 && target >= 0 && target < count
        let progress = reaches ? min(1, over / Self.commit) : 0
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            offsets[current] = min(max(raw, 0), top)
            rubber = reduceMotion ? 0 : -CGFloat(direction) * stretch(over)
            peek?.value = CGFloat(direction) * progress
        }
        let armed = progress >= 1
        if armed != s.armed {
            s.armed = armed
            if armed { commits += 1 }
        }
        s.over = over
        s.direction = direction
    }

    private func finish(_ s: Scroll, velocity vy: CGFloat) {
        let next = current + s.direction
        let reaches = s.direction != 0 && next >= 0 && next < count
        let flung = reaches && s.over > 0 && s.over - vy * CGFloat(s.direction) * Self.project >= Self.commit
        if s.armed || flung {
            if !s.armed { commits += 1 }
            withAnimation(settle(from: 0, velocity: vy, to: next)) {
                rubber = 0
                peek?.value = 0
                onPick(next)
            }
            return
        }
        if s.over > 0 {
            withAnimation(.spring(response: 0.3, dampingFraction: 1)) {
                rubber = 0
                peek?.value = 0
            }
            return
        }
        peek?.value = 0
        guard abs(vy) > 40 else { return }
        let i = current
        let top = limit(i)
        coasting = true
        coast.start(from: offset(i), velocity: -vy, top: top, bounce: !reduceMotion) { x in
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                offsets[i] = min(max(x, 0), top)
                if i == current { rubber = min(max(x, 0), top) - x }
            }
            if !coast.running { coasting = false }
        }
    }

    private func halt() {
        guard coast.running else { return }
        coast.stop()
        coasting = false
        if rubber != 0 {
            withAnimation(.spring(response: 0.3, dampingFraction: 1)) { rubber = 0 }
        }
    }

    private func overFor(_ shown: CGFloat) -> CGFloat {
        let h = max(1, height)
        let r = min(abs(shown), h * 0.95)
        return h * (1 / (1 - r / h) - 1) / 0.55
    }

    private var catcher: some Gesture {
        DragGesture(minimumDistance: 0)
            .onChanged { _ in
                guard coast.running else { return }
                coast.stop()
                coasting = false
                caught = true
            }
            .onEnded { _ in
                Task { @MainActor in caught = false }
                guard scroll == nil, !coast.running, rubber != 0 else { return }
                withAnimation(.spring(response: 0.3, dampingFraction: 1)) { rubber = 0 }
            }
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { v in
                if axis == nil {
                    axis = abs(v.translation.width) > abs(v.translation.height) ? .horizontal : .vertical
                    if axis == .vertical, limit(current) > 0 {
                        let r = rubber
                        let start = offset(current) + (r > 0 ? -overFor(r) : (r < 0 ? overFor(r) : 0))
                        scroll = Scroll(start: start)
                    }
                }
                if axis == .horizontal {
                    if paged { onSwipeX(v.translation.width) }
                } else if var s = scroll {
                    pull(&s, dy: v.translation.height)
                    scroll = s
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
                if let s = scroll {
                    scroll = nil
                    finish(s, velocity: v.velocity.height)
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
