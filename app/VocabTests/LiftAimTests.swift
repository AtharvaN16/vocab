import SwiftData
import SwiftUI
import Testing
@testable import Vocab

@MainActor
struct LiftAimTests {
    private let screen: CGFloat = 812

    private func rows(_ count: Int) throws -> [PersistentIdentifier] {
        let context = try makeTestContext()
        return (0..<count).map { n in
            let collection = WordCollection(name: "\(n)")
            context.insert(collection)
            return collection.persistentModelID
        }
    }

    private func panel(_ ids: [PersistentIdentifier], follow: SheetFollow, drop: CollectDrop) {
        let top: CGFloat = 400
        drop.viewport = CGRect(x: 0, y: top, width: 375, height: screen - top)
        for (n, id) in ids.enumerated() {
            drop.frames[id] = CGRect(x: 16, y: top + 8 + 68 * CGFloat(n) - follow.scroll, width: 343, height: 60)
        }
    }

    private func held(at finger: CGPoint) throws -> LiftTracker {
        let lift = LiftTracker()
        lift.lift = CardLiftState(word: makeWord("loam", in: try makeTestContext()), grab: .zero, size: CGSize(width: 343, height: 500),
                                  home: CGPoint(x: 187, y: 350), start: CGPoint(x: 187, y: 300))
        lift.finger = finger
        lift.broken = true
        lift.up = true
        lift.rise = CardSlide.heldUp
        return lift
    }

    private func follow() -> SheetFollow {
        let follow = SheetFollow(peekHeight: 82, midShare: 0.44, formingTop: 20, rowsAt: 0.3)
        follow.screen = screen
        follow.begin()
        return follow
    }

    @Test func aQuickThrowUpGoesHome() {
        var flick = Flick()
        for n in 0..<4 { flick.add(CGPoint(x: 0, y: 700 - 10 * CGFloat(n)), at: 0.016 * Double(n)) }
        #expect(Flick.throwsBack(flick.speed(at: 0.05)))
        #expect(!Flick.throwsBack(flick.speed(at: 0.2)))
    }

    @Test func onlyTheLastMoveCounts() {
        var flick = Flick()
        for n in 0..<4 { flick.add(CGPoint(x: 0, y: 700 - 20 * CGFloat(n)), at: 0.016 * Double(n)) }
        flick.add(CGPoint(x: 0, y: 650), at: 0.064)
        #expect(!Flick.throwsBack(flick.speed(at: 0.065)))
    }

    @Test func aSidewaysOrDownwardMoveStillSaves() {
        #expect(!Flick.throwsBack(CGSize(width: 900, height: -600)))
        #expect(!Flick.throwsBack(CGSize(width: 0, height: 900)))
    }

    @Test func aLitRowHoldsPastItsBorder() throws {
        let ids = try rows(3)
        let drop = CollectDrop()
        panel(ids, follow: follow(), drop: drop)
        let border = CGPoint(x: 187, y: 400 + 8 + 68 + 2)
        #expect(drop.target(at: border) == ids[1])
        #expect(drop.target(at: border, holding: ids[0]) == ids[0])
        #expect(drop.target(at: CGPoint(x: 187, y: border.y + 12), holding: ids[0]) == ids[1])
    }

