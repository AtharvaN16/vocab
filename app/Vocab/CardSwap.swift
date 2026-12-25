import SwiftUI

nonisolated struct SwapPose: Equatable {
    let x: Double
    let depth: Double

    init(_ turn: Double) {
        let angle = .pi * min(1, max(-1, turn))
        x = -sin(angle)
        depth = (1 - cos(angle)) / 2
    }

    var leads: Bool { depth < 0.5 }
}

struct SwapPlacement: ViewModifier {
    let turn: Double
    let width: CGFloat
    let peeks: Bool

    static let reach: CGFloat = 0.52
    static let lean = 2.5

    func body(content: Content) -> some View {
        let pose = SwapPose(turn)
        content.transaction { $0.animation = nil } body: {
            $0
                .modifier(PileSink(depth: pose.depth, width: width, peeks: peeks))
                .rotationEffect(.degrees(pose.x * Self.lean), anchor: .bottom)
                .offset(x: pose.x * Self.reach * width)
                .opacity(abs(turn) > 1 ? 0 : 1)
        }
        .zIndex(pose.leads ? 1 : 0)
    }
}

struct SwapCard<Face> {
    let id: Int
    let face: Face

    func with<Other>(_ make: (Face) -> Other) -> SwapCard<Other> {
        SwapCard<Other>(id: id, face: make(face))
    }
}

final class SwapProbe {
    var turn = 0.0
}

struct CardSwap {
    static let spring = Animation.spring(duration: 0.4, bounce: 0)
    static let rest = 0.6
    static let landing = 0.002

    private(set) var turns = 0
    private(set) var trail: [SwapCard<Word>] = []
    private(set) var run = 0

    var moving: Bool { !trail.isEmpty }

    func waits(at shown: Double) -> Bool { moving && shown < Double(turns - 1) }

    mutating func advance(past word: Word, at shown: Double) {
        run += 1
        if waits(at: shown) { return }
        trail.removeAll { shown >= Double($0.id + 1) }
        trail.append(SwapCard(id: turns, face: word))
        turns += 1
    }

    func landed(at shown: Double) -> Bool { moving && shown > Double(turns) - Self.landing }

    mutating func settle() { trail = [] }
}

private struct SwapYield: ViewModifier {
    let drag: CGSize

    func body(content: Content) -> some View {
        content
            .offset(y: drag.height)
            .opacity(DeckStack.shown(lift: max(abs(drag.width), abs(drag.height))))
    }
}

struct CardSwapStage<Face: View>: ViewModifier, Animatable {
    var turn: Double
    let swap: CardSwap
    let width: CGFloat
    let peeks: Bool
    let trail: [SwapCard<Face>]
    let probe: SwapProbe
    let drag: () -> CGSize

    init(_ swap: CardSwap, width: CGFloat, peeks: Bool, drag: @escaping () -> CGSize, probe: SwapProbe,
         face: (Word) -> Face) {
        turn = Double(swap.turns)
        self.swap = swap
        trail = swap.trail.map { $0.with(face) }
        self.width = width
        self.peeks = peeks
        self.drag = drag
        self.probe = probe
    }

    nonisolated var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    func body(content: Content) -> some View {
        let _ = probe.turn = turn
        ZStack {
            ForEach(trail, id: \.id) { card in
                card.face
                    .modifier(placement(card.id))
                    .modifier(ObservedModifier { SwapYield(drag: drag()) })
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                    .transition(.identity)
            }
            ZStack { content }
                .modifier(placement(swap.turns))
                .transaction(value: swap.run) { $0.animation = nil }
        }
    }

    private func placement(_ id: Int) -> SwapPlacement {
        SwapPlacement(turn: turn - Double(id), width: width, peeks: peeks)
    }
}
