import SwiftUI

enum QuizMotion {
    static let shift: CGFloat = 40
    static let blur: CGFloat = 6
    static let settle = 0.3
    static let move = Animation.spring(duration: 0.3, bounce: 0)
    static let verdict = Animation.strongEaseOut(0.15)
    static let leave = Animation.timingCurve(1.0 / 3, 2.0 / 3, 2.0 / 3, 1, duration: 0.14)

    static func come(_ delay: Double) -> Animation { .strongEaseOut(0.24).delay(delay) }
}

struct QuizShift: ViewModifier, Animatable {
    var by: CGSize

    var animatableData: CGSize.AnimatableData {
        get { by.animatableData }
        set { by.animatableData = newValue }
    }

    func body(content: Content) -> some View { content.offset(by) }
}

struct QuizSwap: Transition {
    let delay: Double
    var from = CGSize.zero
    var to = CGSize.zero
    let reduce: Bool

    static func page(delay: Double, reduce: Bool) -> QuizSwap {
        QuizSwap(delay: delay, from: CGSize(width: QuizMotion.shift, height: 0),
                 to: CGSize(width: -QuizMotion.shift, height: 0), reduce: reduce)
    }

    func body(content: Content, phase: TransitionPhase) -> some View {
        let shown = phase.isIdentity
        let away = reduce || shown ? CGSize.zero : phase == .willAppear ? from : to
        content
            .animation(phase == .didDisappear ? QuizMotion.leave : QuizMotion.come(delay)) {
                $0.opacity(shown ? 1 : 0).blur(radius: shown || reduce ? 0 : QuizMotion.blur)
            }
            .animation(QuizMotion.move) { $0.modifier(QuizShift(by: away)) }
    }
}

@MainActor @Observable
final class DeckExit {
    var quiz = false
    var turns = false
}

struct QuizTilesSwap: Transition {
    let exit: DeckExit
    let delay: Double
    let reduce: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        QuizSwap(delay: delay, to: CGSize(width: exit.turns ? -QuizMotion.shift : 0, height: 0), reduce: reduce)
            .apply(content: content, phase: phase)
    }
}

struct DeckSwap<Other: Transition>: Transition {
    let exit: DeckExit
    let quiz: QuizSwap
    let other: Other

    func body(content: Content, phase: TransitionPhase) -> some View {
        quiz.apply(content: other.apply(content: content, phase: exit.quiz ? .identity : phase),
                   phase: exit.quiz ? phase : .identity)
    }
}

struct QuizArrives: ViewModifier {
    let delay: Double
    @State private var on = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .animation(QuizMotion.come(delay)) {
                $0.opacity(on ? 1 : 0).blur(radius: on || reduceMotion ? 0 : QuizMotion.blur)
            }
            .animation(QuizMotion.move) {
                $0.modifier(QuizShift(by: CGSize(width: on || reduceMotion ? 0 : QuizMotion.shift, height: 0)))
            }
            .onAppear { on = true }
    }
}
