import SwiftUI
import QuartzCore

enum SwipeDirection: Hashable {
    case left, right, up, down
}

enum CardLift {
    case began(CGPoint, start: CGPoint)
    case moved(CGPoint)
    case ended(CGPoint, velocity: CGSize)
    case cancelled
}

@MainActor
final class OffsetProbe {
    var value: CGSize = .zero
    var movedAt: CFTimeInterval = 0
}

@MainActor @Observable
final class CardDrag {
    private(set) var moving = false
    private(set) var raised = false
    @ObservationIgnored private(set) var movingNow = false
    private var stored: CGSize = .zero

    var offset: CGSize {
        get { stored }
        set {
            guard newValue != stored else { return }
            stored = newValue
            let move = newValue != .zero
            movingNow = move
            if move != moving { moving = move }
            let raise = newValue.height != 0
            if raise != raised { raised = raise }
        }
    }
}

struct ObservedLeaf<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View { content() }
}

struct ObservedModifier<M: ViewModifier>: ViewModifier {
    let make: () -> M

    func body(content: Content) -> some View {
        content.modifier(make())
    }
}

struct ObservedChange<V: Equatable>: ViewModifier {
    let value: () -> V
    let action: (V, V) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: value()) { old, new in action(old, new) }
    }
}

private struct DragPlacement: ViewModifier {
    let drag: CardDrag
    let probe: OffsetProbe
    let tilt: Bool
    let width: CGFloat

    func body(content: Content) -> some View {
        let offset = drag.offset
        content
            .modifier(ProbedOffset(offset: offset, probe: probe))
            .rotationEffect(.degrees(tilt ? Double(offset.width / width) * 10 : 0), anchor: .bottom)
    }
}

struct ProbedOffset: ViewModifier, Animatable {
    var offset: CGSize
    let probe: OffsetProbe

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(offset.width, offset.height) }
        set { offset = CGSize(width: newValue.first, height: newValue.second) }
    }

    func body(content: Content) -> some View {
        probe.value = offset
        return content.offset(offset)
    }
}

struct SwipeCard<Content: View>: View {
    let drag: CardDrag
    var allowed: Set<SwipeDirection>
    var handOff: Set<SwipeDirection> = []
    var tilt = false
    var park: [SwipeDirection: CGFloat] = [:]
    var armHaptic: Set<SwipeDirection> = []
    var quietPark: Set<SwipeDirection> = []
    var parkHeld: () -> Bool = { false }
    var onArmChange: ((Bool) -> Void)? = nil
    var parked = false
    var onUnpark: (() -> Void)? = nil
    var onTap: (() -> Void)? = nil
    var onLongPress: (() -> Void)? = nil
    var onHandOff: ((SwipeDirection, _ velocity: CGFloat) -> Void)? = nil
    var probe: OffsetProbe? = nil
    var suspended: () -> Bool = { false }
    var downArm: CGFloat = 110
    var liftAt: CGFloat? = nil
    var onLift: ((CardLift) -> Void)? = nil
    var onTouch: (() -> Void)? = nil
    var onSwipe: (SwipeDirection) -> Void
    @ViewBuilder var content: () -> Content

