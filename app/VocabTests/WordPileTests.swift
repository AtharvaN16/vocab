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
        #expect(PilePose.kept(1, lift: 0, at: 1, calm: false) == 1)
        #expect(PilePose.kept(1, lift: 0.01, at: 1, calm: false) == 0)
        #expect(PilePose.kept(1, lift: 1, at: 1.5, calm: false) == 0.5)
        #expect(PilePose.kept(3, lift: 1, at: 1, calm: false) == 1)
    }

    @Test func thePileFollowsTheOpenCard() {
        #expect(plan.follow(0, from: 0) == nil)
        #expect(plan.follow(5, from: 0) == plan.reach)
        #expect(plan.follow(0, from: plan.reach) == 0)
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
