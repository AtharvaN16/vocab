import SwiftUI
import Testing
@testable import Vocab

@MainActor struct WordPileTests {
    private let plan = PilePlan(page: CGSize(width: 375, height: 558), box: CGSize(width: 327, height: 470), texts: [137, 200, 113, 160, 160, 260])

    @Test func eachCardShowsItsTextAndThenTheNextOneLiesOnIt() {
        let tops = plan.texts.indices.map { plan.rest($0).middle.y - 470 * PilePlan.small / 2 }
        #expect(abs(tops[0] - PilePlan.top) < 0.01)
        for (i, text) in plan.texts.dropLast().enumerated() {
            #expect(tops[i + 1] - tops[i] >= PilePlan.least - 0.01)
            #expect(tops[i + 1] - tops[i] >= text * PilePlan.small)
        }
    }

    @Test func aCardRestsOnWholePointsSoItDoesNotSnapWhenItLands() {
        for i in plan.texts.indices {
            let left = plan.rest(i).middle.x - plan.box.width / 2
            #expect(abs(left - left.rounded()) < 0.0001)
        }
    }

    @Test func theFirstCardLeavesRoomForThePronunciation() {
        let first = plan.rest(0), half = plan.box.width * PilePlan.small / 2
        let corner = PilePlan.top - half * sin(abs(first.lean) * .pi / 180)
        #expect(corner > -4)
    }

    @Test func theLastCardCanBeScrolledFree() {
        let last = plan.rest(5).middle.y + 470 * PilePlan.small / 2 - plan.reach
        #expect(abs(last - (558 - PilePlan.foot)) < 0.01)
        #expect(PilePlan(page: plan.page, box: plan.box, texts: [100]).reach == 0)
    }

    @Test func aCardGrowsFromItsPlaceToTheMiddle() {
        func pose(_ p: CGFloat, calm: Bool = false) -> PilePose {
            PilePose.front(2, of: plan, lift: p, at: 2, chosen: 2, scroll: 40, pull: 0, step: 351, calm: calm)
        }
        let rest = plan.rest(2), low = pose(0.0001), high = pose(1)
        #expect(abs(low.middle.y - (rest.middle.y - 40)) < 0.2 && abs(low.scale - PilePlan.small) < 0.001)
        #expect(abs(low.lean - rest.lean) < 0.01 && low.shown == 1)
        #expect(high == PilePose(middle: plan.open, scale: 1, lean: 0, shown: 1))
        #expect(pose(0).shown == 0)
        #expect(pose(0.5, calm: true).middle == plan.open)
    }

    @Test func aCardIsNeverInTwoPlaces() {
        #expect(PilePose.kept(1, chosen: 1, lift: 0, at: 1, calm: false) == 1)
        #expect(PilePose.kept(1, chosen: 1, lift: 0.01, at: 1, calm: false) == 0)
        #expect(PilePose.kept(3, chosen: 1, lift: 1, at: 1, calm: false) == 1)
    }

    @Test(arguments: [0.51, 0.75, 1, 1.25, 1.49]) func aSwipeShowsNoSmallCopyOfTheOpenCard(at: CGFloat) {
        #expect(PilePose.kept(1, chosen: 1, lift: 1, at: at, calm: false) == 0)
        #expect(PilePose.kept(1, chosen: 1, lift: 0.4, at: at, calm: false) == 0)
        #expect(PilePose.kept(2, chosen: 1, lift: 0.4, at: at, calm: false) == min(1, 2 - at))
    }

    @Test func thePileFollowsTheOpenCard() {
        #expect(plan.follow(0, from: 0) == nil)
        #expect(plan.follow(5, from: 0) == plan.reach)
        #expect(plan.follow(0, from: plan.reach) == 0)
    }

    @Test func aCardThatWasSwipedToGoesBackBelowTheFade() {
        func top(_ i: Int) -> CGFloat { plan.rest(i).middle.y - 470 * PilePlan.small / 2 }
        for i in plan.texts.indices {
            for scroll in stride(from: CGFloat(0), through: plan.reach, by: 7) {
                let after = plan.follow(i, from: scroll) ?? scroll
                #expect(top(i) - after >= PileEdge.clear || after == 0)
            }
        }
    }

    @Test func theFadeUnderTheWordIsShortAtRestAndLongInAScroll() {
        let start = PileEdge.calm - PileEdge.line
        #expect(start + PileEdge.soft(hidden: 0, lift: 0) <= PilePlan.top)
        #expect(PileEdge.soft(hidden: -40, lift: 0) == PileEdge.near)
        #expect(PileEdge.soft(hidden: PileEdge.grown, lift: 0) == PileEdge.far)
        #expect(PileEdge.soft(hidden: 900, lift: 0) == PileEdge.far)
        let steps = stride(from: CGFloat(0), through: PileEdge.grown, by: 5).map { PileEdge.soft(hidden: $0, lift: 0) }
        #expect(zip(steps, steps.dropFirst()).allSatisfy { $0 < $1 && $1 - $0 < 8 })
    }

