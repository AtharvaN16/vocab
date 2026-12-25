import Foundation
import Testing
@testable import Vocab

@MainActor
@Suite struct ClosestWordTests {
    private struct Canned: Explainer {
        var label = "Canned"
        var reply = ""
        var failure: ExplainerError?

        func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { out in
                if let failure { return out.finish(throwing: failure) }
                out.yield(String(reply.prefix(reply.count / 2)))
                out.yield(reply)
                out.finish()
            }
        }
    }

    private func page(_ word: String, _ definitions: [String], pos: String = "Adjective", article: String? = nil) -> WordLookup {
        WordLookup(headword: word, senses: definitions.map { Sense(partOfSpeech: pos, definition: $0, examples: []) },
                   details: nil, article: article)
    }

    private func find(_ reply: String, in language: Language = .spanish, pages: [String: WordLookup]) async throws -> ForeignEntry? {
        try await ClosestWord.find("insouciant", foreign: false, in: language, ask: Canned(reply: reply)) { pages[$0] }
    }

    @Test func untidyLinesAreRead() {
        let text = """
        Here are three words:
        1. **despreocupado** | carefree
        - la calma | calm | calmness
        "despreocupado" | without worry
        | nothing
        tranquilo | calm
        sereno | serene
        """
        #expect(ClosestWordPrompt.parse(text, language: .spanish) == [
            .init(word: "despreocupado", meaning: "carefree"), .init(word: "calma", meaning: "calm"),
            .init(word: "tranquilo", meaning: "calm"),
        ])
        #expect(ClosestWordPrompt.parse("no idea", language: .spanish).isEmpty)
        #expect(ClosestWordPrompt.parse("essen | to eat\nEssen | food", language: .german).map(\.word) == ["essen", "Essen"])
    }

    @Test func promptNamesTheTypedLanguage() {
        #expect(ClosestWordPrompt.user("insouciant", foreign: false, in: .korean) == "ENGLISH: insouciant")
        #expect(ClosestWordPrompt.user("먹었습니다", foreign: true, in: .korean) == "KOREAN: 먹었습니다")
        let plain = ClosestWordPrompt.instructions(for: .korean, foreign: false, example: false)
        #expect(plain.contains("real Korean words") && !plain.contains("바다"))
        #expect(ClosestWordPrompt.instructions(for: .korean, foreign: false, example: true).contains("바다 | sea"))
    }

    @Test func firstWordInTheDictionaryWins() async throws {
        let pages = ["despreocupado": page("despreocupado", ["carefree, nonchalant"]), "casual": page("casual", ["accidental"])]
        let entry = try #require(try await find("inventado | carefree\ndespreocupado | carefree\ncasual | relaxed", pages: pages))
        #expect(entry.headword == "despreocupado")
        #expect(entry.lead.definition == "carefree")
        #expect(entry.lead.language == .spanish)
    }

    @Test func cardShowsTheDictionaryMeaningNotTheWordsOfTheAI() async throws {
        let number = "In the traditional Japanese number system, ten vigintillion"
        let pages = ["불가사의": page("불가사의", [number, "mysteriousness"], pos: "Noun")]
        let entry = try #require(try await find("불가사의 | beyond words, mysterious", in: .korean, pages: pages))
        #expect(entry.lead.definition == "mysteriousness")
        let odd = try #require(try await find("우비다 | gloomy", in: .korean, pages: ["우비다": page("우비다", ["to poke; to scrape out"], pos: "Verb")]))
        #expect(odd.lead.definition == "to poke")
    }

    @Test func aMeaningTheDictionaryConfirmsWins() async throws {
        let pages = ["éclatant": page("éclater", ["to burst"], pos: "Verb"), "joufflu": page("joufflu", ["chubby-cheeked"]),
                     "enthousiaste": page("enthousiaste", ["inspired, passionate", "enthusiastic"])]
        let reply = "éclatant | shining, bright\njoufflu | cheerful, joyous\nenthousiaste | enthusiastic"
        let best = try #require(try await find(reply, in: .french, pages: pages))
        #expect(best.headword == "enthousiaste" && best.lead.definition == "enthusiastic")
        let own = try #require(try await find(reply, in: .french, pages: pages.filter { $0.key != "enthousiaste" }))
        #expect(own.headword == "joufflu")
        let form = try #require(try await find(reply, in: .french, pages: pages.filter { $0.key == "éclatant" }))
        #expect(form.headword == "éclater")
    }

    @Test func theTypedWordIsShownWhenTheDictionaryHasIt() async throws {
        let entry = try #require(try await find("despreocupado | relaxed", pages: ["despreocupado": page("despreocupado", ["relaxed", "insouciant"])]))
        #expect(entry.lead.definition == "insouciant")
        let relaxed = try #require(try await find("느긋하다 | be relaxed", in: .korean, pages: ["느긋하다": page("느긋하다", ["slow", "relaxed, carefree"])]))
        #expect(relaxed.lead.definition == "relaxed")
    }

    @Test func nounKeepsItsArticle() async throws {
        let entry = try #require(try await find("la manipulación | manipulation",
                                                pages: ["manipulación": page("manipulación", ["manipulation"], pos: "Noun", article: "la")]))
        #expect(Article.join(entry.article, entry.headword) == "la manipulación")
    }

    @Test func nothingInTheDictionaryGivesNoCard() async throws {
        #expect(try await find("quiet | calm\nsilent | not speaking", in: .korean, pages: [:]) == nil)
        #expect(try await find("", pages: [:]) == nil)
        #expect(try await find("vacío | empty", pages: ["vacío": page("vacío", [])]) == nil)
    }

    @Test func failuresReachTheCard() async {
        await #expect(throws: ExplainerError.self) {
            try await ClosestWord.find("x", foreign: false, in: .french, ask: Canned(failure: .rateLimited("429"))) { _ in nil }
        }
        await #expect(throws: URLError.self) {
            try await ClosestWord.find("x", foreign: false, in: .french, ask: Canned(reply: "eau | water")) { _ in
                throw URLError(.notConnectedToInternet)
            }
        }
        #expect(ClosestWord.message(for: URLError(.notConnectedToInternet)) == "No connection")
        #expect(ClosestWord.message(for: ExplainerError.rateLimited("")) == "The AI is busy. Try again in a moment.")
        #expect(ClosestWord.message(for: ExplainerError.noKey("")) == "The AI key did not work")
        #expect(ClosestWord.message(for: ExplainerError.unavailable("raw")) == "The AI did not answer")
    }

    @Test func onlyAWorkingAIIsOffered() {
        #expect(!Engine.working(TemplateExplainer()))
        #expect(!Engine.working(CloudExplainer(provider: .groq, key: "", model: "m")))
        #expect(Engine.working(CloudExplainer(provider: .groq, key: "k", model: "m")))
        #expect(Engine.working(AppleExplainer()) == AppleExplainer.isAvailable)
    }
}
