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
            PilePose.front(2, of: plan, lift: p, at: 2, chosen: 2, scroll: 40, pull: 0, calm: calm)
        }
        let rest = plan.rest(2), low = pose(0.0001), high = pose(1)
        #expect(abs(low.middle.y - (rest.middle.y - 40)) < 0.2 && abs(low.scale - PilePlan.small) < 0.001)
        #expect(abs(low.lean - rest.lean) < 0.01 && low.shown == 1)
        #expect(high == PilePose(middle: plan.open, scale: 1, lean: 0, shown: 1))
        #expect(pose(0).shown == 0)
        #expect(pose(0.5, calm: true).middle == plan.open)
    }

    @Test func aCardIsNeverInTwoPlaces() {
        for index in 0..<6 {
            #expect(PilePose.kept(index, chosen: 1, lift: 0, calm: false) == 1)
            for lift in [0.01, 0.4, 1] as [CGFloat] {
                #expect(PilePose.kept(index, chosen: 1, lift: lift, calm: false) == (index < 3 ? 0 : 1))
                #expect(front(index, chosen: 1, lift: lift).shown == (index < 3 ? 1 : 0))
            }
        }
    }

    private func front(_ index: Int, chosen: Int, lift: CGFloat = 1, at: CGFloat? = nil, calm: Bool = false) -> PilePose {
        PilePose.front(index, of: plan, lift: lift, at: at ?? CGFloat(chosen), chosen: chosen, scroll: 40, pull: 0, calm: calm)
    }

    private func sides(_ pose: PilePose) -> (left: CGFloat, right: CGFloat) {
        (pose.middle.x - plan.box.width * pose.scale / 2, pose.middle.x + plan.box.width * pose.scale / 2)
    }

    @Test(arguments: [false, true]) func theNextAndThePreviousCardWaitAtTheEdges(calm: Bool) {
        for chosen in 1...4 {
            let left = front(chosen - 1, chosen: chosen, calm: calm), right = front(chosen + 1, chosen: chosen, calm: calm)
            #expect(abs(sides(left).right - 12) < 0.01 && abs(sides(right).left - 363) < 0.01)
            #expect(left.shown == 1 && right.shown == 1 && left.lean == 0 && right.middle.y == plan.open.y)
        }
        let seen = { chosen in (0..<6).filter { front($0, chosen: chosen, calm: calm).shown > 0 } }
        #expect(seen(0) == [0, 1] && seen(5) == [4, 5] && seen(2) == [1, 2, 3])
    }

    @Test func aSwipePullsTheWaitingCardInUnderTheFinger() {
        let track = opened(2)
        track.cards.step = plan.step
        let from = (1...3).map { front($0, chosen: 2).middle.x }
        track.cards.grab(.across)
        for finger in stride(from: CGFloat(0), through: -plan.step, by: -23) {
            track.cards.drag(finger)
            let now = (1...3).map { front($0, chosen: 2, at: track.cards.at) }
            for (a, b) in zip(from, now) where b.shown > 0 { #expect(abs(b.middle.x - a - finger) < 0.01) }
            #expect(now[1].shown == 1 && now[2].shown == 1)
            #expect(abs(sides(now[2]).left - sides(now[1]).right - PilePlan.between) < 0.01)
        }
    }

    @Test func pastTheEndTheCardGivesALittleAndComesBack() {
        for (index, way) in [(0, CGFloat(1)), (5, -1)] {
            let track = opened(index)
            track.cards.step = plan.step
            track.cards.grab(.across)
            track.cards.drag(way * 200)
            let moved = front(index, chosen: index, at: track.cards.at).middle.x - plan.open.x
            #expect(moved * way > 20 && moved * way < 40)
            track.cards.letGo(way * 900)
            #expect(track.cards.section == index && track.cards.across.goal == CGFloat(index))
        }
    }

    @Test(arguments: [0.03, 0.3, 0.7, 0.98]) func lettingGoOfASwipeMakesNothingJump(share: CGFloat) {
        for (from, to) in [(2, 3), (2, 1), (0, 1), (5, 4)] {
            let at = CGFloat(from) + CGFloat(to - from) * share
            for index in 0..<6 {
                let before = front(index, chosen: from, at: at), after = front(index, chosen: to, at: at)
                let seen = { (pose: PilePose) in pose.shown > 0 && sides(pose).left < 375 && sides(pose).right > 0 }
                #expect(seen(before) == seen(after))
                if seen(before) { #expect(before == after) }
            }
        }
    }

    @Test func theNeighboursGoSidewaysFirstAndLineUpLast() {
        for index in [1, 3] {
            let home = front(index, chosen: 2, lift: 0.00001).middle, side = front(index, chosen: 2).middle
            for p in stride(from: CGFloat(0.1), through: 0.9, by: 0.1) {
                let now = front(index, chosen: 2, lift: p).middle
                #expect((now.x - home.x) / (side.x - home.x) > p + 0.05)
                #expect((now.y - home.y) / (side.y - home.y) < p - 0.05)
            }
        }
    }

    @Test func aTapOnAWaitingCardGoesToItAndATapElsewhereDoesNot() {
        #expect(plan.beside(2, at: CGPoint(x: 370, y: 200)) == 3 && plan.beside(2, at: CGPoint(x: 5, y: 200)) == 1)
        #expect(plan.beside(0, at: CGPoint(x: 5, y: 200)) == nil && plan.beside(5, at: CGPoint(x: 370, y: 200)) == nil)
        #expect(plan.beside(2, at: CGPoint(x: 370, y: -30)) == nil && plan.beside(2, at: CGPoint(x: 180, y: 540)) == nil)
    }

    @Test func aWaitingCardMakesRoomForTheLightUntilItIsPulledIn() {
        #expect(PilePose.room(3, at: 2, lift: 1) == 1 && PilePose.room(1, at: 2, lift: 1) == 1)
        #expect(PilePose.room(2, at: 2, lift: 1) == 0 && PilePose.room(3, at: 2.5, lift: 1) == 0)
        #expect(PilePose.room(3, at: 2, lift: 0.5) == 0)
        #expect(PilePose.room(0, at: -0.16, lift: 1) == 0)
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

    @Test func theTextOfACardGoesBeforeTheCardReachesTheWord() {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 6, pages: 0)
        track.fit(plan.reach)
        for i in plan.texts.indices {
            for scroll in stride(from: CGFloat(0), through: plan.reach, by: 37) {
                track.scroll.jump(to: scroll)
                let pose = track.smallPose(i, on: plan, calm: false), band = PileEdge.band(on: pose, box: plan.box)
                func page(_ p: UnitPoint) -> CGPoint {
                    let x = (p.x - 0.5) * (plan.box.width - 2 * PileEdge.inset), y = (p.y - 0.5) * (plan.box.height - 2 * PileEdge.inset)
                    let a = pose.lean * .pi / 180
                    return CGPoint(x: pose.middle.x + pose.scale * (x * cos(a) - y * sin(a)), y: pose.middle.y + pose.scale * (x * sin(a) + y * cos(a)))
                }
                #expect(abs(page(band.start).y - PileEdge.wordsGone) < 0.01 && abs(page(band.end).y - PileEdge.wordsClear) < 0.01)
                #expect(abs(page(band.start).x - page(band.end).x) < 0.01)
            }
        }
    }

    @Test func atRestNoTextIsFadedAndNoOpenCardIsCovered() {
        #expect(PileEdge.words(at: PilePlan.top + WordCards.notePad * PilePlan.small) > 0.98)
        #expect(PileEdge.end <= PilePlan.drop)
        #expect(PileEdge.reaches(PilePose(middle: plan.rest(0).middle, scale: PilePlan.small, lean: -3, shown: 1), box: plan.box))
        #expect(!PileEdge.reaches(PilePose(middle: plan.rest(1).middle, scale: PilePlan.small, lean: 2.5, shown: 1), box: plan.box))
    }

    @Test func aCardHasAllItsTextBackBeforeItIsOpen() {
        #expect(PileEdge.words(lift: 0) == 1 && PileEdge.words(lift: 1 - PileTrack.hint) == 0)
        #expect(PileEdge.words(lift: 0, beside: true) == 1 && PileEdge.words(lift: 1, beside: true) == 0)
    }

    @Test func theTextOfTheCardBesideStaysAwayUntilTheCardIsAtTheEdge() {
        for lift in stride(from: CGFloat(0.01), through: 1, by: 0.01) where PileEdge.words(lift: lift, beside: true) < 0.95 {
            let card = PilePose.front(1, of: plan, lift: lift, at: 2, chosen: 2, scroll: 200, pull: 0, calm: false)
            let textEnds = card.middle.x + (WordCards.sideLead + WordCards.readingWidth - plan.box.width / 2) * card.scale
            #expect(textEnds < 20)
        }
    }

    @Test func aTappedCardStartsWhereTheSmallCardIs() {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 6, pages: 0)
        track.fit(plan.reach)
        track.scroll.jump(to: 180)
        track.cards.jump(to: 2)
        track.lift.jump(to: 0.0001)
        let small = track.smallPose(2, on: plan, calm: false), front = track.frontPose(2, on: plan, calm: false)
        #expect(abs(small.middle.x - front.middle.x) < 0.1 && abs(small.middle.y - front.middle.y) < 0.1)
        #expect(abs(small.scale - front.scale) < 0.001 && abs(small.lean - front.lean) < 0.001)
    }

    @Test func theFadesLeaveOnlyWhenNoOtherCardIsUnderTheWord() {
        #expect(PileEdge.covers(lift: 0) == 1 && PileEdge.covers(lift: 1) == 0)
        for lift in stride(from: CGFloat(0), through: 1, by: 0.01) where PileEdge.covers(lift: lift) < 1 {
            #expect(PileMove.aside(0, from: 2, lift: lift, lean: 3).gone > 0.999)
            for (index, side) in [(1, CGFloat(-1)), (3, 1)] {
                let card = PilePose.front(index, of: plan, lift: lift, at: 2, chosen: 2, scroll: 0, pull: 0, calm: false)
                let inner = card.middle.x - side * plan.box.width * card.scale / 2
                #expect((side < 0 ? inner : plan.page.width - inner) < WordCards.margin + 8)
            }
        }
        #expect(PileEdge.covers(lift: 1 - PileTrack.hint) > 0.8)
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
                              pull: track.pull.value, calm: false).middle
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
        #expect((0..<6).allSatisfy { aside($0, 0) == .still } && (1...3).allSatisfy { aside($0, 0.7) == .still })
        #expect(aside(0, 0.5).down == -230 && aside(4, 0.5).down == 230 && aside(5, 0.5).down == 230)
        #expect(aside(4, 0.2).gone == 0 && abs(aside(4, 0.5).gone - 0.5) < 0.001 && aside(4, 0.81).gone == 1)
        #expect(abs(aside(4, 1).lean - 1.8) < 0.001)
    }

    @Test func aPulledCardLeavesItsNeighboursAtTheEdges() {
        let track = opened(2)
        track.dragBack(400)
        for index in [0, 4, 5] { #expect(track.move(index, lean: 3).gone == 1) }
        #expect(sides(front(1, chosen: 2, lift: track.lift.value)).right < 24)
        #expect(sides(front(3, chosen: 2, lift: track.lift.value)).left > 351)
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
            if PilePose.isNear(i, track.cards.section), track.lift.value > 0 {
                let front = PilePose.front(i, of: plan, lift: track.lift.value, at: track.cards.at, chosen: track.cards.section, scroll: scroll,
                                           pull: track.pull.value, calm: false, left: track.left(of: i))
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