    @Test func theListRollsAtItsEdgeWithoutTicks() throws {
        let ids = try rows(9)
        let follow = follow()
        let drop = CollectDrop()
        let lift = try held(at: CGPoint(x: 187, y: 800))
        var now: CFTimeInterval = 10
        for _ in 0..<180 {
            panel(ids, follow: follow, drop: drop)
            lift.aim(at: now, drop: drop, follow: follow, reduce: false)
            if follow.scroll > 0, now - lift.rolledAt < CardSlide.rollRest { #expect(lift.hovers == 0) }
            now += 1.0 / 60
        }
        #expect(abs(follow.scroll - (8 + 68 * 9 - 8 + 8 - (screen - 8 - 400))) < 1)
        #expect(drop.hover == ids[8])
        #expect(lift.hovers == 1)
        lift.finger = CGPoint(x: 187, y: 404)
        for _ in 0..<180 {
            panel(ids, follow: follow, drop: drop)
            lift.aim(at: now, drop: drop, follow: follow, reduce: false)
            now += 1.0 / 60
        }
        #expect(follow.scroll == 0)
    }

    @Test func aShortListStandsStill() throws {
        let ids = try rows(3)
        let follow = follow()
        let drop = CollectDrop()
        let lift = try held(at: CGPoint(x: 187, y: 800))
        for n in 0..<60 {
            panel(ids, follow: follow, drop: drop)
            lift.aim(at: 10 + Double(n) / 60, drop: drop, follow: follow, reduce: false)
        }
        #expect(follow.scroll == 0 && drop.hover == nil)
    }

    @Test func aDroppedCardStopsAiming() throws {
        let ids = try rows(3)
        let follow = follow()
        let drop = CollectDrop()
        panel(ids, follow: follow, drop: drop)
        let lift = try held(at: CGPoint(x: 187, y: 430))
        lift.lift?.goal = LiftGoal(point: .zero, scale: 1, dissolves: true)
        lift.aim(at: 10, drop: drop, follow: follow, reduce: false)
        lift.aim(at: 11, drop: drop, follow: follow, reduce: false)
        #expect(drop.hover == nil && lift.hovers == 0)
    }

    @Test func theRowTakesTheCardFromWhereItIs() throws {
        let ids = try rows(2)
        let drop = CollectDrop()
        #expect(drop.scale(of: ids[0]) == 1)
        drop.hover = ids[0]
        #expect(drop.scale(of: ids[0]) == CardSlide.rowHeld && drop.scale(of: ids[1]) == 1)
        drop.give = CardSlide.rowTaken
        drop.taken = ids[0]
        drop.hover = nil
        #expect(drop.scale(of: ids[0]) == CardSlide.rowTaken && drop.scale(of: ids[1]) == 1)
    }

    @Test func thePanelGrowsToFiveAndAHalfRows() {
        let follow = follow()
        #expect(follow.height(screen: screen) == screen * 0.44)
        follow.fit(rows: 3, step: 68)
        #expect(follow.height(screen: screen) == screen * 0.44)
        follow.fit(rows: 5, step: 68)
        #expect(follow.height(screen: screen) == CGFloat(436))
        follow.fit(rows: 12, step: 68)
        #expect(follow.height(screen: screen) == CGFloat(470))
    }

    @Test func theLowerEdgeFadesOnlyWhileRowsWaitBelow() {
        let follow = follow()
        follow.fit(rows: 5, step: 68)
        #expect(follow.below(seen: follow.height(screen: screen)) == 0)
        follow.fit(rows: 12, step: 68)
        let seen = follow.height(screen: screen)
        #expect(follow.below(seen: seen) == 1)
        follow.scroll = 68 * 12 - 68 * CardSlide.mostRows - 12
        #expect(abs(follow.below(seen: seen) - 0.5) < 0.001)
        follow.scroll += 12
        #expect(follow.below(seen: seen) == 0)
    }

    @Test func aPulledCardBringsNoFog() {
        let follow = follow()
        follow.peek = 1
        follow.rise = CardSlide.heldUp
        #expect(follow.fogNow == 0)
        follow.goal = 536
        follow.settle = 1
        #expect(follow.closing && follow.fogNow == 0)
        follow.begin()
        follow.opening = true
        follow.settle = 0.5
        #expect(follow.fogNow == 0.5)
    }

    @Test func aGrabbedSheetGetsItsListBackAtTheTop() {
        let follow = follow()
        follow.scroll = 120
        follow.letGo()
        #expect(follow.scroll == 0)
        follow.scroll = 120
        follow.begin()
        #expect(follow.scroll == 0)
    }

    @Test func aLowStartStillReachesTheList() {
        #expect(CardSlide.span(start: 300, screen: screen) == CardSlide.riseSpan)
        let low = CardSlide.span(start: 600, screen: screen)
        #expect(low >= CardSlide.leastRise && 600 + CardSlide.liftAt + low <= screen)
        #expect(CardSlide.span(start: 300, screen: 0) == CardSlide.riseSpan)
    }

    @Test func theCardStaysUnderTheFinger() throws {
        let grab = CGSize(width: 40, height: -90)
        let state = CardLiftState(word: makeWord("loam", in: try makeTestContext()), grab: grab, size: CGSize(width: 343, height: 500),
                                  home: CGPoint(x: 187, y: 350), start: CGPoint(x: 227, y: 260))
        for s in stride(from: CGFloat(0), through: 1, by: 0.25) {
            for y in stride(from: CGFloat(500), through: 780, by: 40) {
                let finger = CGPoint(x: 150, y: y)
                let scale = state.scale(finger: finger, c: 1, h: 1, s: s)
                let center = state.center(finger: finger, c: 1, h: 1, s: s)
                #expect(abs(center.x + grab.width * scale - finger.x) < 0.001)
                #expect(abs(center.y + grab.height * scale - finger.y) < 0.001)
            }
        }
    }
}
