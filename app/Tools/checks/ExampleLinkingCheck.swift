import Foundation

@main struct ExampleLinkingCheck {
    static func main() {
        var fails = 0
        func check(_ c: Bool, _ m: String) { if !c { print("FAIL: \(m)"); fails += 1 } }
        let a = CuratedSense(partOfSpeech: "", definition: "a male goose")
        let b = CuratedSense(partOfSpeech: "", definition: "a look")
        let c = CuratedSense(partOfSpeech: "", definition: "a fool")
        func ex(_ t: String, _ s: CuratedSense?) -> CuratedExample { CuratedExample(text: t, senseID: s?.id) }
        func written(_ texts: String...) -> [WrittenExample] { texts.map { WrittenExample($0, language: .english) } }

        check(ExampleSlots.pick(Curated(examples: [ex("x", nil)])) == [ExampleSlot(senseID: nil, count: 2)],
              "pickNoMeanings")
        check(ExampleSlots.pick(Curated(senses: [a])) == [ExampleSlot(senseID: a.id, count: 2)], "pickOneMeaning")
        let uneven = Curated(senses: [a, b, c], examples: [ex("a1", a), ex("c1", c), ex("a2", a)])
        check(ExampleSlots.pick(uneven) == [ExampleSlot(senseID: b.id, count: 1), ExampleSlot(senseID: c.id, count: 1)],
              "pickFewestFirst")
        check(ExampleSlots.pick(Curated(senses: [a, b, c])) == [ExampleSlot(senseID: a.id, count: 1), ExampleSlot(senseID: b.id, count: 1)],
              "pickFewestFirst ties")

        let sa = ExampleSlot(senseID: a.id, count: 1), sb = ExampleSlot(senseID: b.id, count: 1)
        let gone = ExampleSlots.assemble([(sa, written("The gander hissed.")), (sb, written("She took a gander at it."))],
                                         into: Curated(senses: [a, c]))
        check(gone.map(\.text) == ["The gander hissed."], "assembleDropsGoneMeaning text")
        check(gone.first?.senseID == a.id && gone.first?.guessed == nil, "assembleDropsGoneMeaning link")

        let had = Curated(senses: [a, b], examples: [ex("The gander hissed at us.", a)])
        let dup = ExampleSlots.assemble([(sa, written("the gander hissed at us", "Every gander honked.")),
                                         (sb, written("Every gander honked!", "Take a gander."))], into: had)
        check(dup.map(\.text) == ["Every gander honked.", "Take a gander."], "assembleDedupes \(dup.map(\.text))")
        check(dup.map(\.senseID) == [a.id, b.id], "assembleDedupes keeps first slot")

        let none = ExampleSlots.assemble([(ExampleSlot(senseID: nil, count: 2), written("A gander."))], into: Curated())
        check(none.count == 1 && none[0].senseID == nil, "assemble no meanings")

        check(ExamplePrompt.parse("(b) The gander hissed at the dog.", word: "gander", existing: [], count: 1).map(\.text)
              == ["The gander hissed at the dog."], "parseStripsLetter")
        check(ExamplePrompt.parse("I can't help with that request today.", word: "gander", existing: [], count: 2).map(\.text) == [],
              "parseRejectsRefusal")
        check(ExamplePrompt.parse("Sure! Here are two sentences:", word: "gander", existing: [], count: 2).map(\.text) == [],
              "parseRejectsRefusal preamble")
        check(ExamplePrompt.parse("Both ganders hissed at the fox.", word: "gander", existing: [], count: 1).map(\.text)
              == ["Both ganders hissed at the fox."], "parseKeepsInflection")
        let three = "The gander hissed.\nA gander honked loudly.\nOne gander waddled off."
        check(ExamplePrompt.parse(three, word: "gander", existing: [], count: 1).map(\.text) == ["The gander hissed."], "parseCapsCount")
        check(ExamplePrompt.parse("1. \"The gander hissed.\"\n- the gander hissed", word: "gander", existing: [], count: 2).map(\.text)
              == ["The gander hissed."], "parse cleanup and dedupe")
        check(ExamplePrompt.parse("The gander hissed.", word: "gander", existing: ["The gander hissed"], count: 2).map(\.text) == [],
              "parse dedupes existing")

        let u = ExamplePrompt.user(word: "gander", meaning: "a look", otherMeanings: ["a male goose"],
                                   existing: ["Take a gander."], count: 1)
        check(u == "Word: gander\nMeaning to show: a look\nDo not use these other meanings:\n- a male goose\nExamples it already has:\n- Take a gander.\nWrite 1 new example sentence, one per line.",
              "user prompt \(u)")
        check(ExamplePrompt.user(word: "w", meaning: nil, otherMeanings: [], existing: [], count: 2)
              == "Word: w\nWrite 2 new example sentences, one per line.", "user prompt bare")

        check(MeaningPrompt.parse("b", meanings: 3) == 1, "meaningParse b")
        check(MeaningPrompt.parse("(c) because it fits", meanings: 3) == 2, "meaningParse (c)")
        check(MeaningPrompt.parse("d", meanings: 3) == nil, "meaningParse out of range")
        check(MeaningPrompt.parse("I am not sure", meanings: 3) == nil, "meaningParse prose")
        check(MeaningPrompt.user(word: "w", meanings: ["x", "y"], sentence: "s")
              == "Word: w\nMeanings:\n(a) x\n(b) y\nSentence: s", "meaning user prompt")

        check(WordForms.contains("tidy", in: "She tidied the desk."), "forms y")
        check(!WordForms.contains("gander", in: "A goose honked."), "forms missing")
        for (word, sentence) in [("abet", "She abetted the escape."), ("aver", "He averred his innocence."),
                                 ("demur", "They demurred at first."), ("laconic", "He answered laconically."),
                                 ("gentle", "She gently closed the door."), ("subtle", "The tone shifted subtly."),
                                 ("ineffable", "The view was ineffably sad."), ("smite", "He was smitten at once."),
                                 ("o'clock", "We met at nine o’clock."), ("bête noire", "Taxes are her bêtes noires."),
                                 ("abet", "Abetting a thief is a crime.")] {
            check(WordForms.contains(word, in: sentence), "formsInflected \(word)")
        }
        check(!WordForms.contains("abet", in: "The alphabet song."), "forms not inside another word")
        check(!WordForms.contains("gall", in: "She went to the gallery."), "forms prefix needs a long word")

        let live = Curated(senses: [a])
        let kept = ExampleSlots.keeping([ex("The gander hissed.", a), ex("Take a gander.", b), ex("A gander.", nil)], in: live)
        check(kept.map(\.text) == ["The gander hissed.", "A gander."], "keepingDropsGoneMeaning \(kept.map(\.text))")

        check(SortRetry.endsSweep(URLError(.notConnectedToInternet)), "endsSweep offline")
        check(SortRetry.endsSweep(ExplainerError.rateLimited("x")), "endsSweep rate limit")
        check(SortRetry.endsSweep(ExplainerError.noKey("x")), "endsSweep no key")
        check(!SortRetry.endsSweep(ExplainerError.unavailable("Groq returned 400.")), "skips a refused example")
        check(!SortRetry.endsSweep(CocoaError(.featureUnsupported)), "skips other errors")
        print(fails == 0 ? "PASS" : "FAILED")
        exit(fails == 0 ? 0 : 1)
    }
}
