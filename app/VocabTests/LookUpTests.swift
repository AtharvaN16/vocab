import Foundation
import Testing
@testable import Vocab

@MainActor
@Suite struct LookUpTests {
    private struct Canned: Explainer {
        var label = "Canned"
        var reply = ""
        var failure: Error?

        func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { out in
                if let failure { return out.finish(throwing: failure) }
                out.yield(String(reply.prefix(reply.count / 2)))
                out.yield(reply)
                out.finish()
            }
        }
    }

    private static let pages = ["triad": "A group of three.", "tirade": "A long, angry speech."].reduce(into: [String: WordLookup]()) {
        $0[$1.key] = WordLookup(headword: $1.key, senses: [Sense(partOfSpeech: "Noun", definition: $1.value, examples: [])], details: nil)
    }

    private func find(_ typed: String, reply: String? = nil, failure: Error? = nil, guesses: [String] = []) async throws -> WordLookup? {
        let explainer = reply != nil || failure != nil ? Canned(reply: reply ?? "", failure: failure) : nil
        return try await LookUp.find(typed, ask: explainer, guesses: guesses) { Self.pages[$0] }
    }

    @Test func aMisspellingGetsTheDictionaryWord() async throws {
        let found = try #require(try await find("triade", reply: "triadic | invented\ntriad | three things"))
        #expect(found.headword == "triad")
        #expect(found.senses.first?.definition == "A group of three.")
    }

    @Test func aWordInUseKeepsItsNameAndGetsTheWrittenMeaning() async throws {
        let found = try #require(try await find("Rizzler", reply: "rizzler | someone with a lot of charm"))
        #expect(found.headword == "Rizzler")
        #expect(found.senses.map(\.definition) == ["Someone with a lot of charm"])
        #expect(found.details?.senseTags == [] && found.details?.pronunciationsChecked == true)
        #expect(SenseRanker.different(found.senses, tags: found.details?.senseTags, headword: found.headword).count == 1)
    }

    @Test func withoutAIThePhonesSpellingHelps() async throws {
        #expect(try await find("tirad", guesses: ["tirad", "tried", "tirade"])?.headword == "tirade")
        #expect(try await find("tirad", guesses: ["a", "b", "c", "tirade"]) == nil)
        #expect(try await find("qqq") == nil)
    }

    @Test func aFailedAIFallsBackToTheSpelling() async throws {
        #expect(try await find("tirad", failure: ExplainerError.noKey(""), guesses: ["tirade"])?.headword == "tirade")
        await #expect(throws: ExplainerError.self) { try await find("qqq", failure: ExplainerError.noKey("")) }
    }

    @Test func nothingFitsIsNotAnError() async throws {
        #expect(try await find("qqq", reply: "none") == nil)
        #expect(try await find("qqq", reply: "qqq |") == nil)
    }

    @Test func messagesSayWhatWentWrong() {
        #expect(LookUp.message(for: URLError(.notConnectedToInternet)) == "No connection")
        #expect(LookUp.message(for: Wiktionary.LookupError.unanswered) == "The dictionary did not answer")
        #expect(LookUp.message(for: ExplainerError.noKey("")) == "The AI key did not work")
        for text in [LookUp.offer, LookUp.missing, LookUp.none, Wiktionary.LookupError.notFound.localizedDescription] {
            #expect(!text.localizedCaseInsensitiveContains("wiktionary"))
        }
    }

    @Test func onlyAnAnswerCountsAsMissing() throws {
        #expect(try Wiktionary.found(status: 200))
        #expect(try !Wiktionary.found(status: 404))
        #expect(throws: Wiktionary.LookupError.unanswered) { try Wiktionary.found(status: 503) }
        #expect(throws: Wiktionary.LookupError.unanswered) { try Wiktionary.found(status: 429) }
    }

    @Test func linesComeInOneAfterTheOtherAndFinish() {
        let half = (0..<3).map { LinesIn.shown(line: $0, at: 0.2) }
        #expect(half[0] > half[1] && half[1] > half[2])
        #expect((0..<12).allSatisfy { LinesIn.shown(line: $0, at: 0) == 0 && LinesIn.shown(line: $0, at: LinesIn.length) == 1 })
    }
}