    @State private var axis: Axis?
    @State private var parkedBase: CGSize?
    @State private var grabBase: CGSize?
    @State private var ownProbe = OffsetProbe()
    @State private var commits = 0
    @State private var pressed = false
    @State private var holdTask: Task<Void, Never>?
    @State private var held = false
    @State private var holds = 0
    @State private var holding = false
    @State private var armed = false
    @State private var turnArmed = false
    @State private var caught = false
    @State private var slop: CGFloat = 0
    @State private var arms = 0
    @State private var dragging = false
    @State private var sidelined = false
    @State private var lifted = false
    @State private var charging = false
    @State private var dwellPoint: CGPoint = .zero
    @State private var dwellStart: CGPoint = .zero
    @State private var dwellTask: Task<Void, Never>?
    @GestureState private var touching = false
    private let holdDuration = 0.45
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            content()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .scaleEffect(pressed ? 0.98 : 1)
                .animation(.spring(duration: 0.2, bounce: 0), value: pressed)
                .scaleEffect(holding ? 0.98 : 1)
                .scaleEffect(charging ? CardSlide.chargedScale : 1)
                .modifier(DragPlacement(drag: drag, probe: probe ?? ownProbe, tilt: tilt, width: geo.size.width))
                .gesture(drag(in: geo.size))
                .sensoryFeedback(.impact(weight: .light), trigger: commits)
                .sensoryFeedback(.impact(weight: .medium), trigger: holds)
                .sensoryFeedback(.impact(weight: .medium), trigger: arms)
                .accessibilityAddTraits(onTap == nil ? [] : .isButton)
                .accessibilityAction { onTap?() }
                .onChange(of: suspended()) { _, now in
                    guard now else { return }
                    if dragging { sidelined = true }
                    resetTracking()
                }
                .onChange(of: touching) { _, now in
                    guard !now, dragging || sidelined else { return }
                    dragging = false
                    sidelined = false
                    loseTouch()
                }
        }
    }

    private func loseTouch() {
        let wasLifted = lifted
        let rest = parked ? parkedBase ?? drag.offset : .zero
        resetTracking()
        if wasLifted {
            place(.zero)
        } else if drag.offset != rest {
            withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0)) { drag.offset = rest }
        }
    }

    private func resetTracking() {
        if lifted {
            lifted = false
            onLift?(.cancelled)
        }
        cancelHold()
        cancelDwell()
        pressed = false
        held = false
        axis = nil
        grabBase = nil
        parkedBase = nil
        turnArmed = false
        caught = false
        setArmed(false)
    }

    private var shown: CGSize { (probe ?? ownProbe).value }

    private func place(_ offset: CGSize) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) { drag.offset = offset }
    }

    private func catchReturning() {
        guard !parked, abs(shown.width) > SwipeTurn.catchable else { return }
        caught = true
        place(CGSize(width: shown.width, height: 0))
    }

    private func turns(_ dir: SwipeDirection) -> Bool {
        allowed.contains(dir) && handOff.contains(dir)
    }

    private func turnDrag(_ x: CGFloat, width: CGFloat) {
        let base = grabBase?.width ?? 0
        let pull = base + x - slop
        let free = turns(direction(.horizontal, pull))
        let on = free && SwipeTurn.past(base + x, width: width, armed: turnArmed)
        if on != turnArmed {
            turnArmed = on
            if on { commits += 1 }
        }
        place(CGSize(width: free ? pull : rubberBand(pull, limit: width * 0.6), height: 0))
    }

    private func endTurn(_ x: CGFloat, velocity: CGFloat, width: CGFloat) {
        let reach = (grabBase?.width ?? 0) + x
        let dir = direction(.horizontal, reach)
        let felt = turnArmed
        turnArmed = false
        grabBase = nil
        guard turns(dir), let onHandOff,
              SwipeTurn.commits(reach, velocity: velocity, width: width, armed: felt) else {
            springHome(velocity: velocity)
            return
        }
        if !felt { commits += 1 }
        onHandOff(dir, velocity)
    }

    private func springHome(velocity: CGFloat) {
        withAnimation(.interpolatingSpring(duration: 0.3, bounce: reduceMotion ? 0 : 0.2,
                                           initialVelocity: relative(velocity, from: drag.offset.width, to: 0))) {
            drag.offset = .zero
        }
    }

    private func direction(_ axis: Axis, _ value: CGFloat) -> SwipeDirection {
        axis == .horizontal ? (value < 0 ? .left : .right) : (value < 0 ? .up : .down)
    }

    private func drag(in size: CGSize) -> some Gesture {
        DragGesture(minimumDistance: onTap == nil ? 8 : 0, coordinateSpace: onLift == nil ? .local : .global)
            .updating($touching) { _, state, _ in state = true }
            .onChanged { value in
                let began = !dragging
                if began {
                    dragging = true
                    onTouch?()
                }
                if suspended() || sidelined {
                    if !sidelined { sidelined = true; resetTracking() }
                    return
                }
                (probe ?? ownProbe).movedAt = CACurrentMediaTime()
                let t = value.translation
                if held { return }
                if began { catchReturning() }
                if parked {
                    if parkedBase == nil {
                        guard hypot(t.width, t.height) >= 8 else { return }
                        parkedBase = shown
                    }
                    guard let base = parkedBase else { return }
                    let dy = t.height
                    let y = dy < 0 ? base.height + rubberBand(dy, limit: size.height * 0.3) : min(0, base.height + dy)
                    place(CGSize(width: 0, height: y))
                    return
                }
                if axis == nil && hypot(t.width, t.height) < 8 {
                    if caught { return }
                    if onTap != nil { pressed = true }
                    if let onLongPress, holdTask == nil {
                        withAnimation(.linear(duration: holdDuration)) { holding = true }
                        holdTask = Task {
                            try? await Task.sleep(for: .seconds(holdDuration))
                            guard !Task.isCancelled else { return }
                            held = true
                            pressed = false
                            withAnimation(.spring(duration: 0.3, bounce: 0)) { holding = false }
                            holds += 1
                            onLongPress()
                        }
                    }
                    return
                }
                cancelHold()
                if pressed { pressed = false }
                if axis == nil {
                    let from = shown
                    let sideways = abs(from.width) > SwipeTurn.sideways
                    axis = !sideways && abs(t.height) > abs(t.width) * 1.5 ? .vertical : .horizontal
                    slop = max(-SwipeTurn.slop, min(SwipeTurn.slop, t.width))
                    let free = turns(direction(.horizontal, from.width))
                    grabBase = CGSize(width: free ? from.width : unbanded(from.width, limit: size.width * 0.6),
                                      height: from.height)
                }
                if axis == .horizontal {
                    turnDrag(t.width, width: size.width)
                    return
                }
                let raw = t.height
                let limit = size.height
                let dir = direction(.vertical, raw)
                let tracked: CGFloat
                if allowed.contains(dir), let stop = park[dir] {
                    tracked = resisted(raw, stop: stop)
                } else if liftAt != nil, dir == .down {
                    tracked = CardSlide.pull(raw, limit: limit * 0.6)
                } else {
                    tracked = rubberBand(raw, limit: limit * 0.6)
                }
                if lifted {
                    onLift?(.moved(value.location))
                    return
                }
                if armHaptic.contains(dir), allowed.contains(dir) {
                    let threshold = dir == .down ? downArm : 110
                    setArmed(abs(t.height) > abs(t.width) && abs(raw) > (armed ? threshold - 15 : threshold))
                } else {
                    setArmed(false)
                }
                if let liftAt, onLift != nil, dir == .down, !parked, !lifted, armed, raw > liftAt {
                    dwell(at: value.location, start: value.startLocation,
                          speed: hypot(value.velocity.width, value.velocity.height))
                } else if dwellTask != nil || charging {
                    cancelDwell()
                }
                place(CGSize(width: 0, height: (grabBase?.height ?? 0) + tracked))
            }
            .onEnded { value in
                dragging = false
                cancelDwell()
                if sidelined {
                    sidelined = false
                    resetTracking()
                    return
                }
                pressed = false
                cancelHold()
                let wasArmed = armed
                let wasCaught = caught
                caught = false
                defer { setArmed(false) }
                if held { held = false; axis = nil; return }
                if lifted {
                    lifted = false
                    axis = nil
                    grabBase = nil
                    onLift?(.ended(value.location, velocity: value.velocity))
                    place(.zero)
                    return
                }
                if parked {
                    guard let base = parkedBase else {
                        let t = value.translation
                        if hypot(t.width, t.height) < 8 { onTap?() }
                        return
                    }
                    parkedBase = nil
                    let dy = value.translation.height
                    let vy = value.velocity.height
                    let home = dy > min(110, abs(base.height) * 0.5) || (vy > 700 && dy > 0)
                    let target: CGFloat = home ? 0 : base.height
                    if home { commits += 1; onUnpark?() }
                    withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0,
                                                       initialVelocity: relative(vy, from: drag.offset.height, to: target))) {
                        drag.offset = CGSize(width: 0, height: target)
                    }
                    return
                }
                guard let axis else {
                    let t = value.translation
                    if wasCaught { springHome(velocity: 0) } else if hypot(t.width, t.height) < 8 { onTap?() }
                    return
                }
                self.axis = nil
                if axis == .horizontal {
                    endTurn(value.translation.width, velocity: value.velocity.width, width: size.width)
                    return
                }
                grabBase = nil
                let raw = value.translation.height
                let rested = CACurrentMediaTime() - (probe ?? ownProbe).movedAt >= SwipePull.stopped
                let velocity = rested ? 0 : value.velocity.height
                let current = drag.offset.height
                let dir = direction(.vertical, raw)
                let parks = allowed.contains(dir) && park[dir] != nil
                let threshold = parks ? parkThreshold : dir == .down ? downArm : 110
                var cardVelocity = velocity
                if allowed.contains(dir), let stop = park[dir] {
                    cardVelocity *= resistedSlope(raw, stop: stop)
                } else if liftAt != nil, dir == .down {
                    cardVelocity *= CardSlide.pullSlope(raw, limit: size.height * 0.6)
                }
                let straight = abs(value.translation.height) > abs(value.translation.width)
                let kept = parks && parkHeld()
                let committed = allowed.contains(dir) && straight
                    && SwipePull.commits(raw, velocity: velocity, threshold: threshold,
                                         flick: parks ? parkFlick : SwipePull.flick, armed: wasArmed || kept)

                if committed, let stop = park[dir] {
                    let target = raw < 0 ? -stop : stop
                    if !(quietPark.contains(dir) && (kept || abs(raw) > threshold)) { commits += 1 }
                    onSwipe(dir)
                    withAnimation(.interpolatingSpring(duration: 0.45, bounce: 0,
                                                       initialVelocity: relative(cardVelocity, from: current, to: target))) {
                        drag.offset = CGSize(width: 0, height: target)
                    }
                } else {
                    if committed {
                        if !wasArmed { commits += 1 }
                        onSwipe(dir)
                    }
                    withAnimation(.interpolatingSpring(duration: committed ? 0.45 : 0.4,
                                                       bounce: committed || reduceMotion ? 0 : 0.2,
                                                       initialVelocity: relative(cardVelocity, from: current, to: 0))) {
                        drag.offset = .zero
                    }
                }
            }
    }

    private func setArmed(_ on: Bool) {
        guard on != armed else { return }
        armed = on
        if on { arms += 1 }
        onArmChange?(on)
    }

    private func dwell(at point: CGPoint, start: CGPoint, speed: CGFloat) {
        dwellPoint = point
        dwellStart = start
        let fast = speed >= CardSlide.dwellSpeed
        guard fast || dwellTask == nil else { return }
        dwellTask?.cancel()
        withAnimation(.linear(duration: CardSlide.dwell)) { charging = true }
        dwellTask = Task {
            try? await Task.sleep(for: .seconds(CardSlide.dwell))
            guard !Task.isCancelled, !lifted, armed, let onLift else { return }
            dwellTask = nil
            lifted = true
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { charging = false }
            onLift(.began(dwellPoint, start: dwellStart))
        }
    }

    private func cancelDwell() {
        dwellTask?.cancel()
        dwellTask = nil
        if charging { withAnimation(.spring(duration: 0.2, bounce: 0)) { charging = false } }
    }

    private func cancelHold() {
        holdTask?.cancel()
        holdTask = nil
        if holding { withAnimation(.spring(duration: 0.2, bounce: 0)) { holding = false } }
    }

    private func relative(_ velocity: CGFloat, from current: CGFloat, to target: CGFloat) -> Double {
        let remaining = target - current
        guard abs(remaining) > 1 else { return 0 }
        return Double(velocity / remaining)
    }

    private let parkFriction = SwipePark.friction
    private let parkThreshold = SwipePark.threshold
    private let parkFlick = SwipePark.flick

    private func resisted(_ x: CGFloat, stop: CGFloat) -> CGFloat {
        let sign: CGFloat = x < 0 ? -1 : 1
        return sign * stop * (1 - 1 / (abs(x) * parkFriction / stop + 1))
    }

    private func resistedSlope(_ x: CGFloat, stop: CGFloat) -> CGFloat {
        let d = abs(x) * parkFriction / stop + 1
        return parkFriction / (d * d)
    }

    private func rubberBand(_ x: CGFloat, limit: CGFloat) -> CGFloat {
        let sign: CGFloat = x < 0 ? -1 : 1
        return sign * (1 - 1 / (abs(x) * 0.55 / limit + 1)) * limit
    }

    private func unbanded(_ x: CGFloat, limit: CGFloat) -> CGFloat {
        let sign: CGFloat = x < 0 ? -1 : 1
        let near = min(abs(x) / limit, 0.95)
        return sign * (1 / (1 - near) - 1) * limit / 0.55
    }
}

struct Veil: ViewModifier, Animatable {
    var amount: CGFloat

    static let receded: CGFloat = 0.4

    var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    func body(content: Content) -> some View {
        content.overlay {
            Theme.cardShape.fill(Theme.page.opacity(amount)).allowsHitTesting(false)
        }
    }
}

nonisolated enum SwipePull {
    static let flick: CGFloat = 700
    static let stopped: CFTimeInterval = 0.1

    static func commits(_ raw: CGFloat, velocity: CGFloat, threshold: CGFloat, flick: CGFloat, armed: Bool) -> Bool {
        let along = raw < 0 ? -velocity : velocity
        guard along >= -Self.flick else { return false }
        return abs(raw) > threshold || along > flick || armed
    }
}

enum SwipePark {
    static let friction: CGFloat = 0.5
    static let threshold: CGFloat = 170
    static let flick: CGFloat = 1200

    static func commitProgress(stop: CGFloat) -> Double {
        guard stop > 0 else { return 1 }
        return Double(1 - 1 / (threshold * friction / stop + 1))
    }
}
