import SwiftUI

struct FingerPose: Equatable {
    var point: CGPoint
    var opacity: Double
    var scale: CGFloat
    var down: Double
}

enum LessonFingerScript {
    static let size: CGFloat = 44
    static let lead = 0.8
    static let length = 3.4

    private static let appear = 0.0...0.25
    private static let press = 0.25...0.4
    private static let travel = 0.4...1.05
    private static let release = 1.05...1.3
    private static let tapRelease = 0.5...0.75

    static func paths(_ gesture: DeckGesture, card: CGRect, listKey: CGRect) -> [(from: CGPoint, to: CGPoint)] {
        let c = CGPoint(x: card.midX, y: card.midY)
        let dx = card.width * 0.22
        let dy = card.height * 0.16
        switch gesture {
        case .next:
            return [(CGPoint(x: c.x + dx, y: c.y), CGPoint(x: c.x - dx, y: c.y))]
        case .ask:
            return [(CGPoint(x: c.x, y: c.y + dy), CGPoint(x: c.x, y: c.y - dy))]
        case .collect:
            return [(CGPoint(x: c.x, y: c.y - dy), CGPoint(x: c.x, y: c.y + dy))]
        case .hold:
            return [(c, c)]
        case .count:
            let p = CGPoint(x: listKey.midX, y: listKey.midY)
            return [(p, p)]
        case .collections:
            let far = card.width * 0.24
            let near = card.width * 0.07
            return [(CGPoint(x: c.x + far, y: c.y - far), CGPoint(x: c.x + near, y: c.y - near)),
                    (CGPoint(x: c.x - far, y: c.y + far), CGPoint(x: c.x - near, y: c.y + near))]
        }
    }

    static func poses(_ gesture: DeckGesture, at t: Double, card: CGRect, listKey: CGRect, reduce: Bool) -> [FingerPose] {
        let paths = paths(gesture, card: card, listKey: listKey)
        let release = gesture == .count ? tapRelease : release
        if reduce { return paths.flatMap { still($0.from, $0.to, at: t, release: release) } }
        let shown = UnitCurve.strongEaseOut.value(at: phase(t, appear))
        let pressed = UnitCurve.strongEaseOut.value(at: phase(t, press))
        let moved = UnitCurve.strongEaseInOut.value(at: phase(t, travel))
        let gone = UnitCurve.strongEaseOut.value(at: phase(t, release))
        let scale = 1.15 - 0.15 * shown - 0.1 * pressed + 0.2 * gone
        return paths.map { path in
            FingerPose(point: mix(path.from, path.to, moved),
                       opacity: shown * (1 - gone),
                       scale: scale,
                       down: pressed * (1 - gone))
        }
    }

    private static func still(_ from: CGPoint, _ to: CGPoint, at t: Double, release: ClosedRange<Double>) -> [FingerPose] {
        let shown = phase(t, appear)
        let swap = phase(t, travel)
        let gone = phase(t, release)
        guard from != to else {
            return [FingerPose(point: from, opacity: shown * (1 - gone), scale: 1, down: 1)]
        }
        return [FingerPose(point: from, opacity: shown * (1 - swap), scale: 1, down: 1),
                FingerPose(point: to, opacity: swap * (1 - gone), scale: 1, down: 1)]
    }

    private static func phase(_ t: Double, _ range: ClosedRange<Double>) -> Double {
        min(1, max(0, (t - range.lowerBound) / (range.upperBound - range.lowerBound)))
    }

    private static func mix(_ a: CGPoint, _ b: CGPoint, _ p: Double) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * p, y: a.y + (b.y - a.y) * p)
    }
}

struct FingerDot: View {
    var down: Double

    var body: some View {
        Circle()
            .fill(.white.opacity(0.16 + 0.16 * down))
            .frame(width: LessonFingerScript.size, height: LessonFingerScript.size)
    }
}

struct LessonFingers: View {
    let gesture: DeckGesture
    let card: CGRect
    let listKey: CGRect
    let playing: Bool

    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(paused: !playing)) { context in
            let t = context.date.timeIntervalSince(start) - LessonFingerScript.lead
            let poses = t < 0 ? [] : LessonFingerScript.poses(
                gesture, at: t.truncatingRemainder(dividingBy: LessonFingerScript.length),
                card: card, listKey: listKey, reduce: reduceMotion)
            ZStack(alignment: .topLeading) {
                ForEach(poses.indices, id: \.self) { i in
                    FingerDot(down: poses[i].down)
                        .scaleEffect(poses[i].scale)
                        .opacity(poses[i].opacity)
                        .position(poses[i].point)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .opacity(playing ? 1 : 0)
        .animation(.strongEaseOut(0.15), value: playing)
        .onChange(of: playing) { _, on in if on { start = .now } }
        .onChange(of: gesture) { start = .now }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct TapInvite: ViewModifier {
    let playing: Bool

    @State private var start = Date.now
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let press = 0.0...0.2
    private static let release = 0.2...0.5
    private static let ripple = 0.2...1.2
    private static let depth = 0.1
    private static let reach = 0.8
    private static let strength = 0.36

    func body(content: Content) -> some View {
        TimelineView(.animation(paused: !playing)) { context in
            let t = playing ? time(context.date) : -1
            let down = Self.eased(t, Self.press) - Self.eased(t, Self.release)
            let spread = Self.eased(t, Self.ripple)
            content
                .scaleEffect(reduceMotion ? 1 : 1 - Self.depth * down)
                .background {
                    Circle()
                        .fill(.white)
                        .frame(width: Theme.headerKey, height: Theme.headerKey)
                        .scaleEffect(1 + Self.reach * (reduceMotion ? 1 : spread))
                        .opacity(reduceMotion ? Self.strength * Self.swell(t) : t < Self.ripple.lowerBound ? 0 : Self.strength * (1 - spread))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
        }
        .animation(.strongEaseOut(0.15), value: playing)
        .onChange(of: playing) { _, on in if on { start = .now } }
    }

    private func time(_ now: Date) -> Double {
        let t = now.timeIntervalSince(start) - LessonFingerScript.lead
        return t < 0 ? -1 : t.truncatingRemainder(dividingBy: LessonFingerScript.length)
    }

    private static func eased(_ t: Double, _ range: ClosedRange<Double>) -> Double {
        UnitCurve.strongEaseOut.value(at: min(1, max(0, (t - range.lowerBound) / (range.upperBound - range.lowerBound))))
    }

    private static func swell(_ t: Double) -> Double {
        t < 0 ? 0 : max(0, sin(min(t / 1.6, 1) * .pi))
    }
}
