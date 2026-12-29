import CoreGraphics
import Testing
@testable import Vocab

@MainActor @Suite struct GenerateLightTests {
    private final class Log {
        var shown: [Bool] = []
        var seen = true
    }

    private func light() -> GenerateLight {
        let light = GenerateLight(live: false)
        light.size = CGSize(width: 327, height: 470)
        return light
    }

    private func ask(_ light: GenerateLight, _ piece: LightPiece = .origin, at now: Double = 0, reply: Double, _ log: Log) {
        light.begin(piece, on: 2, at: now)
        light.answer(piece, at: reply, seen: { log.seen }, reveal: { log.shown.append($0) })
    }

    private func run(_ light: GenerateLight, from: Double, to: Double, each: (Double) -> Void = { _ in }) {
        var now = from
        while now < to {
            light.step(now)
            each(now)
            now += 1.0 / 60
        }
    }

    private func opening(reply: Double) -> Double {
        let light = light(), log = Log()
        ask(light, reply: reply, log)
        var first = 0.0
        run(light, from: 0, to: reply + 4) { now in if first == 0, !log.shown.isEmpty { first = now } }
        return first
    }

    @Test func aQuickAnswerWaitsForTheLightAndASlowOneDoesNotWait() {
        #expect(abs(opening(reply: 0.3) - 2.44) < 0.03)
        #expect(abs(opening(reply: 1.8) - 2.44) < 0.03)
        #expect(abs(opening(reply: 6) - 6.24) < 0.04)
    }

    @Test func theTextCanBeReadWithinASecondAndHalfASecondWhenLate() {
        func readable(_ kind: LightShow.Kind) -> Double {
            let show = LightShow(id: 1, kind: kind, began: 0, setOff: 10, carries: true)
            return stride(from: 0.0, to: 2, by: 0.01).first { show.look(at: 10 + $0).lens.text > 0.95 } ?? 9
        }
        #expect(readable(.full) < 0.88)
        #expect(readable(.late) < 0.58)
        #expect(readable(.brief) < 0.34)
    }

    @Test func nothingIsLeftWhenItIsOver() {
        let light = light(), log = Log()
        ask(light, reply: 0.5, log)
        run(light, from: 0, to: 6)
        #expect(log.shown == [true] && light.isIdle)
        #expect(light.bands.isEmpty && light.edge == nil && light.lenses.isEmpty && light.open.isEmpty)
        #expect(light.lift == 0 && light.shade == 0)
    }

    @Test func theFullLightPlaysOncePerVisit() {
        let light = light(), log = Log()
        var edges = 0
        ask(light, .origin, reply: 0.5, log)
        run(light, from: 0, to: 6) { _ in if light.edge != nil { edges += 1 } }
        #expect(edges > 60)
        edges = 0
        ask(light, .similar, at: 6, reply: 6.5, log)
        run(light, from: 6, to: 12) { _ in if light.edge != nil || light.lift > 0 { edges += 1 } }
        #expect(edges == 0 && log.shown == [true, true])
    }

    @Test func leavingAtAnyMomentShowsTheAnswerOnceAndFadesWithoutAJump() {
        for moment in stride(from: 1.95, to: 4.9, by: 0.05) {
            let light = light(), log = Log()
            ask(light, reply: 0.5, log)
            run(light, from: 0, to: moment)
            light.step(moment)
            let glow = light.bands.map(\.alpha).max() ?? 0, edge = light.edge?.strength ?? 0, lift = light.lift
            let lens = light.lenses[.origin]
            light.leave(at: moment)
            #expect(log.shown.count == 1)
            #expect(abs((light.bands.map(\.alpha).max() ?? 0) - glow) < 0.001)
            #expect(abs((light.edge?.strength ?? 0) - edge) < 0.001 && abs(light.lift - lift) < 0.001)
            #expect(light.lenses[.origin] == lens)
            light.step(moment + 0.21)
            #expect(light.bands.isEmpty && light.edge == nil && light.lift == 0)
            #expect(light.lenses[.origin].map { $0.isClear } ?? true)
            run(light, from: moment + 0.21, to: moment + 1)
            #expect(log.shown.count == 1 && light.isIdle && light.open.isEmpty)
        }
    }

