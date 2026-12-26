import CoreGraphics
import Foundation
import Testing
@testable import Vocab

@Suite struct RootLanguageTests {
    private func roots(_ text: String) -> [String] {
        RootLanguage.pieces(of: text).compactMap { if case .root(let name, _) = $0 { name } else { nil } }
    }

    private func plain(_ text: String) -> String {
        RootLanguage.pieces(of: text).map {
            switch $0 {
            case .text(let t): t
            case .root(let name, _): name
            }
        }.joined()
    }

    @Test func aSourceLanguageBecomesATile() {
        #expect(RootLanguage.pieces(of: "From Latin *sanguis*, blood.")
            == [.text("From "), .root("Latin", .vatican), .text(" sanguis, blood.")])
    }

    @Test func theLongestNameWins() {
        #expect(roots("From Middle English *loof*, from Old English *lōf*.") == ["Middle English", "Old English"])
        #expect(roots("Via Old French *sanguin*, from Late Latin *sanguineus*.") == ["Old French", "Late Latin"])
    }

    @Test func aNameBeforeItsRootCounts() {
        #expect(roots("The Greek word *ephēmeros* means lasting a day.") == ["Greek"])
        #expect(roots("Ancient Greek “*logos*” is speech.") == ["Ancient Greek"])
    }

    @Test func aNameInPassingStaysText() {
        #expect(roots("A word that Greek poets loved.").isEmpty)
        #expect(roots("It entered English around 1600.").isEmpty)
        #expect(roots("From Latinate forms and pre-Latin roots.").isEmpty)
    }

    @Test func onlyTheFirstMentionIsATile() {
        #expect(roots("From Latin *a*, from Latin *b*.") == ["Latin"])
    }

    @Test func noLetterIsLost() {
        for text in ["From Latin *sanguis*, blood.", "Latin", "", "From Old Norse *vindauga*, literally “wind eye”, via Danish."] {
            #expect(plain(text) == text.replacingOccurrences(of: "*", with: ""))
        }
    }
}

@Suite struct GlidePathTests {
    @Test func aSpringEndsAtItsTargetWithoutPassingIt() {
        let path = GlidePath(course: .spring(to: 1, omega: 2 * .pi / 0.32), x: 0, v: 9)
        var highest: CGFloat = 0
        for i in 0...60 { highest = max(highest, path.state(at: Double(i) / 60).x) }
        #expect(highest <= 1.0001)
        #expect(path.rest(within: 0.0005, at: 1) == 1)
        #expect(path.rest(within: 0.0005, at: 0.05) == nil)
    }

    @Test func aCoastStopsInsideOrAtTheEdge() {
        let short = GlidePath(course: .coast(top: 500, bounce: true), x: 100, v: 200)
        #expect(abs(short.state(at: 10).x - (100 + 200 / GlidePath.glide)) < 0.5)
        let long = GlidePath(course: .coast(top: 150, bounce: true), x: 100, v: 2000)
        #expect(long.rest(within: 0.2, at: 5) == 150)
        let calm = GlidePath(course: .coast(top: 150, bounce: false), x: 100, v: 2000)
        for i in 0...60 { #expect(calm.state(at: Double(i) / 30).x <= 150) }
    }
}

@MainActor @Suite struct CardTrackTests {
    private func track(count: Int = 4, pages: Int = 3) -> CardTrack {
        let track = CardTrack()
        track.fit(count: count, pages: pages)
        return track
    }

    @Test func aSlowDragTurnsAfterTheLine() {
        func land(_ x: CGFloat, speed: CGFloat = 0, far: Bool = false) -> CGFloat {
            CardTrack.landing(x: x, home: 1, from: 1, speed: speed, far: far, low: 0, high: 2)
        }
        #expect(land(1.27) == 1)
        #expect(land(1.29) == 2)
        #expect(land(0.71) == 0)
        #expect(land(1.05, speed: 1.5) == 2)
        #expect(land(1.05, speed: -1.5) == 1)
        #expect(land(1.5, speed: 3, far: true) == 1)
        #expect(land(1.61, far: true) == 2)
    }

    @Test func aSwipeMovesOneCardAtMost() {
        #expect(CardTrack.landing(x: -0.4, home: 0, from: 0, speed: -3, far: false, low: 0, high: 1) == 0)
        #expect(abs(CardTrack.pulled(-1, 0, 1) + CardTrack.stretch) < 0.0001)
        let track = track()
        track.grab(.across)
        track.drag(-900)
        track.letGo(-4000)
        #expect(track.section == 1)
    }

