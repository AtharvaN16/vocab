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

    @Test(arguments: [WordTone.plain, .similar, .opposite, .root]) func theKeyIsOneStepLighterThanItsTile(tone: WordTone) {
        func white(_ color: Color) -> CGFloat {
            var w: CGFloat = 0
            UIColor(color).getWhite(&w, alpha: nil)
            return w
        }
        #expect(white(tone.key) > white(tone.dim))
        #expect(white(tone.key) - white(tone.dim) < 0.1)
    }

    @Test func aNewTileHasRoomForItsKey() {
        #expect(WordTile.plusRoom == TileKey.inset + TileKey.side + 9)
        #expect(WordTile.newWidth("Buoyant") > WordTile.plusRoom + WordTile.pad)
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

@MainActor struct TextStaysTests {
    private static let meanings = [
        "Cheerfully hopeful, even when things look bad.", "Using very few words.", "Lasting for a very short time.",
        "Having or showing a ready insight into and understanding of things.", "Of a deep blood red.",
        "A strong feeling of wanting to travel and see the world.", "Noisy and difficult to control.",
        "Very generous or forgiving, especially towards a rival or less powerful person.",
        "The use of many words where fewer would do, especially in a deliberate attempt to be vague or evasive.",
        "To make someone feel less worried, angry or unhappy about something."
    ]

    @Test(arguments: [327, 345, 354, 382] as [CGFloat]) func aDefinitionHasTheSameLinesOnBothCards(card: CGFloat) {
        for text in Self.meanings { #expect(MeaningFit.sameLines(text, titled: "Sanguine", on: card), "\(text)") }
    }

    @Test func aLongWordMakesTheDeckTextSmallerSoItsLinesCanDiffer() {
        let same = (Self.meanings + ["Pale."]).filter { MeaningFit.sameLines($0, titled: "Incomprehensibilities", on: 327) }
        #expect(same.count < Self.meanings.count && same.contains("Pale."))
    }

    private func page(holds: Bool) -> PageOpening {
        let opening = PageOpening()
        opening.prepare(from: PageOpening.Origin(card: CGRect(x: 24, y: 174, width: 327, height: 458), titleSize: 40), calm: false, style: .pile)
        opening.settle(PageOpening.Landing(card: CGRect(x: -18, y: 163, width: 327, height: 471), scale: PilePlan.small, lean: -3, holds: holds))
        opening.settle(word: CGRect(x: 34, y: 120, width: 180, height: 47))
        return opening
    }

    @Test(arguments: [(true, true), (true, false), (false, true)]) func theTextStaysOnlyWhenTheSameTextWaitsOnThePage(holds: Bool, same: Bool) async {
        let opening = page(holds: holds)
        await opening.takeOff(wordFits: true) { same }
        #expect(opening.flies && opening.stays == (holds && same))
    }

    @Test func theTextFadesWhenTheWordCannotFly() async {
        let opening = page(holds: true)
        await opening.takeOff(wordFits: false) { true }
        #expect(!opening.stays)
    }

    @Test func closingFromAnOpenCardFadesTheText() async {
        let opening = page(holds: true)
        await opening.takeOff(wordFits: true) { true }
        for _ in 0..<100 where opening.stage != .page {
            opening.finish()
            try? await Task.sleep(for: .milliseconds(10))
        }
        #expect(opening.stage == .page && opening.stays)
        opening.landing = { PageOpening.Landing(card: CGRect(x: 24, y: 195, width: 327, height: 471)) }
        opening.close {}
        #expect(opening.leaving || opening.stage == .deck)
        #expect(!opening.stays)
    }

    @Test func onlyAPileAtItsTopHoldsTheText() {
        let track = PileTrack(cards: CardTrack())
        track.cards.fit(count: 5, pages: 0)
        track.first = CGRect(x: -18, y: 163, width: 327, height: 471)
        track.front = CGRect(x: 24, y: 195, width: 327, height: 471)
        #expect(track.landing?.holds == true)
        track.scroll.set(60)
        #expect(track.landing?.holds == false)
        track.scroll.set(0)
        track.open(0)
        #expect(track.landing?.holds == false)
    }
}
