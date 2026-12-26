import CoreGraphics
import Foundation
import Testing
@testable import Vocab

@MainActor @Suite struct RelatedListTests {
    private func opposites(_ words: [String], typed: [String] = [], linked: [String] = []) -> [String] {
        RelatedList.shown(words, of: "gloomy", pinned: typed, linked: linked, limit: RelatedList.opposites, strict: true)
    }

    @Test func atMostFourOppositesShow() {
        #expect(opposites(["a", "b", "c", "d", "e", "f"]) == ["a", "b", "c", "d"])
    }

    @Test func typedWordsShowPastFour() {
        #expect(opposites(["a", "b", "c", "d", "e", "mine"], typed: ["mine"]) == ["a", "b", "c", "d", "mine"])
        #expect(opposites(["A", "B", "C", "D", "E", "Mine"], typed: ["mine"]) == ["A", "B", "C", "D", "Mine"])
    }

    @Test func aWordThatPointsBackComesFirstButStaysInTheFour() {
        #expect(opposites(["a", "b", "c", "d", "back"], linked: ["back"]) == ["a", "b", "c", "back"])
        #expect(opposites(["1", "2", "3", "4", "5"], linked: ["1", "2", "3", "4", "5"]).count == 4)
    }

    @Test func similarWordsKeepTheOldRule() {
        let words = (1...10).map { "w\($0)" }
        let shown = RelatedList.shown(words, of: "gloomy", pinned: [], linked: ["w10"], limit: 8, strict: false)
        #expect(shown == (1...8).map { "w\($0)" } + ["w10"])
    }

    @Test func keptWordsGoToTheirOwnListOnce() {
        var details = WordDetails()
        details.antonyms = ["Bright"]
        details.keep(["bright", "sunny"], asOpposites: true)
        details.keep(["dark"], asOpposites: false)
        #expect(details.antonyms == ["Bright", "sunny"] && details.synonyms == ["dark"])
        #expect(details.userAdded == ["bright", "sunny", "dark"])
    }

    @Test func theWordItselfNeverShows() {
        #expect(opposites(["Gloomy", "a"], typed: ["gloomy"]) == ["a"])
    }
}

@Suite struct FirstLetterTests {
    @Test func theFieldShowsACapitalAndKeepsTheWordAsTyped() {
        var first = FirstLetter()
        #expect(first.take("s") == ("S", "s"))
        #expect(first.take("Su") == ("Su", "su"))
        #expect(first.take("Sunny") == ("Sunny", "sunny"))
    }

    @Test func aRealCapitalStays() {
        var first = FirstLetter()
        #expect(first.take("P") == ("P", "P"))
        #expect(first.take("Paris") == ("Paris", "Paris"))
    }

    @Test func anEmptyFieldStartsAgain() {
        var first = FirstLetter()
        _ = first.take("s")
        #expect(first.take("") == ("", ""))
        #expect(first.take("P") == ("P", "P"))
    }

    @Test func aLanguageWithoutCapitalsIsUntouched() {
        var first = FirstLetter()
        #expect(first.take("빛") == ("빛", "빛"))
    }
}

@MainActor @Suite struct CardPoseTests {
    @Test func theCardHugsItsGroupAboveTheKeys() {
        let pose = CardPose.fitting([nil, 1], focus: 1, floor: 181, ceiling: -168)
        #expect(pose.height == 124)
        #expect(pose.top + pose.height == 181)
        #expect(pose.groups == [nil, pose.top + 24])
        #expect(pose.above == 0 && pose.below == 0)
    }

    @Test func aSecondRowMakesTheCardTallerAndTheFootStays() {
        let one = CardPose.fitting([nil, 1], focus: 1, floor: 181, ceiling: -168)
        let two = CardPose.fitting([nil, 2], focus: 1, floor: 181, ceiling: -168)
        #expect(two.height - one.height == 48)
        #expect(two.top + two.height == one.top + one.height)
    }

    @Test func twoGroupsStandUnderEachOther() throws {
        let pose = CardPose.fitting([1, 2], focus: 0, floor: 181, ceiling: -168)
        let first = try #require(pose.groups[0]), second = try #require(pose.groups[1])
        #expect(first == pose.top + 24)
        #expect(second - first == 102)
        #expect(pose.height == 274)
    }

    @Test func aFullCardStopsAtTheTopAndKeepsTheOpenGroupInView() throws {
        for focus in [0, 1] {
            let pose = CardPose.fitting([4, 4], focus: focus, floor: 181, ceiling: -168)
            #expect(pose.top == -168 && pose.height == 349)
            let top = try #require(pose.groups[focus])
            #expect(top + CardPose.group(rows: 4) <= 181)
            #expect(pose.above + pose.below + pose.height == 514)
            #expect((pose.above > 0) == (focus == 1))
        }
    }

    @Test func rowsBreakWhereTheTilesDo() {
        #expect(CardPose.rows([100, 100, 75], in: 291) == 1)
        #expect(CardPose.rows([100, 100, 76], in: 291) == 2)
        #expect(CardPose.rows([400], in: 291) == 1)
        #expect(CardPose.rows([], in: 291) == 0)
    }
}

@MainActor @Suite struct CardWriterTests {
    init() {
        WindowMetrics.shared.size = CGSize(width: 375, height: 812)
        WindowMetrics.shared.insets.bottom = 34
    }

    private func writer(_ kinds: [CardWriter.Kind] = [.antonyms]) -> CardWriter {
        let writer = CardWriter()
        writer.box = CGRect(x: 24, y: 220, width: 327, height: 470)
        writer.open(kinds, for: "Gloomy", calm: true)
        return writer
    }

