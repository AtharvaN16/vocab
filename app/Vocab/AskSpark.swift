import SwiftUI

@MainActor
final class SparkTrace {
    var scale = AskSpark.rest / AskSpark.full
}

nonisolated struct SparkPose: Equatable {
    var centre = CGPoint.zero
    var size: CGFloat = AskSpark.rest
    var turn = 0.0
    var speed = 0.0
}

nonisolated struct SparkDrift: Equatable {
    enum Phase { case still, turning, home }

    static let round = 1.5
    static let back = 0.35
    static let slow = 46.0
    private static let wait = 0.5
    private static let ramp = 0.7

    private(set) var phase = Phase.still
    private var from = 0.0
    private var speed = 0.0
    private var start = Date.distantPast

    mutating func turn(at now: Date) { move(to: .turning, at: now) }
    mutating func goHome(at now: Date) { move(to: .home, at: now) }

    private mutating func move(to next: Phase, at now: Date) {
        let was = pose(at: now)
        phase = next
        from = was.turn
        speed = was.speed
        start = now
    }

    func pose(at now: Date) -> (turn: Double, speed: Double) {
        let t = max(0, now.timeIntervalSince(start))
        switch phase {
        case .still:
            return (0, 0)
        case .turning:
            let spring = Self.settle(from: from, speed: speed, goal: AskSpark.facing(from) + 360, time: Self.round, at: t)
            let u = min(1, max(0, (t - Self.wait) / Self.ramp))
            let gone = Self.ramp * (u * u * u - u * u * u * u / 2) + max(0, t - Self.wait - Self.ramp)
            return (spring.turn + Self.slow * gone, spring.speed + Self.slow * u * u * (3 - 2 * u))
        case .home:
            return Self.settle(from: from, speed: speed, goal: AskSpark.facing(from), time: Self.back, at: t)
        }
    }

    static func settle(from: Double, speed: Double, goal: Double, time: Double, at t: Double) -> (turn: Double, speed: Double) {
        let omega = 2 * Double.pi / time, gap = from - goal, push = speed + omega * gap, fade = exp(-omega * t)
        return (goal + (gap + push * t) * fade, (push - omega * (gap + push * t)) * fade)
    }
}

struct AskSpark: View {
    let turn: Double
    var grey = 0.0
    @Environment(\.displayScale) private var displayScale

    nonisolated static let rest: CGFloat = 50
    nonisolated static let full: CGFloat = 70
    private static let canvas: CGFloat = 72

    var body: some View {
        Rectangle()
            .fill(.white)
            .frame(width: Self.canvas, height: Self.canvas)
            .colorEffect(Self.shader(turn: turn, grey: grey, pixel: 1 / displayScale))
            .accessibilityHidden(true)
    }

    static func shader(turn: Double, grey: Double, pixel: CGFloat) -> Shader {
        ShaderLibrary.askSpark(.float2(canvas / 2, canvas / 2), .float(full),
                               .float(turn.truncatingRemainder(dividingBy: 360) * .pi / 180), .float(min(1, max(0, grey))),
                               .float(pixel), tone(Theme.aiGlowHex.hi), tone(Theme.aiGlowHex.mid), tone(Theme.aiGlowHex.low),
                               tone(Theme.aiDeepHex))
    }

    private static func tone(_ hex: UInt32) -> Shader.Argument {
        .float3(Double(hex >> 16 & 0xFF) / 255, Double(hex >> 8 & 0xFF) / 255, Double(hex & 0xFF) / 255)
    }

    nonisolated static func facing(_ turn: Double) -> Double { 360 * (turn / 360).rounded() }
}

struct TurningSpark: View {
    let drift: SparkDrift
    let grey: Double
    let shown: Bool

    var body: some View {
        TimelineView(.animation(paused: !shown || drift.phase == .still)) { clock in
            AskSpark(turn: drift.pose(at: clock.date).turn, grey: grey)
        }
    }
}

struct SparkScale: ViewModifier, Animatable {
    var scale: CGFloat
    let trace: SparkTrace

    nonisolated var animatableData: CGFloat {
        get { scale }
        set { scale = newValue }
    }

    func body(content: Content) -> some View {
        trace.scale = scale
        return content.scaleEffect(scale)
    }
}

struct SparkFlight: View, Animatable {
    var progress: Double
    let from: SparkPose
    let to: CGPoint

    nonisolated static let duration = 0.6
    nonisolated static let arrival = 0.46
    nonisolated private static let landed: CGFloat = 14
    nonisolated private static let path = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.5, y: 0),
                                                           endControlPoint: UnitPoint(x: 0.2, y: 1))

    nonisolated var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let pose = Self.pose(at: progress, from: from, to: to)
        AskSpark(turn: pose.turn)
            .scaleEffect(pose.size / AskSpark.full)
            .position(pose.centre)
            .opacity(Self.shown(progress))
    }

    nonisolated static func pose(at progress: Double, from: SparkPose, to: CGPoint) -> SparkPose {
        let f = min(1, max(0, progress)), p = path.value(at: f)
        let move = SparkDrift.settle(from: from.turn, speed: from.speed, goal: 360 * ((from.turn + 180) / 360).rounded(.up),
                                     time: duration, at: f * duration)
        return SparkPose(centre: CGPoint(x: from.centre.x + (to.x - from.centre.x) * p,
                                         y: from.centre.y + (to.y - from.centre.y) * p),
                         size: from.size + (landed - from.size) * smooth(f / 0.82),
                         turn: move.turn, speed: move.speed)
    }

    nonisolated static func shown(_ progress: Double) -> Double {
        1 - UnitCurve.easeOut.value(at: min(1, max(0, (progress - 0.84) / 0.16)))
    }

    nonisolated private static func smooth(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }
}

nonisolated enum AskLine: Equatable {
    case short, near, past

    static let slack: CGFloat = 6

    init(progress: Double, commit: Double, distance: CGFloat) {
        self = progress >= commit ? .past
            : progress >= commit - Double(Self.slack / max(1, distance)) ? .near : .short
    }
}
