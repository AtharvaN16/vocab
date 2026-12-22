import SwiftUI
import SwiftData

enum CardSlide {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "cardSlide") as? Bool ?? true }
    static let armAt: CGFloat = 80
    static let liftAt: CGFloat = 140
    static let liftedScale: CGFloat = 0.34
    static let hoverScale: CGFloat = 0.28
    static let ring: CGFloat = 1.5
    #if DEBUG
    static let log = ProcessInfo.processInfo.arguments.contains("-slideLog")
    #endif
}

@Observable @MainActor
final class CollectDrop {
    @ObservationIgnored var frames: [PersistentIdentifier: CGRect] = [:]
    @ObservationIgnored var viewport: CGRect = .zero
    var hover: PersistentIdentifier?

    func target(at point: CGPoint) -> PersistentIdentifier? {
        guard viewport.insetBy(dx: 0, dy: -8).contains(point) else { return nil }
        return frames.first { $0.value.insetBy(dx: 0, dy: -4).contains(point) }?.key
    }
}

@Observable @MainActor
final class LiftTracker {
    var finger: CGPoint = .zero
}

struct LiftGoal {
    let point: CGPoint
    let scale: CGFloat
    let dissolves: Bool
}

struct CardLiftState {
    let word: Word
    let grab: CGSize
    let slack: CGSize
    let size: CGSize
    var goal: LiftGoal?
    let id = UUID()

    func scale(t: CGFloat, h: CGFloat) -> CGFloat {
        let lifted = CardSlide.liftedScale + (CardSlide.hoverScale - CardSlide.liftedScale) * h
        return 1 + (lifted - 1) * t
    }

    func center(finger: CGPoint, t: CGFloat, h: CGFloat) -> CGPoint {
        let s = scale(t: t, h: h)
        return CGPoint(x: finger.x - grab.width * s - slack.width * (1 - t),
                       y: finger.y - grab.height * s - slack.height * (1 - t))
    }
}

struct LiftPlacement: ViewModifier, Animatable {
    var t: CGFloat
    var f: CGFloat
    var h: CGFloat
    let lift: CardLiftState
    let finger: CGPoint
    let origin: CGPoint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(t, f), h) }
        set { t = newValue.first.first; f = newValue.first.second; h = newValue.second }
    }

    func body(content: Content) -> some View {
        let held = lift.center(finger: finger, t: t, h: h)
        let heldScale = lift.scale(t: t, h: h)
        let goal = lift.goal ?? LiftGoal(point: held, scale: heldScale, dissolves: false)
        let dissolves = goal.dissolves
        let center = dissolves
            ? CGPoint(x: held.x - origin.x, y: held.y - origin.y)
            : CGPoint(x: held.x + (goal.point.x - held.x) * f - origin.x,
                      y: held.y + (goal.point.y - held.y) * f - origin.y)
        let scale = dissolves ? heldScale * (1 - (reduceMotion ? 0 : 0.08) * f) : heldScale + (goal.scale - heldScale) * f
        let ring = min(1, max(0, t)) * (dissolves ? 1 : 1 - f)
        return content
            .frame(width: lift.size.width, height: lift.size.height)
            .overlay {
                Theme.cardShape
                    .strokeBorder(Theme.cardOutline, lineWidth: CardSlide.ring / max(0.1, scale))
                    .opacity(ring)
            }
            .scaleEffect(scale)
            .blur(radius: dissolves && !reduceMotion ? 4 * f : 0)
            .opacity(dissolves ? 1 - f : 1)
            .position(center)
    }
}

struct LiftCard<Face: View>: View {
    let lift: CardLiftState
    let tracker: LiftTracker
    let t: CGFloat
    let f: CGFloat
    let h: CGFloat
    let origin: CGPoint
    @ViewBuilder let face: () -> Face

    var body: some View {
        face().modifier(LiftPlacement(t: t, f: f, h: h, lift: lift, finger: tracker.finger, origin: origin))
    }
}

enum LiftRelease {
    static func velocity(_ v: CGSize, from a: CGPoint, to b: CGPoint) -> Double {
        let dx = b.x - a.x, dy = b.y - a.y
        let d2 = dx * dx + dy * dy
        guard d2 > 1 else { return 0 }
        return Double(max(0, (v.width * dx + v.height * dy) / d2))
    }
}
