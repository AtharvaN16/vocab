import CoreGraphics
import Testing
@testable import Vocab

@Suite struct SwipeTurnTests {
    let width: CGFloat = 327

    func commits(_ reach: CGFloat, _ velocity: CGFloat, armed: Bool = false) -> Bool {
        SwipeTurn.commits(reach, velocity: velocity, width: width, armed: armed)
    }

    @Test func distanceTurnsBothWays() {
        #expect(commits(-120, 0))
        #expect(commits(120, 0))
        #expect(!commits(-100, 0))
        #expect(!commits(100, 0))
    }

    @Test func armedHoldsWithinTheSlack() {
        #expect(commits(-104, 0, armed: true))
        #expect(!commits(-98, 0, armed: true))
    }

    @Test func flickTurnsOverAShortDistance() {
        #expect(commits(-30, -800))
        #expect(commits(60, 600))
        #expect(!commits(-30, -500))
    }

    @Test func flickBackCancelsPastTheLine() {
        #expect(!commits(-185, 1200, armed: true))
        #expect(!commits(185, -1200, armed: true))
        #expect(commits(-185, 300, armed: true))
    }

    @Test func swingBackToTheStartCancels() {
        #expect(!commits(1, 1700))
        #expect(!commits(-7, -1700))
    }

    @Test func pileSettlesEarly() {
        #expect(PileTurn.depth(0) == 1)
        #expect(PileTurn.depth(0.5) == 0.25)
        #expect(PileTurn.depth(1) == 0)
        #expect(PileTurn.depth(-0.2) == 1)
        #expect(PileTurn.depth(1.3) == 0)
    }
}
