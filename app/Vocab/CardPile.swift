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
    var layers: Int
    var progress: CGFloat
    var run = 0
    var spring: Animation?

    static func rest(_ layers: Int) -> PileTurn { PileTurn(layers: layers, progress: 0) }

    nonisolated static func depth(_ progress: CGFloat) -> CGFloat {
        let left = 1 - min(1, max(0, progress))
        return left * left
    }
}

@MainActor @Observable
final class PileSettle {
    private(set) var turn: PileTurn?
    @ObservationIgnored private var run = 0

    func settle(layers: Int, spring: Animation) -> Int {
        run += 1
        turn = PileTurn(layers: layers, progress: 1, run: run, spring: spring)
        return run
    }

    func finish(_ run: Int) {
        if run == self.run { clear() }
    }

    func clear() {
        if turn != nil { turn = nil }
    }
}

struct PileCast: ViewModifier {
    func body(content: Content) -> some View {
        content.shadow(color: .black.opacity(0.45), radius: 2.5, y: 1.5)
    }
}

struct CardCast: View {
    var lift: CGFloat = 0

    var body: some View {
        Theme.cardShape.fill(Theme.card).modifier(PileCast()).opacity(DeckStack.shown(lift: lift))
    }
}

struct PileSink: ViewModifier {
    let depth: CGFloat
    let width: CGFloat
    let peeks: Bool
    var tilts = true

    static let veil: CGFloat = 0.42
    static let blur: CGFloat = 2
    static let tucked: CGFloat = 0.01

    func body(content: Content) -> some View {
        let out = min(1, (1 - depth) / Self.tucked)
        let radius = Self.blur * depth * out
        let soft = radius >= 0.1
        let veil = 1 - out * (1 - Self.veil * depth)
        content
            .blur(radius: soft ? radius : 0)
            .background { if soft { sheet(Theme.card) } }
            .overlay { if veil > 0 { sheet(Theme.stackNear.opacity(veil)) } }
            .scaleEffect(1 - 2 * DeckStack.near.inset / max(width, 1) * depth, anchor: .bottom)
            .offset(y: peeks ? DeckStack.near.drop * depth : 0)
    }

    private func sheet(_ color: Color) -> some View {
        Theme.cardShape.fill(color).modifier(CardTilt(on: tilts)).allowsHitTesting(false).transition(.identity)
    }
}

struct PileSlot: ViewModifier, Animatable {
    var progress: CGFloat
    let width: CGFloat
    let peeks: Bool
    var hidesAtRest = false
    var flat = false
    var tilts = true

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content
            .modifier(PileSink(depth: flat ? 0 : PileTurn.depth(progress), width: width, peeks: peeks, tilts: tilts))
            .opacity(hidesAtRest && progress <= 0 ? 0 : 1)
    }
}

struct PilePlate: View {
    let place: (inset: CGFloat, drop: CGFloat)
    let width: CGFloat
    var near = 0.0
    var tilts = true

    var body: some View {
        Theme.cardShape.fill(Theme.stackFar)
            .modifier(PileCast())
            .overlay { Theme.cardShape.fill(Theme.stackNear.opacity(near)) }
            .modifier(CardTilt(on: tilts))
            .scaleEffect(1 - 2 * place.inset / max(width, 1), anchor: .bottom)
            .offset(y: place.drop)
    }
}

struct PilePlates: View, Animatable {
    let layers: Int
    let swapping: Bool
    let width: CGFloat
    var progress: CGFloat

    init(_ turn: PileTurn, swapping: Bool, width: CGFloat) {
        layers = turn.layers
        progress = turn.progress
        self.swapping = swapping
        self.width = width
    }

    nonisolated var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let moving = progress > 0
        let depth = PileTurn.depth(progress)
        let far = DeckStack.far, near = DeckStack.near
        ZStack {
            PilePlate(place: far, width: width)
                .opacity(layers >= 2 ? 1 : 0)
            if moving, layers >= 1 {
                PilePlate(place: (near.inset + (far.inset - near.inset) * depth, near.drop + (far.drop - near.drop) * depth),
                          width: width, near: 1 - depth)
                    .opacity(layers >= 2 ? 1 : 1 - depth)
                    .transition(.identity)
            }
            PilePlate(place: near, width: width, near: 1)
                .opacity(moving || swapping || layers < 1 ? 0 : 1)
                .transaction { if swapping { $0.animation = nil } }
        }
    }
}

struct DeckStack: View {
    let turn: PileTurn
    let swapping: Bool
    let width: CGFloat
    let lift: CGFloat
    let hidden: Bool
    let reveal: Animation

    static let near = (inset: CGFloat(18), drop: CGFloat(11))
    static let far = (inset: CGFloat(36), drop: CGFloat(22))
    static let fadeDistance: CGFloat = 30

    static func shown(lift: CGFloat) -> Double {
        let t = min(1, abs(lift) / fadeDistance)
        return Double(1 - t * t * (3 - 2 * t))
    }

    var body: some View {
        PilePlates(turn, swapping: swapping, width: width)
            .transaction(value: turn.run) {
                guard let spring = turn.spring else { return }
                $0.disablesAnimations = false
                $0.animation = spring
            }
            .offset(y: lift)
            .opacity(Self.shown(lift: lift))
            .opacity(hidden ? 0 : 1)
            .animation(hidden ? .strongEaseOut(0.25) : reveal, value: hidden)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
