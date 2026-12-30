import Foundation
import Testing
@testable import Vocab

@MainActor
struct AskSparkTests {
    private let commit = SwipePark.commitProgress(stop: 544)
    private let notch = CGPoint(x: 187.5, y: 15)

    private func line(_ card: CGFloat) -> AskLine {
        AskLine(progress: Double(card / 544), commit: commit, distance: 544)
    }

    @Test func theLightComesOnAtTheLineAndGoesOutBelowIt() {
        let on = CGFloat(commit) * 544
        #expect(line(on + 0.1) == .past)
        #expect(line(on - 0.1) == .near)
        #expect(line(on - 5.9) == .near)
        #expect(line(on - 6.1) == .short)
        #expect(line(0) == .short)
    }

    @Test func theFlightStartsWhereTheSparkleIs() {
        let from = SparkPose(centre: CGPoint(x: 187, y: 598), size: 63, turn: 143, speed: 700)
        let start = SparkFlight.pose(at: 0, from: from, to: notch)
        #expect(start.centre == from.centre)
        #expect(start.size == from.size)
        #expect(start.turn == from.turn)
    }

    @Test func theFlightKeepsTheSpeedOfTheTurn() {
        let from = SparkPose(centre: CGPoint(x: 187, y: 598), size: 63, turn: 143, speed: 700)
        let step = 0.0005
        let soon = SparkFlight.pose(at: step / SparkFlight.duration, from: from, to: notch)
        #expect(abs((soon.turn - from.turn) / step - from.speed) < 20)
    }

    @Test(arguments: [0.0, 37, 143, 251, 360, 1000])
    func theFlightLandsSmallFacingYouAndGone(turn: Double) {
        let from = SparkPose(centre: CGPoint(x: 187, y: 598), size: 70, turn: turn, speed: 0)
        let end = SparkFlight.pose(at: 1, from: from, to: notch)
        #expect(end.centre == notch)
        #expect(abs(end.size - 14) < 0.001)
        #expect(abs(end.turn - AskSpark.facing(end.turn)) < 8)
        #expect(end.turn - turn > 170 && end.turn - turn < 550)
        #expect(SparkFlight.shown(1) == 0)
        #expect(SparkFlight.shown(0.8) == 1)
    }

    private let start = Date(timeIntervalSinceReferenceDate: 1000)

    private func turned(_ drift: SparkDrift, _ after: Double) -> (turn: Double, speed: Double) {
        drift.pose(at: start.addingTimeInterval(after))
    }

    @Test func theSparkleRestsUntilTheLine() {
        #expect(turned(SparkDrift(), 5).turn == 0)
        #expect(turned(SparkDrift(), 5).speed == 0)
    }

    @Test func itTurnsOnceAndThenKeepsDrifting() {
        var drift = SparkDrift()
        drift.turn(at: start)
        #expect(turned(drift, 0).turn == 0)
        #expect(abs(turned(drift, 3).turn - 360 - SparkDrift.slow * 2.15) < 1)
        #expect(abs(turned(drift, 6).speed - SparkDrift.slow) < 0.01)
        #expect(abs(turned(drift, 7).turn - turned(drift, 6).turn - SparkDrift.slow) < 0.01)
    }

    @Test(arguments: [0.05, 0.3, 0.8, 2.0, 9.0])
    func aChangeOfMindHasNoJumpAndEndsFacingYou(after: Double) {
        var drift = SparkDrift()
        drift.turn(at: start)
        let before = turned(drift, after)
        drift.goHome(at: start.addingTimeInterval(after))
        #expect(abs(turned(drift, after).turn - before.turn) < 0.001)
        #expect(abs(turned(drift, after).speed - before.speed) < 0.001)
        let end = turned(drift, after + 1)
        #expect(abs(end.turn - AskSpark.facing(end.turn)) < 0.01)
        #expect(abs(end.speed) < 0.1)
    }

    @Test func theSpeedIsTheSlopeOfTheAngle() {
        var drift = SparkDrift()
        drift.turn(at: start)
        for t in stride(from: 0.1, to: 3, by: 0.1) {
            let slope = (turned(drift, t + 0.0005).turn - turned(drift, t - 0.0005).turn) / 0.001
            #expect(abs(slope - turned(drift, t).speed) < 0.5)
        }
    }

    @Test func aSecondCrossingTurnsAgainFromWhereItIs() {
        var drift = SparkDrift()
        drift.turn(at: start)
        drift.goHome(at: start.addingTimeInterval(2))
        drift.turn(at: start.addingTimeInterval(2.1))
        let again = turned(drift, 2.1).turn
        #expect(turned(drift, 3.5).turn - again > 180)
    }
}