    @Test func theCardsStopAtBothEnds() {
        for (end, d) in [(0, 300.0), (3, -300)] {
            let track = track()
            track.pick(end)
            track.across.jump(to: CGFloat(end))
            track.grab(.across)
            track.drag(d)
            #expect(abs(track.at - CGFloat(end)) < 0.2)
            track.letGo(d * 10)
            #expect(track.section == end)
            #expect(track.across.goal == CGFloat(end))
        }
    }

    @Test func aFarSectionCanBeAskedFor() {
        let track = track()
        track.pick(3)
        #expect(track.section == 3)
        #expect(track.clicks == 1)
        track.pick(4)
        #expect(track.section == 3)
        track.fit(count: 3, pages: 1)
        #expect(track.section == 0)
        #expect(track.at == 0)
    }

    @Test func aFingerOnTheRowClicksOncePerTab() {
        let track = track()
        track.pickUp()
        #expect(track.busy)
        track.slide(-28)
        #expect(track.clicks == 0)
        track.slide(-30)
        #expect(track.clicks == 1)
        for d in [-25.0, -28, -24, -27] { track.slide(d) }
        #expect(track.clicks == 1)
        track.slide(-3 * CardTrack.click)
        #expect(track.section == 0)
        track.drop()
        #expect(track.section == 3)
        #expect(track.clicks == 2)
    }

    @Test func theRowPullsSoftlyAtBothEnds() {
        for (end, way) in [(0, 1.0), (3, -1)] {
            let track = track()
            track.jump(to: end)
            track.pickUp()
            track.slide(way * 26)
            #expect(abs(abs(track.at - CGFloat(end)) - 0.2) < 0.0001)
            track.slide(way * 200)
            #expect(abs(track.at - CGFloat(end)) < 0.45)
            track.drop(way * 900)
            #expect(track.section == end)
            #expect(track.clicks == 0)
            #expect(track.across.goal == CGFloat(end))
        }
    }

    @Test func aClickDoesNotJump() {
        let track = track()
        track.pickUp()
        var last = track.at, largest: CGFloat = 0
        for i in 1...600 {
            track.slide(-CGFloat(i) * 0.4)
            largest = max(largest, abs(track.at - last))
            last = track.at
        }
        #expect(track.clicks == 3)
        #expect(largest < 0.03)
    }

    @Test func aQuickFlickOnTheRowMovesOneTab() {
        func land(_ d: CGFloat, _ speed: CGFloat) -> (Int, Int) {
            let track = track()
            track.pickUp()
            track.slide(d)
            track.drop(speed)
            return (track.section, track.clicks)
        }
        #expect(land(-15, -400) == (1, 1))
        #expect(land(15, 400) == (0, 0))
        #expect(land(-15, -100) == (0, 0))
        #expect(land(-15, 400) == (0, 0))
        #expect(land(-52, -900) == (1, 1))
    }

    @Test func aHeldTapStillOpensTheTab() {
        let track = track()
        track.pickUp()
        track.drop(beside: 1)
        #expect(track.section == 1)
        #expect(track.clicks == 1)
        track.jump(to: 0)
        track.pickUp()
        track.drop(beside: -1)
        #expect(track.section == 0)
        #expect(track.clicks == 1)
    }

    @Test func aCaughtRowStaysWhereItIs() {
        let track = track()
        track.across.set(0.6)
        track.pickUp()
        #expect(abs(track.at - 0.6) < 0.0001)
        track.jump(to: 2)
        #expect(!track.busy)
        #expect(track.at == 2)
        track.slide(-100)
        track.drop()
        #expect(track.section == 2)
        #expect(track.raise.value == 0)
    }

    @Test func aPullUpShowsTheNextDefinition() {
        let track = track()
        #expect(track.atTop)
        track.grab(.down)
        track.drag(-80)
        track.letGo(0)
        #expect(track.page == 1)
        #expect(!track.atTop)
    }

    @Test func aLongCardScrollsBeforeItTurns() {
        let track = track(), first = CardTrack.Roll(section: 0, page: 0)
        track.setReach(120, for: first)
        track.grab(.down)
        track.drag(-100)
        #expect(track.roll(first).value == 100)
        #expect(track.down.value == 0)
        track.drag(-180)
        track.letGo(-2000)
        #expect(track.page == 0)
        track.roll(first).jump(to: 120)
        track.grab(.down)
        track.drag(-60)
        track.letGo(0)
        #expect(track.page == 1)
    }

    @Test func fewerDefinitionsKeepAValidPage() {
        let track = track()
        track.turn(2)
        track.fit(count: 4, pages: 1)
        #expect(track.page == 0)
    }

    @Test func aFingerOnABouncingCardBringsItBack() {
        let track = track(), first = CardTrack.Roll(section: 0, page: 0)
        track.setReach(120, for: first)
        track.roll(first).jump(to: 150)
        track.catchRoll()
        #expect(track.busy)
        #expect(track.roll(first).goal == 120)
        track.roll(first).jump(to: 60)
        track.catchRoll()
        #expect(track.roll(first).value == 60)
    }