    @Test func noFrameJumpsWhileItRunsOrWhenItIsLeft() {
        for stop in [Double.infinity, 2.2, 2.6, 2.75, 3.0, 3.4] {
            for reply in [0.5, 5.0] {
                let light = light(), log = Log()
                ask(light, reply: reply, log)
                let leaves = stop + (reply == 0.5 ? 0 : 3.1)
                var glow: CGFloat = 0, edge: CGFloat = 0, lift: CGFloat = 0, text: CGFloat = 0, bend: CGFloat?
                run(light, from: 0, to: 9) { now in
                    if now >= leaves { light.leave(at: now) }
                    let a = light.bands.map(\.alpha).max() ?? 0, e = light.edge?.strength ?? 0
                    #expect(abs(a - glow) < 0.13)
                    #expect(abs(e - edge) < 0.05)
                    #expect(abs(light.lift - lift) < 0.2)
                    if let lens = light.lenses[.origin] {
                        #expect(abs(lens.text - text) < 0.3)
                        if let bend { #expect(abs(lens.bend - bend) < 0.2) }
                        (text, bend) = (lens.text, lens.bend)
                    }
                    (glow, edge, lift) = (a, e, light.lift)
                }
            }
        }
    }

    @Test func anAnswerForACardOutOfSightJustAppears() {
        let light = light(), log = Log()
        log.seen = false
        ask(light, reply: 0.5, log)
        run(light, from: 0, to: 4) { _ in #expect(light.edge == nil && light.lenses.isEmpty) }
        #expect(log.shown == [false] && light.isIdle)
    }

    @Test func aSecondQuestionKeepsTheLightThatIsThere() {
        let light = light(), log = Log()
        light.begin(.origin, on: 2, at: 0)
        run(light, from: 0, to: 1.5)
        let glow = light.bands[0].alpha
        light.begin(.similar, on: 1, at: 1.5)
        #expect(light.bands.count == 1 && light.bands[0].alpha == glow)
        light.answer(.origin, at: 1.6, seen: { true }, reveal: { log.shown.append($0) })
        run(light, from: 1.6, to: 5)
        #expect(log.shown == [true] && light.bands.count == 1 && light.bands[0].alpha > 0.4)
        light.answer(.similar, at: 5, seen: { true }, reveal: { log.shown.append($0) })
        run(light, from: 5, to: 9)
        #expect(log.shown == [true, true] && light.isIdle)
    }

    @Test func tryAgainWhileTheLightGoesOutDoesNotJump() {
        let light = light()
        light.begin(.origin, on: 2, at: 0)
        run(light, from: 0, to: 2.4)
        light.fail(.origin, at: 2.4)
        light.step(2.5)
        let before = light.bands
        light.begin(.origin, on: 2, at: 2.5)
        #expect(light.bands.first == before.first && light.bands.last?.alpha == 0)
        run(light, from: 2.5, to: 4)
        #expect(light.bands.count == 1 && light.bands[0].alpha > 0.45)
    }

    @Test func fiveQuickTapsAskOnce() {
        let light = light(), log = Log()
        for i in 0..<5 { light.begin(.origin, on: 2, at: Double(i) * 0.2) }
        light.answer(.origin, at: 1, seen: { true }, reveal: { log.shown.append($0) })
        run(light, from: 1, to: 6)
        #expect(log.shown == [true] && light.isIdle)
    }

    @Test func editModeGetsTheAnswerAtOnce() {
        for moment in [0.7, 2.0, 2.4, 2.7, 3.2] {
            let light = light(), log = Log()
            ask(light, reply: 0.5, log)
            run(light, from: 0, to: moment)
            light.handOver(at: moment)
            #expect(log.shown.count == 1)
            run(light, from: moment, to: moment + 0.8)
            #expect(log.shown.count == 1 && light.isIdle)
        }
    }

    @Test func aClosedAppKeepsTheAnswerAndTheLightComesBackForAnOpenQuestion() {
        for moment in [1.0, 2.2, 2.9] {
            let light = light(), log = Log()
            ask(light, reply: 0.5, log)
            light.begin(.similar, on: 1, at: 0.6)
            run(light, from: 0.6, to: moment)
            light.sleep()
            #expect(log.shown.count == 1 && light.bands.isEmpty && light.open.isEmpty)
            light.wake(at: 60)
            run(light, from: 60, to: 62)
            #expect(light.bands.count == 1 && light.bands[0].alpha > 0.45)
            light.sleep()
            light.answer(.similar, at: 70, seen: { true }, reveal: { log.shown.append($0) })
            light.wake(at: 80)
            #expect(log.shown.last == false && log.shown.count == 2 && light.isIdle)
        }
    }

    @Test func aQuestionThatAlreadyWaitedInEditModeOpensAsSoonAsItsAnswerIsThere() {
        let light = light(), log = Log()
        var opened = 0.0
        light.begin(.origin, on: 2, at: 0, waited: true)
        light.answer(.origin, at: 0.3, seen: { true }, reveal: { log.shown.append($0) })
        run(light, from: 0.3, to: 3) { now in if opened == 0, !log.shown.isEmpty { opened = now } }
        #expect(log.shown == [true] && opened < 0.65)
    }

    private func opened(_ lens: LightLens, at away: CGFloat) -> (shown: CGFloat, bend: CGFloat) {
        let reach = lens.reach(in: CGSize(width: 327, height: 470)), k = min(1, away / reach)
        return ((1 - OpeningCurve.smooth(away, reach - LightLens.soft, reach)) * lens.text,
                away / lens.zoom * (1 + lens.bend * (0.30 * pow(k, 5) + 0.02)) - away)
    }

    @Test func theLensMovesAsInTheApprovedMockUp() {
        for kind in [LightShow.Kind.full, .late, .brief] {
            let show = LightShow(id: 1, kind: kind, began: 0, setOff: 0, carries: true)
            let start = kind == .full ? 0.72 : kind == .late ? 0.42 : 0.18
            for (r, shown, bend) in [(0.15, 0.09, 36.9), (0.20, 0.62, 15.8), (0.25, 1.0, 8.9), (0.35, 1.0, 4.6)] {
                let now = opened(show.look(at: start + r).lens, at: 130)
                #expect(abs(now.shown - shown) < 0.12 && abs(now.bend - bend) < 3)
            }
        }
    }

    @Test func textBendsTheSameAnywhereOnTheCard() {
        let card = CGSize(width: 327, height: 470), above = LightLens.above
        let light = light()
        #expect(light.head == 0)
        let tab = LightLens.centre(of: CGRect(x: 24, y: 31, width: 285, height: 96), in: card, under: light.head, low: false)
        light.apart = true
        let pile = LightLens.centre(of: CGRect(x: 24, y: 73, width: 285, height: 96), in: card, under: light.head, low: false)
        let foot = LightLens.centre(of: CGRect(x: 24, y: 380, width: 285, height: 66), in: card, under: light.head, low: true)
        #expect(tab == CGPoint(x: 139.5, y: -above) && pile == tab && foot == tab)
        let tiles = LightLens.centre(of: CGRect(x: 24, y: 300, width: 285, height: 140), in: card, under: light.head, low: false)
        #expect(tiles.y == 73 - 300 - above)
    }

    @Test func theCardIsNeverEmptyForLongWhileTheTextOpens() {
        let show = LightShow(id: 1, kind: .full, began: 0, setOff: 3, carries: true)
        let faint = stride(from: 0.5, to: 1.2, by: 0.005).filter {
            let lens = show.look(at: 3 + $0).lens
            return max(lens.label, opened(lens, at: 45).shown) < 0.25
        }
        #expect(Double(faint.count) * 0.005 < 0.12)
    }

    @Test func reduceMotionHasNoLensNoEdgeAndNoSway() {
        let light = light(), log = Log()
        light.setCalm(true, at: 0)
        ask(light, reply: 0.5, log)
        run(light, from: 0, to: 4) { _ in
            #expect(light.edge == nil && light.lenses.isEmpty && light.lift == 0)
            #expect(light.bands.allSatisfy { $0.sway == 0 && $0.place == 0 })
        }
        #expect(log.shown == [false] && light.isIdle)
    }

    @Test func reduceMotionTurnedOnHalfwayEndsTheShow() {
        let light = light(), log = Log()
        ask(light, reply: 0.5, log)
        run(light, from: 0, to: 2.2)
        light.setCalm(true, at: 2.2)
        #expect(log.shown == [false])
        run(light, from: 2.2, to: 3)
        #expect(light.isIdle)
    }

    @Test func theLensIsPlainAtTheEndAndReachesAllTheText() {
        #expect(LightLens().isClear)
        for card in [CGSize(width: 327, height: 470), CGSize(width: 345, height: 560), CGSize(width: 392, height: 640)] {
            #expect(LightLens().reach(in: card) - LightLens.soft >= hypot(card.width / 2 - 24, card.height - 24))
        }
        for kind in [LightShow.Kind.full, .late, .brief] {
            let show = LightShow(id: 1, kind: kind, began: 0, setOff: 3, carries: true)
            #expect(show.look(at: show.restsAt).lens.isClear)
            #expect(show.look(at: show.restsAt).lens.label == 0)
        }
    }
}
