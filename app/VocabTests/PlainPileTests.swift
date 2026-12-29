import SwiftUI
import Testing
@testable import Vocab

@MainActor struct PlainPileTests {
    private func opened(_ index: Int = 2) -> PileTrack {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 6, pages: 0)
        track.open(index)
        track.lift.set(1)
        return track
    }

    @Test func pillsGrowWithTheCard() {
        #expect(PilePose.grown(0) == 0 && PilePose.grown(1) == 1)
        for step in 1...100 {
            let p = CGFloat(step) / 100
            #expect(PilePose.grown(p) >= PilePose.grown(p - 0.01))
        }
    }

    @Test func aHeldCardKeepsItsTiles() {
        #expect(PilePose.grown(1 - PileTrack.hint) == 1)
    }

    @Test func aWordStaysInItsRowWhenTheCardOpens() {
        let words = ["Gentle", "Kindly", "Loving", "Warm", "Benign", "Soft", "Caring", "Humane"].map(PilePill.fit)
        let lines = CardPose.lines(words.map(\.new), in: WordCards.tileRoom)
        #expect(lines == [0, 0, 1, 1, 2, 2, 2, 3])
        let small = TileFit.small(words.map(\.small), on: lines), open = TileFit.open(words.map(\.new), on: lines)
        #expect(small.map(\.y) == lines.map { CGFloat($0) * 39 } && open.map(\.y) == lines.map { CGFloat($0) * 48 })
        #expect(small.map { $0.x == 0 } == open.map { $0.x == 0 })
    }

    @Test(arguments: [1, 1.2, 1.4]) func aFullRowOfPillsFitsOnTheSmallCard(size: CGFloat) {
        let texts = ["Hopeful", "Buoyant", "Optimistic", "Assured", "Ruddy", "Florid", "Confident", "Consanguinity", "Beating around the bush", "Wan"]
        for first in texts {
            for second in texts {
                let pair = [first, second].map(PilePill.fit)
                guard CardPose.lines(pair.map(\.new), in: WordCards.tileRoom * size) == [0, 0] else { continue }
                #expect(pair[0].small + PilePill.gap + pair[1].small <= WordCards.tileRoom * size)
            }
        }
    }

    @Test func aVeryLongWordStaysOnTheCard() {
        #expect(PilePill.label("pneumonoultramicroscopicsilicovolcanoconiosis") + 2 * PilePill.pad == PilePill.room)
        #expect(PilePill.label("wan") < 50)
    }

    @Test func aTapLiftsOnceAndLandsOnce() {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 6, pages: 0)
        track.land()
        #expect(track.lifts == 0 && track.lands == 0)
        track.open(2)
        #expect(track.lifts == 1 && !track.arrived)
        track.lift.set(PileTrack.touch + 0.01)
        #expect(track.arrived)
        track.land()
        track.land()
        #expect(track.lands == 1)
        track.close()
        #expect(track.lifts == 2 && !track.arrived)
        track.lift.set(0.01)
        #expect(track.arrived)
        track.land()
        #expect(track.lands == 2)
    }

    @Test func aPullTicksAtTheLineAndNotAgainWhenLetGo() {
        let track = opened()
        track.land()
        track.dragBack(PileTrack.line + 10)
        track.letBack(0)
        #expect(track.ticks == 1 && track.lifts == 1)
        track.lift.set(0)
        track.land()
        #expect(track.lands == 2)
    }

    @Test func aCardThatComesBackFromAShortPullIsSilent() {
        let track = opened()
        track.land()
        track.dragBack(60)
        track.letBack(0)
        track.lift.set(1)
        track.land()
        #expect(track.ticks == 0 && track.lifts == 1 && track.lands == 1)
    }

    @Test func theRootsMoveFromTheirPlaceInThePileToTheirPlaceOnTheOpenCard() {
        let track = PileTrack(cards: CardTrack())
        track.note(roots: 350, copy: true)
        #expect(track.rootsDrop == 0)
        track.note(roots: 300, copy: false)
        #expect(track.rootsDrop == 50)
        track.note(roots: 260, copy: false)
        #expect(track.rootsDrop == 90)
    }
}

@MainActor struct TitleFitTests {
    @Test func aShortWordKeepsItsSize() {
        let fit = TitleFit("Sanguine", in: 280)
        #expect(fit.size == Theme.detailWordSize && fit.fits)
        #expect(fit.above == 0 && fit.below == 0 && fit.tracking == Theme.wordTracking)
    }

    @Test(arguments: ["Circumlocution", "Perspicacious", "Magnanimous"]) func aLongWordShrinksUntilItFits(word: String) {
        let whole = TitleFit(word, in: 1000).width
        let fit = TitleFit(word, in: whole - 30)
        #expect(fit.fits && fit.size < Theme.detailWordSize && fit.size >= Theme.detailWordLeast)
        #expect(fit.width <= whole - 30)
    }

    @Test func aWordThatStillDoesNotFitStopsAtTheLeastSize() {
        let fit = TitleFit("Antidisestablishmentarianism", in: 280)
        #expect(!fit.fits && fit.size == Theme.detailWordLeast && fit.width > 280)
    }
}

@MainActor struct MeaningFitTests {
    private let long = "The use of many words where fewer would do, especially in a deliberate attempt to be vague or evasive when a plain answer is expected of you by everyone in the room."

    private func example(_ text: String) -> WordDetailView.Example { WordDetailView.Example(text: text) }

    @Test func aShortMeaningStaysBig() {
        #expect(MeaningFit.fits("Cheerfully hopeful, even when things look bad.", with: [example("She stayed sanguine all through the trial.")], in: 470))
    }

    @Test func aMeaningStepsDownOnlyWhenItAndItsExampleDoNotFit() {
        #expect(MeaningFit.fits(long, with: [], in: 700))
        #expect(!MeaningFit.fits(long, with: [example("His answer was a masterpiece of circumlocution, and nobody left the hall any wiser than before.")], in: 470))
    }

    @Test func aFirstShortExampleDoesNotChangeTheSize() {
        for room in stride(from: CGFloat(300), through: 700, by: 10) {
            #expect(MeaningFit.fits(long, with: [], in: room) == MeaningFit.fits(long, with: [example("A short one.")], in: room))
        }
    }
}
