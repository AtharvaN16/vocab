import CoreGraphics
import Foundation
import SwiftData
import SwiftUI
import Testing
@testable import Vocab

@MainActor @Suite struct WordCardsTests {
    let wall = WordWall(page: CGSize(width: 375, height: 812), deck: CGRect(x: 24, y: 174, width: 327, height: 457.8),
                        head: 74, bar: 738, count: 27)

    func close(_ a: CGFloat, _ b: CGFloat, _ by: CGFloat = 0.01) -> Bool { abs(a - b) < by }

    @Test func threeColumnsFillThePage() {
        #expect(close(wall.card.width, 102.33))
        #expect(wall.rows == 9)
        #expect(close(wall.home(0).x - wall.card.width / 2, 24))
        #expect(close(wall.home(2).x + wall.card.width / 2, 351))
        #expect(close(wall.home(24).y + wall.card.height / 2 - wall.most, wall.foot))
    }

    @Test func fewWordsDoNotScroll() {
        var few = wall
        few.count = 5
        #expect(few.most == 0)
        #expect(few.scroll(for: 4) == 0)
        few.count = 0
        #expect(few.slots(near: 0).isEmpty)
        #expect(few.middle(0) == nil)
    }

    @Test func theDeckEndIsTheDeckCard() {
        for slot in [0, 13, 26] {
            let scroll = wall.scroll(for: slot), place = wall.fromDeck(slot, scroll: scroll, progress: 0)
            #expect(close(place.wall.scale * wall.card.width, wall.deck.width))
            #expect(close(place.card.x, wall.deck.midX) && close(place.card.y, wall.deck.midY))
        }
    }

    @Test func theWallEndIsTheGrid() {
        for slot in [0, 13, 26] {
            let scroll = wall.scroll(for: slot), place = wall.fromDeck(slot, scroll: scroll, progress: 1)
            for other in 0..<27 {
                let home = wall.home(other, scrolled: scroll), seen = place.wall.place(home)
                #expect(close(seen.x, home.x) && close(seen.y, home.y))
            }
            #expect(close(place.card.y, wall.home(slot, scrolled: scroll).y))
        }
    }

    @Test func noNeighbourShowsBesideTheDeckCard() {
        let scroll = wall.scroll(for: 13), look = wall.fromDeck(13, scroll: scroll, progress: 0).wall
        let half = CGSize(width: wall.deck.width / 2, height: wall.card.height * look.scale / 2)
        for other in 0..<27 where other != 13 {
            let at = look.place(wall.home(other, scrolled: scroll))
            let across = at.x + half.width > 0 && at.x - half.width < 375
            let down = at.y + half.height > 0 && at.y - half.height < 812
            #expect(!(across && down), "slot \(other) at \(at)")
        }
    }

    @Test func aWordScrolledAwayStillComesFromTheEdge() {
        let place = wall.fromDeck(0, scroll: wall.most, progress: 1)
        #expect(close(place.card.y, wall.home(0, scrolled: wall.most).y))
        #expect(abs(wall.fromDeck(0, scroll: wall.most, progress: 0.5).wall.at.y) < 812)
    }

