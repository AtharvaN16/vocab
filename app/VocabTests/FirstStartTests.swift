import Testing
@testable import Vocab

@Suite struct FirstStartTests {
    func starts(_ first: inout FirstStart, after seconds: Double, idle: Bool = true) -> Bool {
        for _ in 0..<Int((seconds * 10).rounded()) where first.passed(0.1, idle: idle) { return true }
        return false
    }

    @Test func lessonsWaitForAQuietDeck() {
        var first = FirstStart(lessonsWait: true)
        #expect(!starts(&first, after: 5, idle: false))
        #expect(!starts(&first, after: 1.2))
        #expect(!starts(&first, after: 0.1, idle: false))
        #expect(!starts(&first, after: 1.2))
        #expect(starts(&first, after: 0.5))
    }

    @Test func lessonsStartOnlyOnce() {
        var first = FirstStart(lessonsWait: true)
        #expect(starts(&first, after: 2))
        #expect(!starts(&first, after: 10))
        var seen = FirstStart(lessonsWait: false)
        #expect(!starts(&seen, after: 10))
    }

    @Test func aRestoredBackupSkipsTheLessons() {
        var restored = FirstStart(lessonsWait: true)
        restored.wordsArrived(from: 0, to: 40)
        #expect(!restored.lessonsWait)
        var one = FirstStart(lessonsWait: true)
        one.wordsArrived(from: 0, to: 1)
        #expect(one.lessonsWait)
    }
}
