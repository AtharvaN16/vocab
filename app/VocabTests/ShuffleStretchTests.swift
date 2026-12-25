import Foundation
import Testing
@testable import Vocab

struct ShuffleStretchTests {
    private func run(taps: [Int], frames: Int, stall: Range<Int> = 0..<0) -> [ShufflePull] {
        var stretch = ShuffleStretch()
        var date = Date(timeIntervalSinceReferenceDate: 0)
        return (0..<frames).map { frame in
            date += stall.contains(frame) ? 0.2 : 1.0 / 60
            let pull = stretch.pull(at: date)
            if taps.contains(frame) { stretch.tap() }
            return pull
        }
    }

    @Test func oneTapStretchesAndComesToRest() {
        let run = run(taps: [0], frames: 100)
        #expect(run[0] == ShufflePull())
        #expect(run.map(\.head).max()! > 3)
        #expect(run.map { $0.head - $0.tail }.min()! < -0.5)
        #expect(run.map(\.head).min()! > -0.1)
        #expect(abs(run.last!.head) < 0.01 && abs(run.last!.tail) < 0.01)
    }

    @Test func fastTapsKeepItStretchedInsideThePill() {
        let run = run(taps: Array(stride(from: 0, to: 80, by: 9)), frames: 80)
        #expect(run[8...].allSatisfy { $0.head > 1 && $0.head < 5.5 })
    }

    @Test func fastTapsAndLateFramesNeverJump() {
        for run in [run(taps: [0, 9, 18, 27, 36], frames: 120), run(taps: [0], frames: 60, stall: 1..<4)] {
            #expect(zip(run, run.dropFirst()).allSatisfy { abs($1.head - $0.head) < 2.5 })
        }
    }
}
