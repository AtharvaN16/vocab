import SwiftUI

enum WordPageStyle: String {
    case row, stack, tabs, pile

    static let key = "wordPageLook"
    static let standard = WordPageStyle.pile.rawValue
    static var now: WordPageStyle { UserDefaults.standard.string(forKey: key).flatMap(WordPageStyle.init) ?? .pile }

    var isSheet: Bool { self == .tabs || self == .pile }
    var pageGrey: CGFloat { isSheet ? Theme.tabPageGrey : Theme.wordPageGrey }
    var cardGrey: CGFloat { isSheet ? Theme.tabCardGrey : Theme.cardGrey }
    var keyGrey: CGFloat { isSheet ? Theme.tileGrey : Theme.controlGrey }
    var keyFilm: CGFloat { Theme.keyFilm(keyGrey, on: pageGrey) }
}

@Observable final class StackMotion {
    var drag: CGFloat = 0
    var offsets: [Int: CGFloat] = [:]
    var rubber: CGFloat = 0
}

struct StackShift {
    let motion: StackMotion
    let index: Int
    let current: Bool

    var value: CGFloat { -(motion.offsets[index] ?? 0) + (current ? motion.rubber : 0) }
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
    var onSwipeX: (CGFloat) -> Void = { _ in }
    var onSwipeXEnd: (CGFloat, CGFloat) -> Void = { _, _ in }
    var onTap: () -> Void = {}
    var opening: PageOpening? = nil
    var onPull: ((CGFloat) -> Void)? = nil
    var onPullEnd: (CGFloat) -> Void = { _ in }
    @ViewBuilder let card: (Int, StackShift) -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var motion = StackMotion()
    @State private var height: CGFloat = 0
    @State private var axis: Axis?
    @State private var limits: [Int: CGFloat] = [:]
    @State private var firstScrolled = false
    @State private var scroll: Scroll?
    @State private var commits = 0
    @State private var coast = CardCoast()
    @State private var coasting = false
    @State private var caught = false
    @State private var pulling = false
    @GestureState private var touching = false

    private struct Scroll {
        var start: CGFloat
        var over: CGFloat = 0
        var direction = 0
        var armed = false
    }

    private var below: CGFloat { max(1, height + 160) }
    private static var shadowOpacity: Double { 0.35 }
    private static var shadowRadius: CGFloat { 20 }
    private static var shadowDrop: CGFloat { 10 }
    private static var follow: Animation { StackPose.follow }
    private static var commit: CGFloat { 90 }
    private static var project: CGFloat { 0.18 }

