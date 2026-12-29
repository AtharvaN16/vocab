import Foundation
import Testing
@testable import Vocab

@MainActor private final class ScriptedAI: Explainer {
    let label = "Scripted"
    var replies: [Result<String, any Error>]
    var prompts: [String] = [], instructions: [String] = []

    init(_ replies: [Result<String, any Error>]) { self.replies = replies }

    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
        prompts.append(prompt)
        self.instructions.append(instructions)
        let reply = replies.isEmpty ? .success("") : replies.removeFirst()
        return AsyncThrowingStream {
            if case .success(let text) = reply { $0.yield(text) }
            if case .failure(let error) = reply { $0.finish(throwing: error) } else { $0.finish() }
        }
    }
}

@MainActor @Suite struct SectionAITests {
    private let ask = AIAsk(instructions: "I", prompt: "P", fix: .note("Why."))

    private func run(_ ai: ScriptedAI, backup: ScriptedAI? = nil, ask: AIAsk? = nil) async -> Result<String, AIFailure> {
        await AIRun.answer([ask ?? self.ask], from: ai, backup: backup, pause: .zero) { $0[0].hasPrefix("good") ? $0[0] : nil }
    }

    @Test func aGoodFirstAnswerAsksOnce() async {
        let ai = ScriptedAI([.success("good")])
        #expect(await run(ai) == .success("good") && ai.prompts == ["P"])
    }

    @Test func anUnusableAnswerIsReworded() async {
        let ai = ScriptedAI([.success("bad words"), .success("good")])
        #expect(await run(ai) == .success("good"))
        #expect(ai.prompts.count == 2 && ai.prompts[1].contains("Why.") && ai.prompts[1].contains("bad words"))
    }

    @Test func aDropSendsTheSamePromptAgain() async {
        for error: any Error in [URLError(.networkConnectionLost), ExplainerError.rateLimited("")] {
            let ai = ScriptedAI([.failure(error), .success("good")])
            #expect(await run(ai) == .success("good") && ai.prompts == ["P", "P"])
        }
    }

    @Test func noConnectionAndABadKeyAreNotRetried() async {
        let offline = ScriptedAI([.failure(URLError(.notConnectedToInternet))])
        #expect(await run(offline) == .failure(.offline) && offline.prompts.count == 1)
        let key = ScriptedAI([.failure(ExplainerError.noKey(""))]), backup = ScriptedAI([.success("good")])
        #expect(await run(key, backup: backup) == .failure(.badKey) && key.prompts.count == 1 && backup.prompts.isEmpty)
    }

    @Test func theBackupStepsInAndTheFirstCauseStays() async {
        let offline = [Result<String, any Error>.failure(URLError(.notConnectedToInternet))]
        #expect(await run(ScriptedAI(offline), backup: ScriptedAI([.success("good")])) == .success("good"))
        #expect(await run(ScriptedAI(offline), backup: ScriptedAI([.success("bad")])) == .failure(.offline))
    }

    @Test func twoUnusableAnswersEndWithNothing() async {
        let ai = ScriptedAI([.success("bad"), .success("bad")])
        #expect(await run(ai) == .failure(.nothing) && ai.prompts.count == 2)
    }

    @Test func originWithoutHistoryIsNotPushed() async {
        let ai = ScriptedAI([.success("bad"), .success("good")])
        #expect(await run(ai, ask: AIAsk(instructions: "I", prompt: "P", fix: .stop)) == .failure(.nothing))
        #expect(ai.prompts.count == 1)
    }

    @Test func noEngineSaysSo() async {
        let reply = await AIRun.answer([ask], from: TemplateExplainer()) { $0.first }
        #expect(reply == .failure(.noAI))
    }

    @Test func relatedPromptHoldsTheMeanings() {
        let prompt = RelatedPrompt.user(word: "bank", meanings: ["The side of a river."], opposite: false, existing: ["shore"])
        #expect(prompt.contains("this meaning of it:\n- The side of a river.\n") && prompt.contains("Already listed: shore"))
    }
}

@MainActor @Suite struct OriginTrailTests {
    private let pages = ["techy": "From tech +\u{200E} -y. Compare techie.",
                         "tech": "Clipping of technology, technician, and technique.",
                         "technology": "Learned borrowing from Ancient Greek τεχνολογία (tekhnología), from τέχνη (tékhnē, “art”) + -λογία. By surface analysis, techno- +\u{200E} -logy."]

    @Test func theNextWordIsFound() {
        #expect(OriginTrail.parent(in: "techy +\u{200E} -ness") == "techy")
        #expect(OriginTrail.parent(in: "From happy + -ness.") == "happy")
        #expect(OriginTrail.parent(in: "un- +\u{200E} happy") == "happy")
        #expect(OriginTrail.parent(in: "Clipping of technology, technician, and technique.") == "technology")
        #expect(OriginTrail.parent(in: pages["technology"]!) == nil)
        #expect(OriginTrail.parent(in: "Coined by Horace Walpole + others.") == nil)
        #expect(OriginTrail.parent(in: "Unknown.") == nil)
    }

    @Test func techinessLeadsToGreek() async {
        let steps = await OriginTrail.follow("techy +\u{200E} -ness", of: "techiness") { pages[$0] }
        #expect(steps.map(\.word) == ["techy", "tech", "technology"])
        #expect(OriginTrail.shallow("From *techy* plus the ending *-ness*.", trail: steps))
        #expect(!OriginTrail.shallow("From Greek *tekhnē*, art.", trail: steps))
        let prompt = OriginPrompt.user(word: "techiness", definitions: [], etymology: "techy + -ness", trail: steps)
        #expect(prompt.contains("Dictionary history of technology: Learned borrowing from Ancient Greek"))
        let plain = OriginTrail.dictionaryText("techy +\u{200E} -ness", trail: steps)
        #expect(plain.hasPrefix("techy + -ness. Technology: Learned borrowing from Ancient Greek") && plain.hasSuffix("."))
    }

    @Test func aLoopOrAMissingPageEndsTheTrail() async {
        #expect(await OriginTrail.follow("b + -y", of: "a") { _ in "a + -s" }.map(\.word) == ["b"])
        #expect(await OriginTrail.follow("b + -y", of: "a") { _ in throw URLError(.notConnectedToInternet) }.isEmpty)
    }

    @Test func reconstructedFormsDoNotTurnBold() {
        #expect(!OriginTrail.dictionaryText("From Proto-Germanic *hampą.", trail: []).contains("*"))
    }
}
