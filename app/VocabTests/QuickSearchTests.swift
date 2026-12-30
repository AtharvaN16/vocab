import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct QuickSearchTests {
    private final class Count { var reloads = 0 }

    private static func entry(_ word: String, _ meaning: String = "a sudden change of mind") -> WordLookup {
        WordLookup(headword: word, senses: [Sense(partOfSpeech: "Noun", definition: meaning, examples: [])], details: nil)
    }

    private func search(in context: ModelContext, count: Count = Count(), wait: Double = 0,
                        answer: QuickAnswer, guess: QuickAnswer = .missing) -> QuickSearch {
        QuickSearch(reload: { count.reloads += 1 },
                    look: { _ in
                        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                        return answer
                    },
                    guess: { _ in guess },
                    context: { context })
    }

    @Test func aFastAnswerShowsNoGreyLines() async throws {
        let count = Count()
        let search = search(in: try makeTestContext(), count: count, answer: .found(Self.entry("caprice")))
        await search.begin(" caprice ")
        #expect(search.phase == .found)
        #expect(search.canAdd)
        #expect(count.reloads == 0)
        search.present()
        #expect(search.face.word == "Caprice")
        #expect(search.face.text == "A sudden change of mind")
        #expect(!search.face.shown)
        try await until { search.face.shown && count.reloads == 1 }
        search.end()
    }

    @Test func greyLinesStayLongEnoughToBeSeen() async throws {
        let search = search(in: try makeTestContext(), wait: 0.4, answer: .found(Self.entry("caprice")))
        let start = Date.now
        await search.begin("caprice")
        #expect(search.face.bars)
        #expect(Date.now.timeIntervalSince(start) >= 1)
        search.end()
    }

    @Test func addSavesTheWord() async throws {
        let context = try makeTestContext()
        let search = search(in: context, answer: .found(Self.entry("caprice")))
        await search.begin("caprice")
        search.keep()
        #expect(Word.find("caprice", in: context) != nil)
    }

    @Test func aSavedWordHasNoAdd() async throws {
        let context = try makeTestContext()
        _ = makeWord("caprice", in: context)
        let search = search(in: context, answer: .found(Self.entry("caprice")))
        await search.begin("Caprice")
        #expect(search.owned)
        #expect(!search.canAdd)
    }

    @Test func lookUpChangesTheNameToTheRightWord() async throws {
        let search = search(in: try makeTestContext(), answer: .missing, guess: .found(Self.entry("caprice")))
        await search.begin("capprice")
        #expect(search.phase == .missing)
        #expect(!search.canAdd)
        #expect(search.pick == SearchPick(text: "capprice", missing: true))
        search.present()
        #expect(search.face.text == "Word not found")
        await search.lookUp()
        search.present()
        try await until { search.face.word == "Caprice" }
        #expect(search.face.renamed)
        #expect(search.canAdd)
        #expect(search.pick == SearchPick(text: "caprice", missing: false))
        search.end()
    }

    @Test func aClosedCardIsNeverDrawnAgain() async throws {
        let count = Count()
        let search = search(in: try makeTestContext(), count: count, answer: .found(Self.entry("caprice")))
        await search.begin("caprice")
        search.present()
        search.end()
        try await Task.sleep(for: .seconds(0.4))
        #expect(count.reloads == 0)
    }
}

@MainActor
@Suite struct LaterWordsTests {
    private func defaults() throws -> UserDefaults {
        let name = "later-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defaults.removePersistentDomain(forName: name)
        return defaults
    }

    private static func found(_ word: String) -> QuickAnswer {
        .found(WordLookup(headword: word, senses: [Sense(partOfSpeech: "Noun", definition: "a meaning", examples: [])], details: nil))
    }

    @Test func aWordWaitsOnce() throws {
        let defaults = try defaults()
        LaterWords.add("caprice ", in: defaults)
        LaterWords.add("Caprice", in: defaults)
        LaterWords.add("  ", in: defaults)
        #expect(LaterWords.waiting(in: defaults) == ["caprice"])
    }

    @Test func waitingWordsAreSavedWhenTheNetworkIsBack() async throws {
        let defaults = try defaults()
        let context = try makeTestContext()
        ["caprice", "qwxz", "solace"].forEach { LaterWords.add($0, in: defaults) }
        var told: [Toast] = []
        await LaterWords.collect(in: context, defaults: defaults, look: { $0 == "qwxz" ? .missing : Self.found($0) },
                                 notify: { told.append($0) })
        #expect(LaterWords.waiting(in: defaults).isEmpty)
        #expect(Word.find("caprice", in: context) != nil)
        #expect(Word.find("solace", in: context) != nil)
        #expect(told == [.done("Added Caprice"), .failed("Couldn’t find qwxz"), .done("Added Solace")])
    }

    @Test func withoutANetworkTheWordsKeepWaiting() async throws {
        let defaults = try defaults()
        LaterWords.add("caprice", in: defaults)
        await LaterWords.collect(in: try makeTestContext(), defaults: defaults, look: { _ in .offline }, notify: { _ in })
        #expect(LaterWords.waiting(in: defaults) == ["caprice"])
    }
}

@MainActor
private func until(_ ready: () -> Bool) async throws {
    for _ in 0..<400 where !ready() { try await Task.sleep(for: .milliseconds(10)) }
    #expect(ready())
}