    private var drag: CGFloat {
        get { motion.drag }
        nonmutating set { motion.drag = newValue }
    }
    private var rubber: CGFloat {
        get { motion.rubber }
        nonmutating set { motion.rubber = newValue }
    }
    private func offset(_ i: Int) -> CGFloat { motion.offsets[i] ?? 0 }
    private func setOffset(_ i: Int, _ x: CGFloat) {
        motion.offsets[i] = x
        if i == 0, (x > 0.5) != firstScrolled { firstScrolled = x > 0.5 }
    }
    private func limit(_ i: Int) -> CGFloat { (limits[i] ?? 0) > 1 ? limits[i] ?? 0 : 0 }
    private var exclusive: Bool { current > 0 || firstScrolled }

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
        .onChange(of: touching) { _, now in
            guard !now else { return }
            Task { @MainActor in
                guard pulling, !touching else { return }
                pulling = false
                axis = nil
                onPullEnd(0)
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityScrollAction { edge in
            switch edge {
            case .top, .leading: step(-1)
            case .bottom, .trailing: step(1)
            }
        }
        .accessibilityActions {
            if current < count - 1 { Button("Next section") { step(1) } }
            if current > 0 { Button("Previous section") { step(-1) } }
        }
    }

    private func step(_ by: Int) {
        let next = current + by
        guard next >= 0, next < count else { return }
        onPick(next)
    }

    private func layer(_ i: Int) -> some View {
        let k = i - current
        return ZStack {
            Theme.cardShape.fill(Theme.card)
                .shadow(color: .black.opacity(Self.shadowOpacity), radius: Self.shadowRadius, y: Self.shadowDrop)
                .modifier(OpeningLanded(opening: opening, on: k == 0))
            if k >= -1 && k <= 1 {
                card(i, StackShift(motion: motion, index: i, current: k == 0))
                    .onPreferenceChange(CardScrollLimit.self) { value in
                        limits[i] = value
                        if offset(i) > value { setOffset(i, max(0, value)) }
                    }
            }
        }
        .frame(height: height > 0 ? height : nil)
        .modifier(StackPose(index: i, current: current, count: count, below: below,
                            reduceMotion: reduceMotion, motion: motion))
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
            setOffset(current, min(max(raw, 0), top))
            rubber = reduceMotion ? 0 : -CGFloat(direction) * stretch(over)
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
                onPick(next)
            }
            return
        }
        if s.over > 0 {
            withAnimation(.spring(response: 0.3, dampingFraction: 1)) { rubber = 0 }
            return
        }
        guard abs(vy) > 40 else { return }
        let i = current
        let top = limit(i)
        coasting = true
        coast.start(from: offset(i), velocity: -vy, top: top, bounce: !reduceMotion) { x in
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                setOffset(i, min(max(x, 0), top))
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
        DragGesture(minimumDistance: 12, coordinateSpace: .global)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { v in
                if axis == nil {
                    axis = abs(v.translation.width) > abs(v.translation.height) ? .horizontal : .vertical
                    let atTop = v.translation.height > 0 && current == 0 && offset(0) < 0.5
                    pulling = axis == .vertical && onPull != nil && (atTop || opening?.leaving == true)
                    if !pulling { opening?.finish() }
                    if axis == .vertical, !pulling, limit(current) > 0 {
                        let r = rubber
                        let start = offset(current) + (r > 0 ? -overFor(r) : (r < 0 ? overFor(r) : 0))
                        scroll = Scroll(start: start)
                    }
                }
                if pulling {
                    onPull?(v.translation.height)
                } else if axis == .horizontal {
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
                if pulling {
                    pulling = false
                    onPullEnd(v.velocity.height)
                    return
                }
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

private struct StackPose: ViewModifier {
    let index: Int
    let current: Int
    let count: Int
    let below: CGFloat
    let reduceMotion: Bool
    let motion: StackMotion

    static var follow: Animation { .interactiveSpring(response: 0.1, dampingFraction: 1) }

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

    private func position(_ drag: CGFloat) -> CGFloat {
        if drag < 0 && current < count - 1 { return CGFloat(current) + min(1, -drag / below) }
        if drag > 0 && current > 0 { return CGFloat(current) - min(1, drag / below) }
        return CGFloat(current)
    }

    private func pose(_ drag: CGFloat) -> Pose {
        if reduceMotion { return Pose(opacity: index == current ? 1 : 0) }
        let p = position(drag)
        if p == CGFloat(current), index == current { return Pose(offset: drag * 0.2) }
        let d = CGFloat(index) - p
        if d >= 2 { return Pose(offset: below, opacity: 0) }
        if d >= 1 { return Pose(offset: below) }
        if d > 0 { return Pose(offset: d * below) }
        if d > -1 { return .covered(1 + d) }
        return .covered(0)
    }

    func body(content: Content) -> some View {
        let p = pose(motion.drag)
        let reduce = reduceMotion
        content
            .modifier(MotifGate(opacity: p.opacity))
            .scaleEffect(p.scale)
            .blur(radius: p.blur)
            .offset(y: p.offset)
            .opacity(p.opacity)
            .transaction(value: current) { t in
                guard t.animation == nil else { return }
                t.animation = reduce ? .strongEaseOut(0.2) : .drawer(0.32)
            }
    }
}

private struct MotifGate: ViewModifier, Animatable {
    var opacity: Double

    var animatableData: Double {
        get { opacity }
        set { opacity = newValue }
    }

    func body(content: Content) -> some View {
        content.environment(\.motifHidden, opacity <= 0)
    }
}