    @Test func theBandCoversTheScreen() {
        for scroll in stride(from: CGFloat(0), through: wall.most, by: 17) {
            let kept = wall.slots(near: wall.band(scroll))
            for slot in 0..<27 {
                let y = wall.home(slot, scrolled: scroll).y
                if y + wall.card.height / 2 > 0, y - wall.card.height / 2 < 812 { #expect(kept.contains(slot)) }
            }
        }
    }

    @Test func theHandLandsInTheFan() throws {
        let minis = (0..<4).map { StackMini(word: "Word \($0)", meaning: nil) }
        let tile = StackTile(lead: .all, name: "All words", count: 27, icon: .motif(.allWords), minis: minis, top: 1)
        let slot = CGRect(x: 24, y: 234, width: 327, height: StackMetrics.browseHeight)
        let hand = try #require(WordHand(tile: tile, slot: slot, current: 13))
        #expect(hand.from == 12 && hand.holds(15) && !hand.holds(16) && !hand.holds(11))
        let scroll = wall.scroll(for: 13)
        for i in 0..<4 {
            let start = hand.pose(i, in: wall, scroll: scroll, progress: 0), end = hand.pose(i, in: wall, scroll: scroll, progress: 1)
            let home = wall.home(12 + i, scrolled: scroll)
            #expect(close(start.at.x, home.x) && close(start.at.y, home.y) && close(start.scale, 1) && start.lean == 0)
            #expect(close(end.at.x, hand.seat(i).x) && close(end.at.y, hand.seat(i).y))
            #expect(close(end.scale * wall.card.width, MiniFan.width) && end.lean == MiniFan.tilt(i, of: 4, fan: 0))
        }
    }

    @Test func aPinchPastTheLineGoesOnAndAShortOneComesBack() {
        var far = ZoomPinch(at: 0, now: 0)
        #expect(!far.move(0.9, now: 0.1).arms)
        #expect(far.move(0.7, now: 0.4).arms)
        #expect(far.end(now: 0.6).target == 1)
        var short = ZoomPinch(at: 0, now: 0)
        _ = short.move(0.9, now: 0.3)
        #expect(short.end(now: 0.6).target == 0)
        var back = ZoomPinch(at: 1, now: 0)
        #expect(back.move(1.4, now: 0.4).arms)
        #expect(back.end(now: 0.6).target == 0)
    }

    @Test func aFlickBackCancels() {
        var pinch = ZoomPinch(at: 0, now: 0)
        _ = pinch.move(0.6, now: 0.2)
        _ = pinch.move(0.62, now: 0.29)
        _ = pinch.move(0.8, now: 0.31)
        #expect(pinch.end(now: 0.32).target == 0)
    }

    @Test func aPinchPastTheEndGivesALittle() {
        var pinch = ZoomPinch(at: 1, now: 0)
        let value = pinch.move(0.5, now: 0.2).value
        #expect(value > 1 && value < 1.15)
    }

    @Test func theZoomRunsLandsAndTellsOnce() {
        let zoom = WordZoom()
        var landed = 0
        zoom.enter(at: 0)
        #expect(zoom.driving && zoom.cards && !zoom.holdsCard)
        zoom.mounted = true
        #expect(zoom.holdsCard)
        zoom.settle(to: 1) { landed += 1 }
        for _ in 0..<120 { zoom.advance(1 / 120) }
        #expect(zoom.progress == 1 && landed == 1)
        zoom.settle(to: 0) { landed += 1 }
        #expect(zoom.leaving)
        for _ in 0..<8 { zoom.advance(1 / 120) }
        let mid = zoom.progress
        #expect(mid > 0 && mid < 1)
        zoom.settle(to: 1) { landed += 10 }
        for _ in 0..<120 { zoom.advance(1 / 120) }
        #expect(zoom.progress == 1 && landed == 11 && !zoom.leaving)
        zoom.leave()
        #expect(!zoom.driving && zoom.progress == 0)
    }

    @Test func turningBackOnTheWayToCollectionsReturnsAndGoesOn() async throws {
        let stack = StackZoom()
        var went = 0
        stack.turnBack { went += 1 }
        #expect(went == 0 && !stack.active)
        stack.settle(to: 1)
        for _ in 0..<200 where stack.progress < 0.1 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(stack.progress >= 0.1)
        stack.turnBack { went += 1 }
        for _ in 0..<400 where went == 0 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(went == 1 && stack.progress == 0 && !stack.active)
    }

    @Test func theListKeepsItsOwnClock() {
        let zoom = WordZoom()
        #expect(zoom.shown(0...1, otherwise: true) == 1 && zoom.shown(0...1, otherwise: false) == 0)
        zoom.take()
        #expect(zoom.progress == 1 && !zoom.cards)
        zoom.show(cards: true)
        zoom.release()
        #expect(zoom.driving)
        zoom.show(cards: false)
        zoom.release()
        #expect(!zoom.driving)
    }

    @Test func theStudyCardKeepsItsFanBetweenTheTitleAndTheKeys() {
        for height in stride(from: CGFloat(330), through: 520, by: 10) {
            let layout = StudyLiftLayout(height: height)
            let half = MiniFan.height * layout.fanScale / 2
            #expect(layout.fanScale >= 1 && layout.fanScale <= StudyLiftLayout.largest)
            #expect(layout.fanMiddle - half >= StudyLiftLayout.headRoom, "title at \(height)")
            #expect(layout.fanMiddle + half <= height - StudyLiftLayout.footRoom, "keys at \(height)")
        }
    }

    @Test func theStudyTitleComesInAfterTheRowIsGone() {
        #expect(StudyLiftMotion.titleIn.lowerBound >= StudyLiftMotion.markOut.upperBound)
        #expect(StudyLiftMotion.keysIn.lowerBound >= StudyLiftMotion.rowPartsOut.upperBound)
        #expect(StudyLiftMotion.titleIn.upperBound == 1 && StudyLiftMotion.keysIn.upperBound == 1)
    }

    private func light(_ view: some View, at x: CGFloat) -> Int? {
        let side: CGFloat = 400
        let renderer = ImageRenderer(content: ZStack { Color.white; view }.frame(width: side, height: side))
        guard let image = renderer.cgImage else { return nil }
        var out = [UInt8](repeating: 0, count: 4)
        let context = CGContext(data: &out, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: -x, y: -side / 2, width: side, height: side))
        return Int(out[0])
    }