    @Test func theFadeUnderTheWordNeverCoversAnOpenCard() {
        let start = PileEdge.calm - PileEdge.line
        #expect(start + PileEdge.soft(hidden: 400, lift: 1) <= PilePlan.drop)
        #expect(PileEdge.soft(hidden: 400, lift: 1 - PileTrack.hint) == PileEdge.near)
    }

    @Test(arguments: [CGFloat(0), 34]) func theFadeAtTheBottomLeavesTheLastCardAndTheOpenCardClear(under: CGFloat) {
        let bar = PileEdge.bar(under: under), near = PileEdge.foot(under: under) - bar, last = plan.rest(5), half = plan.box.width * PilePlan.small / 2
        let edge = last.middle.y + 470 * PilePlan.small / 2 - plan.reach + half * sin(abs(last.lean) * .pi / 180)
        let bottom = plan.page.height + under - bar
        #expect(bottom - PileEdge.soft(near: near, hidden: 0, lift: 0) >= edge - 2)
        #expect(bottom - PileEdge.soft(near: near, hidden: 400, lift: 1) >= plan.open.y + plan.box.height / 2)
        #expect(PileEdge.soft(near: near, hidden: 400, lift: 0) == PileEdge.far)
    }

    @Test func aPulledCardGoesBackAndAShortPullDoesNot() {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 6, pages: 0)
        track.open(3)
        #expect(track.isOpen && track.cards.section == 3)
        track.dragBack(60)
        track.letBack(0)
        #expect(track.isOpen && track.ticks == 0)
        track.dragBack(PileTrack.line + 10)
        #expect(track.ticks == 1)
        track.letBack(0)
        #expect(!track.isOpen && track.lift.goal == 0)
        track.open(1)
        track.dragBack(40)
        track.letBack(PileTrack.flick + 100)
        #expect(!track.isOpen && track.ticks == 2)
    }

    private func opened(_ index: Int) -> PileTrack {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 6, pages: 0)
        track.open(index)
        track.lift.set(1)
        return track
    }

    private func place(_ track: PileTrack) -> CGPoint {
        let index = track.cards.section
        return PilePose.front(index, of: plan, lift: track.lift.value, at: track.cards.at, chosen: index, scroll: track.scroll.value,
                              pull: track.pull.value, step: 351, calm: false).middle
    }

    @Test func aPulledCardMovesExactlyAsFarAsTheFinger() {
        for index in plan.texts.indices {
            for finger in [20, 110, 150] as [CGFloat] {
                let track = opened(index), from = place(track).y
                track.dragBack(finger)
                #expect(abs(place(track).y - from - finger) < 0.01)
            }
        }
    }

    @Test func aPullWhileTheCardStillOpensStartsWhereTheCardIs() {
        let track = opened(3)
        track.lift.set(0.8)
        let from = place(track).y
        track.dragBack(1)
        #expect(abs(place(track).y - from) <= 1)
        #expect(track.lift.value == 0.8 && track.lift.goal > 0.99)
    }

    @Test func aTapOnACardOnItsWayBackStartsWhereTheCardIs() {
        let track = opened(1)
        track.dragBack(150)
        track.letBack(600)
        track.lift.set(0.2)
        track.pull.set(33)
        let from = place(track).y
        track.open(1)
        #expect(abs(place(track).y - from) < 0.01)
        #expect(track.isOpen && track.pull.goal == 0 && track.lift.goal == 1)
    }

    @Test func aPullThatTheSystemStopsLeavesTheCardOpen() {
        let track = opened(2)
        track.dragBack(PileTrack.line + 30)
        track.stay()
        #expect(track.isOpen && track.lift.goal == 1 && track.pull.goal == 0)
        track.letBack(0)
        #expect(track.isOpen)
    }

    @Test func theCardAroundAddHasRoomForTheWiderTitleGap() {
        let plain = CardPose.fitting([nil, 1], focus: 1, floor: 181, ceiling: -168)
        let pile = CardPose.fitting([nil, 1], focus: 1, floor: 181, ceiling: -168, gap: CardPose.titleGap)
        #expect(pile.height - plain.height == CardPose.titleGap - CardPose.labelGap)
    }

    @Test func theOtherCardsMakeRoomUpAndDownAndLeave() {
        func aside(_ i: Int, _ p: CGFloat) -> PileMove { .aside(i, from: 2, lift: p, lean: 3) }
        #expect((0..<6).allSatisfy { aside($0, 0) == .still } && aside(2, 0.7) == .still)
        #expect(aside(0, 0.5).down == -230 && aside(1, 0.5).down == -230)
        #expect(aside(3, 0.5).down == 230 && aside(5, 0.5).down == 230)
        #expect(aside(3, 0.2).gone == 0 && abs(aside(3, 0.5).gone - 0.5) < 0.001 && aside(3, 0.81).gone == 1)
        #expect(abs(aside(3, 1).lean - 1.8) < 0.001)
    }

    @Test func aPulledCardIsAloneOnThePage() {
        let track = opened(2)
        track.dragBack(400)
        for index in [0, 1, 3, 4, 5] { #expect(track.move(index, lean: 3).gone == 1) }
    }

    @Test func anotherCardTappedOnTheWayBackMakesNothingJump() {
        let track = opened(1)
        track.fit(plan.reach)
        track.scroll.set(40)
        track.dragBack(150)
        track.letBack(600)
        track.lift.set(0.3)
        track.pull.set(20)
        func seen(_ i: Int) -> [CGFloat] {
            let rest = plan.rest(i), move = track.move(i, lean: rest.lean), scroll = track.scroll.value
            if i == track.cards.section, track.lift.value > 0 {
                let front = PilePose.front(i, of: plan, lift: track.lift.value, at: track.cards.at, chosen: i, scroll: scroll,
                                           pull: track.pull.value, step: 351, calm: false, left: track.left(of: i))
                return [front.middle.x, front.middle.y, 100 * front.scale, front.lean, 100 * front.shown, 100 * track.left(of: i).haze]
            }
            return [rest.middle.x + move.across, rest.middle.y - scroll + move.down, 100 * PilePlan.small * (1 + move.grow),
                    rest.lean + move.lean, 100 * (1 - move.gone), 100 * move.haze]
        }
        for next in [3, 0, 3] {
            let before = plan.texts.indices.map(seen)
            track.open(next, on: plan)
            track.settle.set(1)
            #expect(track.isOpen && track.cards.section == next && track.lift.goal == 1)
            for lift in [0, 0.0001] as [CGFloat] {
                track.lift.set(lift)
                for (a, b) in zip(before, plan.texts.indices.map(seen)) {
                    #expect(zip(a, b).allSatisfy { abs($0 - $1) < 0.2 })
                }
            }
            track.settle.set(0.5)
            track.lift.set(0.2)
            track.close()
        }
        track.settle.set(0)
        #expect(plan.texts.indices.allSatisfy { track.left(of: $0) == .still })
    }

    @Test func thePileMovesAtOnceBehindAnOpenCard() {
        let track = opened(0)
        track.fit(plan.reach)
        track.cards.jump(to: 5)
        track.follow(plan)
        #expect(track.scroll.value == plan.reach)
    }

    @Test func examplesTurnOneAtATimeAndStopAtTheEnds() {
        let track = ExampleTrack()
        track.fit(3)
        func swipe(_ d: CGFloat, _ speed: CGFloat = 0) {
            track.grab()
            track.drag(d)
            track.letGo(speed)
            track.at.jump(to: track.at.goal)
        }
        swipe(-20)
        #expect(track.page == 0)
        swipe(-40)
        #expect(track.page == 1)
        swipe(-900, -3000)
        #expect(track.page == 2)
        swipe(-900, -3000)
        #expect(track.page == 2)
        swipe(20, 600)
        #expect(track.page == 1)
        track.fit(1)
        #expect(track.page == 0 && track.at.value == 0)
    }

    @Test func aPullOnTheFirstExampleIsLeftToTheCard() {
        let track = ExampleTrack()
        track.area = 380...439
        #expect(!track.takes(-20, from: 400, tall: false))
        track.fit(3)
        #expect(track.takes(-20, from: 100, tall: false) && !track.takes(-20, from: 100, tall: true))
        #expect(!track.takes(20, from: 400, tall: false))
        track.turn(by: 1)
        #expect(track.takes(20, from: 400, tall: false) && !track.takes(20, from: 100, tall: false))
    }

    @Test func thePageLandsOnTheCardYouSee() {
        let track = PileTrack(cards: CardTrack())
        #expect(track.landing == nil)
        track.first = CGRect(x: 10, y: 100, width: 327, height: 470)
        track.front = CGRect(x: 24, y: 241, width: 327, height: 470)
        track.scroll.set(50)
        #expect(track.landing == PageOpening.Landing(card: CGRect(x: 10, y: 50, width: 327, height: 470), scale: PilePlan.small, lean: -3))
        track.open(0)
        #expect(track.landing == PageOpening.Landing(card: track.front))
    }

    @Test func antonymsOnTheirOwnCardOpenFromTheTop() {
        let light = GenerateLight(live: false)
        #expect(light.isLow(.opposite) && !light.isLow(.similar))
        light.apart = true
        #expect(!light.isLow(.opposite) && light.isLow(.examples(0)))
    }

    @Test func greyTilesDifferByTheirInkAndFillVisibly() {
        let plain = WordTone.plain
        #expect(plain.on == plain.off && plain.onInk != plain.offInk)
        #expect(plain.filling(0) != Color(uiColor: UIColor(plain.dim)))
    }
}
