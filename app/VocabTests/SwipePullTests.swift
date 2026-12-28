import CoreGraphics
import Testing
@testable import Vocab

struct SwipePullTests {
    private func commits(_ raw: CGFloat, _ velocity: CGFloat, armed: Bool = true) -> Bool {
        SwipePull.commits(raw, velocity: velocity, threshold: 80, flick: SwipePull.flick, armed: armed)
    }

    @Test func aFlickBackCancelsEvenPastTheLine() {
        #expect(!commits(120, -900))
        #expect(!commits(-120, 900))
        #expect(!commits(70, -900))
    }

    @Test func lettingGoPastTheLineCommits() {
        #expect(commits(120, 0))
        #expect(commits(-120, 0))
        #expect(commits(120, -300))
        #expect(commits(70, 0))
    }

    @Test func aFlickForwardCommitsEarly() {
        #expect(commits(40, 900, armed: false))
        #expect(!commits(40, 300, armed: false))
        #expect(!commits(40, -900, armed: false))
    }
}
