import SwiftUI
import SwiftData

enum CardSlide {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "cardSlide") as? Bool ?? true }
    static let liftAt: CGFloat = 200
    static let liftedScale: CGFloat = 0.26
    static let fingerGap: CGFloat = 20
}

@Observable @MainActor
final class CollectDrop {
    @ObservationIgnored var frames: [PersistentIdentifier: CGRect] = [:]
    @ObservationIgnored var viewport: CGRect = .zero
    var hover: PersistentIdentifier?
    var dropped: PersistentIdentifier?
    var drops = 0

    func target(at point: CGPoint) -> PersistentIdentifier? {
        guard viewport.contains(point) else { return nil }
        return frames.first { $0.value.contains(point) }?.key
    }
}

struct CardLiftState {
    let word: Word
    var finger: CGPoint
    let size: CGSize
    var target: CGPoint?
    let id = UUID()

    func liftedCenter(scale: CGFloat = CardSlide.liftedScale) -> CGPoint {
        CGPoint(x: finger.x, y: finger.y - size.height * scale / 2 - CardSlide.fingerGap)
    }
}

struct LiftPlacement: ViewModifier, Animatable {
    var t: CGFloat
    var f: CGFloat
    let lift: CardLiftState
    let deckCenter: CGPoint
    let targetScale: CGFloat

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(t, f) }
        set { t = newValue.first; f = newValue.second }
    }

    func body(content: Content) -> some View {
        let s1 = CardSlide.liftedScale
        let up = lift.liftedCenter()
        let scale = 1 - (1 - s1) * t
        let held = CGPoint(x: deckCenter.x + (up.x - deckCenter.x) * t,
                           y: deckCenter.y + (up.y - deckCenter.y) * t)
        let goal = lift.target ?? held
        let center = CGPoint(x: held.x + (goal.x - held.x) * f, y: held.y + (goal.y - held.y) * f)
        let fade = min(1, max(0, (f - 0.35) / 0.65))
        return content
            .frame(width: lift.size.width, height: lift.size.height)
            .scaleEffect(scale + (targetScale - scale) * f)
            .opacity(1 - fade)
            .position(center)
    }
}
