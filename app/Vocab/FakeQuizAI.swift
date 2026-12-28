#if DEBUG
import Foundation

final class FakeQuizAI: Explainer, @unchecked Sendable {
    static let shared = FakeQuizAI()
    var label: String { "Fake quiz AI" }
    private var target = ""

    private var delay: Double {
        let args = ProcessInfo.processInfo.arguments
        return args.firstIndex(of: "-fakeAIDelay").flatMap { args[safe: $0 + 1] }.flatMap(Double.init) ?? 0.6
    }

    private static func section(_ instructions: String, _ prompt: String) -> String? {
        let word = prompt.components(separatedBy: .newlines).first { $0.hasPrefix("Word: ") }?.dropFirst(6) ?? "It"
        if instructions == OriginPrompt.instructions || instructions == OriginPrompt.retellInstructions {
            return "ORIGIN: From Latin *sanguis*, blood, which was once thought to make people cheerful.\nSAME ROOT: sangfroid, sangria, consanguinity"
        }
        if instructions == RelatedPrompt.instructions {
            return prompt.contains("mean the opposite") ? "gloomy\ndespondent" : "hopeful\nbuoyant\noptimistic\nbullish"
        }
        if instructions == LookUpPrompt.instructions {
            return "\(prompt.dropFirst(LookUpPrompt.user("").count)) | A group of three related people or things."
        }
        if instructions == DefinitionPrompt.instructions { return "Cheerful and sure that things will go well.\nOf a deep, warm red." }
        guard instructions == ExamplePrompt.instructions else { return nil }
        return "The word \(word) stayed with them long after the letter had been read.\nNobody at the table could say \(word) without smiling."
    }

    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
        let reply: String
        if let language = Language.foreign.first(where: { instructions.contains("real \($0.name) words") }) {
            reply = switch language {
            case .french: "insouciant | carefree"
            case .german: "unbekümmert | carefree"
            case .korean: "무심 | indifference"
            case .english, .spanish: "despreocupado | carefree"
            }
        } else if let made = Self.section(instructions, prompt) {
            reply = made
        } else if let line = prompt.components(separatedBy: .newlines).first(where: { $0.hasPrefix("Target word: ") }) {
            target = String(line.dropFirst("Target word: ".count).prefix { $0.isLetter || $0 == "-" })
            reply = "SENTENCE: After the long meeting, everyone agreed the new plan was \(QuizQuestion.blank) and worth trying again next week."
        } else {
            let words = prompt.components(separatedBy: .newlines)
                .filter { $0.hasPrefix("- ") }
                .compactMap { $0.dropFirst(2).split(separator: ":").first.map(String.init) }
            reply = words.map { "\($0): \($0 == target ? "YES" : "NO")" }.joined(separator: "\n")
        }
        let wait = delay
        return AsyncThrowingStream { continuation in
            let task = Task {
                try? await Task.sleep(for: .seconds(wait))
                continuation.yield(reply)
                continuation.finish()
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}
#endif
