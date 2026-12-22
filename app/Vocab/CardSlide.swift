import SwiftUI
import SwiftData

enum CardSlide {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "cardSlide") as? Bool ?? true }
    static let liftAt: CGFloat = 170
    static let liftedScale: CGFloat = 0.34
    static let hoverScale: CGFloat = 0.28
    static let checkInset: CGFloat = 27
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

struct CardLiftState {
    let word: Word
    var finger: CGPoint
    let grab: CGSize
    let size: CGSize
    var startScale: CGFloat
    var target: CGPoint?
    let id = UUID()
}

struct LiftPlacement: ViewModifier, Animatable {
    var t: CGFloat
    var f: CGFloat
    var h: CGFloat
    let lift: CardLiftState
    let deckCenter: CGPoint
    let origin: CGPoint
    let targetScale: CGFloat

    nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(t, f), h) }
        set { t = newValue.first.first; f = newValue.first.second; h = newValue.second }
    }

    func body(content: Content) -> some View {
        let lifted = CardSlide.liftedScale + (CardSlide.hoverScale - CardSlide.liftedScale) * h
        let scale = lift.startScale + (lifted - lift.startScale) * t
        let up = CGPoint(x: lift.finger.x - lift.grab.width * lifted, y: lift.finger.y - lift.grab.height * lifted)
        let held = CGPoint(x: deckCenter.x + (up.x - deckCenter.x) * t, y: deckCenter.y + (up.y - deckCenter.y) * t)
        let goal = lift.target ?? held
        let center = CGPoint(x: held.x + (goal.x - held.x) * f - origin.x,
                             y: held.y + (goal.y - held.y) * f - origin.y)
        let fade = min(1, max(0, (f - 0.4) / 0.6))
        return content
            .frame(width: lift.size.width, height: lift.size.height)
            .scaleEffect(scale + (targetScale - scale) * f)
            .opacity(1 - fade)
            .position(center)
    }
}
