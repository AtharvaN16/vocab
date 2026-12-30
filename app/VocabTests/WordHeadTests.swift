import SwiftUI
import Testing
@testable import Vocab

@MainActor struct WordHeadTests {
    private nonisolated static let words = ["Wry", "Sanguine", "Circumlocution", "Incomprehensibilities", "Antidisestablishmentarianism", "In the nick of time"]
    private nonisolated static let pages: [CGFloat] = [375, 393, 402, 440]

    private func ends(_ plan: HeadPlan, _ pose: HeadPose) -> (left: CGFloat, right: CGFloat) {
        let glyph = 28.5 * HeadPlan.beside(pose.size).zoom / 2
        return (pose.left, plan.speaker(beside: pose).x + glyph)
    }

    @Test func aShortWordIs48PointsAnd24InTheHeader() {
        let plan = HeadPlan("Sanguine", page: 375)
        #expect(plan.large == 48 && plan.small == 24)
        #expect(plan.pose(rise: 0).baseline == HeadPlan.base && plan.pose(rise: 1).baseline == HeadPlan.dock)
    }

    @Test(arguments: words, pages) func theWordAndItsSpeakerStandInTheMiddleAndFit(word: String, page: CGFloat) {
        let plan = HeadPlan(word, page: page)
        for rise in [0, 1] as [CGFloat] {
            let (left, right) = ends(plan, plan.pose(rise: rise)), room = rise == 0 ? HeadPlan.side : HeadPlan.besideKeys
            #expect(abs(left + right - page) < 0.5)
            #expect(left >= room - 0.5 && right <= page - room + 0.5)
        }
    }

    @Test(arguments: words, pages) func onItsWayUpTheWordNeverTouchesTheKeys(word: String, page: CGFloat) {
        let plan = HeadPlan(word, page: page), key = Theme.headerButton
        for scroll in stride(from: CGFloat(0), through: 130, by: 1) {
            let pose = plan.pose(rise: HeadPlan.rise(scroll: scroll, lift: 0)), (left, right) = ends(plan, pose)
            for (middle, near) in [(CGFloat(42), left), (page - 42, right)] {
                let top = pose.baseline - 0.75 * pose.size, down = max(0, top + 46)
                let across = max(0, middle < page / 2 ? near - middle : middle - near)
                #expect(hypot(across, down) > key / 2 + 4)
            }
        }
    }

    @Test func theWordLeavesAtTheSpeedOfTheFingerAndNeverTurnsBack() {
        let plan = HeadPlan("Sanguine", page: 375)
        func baseline(_ scroll: CGFloat) -> CGFloat { plan.pose(rise: HeadPlan.rise(scroll: scroll, lift: 0)).baseline }
        #expect(abs(baseline(0) - baseline(1) - 1) < 0.05)
        for scroll in stride(from: CGFloat(0), through: 129, by: 1) { #expect(baseline(scroll + 1) <= baseline(scroll) + 0.001) }
        #expect(HeadPlan.rise(scroll: HeadPlan.way, lift: 0) == 1 && HeadPlan.rise(scroll: 900, lift: 0) == 1)
        #expect(HeadPlan.rise(scroll: 900, lift: 1) == 0)
    }

    @Test func theLongerTheWordTheSmallerItsSpeakerButNeverTiny() {
        #expect(abs(HeadPlan.beside(48).zoom - 1.2) < 0.001 && HeadPlan.beside(24).zoom == 0.7 && HeadPlan.beside(12).zoom == 0.7)
    }

    @Test func withReduceMotionTheWordFadesBetweenItsTwoPlaces() {
        let track = PileTrack(cards: CardTrack())
        track.scroll.jump(to: 300)
        #expect(track.rise(calm: true) == 1 && track.headShown(calm: true) == 1)
        track.lift.set(0.4)
        #expect(track.rise(calm: true) == 0 && track.headShown(calm: true) == 0)
        track.lift.set(1)
        #expect(track.rise(calm: true) == 0 && track.headShown(calm: true) == 1)
    }

    private func opening(_ plan: HeadPlan, scroll: CGFloat) async -> (PageOpening, PileTrack) {
        let opening = PageOpening(), track = PileTrack(cards: CardTrack())
        opening.prepare(from: PageOpening.Origin(card: CGRect(x: 24, y: 174, width: 327, height: 458), titleSize: 40), calm: false, style: .pile)
        track.head = plan
        track.headTop = 120
        track.first = CGRect(x: -18, y: 153, width: 327, height: 470)
        opening.settle(PageOpening.Landing(card: track.first, scale: PilePlan.small, lean: -3, holds: true))
        if let head = track.headPose { opening.settle(head: head) }
        await opening.takeOff(wordFits: true) { true }
        for _ in 0..<100 where opening.stage != .page {
            opening.finish()
            try? await Task.sleep(for: .milliseconds(10))
        }
        track.scroll.jump(to: scroll)
        opening.landing = { track.landing }
        opening.close {}
        return (opening, track)
    }

    @Test func theWordFliesFromTheDeckToItsPlaceAndBackFromTheHeader() async throws {
        let plan = HeadPlan("Sanguine", page: 375)
        let (opening, _) = await opening(plan, scroll: 300)
        #expect(opening.flies && opening.late && !opening.stays)
        let from = try #require(opening.wordPose(open: 1, grip: 0)), deck = try #require(opening.wordPose(open: 0, grip: 0))
        #expect(from == HeadPose(left: plan.pose(rise: 1).left, baseline: 120 + HeadPlan.dock, size: 24))
        #expect(deck.left == 56 && deck.size == 40 && abs(deck.baseline - 244.2) < 0.5)
    }

    @Test func aPageClosedAtItsTopKeepsTheTextOfTheCard() async {
        let (opening, _) = await opening(HeadPlan("Sanguine", page: 375), scroll: 0)
        #expect(opening.stays && !opening.late)
    }

    @Test func aSmallCardOnItsWayFromTheDeckStartsAsTheDeckCard() {
        let plan = PilePlan(page: CGSize(width: 375, height: 570), box: CGSize(width: 327, height: 470), texts: [137, 200, 113])
        let deal = PilePose.Deal(open: 0, grip: 0, slide: -42, rise: -21, growth: 12, carried: true)
        let start = PilePose.dealt(0, to: plan.rest(0), deal)
        #expect(start.scale == 1 && start.lean == 0 && start.middle.x == plan.rest(0).middle.x + 42 && start.shown == 0)
        #expect(PilePose.dealt(1, to: plan.rest(1), .done) == PilePose(middle: plan.rest(1).middle, scale: PilePlan.small, lean: 2.5, shown: 1))
    }
}
