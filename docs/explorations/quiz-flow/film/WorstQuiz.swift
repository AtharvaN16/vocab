import SwiftUI
import Testing
import UIKit
@testable import Vocab

private struct WorstCase { let name: String; let q: QuizQuestion; let meaning: String? }

private final class WorstHost<V: View>: _UIHostingView<V> {
    var insets = UIEdgeInsets(top: 44, left: 0, bottom: 34, right: 0)
    override var safeAreaInsets: UIEdgeInsets { insets }
}
@MainActor @Observable private final class WorstState { var picked: String? }

private struct WorstPage: View {
    let c: WorstCase
    let s: WorstState
    let wide: CGFloat
    var body: some View {
        ZStack {
            Theme.card.ignoresSafeArea()
            VStack(spacing: 18) {
                Color.clear.frame(height: Theme.headerKey)
                QuizCard(question: c.q, answered: s.picked != nil, width: wide - 48).padding(.bottom, 0)
                QuizTiles(page: "a", question: c.q, meaning: c.meaning, picked: s.picked, pick: { _ in }, next: {}, tap: {})
            }
            .padding(.horizontal, 24).padding(.top, 8)
        }
    }
}

@MainActor @Suite(.serialized) struct WorstQuiz {
    @Test func worst() async throws {
        let out = ProcessInfo.processInfo.environment["FILM_OUT"]! + "/"
        let long = "Used of a person or their manner: so eager to please, to agree with everyone in the room and to smooth over every difficulty that the kindness no longer seems sincere, especially when something is wanted in return; by extension, of writing or music that flatters its audience."
        let cases: [WorstCase] = [
            .init(name: "1-phrase", q: .init(sentence: "In an instant; so quickly that it is over before anybody present has understood what is happening, let alone had the time to do something useful about it, as when a magician makes a coin vanish or a child grows up.", answer: "In the twinkling of an eye", options: ["Wear one's heart on a sleeve", "In the twinkling of an eye", "A far cry from", "Ne'er-do-well"], asksMeaning: true, example: "The summer was gone in the twinkling of an eye, and with it the last of the visitors who had filled every one of the little hotels along the harbour since the beginning of May."), meaning: nil),
            .init(name: "2-ebb", q: .init(sentence: "By midnight the crowd had finally begun to ____.", answer: "ebb", options: ["ebb", "vie", "jut", "eke"]), meaning: "Go out."),
            .init(name: "3-35words", q: .init(sentence: "Notwithstanding the extraordinarily uncharitable characterisation of the prime minister's correspondence, contemporary commentators nevertheless acknowledged that the notoriously ____ archivist had conscientiously catalogued practically everything, including embarrassing misunderstandings, telegrams, invitations, and countless unanswered administrative complaints from disappointed provincial representatives.", answer: "incomprehensible", options: ["incomprehensible", "uncharacteristic", "sesquipedalian", "disproportionate"]), meaning: long),
            .init(name: "4-start", q: .init(sentence: "____ was the last thing the committee expected from its youngest and quietest member.", answer: "obstreperousness", options: ["obstreperousness", "élan", "naïveté", "sprezzatura"]), meaning: long),
            .init(name: "5-korean", q: .init(sentence: "To feel proud and satisfied because something you worked hard for went well.", answer: "뿌듯하다", options: ["뿌듯하다", "아쉽다", "어색하다", "그럭저럭"], asksMeaning: true, example: "아이가 스스로 숙제를 끝낸 것을 보니 마음이 뿌듯했다."), meaning: nil),
            .init(name: "6-glued", q: .init(sentence: "Critics called it “____”; the painter's ____-like calm (if calm it was) hid a furious temper.", answer: "wily", options: ["wily", "candid", "limpid", "morose"]), meaning: "Clever at getting what you want, often by tricks."),
            .init(name: "7-two", q: .init(sentence: "A strong, unreasonable dislike.", answer: "antipathy", options: ["antipathy", "candor"], asksMeaning: true), meaning: nil),
            .init(name: "8-wide", q: .init(sentence: "Her answer was so mmm and warm that WWW even the ____, wwwmmm sat.", answer: "MWWMWMWMWMWMWMWM", options: ["MWWMWMWMWMWMWMWM", "ill", "lilt", "til"]), meaning: "Wide."),
        ]
        let phones: [(String, CGSize, UIEdgeInsets)] = [("se", CGSize(width: 375, height: 667), UIEdgeInsets(top: 20, left: 0, bottom: 0, right: 0)), ("max", CGSize(width: 440, height: 956), UIEdgeInsets(top: 62, left: 0, bottom: 34, right: 0))]
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        for (phone, size, insets) in phones { for c in cases {
            for state in ["rest", "right", "wrong"] {
                let s = WorstState()
                let host = WorstHost(rootView: WorstPage(c: c, s: s, wide: size.width).environment(\.colorScheme, .dark))
                host.insets = insets
                host.frame = CGRect(origin: .zero, size: size); host.layoutIfNeeded()
                for _ in 0..<8 { host._renderForTest(interval: 1.0 / 30) }
                if state != "rest" {
                    withAnimation(QuizMotion.move) { s.picked = state == "right" ? c.q.answer : c.q.options.last { $0 != c.q.answer }! }
                    for _ in 0..<30 { host._renderForTest(interval: 1.0 / 30) }
                }
                let i = UIGraphicsImageRenderer(size: size, format: f).image { host.layer.render(in: $0.cgContext) }
                try i.pngData()?.write(to: URL(fileURLWithPath: out + "\(phone)-\(c.name)-\(state).png"))
            }
        }
        }
        print("FILMED")
    }
}
