import CoreGraphics
import Testing
@testable import Vocab

@MainActor
struct SheetFollowTests {
    private let travel: CGFloat = 600
    private let steps = stride(from: CGFloat(0), through: 1, by: 0.05)

    @Test(arguments: [CGFloat(0), 40, 82, 300])
    func closingOnlySinks(visible: CGFloat) {
        let path = steps.map { SheetFollow.place(held: travel - visible, settle: $0, goal: travel * $0) }
        #expect(zip(path, path.dropFirst()).allSatisfy { $1 >= $0 - 0.001 })
        #expect(abs(path[0] - (travel - visible)) < 0.001)
        #expect(abs(path[path.count - 1] - travel) < 0.001)
    }

    @Test func closingWhileOpeningOnlySinks() {
        let path = steps.map { SheetFollow.place(held: travel - 82, settle: 0.5 + 0.5 * $0, goal: travel * $0) }
        #expect(zip(path, path.dropFirst()).allSatisfy { $1 >= $0 - 0.001 })
    }

    @Test func openingOnlyRises() {
        let path = steps.map { SheetFollow.place(held: travel - 82, settle: $0, goal: 0) }
        #expect(zip(path, path.dropFirst()).allSatisfy { $1 <= $0 + 0.001 })
        #expect(abs(path[path.count - 1]) < 0.001)
    }

    @Test func aSheetOnItsWayOutCanBeAskedToOpenAgain() {
        let follow = SheetFollow(peekHeight: 82, midShare: 0.44, formingTop: 20, rowsAt: 0.3)
        follow.begin()
        #expect(!follow.closing)
        follow.settle = 1
        #expect(follow.closing)
        follow.opening = true
        #expect(!follow.closing)
        let round = follow.round
        follow.letGo()
        #expect(!follow.on && follow.settle == 0 && follow.round != round)
    }
}
