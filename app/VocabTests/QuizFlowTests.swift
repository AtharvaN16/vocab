import SwiftUI
import Testing
@testable import Vocab

@MainActor
@Suite struct QuizFlowTests {
    private func blank(size: CGFloat = 30, full: CGFloat = 80, still: Bool = false) -> QuizBlank {
        QuizBlank(elapsed: 0, size: size, box: QuizSentence.boxWidth * size, full: full, still: still)
    }

    @Test func theBoxIsAsWideForEveryAnswer() {
        #expect(blank(full: 40).width(at: 0) == 150)
        #expect(blank(full: 260).width(at: 0) == 150)
        #expect(blank(size: 22).width(at: 0) == 110)
    }

    @Test func theLineClosesOntoTheAnswerWithoutPassingIt() {
        for full: CGFloat in [40, 150, 260] {
            let renderer = blank(full: full)
            let widths = stride(from: 0, through: QuizBlank.length, by: 1.0 / 60).map { renderer.width(at: $0) }
            for (a, b) in zip(widths, widths.dropFirst()) {
                #expect(full < 150 ? b <= a : b >= a)
            }
            #expect(abs(renderer.width(at: QuizBlank.length) - full) < 0.1)
        }
    }

    @Test func reduceMotionClosesTheLineAtOnce() {
        #expect(blank(still: true).width(at: 0) == 150)
        #expect(blank(still: true).width(at: 1.0 / 60) == 80)
    }

    @Test func theSentenceDimsOnlyAfterTheAnswer() {
        #expect(QuizBlank.dim(at: 0) == 1)
        #expect(QuizBlank.dim(at: 0.2) < 1)
        #expect(abs(QuizBlank.dim(at: 0.4) - QuizBlank.answered) < 0.001)
        #expect(abs(QuizBlank.dim(at: QuizBlank.length) - QuizBlank.answered) < 0.001)
    }

    @Test func theCounterCountsUpToTheTotal() throws {
        let context = try makeTestContext()
        let words = ["limpid", "coda", "candid"].map { makeWord($0, in: context) }
        var session = StudySession(scope: .all, queue: words, total: 3, returnIndex: 0, mode: .quiz)
        var seen: [Int] = []
        while !session.queue.isEmpty {
            seen.append(session.question)
            session.queue.removeFirst()
            session.reviewed += 1
        }
        #expect(seen == [1, 2, 3])
        #expect(session.total == 3)
    }
}
