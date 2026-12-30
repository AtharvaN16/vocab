import SwiftUI
import Testing
@testable import Vocab

@MainActor
@Suite struct ShimmerTests {
    @Test(arguments: [AIPacing.Pace.work, .voice])
    func everyPassLooksTheSame(pace: AIPacing.Pace) {
        for time in stride(from: 0.0, to: pace.period, by: 0.07) {
            let first = AIPacing.center(since: time, pace: pace)
            let third = AIPacing.center(since: time + 2 * pace.period, pace: pace)
            #expect(abs(first - third) < 0.0001)
            #expect(first >= -AIPacing.half && first <= 1 + AIPacing.half)
        }
    }

    @Test func thePronunciationStartsAtTheFirstLetter() {
        #expect(AIPacing.center(since: 0, pace: .voice) == -AIPacing.half)
    }

    @Test func theLightInYourWordsMovesLikeTheSharedOne() {
        var light = DescribeLight()
        light.begin(at: 0)
        for time in stride(from: 0.0, to: 2.3, by: 0.1) {
            light.step(to: time, share: 1)
            #expect(abs(light.x - AIPacing.center(since: time - AIPacing.Pace.work.lead)) < 0.0001)
        }
    }

    @Test func theLightInYourWordsHasTheSharedGreys() {
        let space = EnvironmentValues()
        #expect(abs(Double(Theme.aiShimmer.resolve(in: space).red) - DescribeLight.base) < 0.001)
        #expect(abs(Double(Theme.aiShimmerPeak.resolve(in: space).red) - DescribeLight.peak) < 0.001)
    }
}
