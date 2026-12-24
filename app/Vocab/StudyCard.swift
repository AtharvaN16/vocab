import SwiftUI

enum StudyMode {
    case cards, quiz
}

struct StudySession {
    let scope: DeckScope
    var queue: [Word]
    var total: Int
    var reviewed = 0
    var dropped = 0
    let returnIndex: Int
    var mode: StudyMode = .cards
    var results: [QuizResult] = []

    var progress: Double { total == 0 ? 1 : 1 - Double(queue.count) / Double(total) }

    static func queue(from words: [Word], all: Bool, now: Date = .now) -> [Word] {
        words
            .filter { all || $0.due <= now }
            .sorted { $0.due < $1.due }
    }
}

struct StudyCard: View {
    let word: Word
    let flipped: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if reduceMotion {
                ZStack {
                    front.opacity(flipped ? 0 : 1)
                    CardFace(word: word, lit: false).opacity(flipped ? 1 : 0)
                }
            } else {
                Flip(angle: flipped ? -180 : 0, front: front, back: CardFace(word: word, lit: false))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(flipped ? backLabel : word.title)
    }

    private var front: some View {
        CardTitle(text: word.title)
            .multilineTextAlignment(.center)
            .padding(32)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.card, in: Theme.cardShape)
    }

    private var backLabel: String {
        let meaning = word.primaryDefinition
        return [word.title, meaning].compactMap { $0 }.joined(separator: ". ")
    }
}

private struct Flip<Front: View, Back: View>: View, Animatable {
    var angle: Double
    let front: Front
    let back: Back

    nonisolated var animatableData: Double {
        get { angle }
        set { angle = newValue }
    }

    var body: some View {
        let showsBack = abs(angle) > 90
        ZStack {
            front.opacity(showsBack ? 0 : 1)
            back
                .opacity(showsBack ? 1 : 0)
                .rotation3DEffect(.degrees(180), axis: (x: 0, y: 1, z: 0))
        }
        .rotation3DEffect(.degrees(angle), axis: (x: 0, y: 1, z: 0), perspective: 0.35)
    }
}