    @Test func leavingInTheMiddleOfADragLeavesNothingHeld() {
        let track = track()
        track.turn(2)
        track.grab(.across)
        track.drag(-120)
        track.jump(to: 1, page: track.page)
        #expect(!track.busy)
        #expect(track.at == 1)
        #expect(track.section == 1)
        #expect(track.page == 2)
        track.letGo(-3000)
        #expect(track.section == 1)
    }
}

@Suite struct TabRowTests {
    private let rows = [TabRow(names: [119, 117, 117, 81], room: 375), TabRow(names: [125, 117, 117], room: 375),
                        TabRow(names: [119, 117, 117, 81], room: 440)]

    @Test func theOpenTabIsAlwaysInTheMiddle() {
        for row in rows {
            for i in row.names.indices {
                let z = CGFloat(i)
                #expect(abs(row.x(of: i, at: z) + row.width(of: i, at: z) / 2 - row.room / 2) < 0.001)
                #expect(abs(row.tile(at: z) - row.width(of: i, at: z)) < 0.001)
            }
        }
    }

    @Test func noNameJumps() {
        for row in rows {
            var last: [CGFloat] = []
            for step in -100...700 {
                let z = CGFloat(step) / 200, now = row.names.indices.map { row.x(of: $0, at: z) }
                if !last.isEmpty { #expect(zip(now, last).allSatisfy { $0 < $1 && $1 - $0 < 1.6 }) }
                last = now
            }
        }
    }

    @Test func theTileKeepsItsSizePastTheEnds() {
        for row in rows {
            let end = CGFloat(row.names.count - 1)
            #expect(row.tile(at: -0.2) == row.tile(at: 0))
            #expect(row.tile(at: end + 0.2) == row.tile(at: end))
            #expect(abs(row.x(of: 0, at: -0.2) - row.x(of: 0, at: 0) - 26) < 0.001)
        }
    }

    @Test func aTapKnowsItsSide() {
        let row = rows[0]
        #expect(row.side(of: 187, at: 0) == 0)
        #expect(row.side(of: 300, at: 0) == 1)
        #expect(row.side(of: 40, at: 0) == -1)
    }
}

@MainActor @Suite struct TabHandTests {
    private let track = CardTrack(), hand = TabHand()

    init() { track.fit(count: 4, pages: 1) }

    private func move(_ x: CGFloat, _ y: CGFloat = 0) { hand.move(CGSize(width: x, height: y), on: track) {} }

    private func leave(_ side: Int = 0, speed: CGFloat = 0) {
        hand.leave(side, speed: speed, on: track) { track.pick($0) }
    }

    @Test func aTapGoesToTheTabOnThatSide() {
        for _ in 0..<3 {
            move(0)
            leave(1)
        }
        #expect(track.section == 3)
        move(2, 3)
        leave(-1)
        #expect(track.section == 2)
        move(0)
        leave(0)
        #expect(track.section == 2)
        #expect(track.clicks == 4)
    }

    @Test func aSlideIsNeverATap() {
        move(0)
        move(-9)
        #expect(track.busy)
        #expect(track.at == 0)
        move(-20)
        leave(1)
        #expect(track.section == 0)
        move(0)
        move(-9)
        move(-9 - 2 * CardTrack.click)
        leave(1)
        #expect(track.section == 2)
        #expect(track.clicks == 1)
    }

    @Test func aHoldPicksTheRowUp() async throws {
        move(0)
        #expect(!track.busy)
        for _ in 0..<500 where !track.busy { try await Task.sleep(for: .seconds(0.01)) }
        #expect(track.busy)
        move(-3)
        #expect(track.at < 0.1 && track.at > 0)
        leave(1)
        #expect(track.section == 1)
        #expect(track.raise.goal == 0)
    }

    @Test func aQuickTapDoesNotPickItUpLater() async throws {
        move(0)
        leave()
        try await Task.sleep(for: .seconds(TabHand.hold + 0.1))
        #expect(!track.busy)
        #expect(track.raise.goal == 0)
    }

    @Test func aPullUpOnTheRowDoesNothing() async throws {
        move(0)
        move(2, -12)
        move(-90, -20)
        try await Task.sleep(for: .seconds(TabHand.hold + 0.1))
        #expect(!track.busy)
        leave(1, speed: -900)
        #expect(track.section == 0)
    }

    @Test func aLostTouchPutsTheTileDown() async throws {
        move(0)
        move(-9)
        move(-9 - CardTrack.click)
        hand.lose(track)
        #expect(track.section == 1)
        #expect(track.raise.goal == 0)
        try await Task.sleep(for: .seconds(0.02))
        #expect(!track.busy)
    }
}
