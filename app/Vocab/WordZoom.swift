import QuartzCore
import SwiftUI

struct ZoomPinch {
    static let range: CGFloat = 0.5
    private static let armAt: CGFloat = 0.3
    private static let disarmAt: CGFloat = 0.27
    private static let flick: CGFloat = 1.6
    private static let flickBack: CGFloat = 1
    private static let staleRelease: CFTimeInterval = 0.05
    private static let fastest: CGFloat = 12

    let start: CGFloat
    let fromFar: Bool
    private var armed = false
    private var samples: [(t: CFTimeInterval, p: CGFloat)]

    init(at start: CGFloat, now: CFTimeInterval = CACurrentMediaTime()) {
        self.start = start
        fromFar = start > 0.5
        samples = [(now, start)]
    }

    mutating func move(_ magnification: CGFloat, now: CFTimeInterval = CACurrentMediaTime()) -> (value: CGFloat, arms: Bool) {
        let value = Self.rubber(start + log(max(magnification, 0.01)) / log(Self.range))
        samples.append((now, value))
        while samples.count > 2, let first = samples.first, now - first.t > 0.1 { samples.removeFirst() }
        let line = armed ? Self.disarmAt : Self.armAt
        let over = fromFar ? value < 1 - line : value > line
        let arms = over && !armed
        armed = over
        return (value, arms)
    }

    func end(now: CFTimeInterval = CACurrentMediaTime()) -> (target: CGFloat, velocity: CGFloat) {
        var velocity: CGFloat = 0
        if let a = samples.first, let b = samples.last, b.t - a.t > 0.008, now - b.t < Self.staleRelease {
            velocity = (b.p - a.p) / CGFloat(b.t - a.t)
        }
        let goes = fromFar
            ? (armed || velocity < -Self.flick) && velocity < Self.flickBack
            : (armed || velocity > Self.flick) && velocity > -Self.flickBack
        return (goes == fromFar ? 0 : 1, max(-Self.fastest, min(Self.fastest, velocity)))
    }

    static func calm(_ velocity: CGFloat, over remaining: CGFloat) -> CGFloat {
        guard remaining * velocity > 0 else { return velocity }
        let limit = CGFloat(2 * Double.pi / StackZoom.spring * 0.9) * abs(remaining)
        return max(-limit, min(limit, velocity))
    }

    private static func rubber(_ x: CGFloat) -> CGFloat {
        if x > 1 { let o = x - 1; return 1 + 0.5 * o / (1 + 4 * o) }
        if x < 0 { let o = -x; return -0.5 * o / (1 + 4 * o) }
        return x
    }
}

@MainActor
enum StillWrite {
    private static var open = false

    static func all(_ writes: () -> Void) {
        guard !open else { return writes() }
        open = true
        defer { open = false }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still, writes)
    }
}

@MainActor @Observable
final class WordZoom {
    static let turn = 0.26
    static let chromeOut: ClosedRange<CGFloat> = 0...0.35
    static let fogIn: ClosedRange<CGFloat> = 0...0.75
    static let fogOut: ClosedRange<CGFloat> = 0...0.5
    static let rowsIn: ClosedRange<CGFloat> = 0.45...0.95

    private(set) var progress: CGFloat = 0
    private(set) var driving = false
    private(set) var cards = false
    private(set) var pinching = false
    private(set) var arms = 0
    private(set) var nudge: CGSize = .zero
    var mounted = false

    @ObservationIgnored private var pinch: ZoomPinch?
    @ObservationIgnored private var spring = StackSpring(at: 0)
    @ObservationIgnored private var going = false
    @ObservationIgnored private var landed: () -> Void = {}
    @ObservationIgnored private var slip = StackSpring(at: 0)
    @ObservationIgnored private var slipFrom: CGSize = .zero
    @ObservationIgnored private var last: CFTimeInterval = 0
    @ObservationIgnored private lazy var ticker = StackTicker { [weak self] in self?.tick() }

    var clamped: CGFloat { min(1, max(0, progress)) }
    var leaving: Bool { going && spring.goal == 0 }
    var pinchedFromDeck: Bool { pinch.map { !$0.fromFar } ?? false }
    var holdsCard: Bool { driving && cards && mounted }

    func shown(_ range: ClosedRange<CGFloat>, otherwise visible: Bool) -> CGFloat {
        driving ? StackZoom.window(range, clamped) : visible ? 1 : 0
    }

    func enter(at start: CGFloat, nudge from: CGSize = .zero) {
        going = false
        cards = true
        driving = true
        set(start)
        slipFrom = from
        slip = StackSpring(at: from == .zero ? 0 : 1)
        slip.aim(at: 0, duration: StackZoom.nudgeSpring)
        nudge = from
        run()
    }

    func take() {
        guard !driving else { return }
        driving = true
        set(1)
    }

    func show(cards: Bool) {
        take()
        self.cards = cards
    }

    func release() {
        guard driving, !cards else { return }
        going = false
        driving = false
    }

    func begin() {
        going = false
        pinch = ZoomPinch(at: progress)
        pinching = true
    }

    func change(_ magnification: CGFloat) {
        guard let next = pinch?.move(magnification) else { return }
        if next.arms { arms += 1 }
        set(next.value)
    }

    func end() -> (target: CGFloat, velocity: CGFloat)? {
        let release = pinch?.end()
        pinch = nil
        pinching = false
        return release
    }

    func settle(to goal: CGFloat, velocity: CGFloat? = nil, then: @escaping () -> Void = {}) {
        landed = then
        if !going { spring = StackSpring(at: progress) }
        if let velocity { spring.velocity = ZoomPinch.calm(velocity, over: goal - progress) }
        spring.aim(at: goal, duration: StackZoom.spring)
        going = true
        run()
    }

    func finish() {
        guard going else { return }
        land()
    }

    func leave() {
        going = false
        pinch = nil
        pinching = false
        driving = false
        cards = false
        mounted = false
        nudge = .zero
        set(0)
        ticker.stop()
    }

    func advance(_ dt: Double) {
        if nudge != .zero {
            slip.step(dt)
            nudge = slip.resting ? .zero : CGSize(width: slipFrom.width * slip.x, height: slipFrom.height * slip.x)
        }
        guard going else { return }
        spring.step(dt)
        if spring.resting { land() } else { set(spring.x) }
    }

    private func land() {
        going = false
        set(spring.goal)
        let done = landed
        landed = {}
        done()
    }

    private func run() {
        last = CACurrentMediaTime()
        ticker.start()
    }

    private func tick() {
        let now = CACurrentMediaTime()
        advance(min(0.05, now - last))
        last = now
        if !going, nudge == .zero { ticker.stop() }
    }

    private func set(_ value: CGFloat) {
        guard value != progress else { return }
        StillWrite.all { progress = value }
    }
}
