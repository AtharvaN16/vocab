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
    private func track(pages: Int = 3) -> CardTrack {
        let track = CardTrack()
        track.fit(count: 4, pages: pages)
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

    @Test func thereIsNothingPastTheEnds() {
        #expect(CardTrack.landing(x: -0.4, home: 0, from: 0, speed: -3, far: false, low: 0, high: 1) == 0)
        #expect(abs(CardTrack.pulled(-1, 0, 1) + CardTrack.stretch) < 0.0001)
    }

    @Test func aFarTabIsOneCardAway() {
        let track = track()
        track.pick(3)
        #expect(track.section == 3)
        #expect(track.across.goal == 1)
        #expect(track.places[1] == 3)
        track.across.jump(to: 1)
        track.pick(0)
        #expect(track.section == 0)
        #expect(track.across.goal == 0)
    }

    @Test func aSwipeAfterAFarTabGoesToTheNeighbour() {
        let track = track()
        track.pick(3)
        track.across.jump(to: 1)
        track.grab(.across)
        track.drag(200)
        track.letGo(0)
        #expect(track.section == 2)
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
        #expect(track.across.value == 0)
        #expect(track.section == 1)
        #expect(track.page == 2)
        track.letGo(-3000)
        #expect(track.section == 1)
    }
}
