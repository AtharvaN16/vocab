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

    private static let slang = [
        "mate | close friend (British)",
        "knackered | very tired, exhausted",
        "brolly | umbrella (informal)",
        "gutted | deeply disappointed",
        "plastered | very drunk",
        "barmy | insane, crazy",
        "chuffed | very pleased, proud",
        "gobsmacked | astonished, amazed",
        "blimey | expression of surprise",
        "cheers | thanks or good luck",
        "loo | toilet",
        "telly | television",
        "skint | out of money, broke",
        "pants | poor quality, bad",
        "snog | kiss passionately",
        "nonsense | rubbish, lies",
        "prat | fool, idiot",
        "chunder | vomit, throw up",
        "quid | pound sterling (£)",
        "biscuit | cookie",
        "wally | foolish person",
        "nutter | crazy person",
        "bloke | man, fellow",
        "chav | a young lower class person",
        "tosser | a foolish or annoying person",
        "gob | mouth or to eat",
        "dosh | money",
        "blag | obtain by trickery",
        "suss | figure out or understand",
        "plonk | cheap, low quality wine",
        "nosh | food or to eat",
        "chatty | talks a lot",
        "garrulous | excessively talkative",
        "loquacious | speaks too much",
        "voluble | quick to talk",
        "talkative | likes to speak",
        "verbose | uses many words",
        "wordy | uses many words",
        "babbler | one who talks excessively",
        "chatterbox | someone who talks a lot",
        "blabbermouth | person who talks too much",
        "windbag | talker who uses empty words",
        "bloviate | talk loudly and at length",
        "blather | speak nonsense",
        "yak | talk too much",
        "ramble | speak aimlessly",
        "prattle | talk in a childish way",
        "jabber | talk rapidly",
        "blatherer | person who blathers",
        "rant | speak at length angrily",
        "chatter | talk frequently and loudly",
        "synergy | collaborative interaction that enhances performance",
        "leverage | use something to one's advantage",
        "paradigm | model or typical example",
        "catalyst | something that accelerates change",
        "framework | structured plan or system",
        "optimization | process of improving efficiency",
        "scalability | capacity to grow or expand",
        "initiative | new project or action plan",
        "benchmark | standard for comparison",
        "milestone | significant event or goal",
        "deliverable | item or outcome to hand over",
        "roi | return on investment measurement",
        "kpi | key performance indicator",
    ]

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
        if instructions.hasPrefix(DescribePrompt.lead) {
            let have = Set((prompt.components(separatedBy: "ALREADY HAVE, do not repeat: ")[safe: 1] ?? "")
                .components(separatedBy: ", "))
            let count = prompt.firstMatch(of: /HOW MANY: (\d+)/).flatMap { Int($0.1) } ?? 20
            return slang.filter { !have.contains(String($0.prefix { $0 != "|" }).trimmingCharacters(in: .whitespaces)) }
                .prefix(count).joined(separator: "\n")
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