    private func words(_ writer: CardWriter, _ kind: CardWriter.Kind = .antonyms) -> [String] {
        writer.finish().first { $0.kind == kind }?.words ?? []
    }

    @Test func returnAddsTheWordAndOpensTheNext() {
        let writer = writer()
        writer.type("sunny", in: .antonyms)
        #expect(writer.enter(.antonyms))
        #expect(writer.added[.antonyms] == ["sunny"])
        #expect(writer.drafts[.antonyms] == "")
        #expect(writer.isOpen && writer.turns == 1)
    }

    @Test func returnOnAnEmptyFieldAsksToClose() {
        let writer = writer()
        #expect(!writer.enter(.antonyms))
        writer.type("  ", in: .antonyms)
        #expect(!writer.enter(.antonyms))
    }

    @Test func doneTakesTheOpenWordToo() {
        let writer = writer()
        writer.type("sunny", in: .antonyms)
        _ = writer.enter(.antonyms)
        writer.type(" bright ", in: .antonyms)
        #expect(words(writer) == ["sunny", "bright"])
        #expect(writer.wrote == ["sunny", "bright"])
    }

    @Test func doublesAndTheWordItselfAreIgnored() {
        let writer = writer()
        for text in ["sunny", "Sunny", "gloomy"] {
            writer.type(text, in: .antonyms)
            #expect(writer.enter(.antonyms))
        }
        #expect(words(writer) == ["sunny"])
    }

    @Test func backspaceOnAnEmptyFieldTakesTheLastWordBack() {
        let writer = writer()
        writer.type("sunny", in: .antonyms)
        writer.back(.antonyms)
        #expect(writer.drafts[.antonyms] == "sunny")
        _ = writer.enter(.antonyms)
        writer.back(.antonyms)
        #expect(words(writer).isEmpty && !writer.filled)
        writer.back(.antonyms)
        #expect(writer.isOpen)
    }

    @Test func doneIsReadyOnlyWhenSomethingIsTyped() {
        let writer = writer()
        #expect(!writer.filled)
        writer.type("s", in: .antonyms)
        #expect(writer.filled)
        writer.type("", in: .antonyms)
        #expect(!writer.filled)
    }

    @Test func bothGroupsOpenWithSimilarFirst() {
        let writer = writer([.antonyms, .synonyms])
        #expect(writer.kinds == [.synonyms, .antonyms] && writer.focus == .synonyms)
        writer.type("dark", in: .synonyms)
        writer.pick(.antonyms)
        writer.type("sunny", in: .antonyms)
        #expect(words(writer, .synonyms) == ["dark"])
        #expect(words(writer) == ["sunny"])
    }

    @Test func closingPutsTheCardBackAndANewVisitStartsEmpty() {
        let writer = writer()
        writer.type("sunny", in: .antonyms)
        #expect(writer.pose != nil)
        writer.close()
        #expect(!writer.isOpen && writer.pose == nil && writer.added.isEmpty)
        writer.open([.antonyms], for: "Gloomy", calm: true)
        #expect(words(writer).isEmpty && writer.wrote.isEmpty)
    }

    @Test func theKeyboardSetsTheHeight() throws {
        let writer = writer()
        writer.keyboard(top: 500)
        let high = try #require(writer.pose)
        writer.keyboard(top: 460)
        let low = try #require(writer.pose)
        #expect(high.top - low.top == 40)
        #expect(high.height == low.height)
    }
}

@MainActor @Suite struct WordFieldTests {
    private final class Heard {
        var text = "", returns = 0, backs = 0
    }

    private let heard = Heard()
    private let view = WordField.Field()

    private func hand() -> WordField.Hand {
        let heard = heard
        return WordField.Hand(WordField(text: "", prompt: "Add word", tone: .opposite, focused: true, label: "",
                                        onText: { heard.text = $0 }, onReturn: { heard.returns += 1 },
                                        onBack: {}, onFocus: {}))
    }

    @Test func theFieldShowsTheCapitalAndPassesTheWord() {
        let hand = hand()
        view.text = "s"
        hand.changed(view)
        #expect(view.text == "S" && heard.text == "s")
        view.text = "Sunny"
        hand.changed(view)
        #expect(view.text == "Sunny" && heard.text == "sunny")
    }

    @Test func aLongWordStopsAtTheLimit() {
        let hand = hand()
        view.text = String(repeating: "a", count: 90)
        hand.changed(view)
        #expect(heard.text.count == TextLimit.relatedWord && view.text?.count == TextLimit.relatedWord)
    }

    @Test func returnNeverClosesTheKeyboardItself() {
        let hand = hand()
        view.text = "sunny"
        #expect(!hand.textFieldShouldReturn(view))
        #expect(heard.text == "sunny" && heard.returns == 1)
    }

    @Test func backspaceIsOnlyPassedOnWhenTheFieldIsEmpty() {
        let heard = heard
        view.onBack = { heard.backs += 1 }
        view.text = "S"
        view.deleteBackward()
        #expect(heard.backs == 0)
        view.text = ""
        view.deleteBackward()
        #expect(heard.backs == 1)
    }
}

@MainActor @Suite struct WordToneTests {
    @Test(arguments: [WordTone.similar, .opposite, .root])
    func everyWordReadsWellOnItsTile(_ tone: WordTone) {
        #expect(contrast(tone.on, tone.onInk) > 6)
        #expect(contrast(tone.off, tone.offInk) > 5)
    }

    private func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        func light(_ v: UInt32) -> Double {
            func part(_ s: UInt32) -> Double {
                let c = Double(v >> s & 0xFF) / 255
                return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * part(16) + 0.7152 * part(8) + 0.0722 * part(0) + 0.05
        }
        return max(light(a), light(b)) / min(light(a), light(b))
    }
}
