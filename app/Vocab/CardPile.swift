import SwiftUI

nonisolated enum SwipeTurn {
    static let line: CGFloat = 0.35
    static let slack: CGFloat = 15
    static let glide: CGFloat = 0.099
    static let flick: CGFloat = 700
    static let slop: CGFloat = 8
    static let catchable: CGFloat = 8
    static let sideways: CGFloat = 3

    static func past(_ reach: CGFloat, width: CGFloat, armed: Bool) -> Bool {
        abs(reach) > width * line - (armed ? slack : 0)
    }

    static func commits(_ reach: CGFloat, velocity: CGFloat, width: CGFloat, armed: Bool) -> Bool {
        guard abs(reach) >= slop else { return false }
        let along = reach < 0 ? -velocity : velocity
        return along > flick || past(max(0, abs(reach) + along * glide), width: width, armed: armed)
    }
}

struct PileTurn {
    var from: Int
    var to: Int
    var progress: CGFloat
    var run = 0
    var spring: Animation?

    static func rest(_ layers: Int) -> PileTurn { PileTurn(from: layers, to: layers, progress: 0) }

    nonisolated static func depth(_ progress: CGFloat) -> CGFloat {
        let left = 1 - min(1, max(0, progress))
        return left * left
    }
}

@MainActor @Observable
final class PileSettle {
    private(set) var turn: PileTurn?
    @ObservationIgnored private var run = 0

    func settle(from: Int, to: Int, spring: Animation) -> Int {
        run += 1
        turn = PileTurn(from: from, to: to, progress: 1, run: run, spring: spring)
        return run
    }

    func finish(_ run: Int) {
        if run == self.run { clear() }
    }

    func clear() {
        if turn != nil { turn = nil }
    }
}

struct PileSlot: ViewModifier, Animatable {
    var progress: CGFloat
    let width: CGFloat
    let peeks: Bool
    var hidesAtRest = false
    var flat = false

    static let veil: CGFloat = 0.42
    static let blur: CGFloat = 2

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let depth = flat ? 0 : PileTurn.depth(progress)
        let radius = Self.blur * depth
        let soft = radius >= 0.1
        content
            .blur(radius: soft ? radius : 0)
            .background { Theme.cardShape.fill(Theme.card.opacity(soft ? 1 : 0)) }
            .overlay {
                Theme.cardShape.fill(Theme.page.opacity(Self.veil * depth)).allowsHitTesting(false)
            }
            .scaleEffect(1 - 2 * DeckStack.near.inset / max(width, 1) * depth, anchor: .bottom)
            .offset(y: peeks ? DeckStack.near.drop * depth : 0)
            .opacity(hidesAtRest && progress <= 0 ? 0 : 1)
    }
}

struct PilePlate: Shape {
    let inset: CGFloat

    nonisolated func path(in rect: CGRect) -> Path {
        let top = rect.height * 2 * inset / max(rect.width, 1)
        return Theme.cardShape.path(in: CGRect(x: rect.minX + inset, y: rect.minY + top,
                                               width: max(0, rect.width - 2 * inset), height: max(0, rect.height - top)))
    }
}

struct PilePlates: View, Animatable {
    let from: Int
    let to: Int
    var progress: CGFloat

    init(_ turn: PileTurn) {
        from = turn.from
        to = turn.to
        progress = turn.progress
    }

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let moving = progress > 0
        let depth = PileTurn.depth(progress)
        let arriving = from >= 2 ? 1 : 1 - depth
        let leaving = from >= 2 ? depth : 0
        let far = DeckStack.far, near = DeckStack.near
        let rising = PilePlate(inset: near.inset + (far.inset - near.inset) * depth)
        ZStack {
            PilePlate(inset: far.inset).fill(Theme.stackFar)
                .offset(y: far.drop)
                .opacity(moving ? (to >= 2 ? arriving : 0) : (from >= 2 ? 1 : 0))
            rising.fill(Theme.stackFar)
                .overlay { rising.fill(Theme.stackNear.opacity(1 - depth)) }
                .offset(y: near.drop + (far.drop - near.drop) * depth)
                .opacity(moving ? (to >= 1 ? arriving : leaving) : 0)
            PilePlate(inset: near.inset).fill(Theme.stackNear)
                .offset(y: near.drop)
                .opacity(!moving && from >= 1 ? 1 : 0)
        }
    }
}

struct DeckStack: View {
    let turn: PileTurn
    let lift: CGFloat
    let hidden: Bool
    let reveal: Animation

    static let near = (inset: CGFloat(18), drop: CGFloat(11))
    static let far = (inset: CGFloat(36), drop: CGFloat(22))
    static let fadeDistance: CGFloat = 30

    private var trackedOpacity: Double {
        let t = min(1, abs(lift) / Self.fadeDistance)
        return Double(1 - t * t * (3 - 2 * t))
    }

    var body: some View {
        PilePlates(turn)
            .transaction(value: turn.run) {
                guard let spring = turn.spring else { return }
                $0.disablesAnimations = false
                $0.animation = spring
            }
            .modifier(CardTilt(on: true))
            .offset(y: lift)
            .opacity(trackedOpacity)
            .opacity(hidden ? 0 : 1)
            .animation(hidden ? .strongEaseOut(0.25) : reveal, value: hidden)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