    @Test func nothingStandsAroundTheDeckCardWhileItGrows() throws {
        let deck = CGSize(width: 200, height: 280)
        for out in [CGFloat(1), 0.5] {
            let view = MorphShadow(deck: deck, out: out)
            let inside = try #require(light(view, at: 110)), beside = try #require(light(view, at: 80))
            #expect(inside < 160, "card at \(out)")
            #expect(beside > 190, "beside the card at \(out): \(beside)")
        }
    }

    @Test func aPinchThatTurnsAroundLeavesNothingOfCollections() {
        let stack = StackZoom()
        stack.prepare(lead: .all, card: .zero, from: .cards)
        stack.begin()
        stack.change(0.8)
        #expect(stack.active && stack.progress > 0)
        stack.drop()
        #expect(!stack.active && !stack.isPinching && !stack.pinching && stack.progress == 0 && !stack.shown)
        stack.begin()
        stack.change(0.8)
        #expect(stack.active && stack.progress > 0)
        stack.drop()
    }

    private func wallPicture(after pinch: [CGFloat]) throws -> [UInt8] {
        let stack = StackZoom(), zoom = WordZoom()
        let minis = (0..<4).map { StackMini(word: "Word \($0)", meaning: nil) }
        stack.slots.tiles = [StackTile(lead: .all, name: "All words", count: 27, icon: .motif(.allWords), minis: minis, top: 1)]
        stack.slots.frames[.all] = CGRect(x: 24, y: 234, width: 327, height: StackMetrics.browseHeight)
        zoom.enter(at: 1)
        zoom.mounted = true
        zoom.begin()
        defer { zoom.leave() }
        let view = WordWallView(wall: wall, order: (0..<27).map { "word\($0)" }, current: 4, layers: 2, shelf: WordShelf(),
                                zoom: zoom, stack: stack, eye: WallEye(scroll: 0, band: 0), usable: true,
                                pick: { _ in }, hold: { _ in }, position: .constant(ScrollPosition()))
        let host = _UIHostingView(rootView: view)
        host.frame = CGRect(origin: .zero, size: wall.page)
        host._renderForTest(interval: 1.0 / 60)
        for magnification in pinch {
            StillWrite.all {
                if magnification < 1 {
                    if !stack.isPinching {
                        stack.prepare(lead: .all, card: .zero, from: .cards)
                        stack.begin()
                    }
                    stack.change(magnification)
                } else {
                    stack.drop()
                }
                zoom.change(max(1, magnification))
            }
            host._renderForTest(interval: 1.0 / 60)
        }
        let width = Int(wall.page.width), height = Int(wall.page.height)
        var pixels = [UInt8](repeating: 0, count: width * height)
        let context = try #require(CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
                                             space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        host.layer.render(in: context)
        return pixels
    }

    @Test func theWallFollowsAPinchThatTurnsAround() throws {
        func apart(_ a: [UInt8], _ b: [UInt8]) -> Int { zip(a, b).count { abs(Int($0) - Int($1)) > 6 } }
        let rest = try wallPicture(after: []), straight = try wallPicture(after: [1.1])
        #expect(apart(rest, straight) > 2_000)
        #expect(apart(try wallPicture(after: [0.9, 1.1]), straight) < 50)
        #expect(apart(try wallPicture(after: [0.9, 1.2, 0.85, 1.1]), straight) < 50)
    }

    @Test func collectionsTakesTouchesOnceItIsNearlyThere() async throws {
        let stack = StackZoom()
        stack.begin()
        stack.change(0.5)
        #expect(!stack.takesTouches)
        let end = stack.end()
        stack.settle(to: end.target, velocity: end.velocity)
        for _ in 0..<200 where stack.progress <= 0.9 { try await Task.sleep(for: .milliseconds(5)) }
        #expect(stack.takesTouches || stack.settledOnStack)
        stack.settle(to: 0)
        #expect(!stack.takesTouches)
        stack.finish()
    }

    @Test func onlyAPinchFromTheDeckCountsAsOne() {
        let zoom = WordZoom()
        #expect(!zoom.pinchedFromDeck)
        zoom.enter(at: 0)
        zoom.begin()
        #expect(zoom.pinchedFromDeck)
        zoom.leave()
        zoom.enter(at: 1)
        zoom.begin()
        #expect(!zoom.pinchedFromDeck)
        zoom.leave()
    }

    @Test func theShelfForgetsADeletedWord() throws {
        let context = try makeTestContext()
        let gone = makeWord("halcyon", in: context), stays = makeWord("lucid", in: context)
        try context.save()
        let shelf = WordShelf(), token = gone.token, id = gone.persistentModelID
        shelf.fill([gone, stays])
        Word.delete([gone], in: context)
        try context.save()
        shelf.forget([id])
        #expect(shelf.word(token) == nil && shelf.word(stays.token) === stays)
        #expect(shelf.mini(token).meaning == nil)
    }
}
