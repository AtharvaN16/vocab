import Foundation
import FoundationModels

protocol Explainer {
    var label: String { get }
    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error>
    func answer(word: String, facts: String, question: String) -> AsyncThrowingStream<String, Error>
}

extension Explainer {
    func answer(word: String, facts: String, question: String) -> AsyncThrowingStream<String, Error> {
        respond(instructions: TutorPrompt.instructions,
                prompt: TutorPrompt.user(word: word, facts: facts, question: question))
    }
}

enum Engine: String, CaseIterable, Identifiable {
    case automatic, cloud = "groq", apple, templates
    var id: String { rawValue }
    var title: String {
        switch self {
        case .automatic: "Automatic"
        case .cloud: "Your API key"
        case .apple: "Apple (on-device)"
        case .templates: "Templates (no AI)"
        }
    }

    static func resolve(_ choice: Engine) -> any Explainer {
        switch choice {
        case .apple: return AppleExplainer()
        case .cloud:
            return AIConfig.userExplainer ?? AIConfig.bundledGroq
                ?? CloudExplainer(provider: AIConfig.provider, key: "", model: AIConfig.model(for: AIConfig.provider))
        case .templates: return TemplateExplainer()
        case .automatic:
            if let mine = AIConfig.userExplainer { return mine }
            if AppleExplainer.isAvailable { return AppleExplainer() }
            if let bundled = AIConfig.bundledGroq { return bundled }
            return TemplateExplainer()
        }
    }

    static func cloud() -> CloudExplainer? {
        AIConfig.userExplainer ?? AIConfig.bundledGroq
    }
}

enum TutorPrompt {
    static let instructions = """
    You help a fluent, native English speaker bring precise, literary words into their \
    active vocabulary. Base every claim about the word's meaning on the DICTIONARY FACTS \
    provided. If the facts do not settle something, say you are unsure rather than guess. \
    Write plainly and briefly, under 150 words, with no preamble. \
    Use plain text only: no markdown, asterisks, pound signs or backticks. \
    Put each example sentence, synonym or quiz question on its own line, \
    separated by a blank line. \
    Answer only the question asked. Do not add quizzes, quiz questions, synonym \
    lists or other extra sections unless the question asks for them.
    """

    static func user(word: String, facts: String, question: String) -> String {
        "WORD: \(word)\n\nDICTIONARY FACTS:\n\(facts)\n\nQUESTION: \(question)"
    }
}

enum GeneralPrompt {
    static let instructions = """
    You help a fluent, native English speaker express themselves with precise, \
    literary words. Answer the question plainly and briefly, under 150 words, with \
    no preamble. Use plain text only: no markdown, asterisks, pound signs or backticks. \
    Put each example sentence or list item on its own line, separated by a blank line. \
    Whenever you suggest an English word or short set phrase the reader could learn, \
    write it inside double square brackets, like [[inquisitive]], only the first time \
    you name it, and never bracket words inside example sentences. \
    If you are unsure of a fact, say so rather than guess.
    """

    static func user(question: String, previous: (question: String, answer: String)?,
                     about word: String? = nil) -> String {
        let topic = word.map { "WORD: \($0)\n\n" } ?? ""
        guard let previous else { return word == nil ? question : topic + "QUESTION: \(question)" }
        return topic + "EARLIER QUESTION: \(previous.question)\n\nEARLIER ANSWER: \(previous.answer)\n\nFOLLOW-UP: \(question)"
    }
}

enum FindWordPrompt {
    static let instructions = """
    You find the precise English word for a description. Suggest 4 to 6 real English \
    words or short set phrases that fit, the most precise first. Prefer words a well-read \
    adult would use in writing. Output one per line, exactly as: word | gloss \
    The gloss says in under 10 words how the word fits the description. \
    Write each word in lowercase unless it is a proper noun. \
    No numbering, no bullets, no other text.
    """

    static func matches(_ text: String) -> Bool {
        let t = text.lowercased()
        return cues.contains { t.contains($0) }
    }

    private static let cues = [
        "word for", "words for", "word that", "words that", "word which", "words which",
        "word meaning", "word to describe", "word to say", "single word", "one word",
        "word or phrase", "words or phrases", "phrase for", "phrase that", "term for",
        "what do you call", "synonym", "another way to say", "better way to say",
    ]

    struct Candidate: Hashable {
        var word: String
        var gloss: String
    }

    private static func lowercasedStart(_ w: String) -> String {
        guard let first = w.first, first.isUppercase,
              w.dropFirst().allSatisfy({ !$0.isUppercase }) else { return w }
        let eponyms = ["machiavellian", "byzantine", "kafkaesque", "orwellian", "pyrrhic",
                       "dickensian", "sisyphean", "herculean", "freudian", "panglossian"]
        if eponyms.contains(where: { w.lowercased().hasPrefix($0) }) { return w }
        return first.lowercased() + w.dropFirst()
    }

    static func parse(_ text: String, complete: Bool) -> [Candidate] {
        var lines = text.components(separatedBy: .newlines)
        if !complete { lines.removeLast() }
        return lines.compactMap { line in
            let parts = line.split(separator: "|", maxSplits: 1).map {
                $0.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "-•*0123456789.)\"")))
            }
            guard parts.count == 2, !parts[0].isEmpty, parts[0].count < 40 else { return nil }
            return Candidate(word: lowercasedStart(parts[0]), gloss: parts[1])
        }
    }
}

struct AppleExplainer: Explainer {
    let label = "Apple Foundation Models · on-device"
    static var isAvailable: Bool { SystemLanguageModel.default.isAvailable }

    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            let task = Task {
                do {
                    guard Self.isAvailable else {
                        throw ExplainerError.unavailable("Apple Intelligence is off or unsupported on this device.")
                    }
                    let session = LanguageModelSession(instructions: instructions)
                    let stream = session.streamResponse(to: prompt)
                    for try await snapshot in stream {
                        continuation.yield(snapshot.content)
                    }
                    continuation.finish()
                } catch {
                    continuation.finish(throwing: error)
                }
            }
            continuation.onTermination = { _ in task.cancel() }
        }
    }
}

struct TemplateExplainer: Explainer {
    let label = "Templates · no AI"

    func answer(word: String, facts: String, question: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.yield("No AI engine is available, so here is what the dictionary says about “\(word)”:\n\n\(facts)")
            continuation.finish()
        }
    }

    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
        AsyncThrowingStream { continuation in
            continuation.finish(throwing: ExplainerError.unavailable(
                "No AI engine is available. Turn on Apple Intelligence, or pick another engine in Settings."))
        }
    }
}

enum ExplainerError: LocalizedError {
    case unavailable(String)
    case noKey(String)
    case rateLimited(String)
    var errorDescription: String? {
        switch self { case .unavailable(let m), .noKey(let m), .rateLimited(let m): m }
    }
}

nonisolated enum DefinitionPrompt {
    static let instructions = """
    You write dictionary definitions for a fluent, native English speaker who wants short, \
    plain meanings they can remember. Each definition is one line of under 14 words, in \
    everyday English, with no part-of-speech label, no quotation marks, no numbering and \
    no preamble. Never repeat or rephrase a definition you are told already exists.
    """

    static func user(word: String, existing: [String]) -> String {
        var p = "Word: \(word)\n"
        if !existing.isEmpty {
            p += "Definitions it already has:\n" + existing.map { "- \($0)" }.joined(separator: "\n") + "\n"
        }
        p += "Write up to two new definitions of different meanings or a simpler wording, one per line."
        return p
    }

    static func parse(_ text: String, existing: [String]) -> [String] {
        func key(_ s: String) -> String {
            s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        }
        var seen = Set(existing.map(key))
        var out: [String] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)]|[a-z][.)])\s*"#, with: "", options: .regularExpression)
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'"))
                .trimmingCharacters(in: .whitespaces)
            guard line.count > 3, !line.hasSuffix(":"), seen.insert(key(line)).inserted else { continue }
            if let first = line.first, first.isLowercase { line = first.uppercased() + line.dropFirst() }
            out.append(line)
            if out.count == 2 { break }
        }
        return out
    }
}

nonisolated enum ExamplePrompt {
    static let instructions = """
    You write natural example sentences that show how a word is used, for a fluent, native \
    English speaker. Each sentence is under 22 words, uses the word exactly once, and sounds \
    like something a good writer would say. Start each sentence with the letter of the meaning \
    it shows, in brackets, like (a). One sentence per line, no quotation marks, no preamble.
    """

    static func user(word: String, definitions: [String], existing: [String]) -> String {
        var p = "Word: \(word)\n"
        if !definitions.isEmpty {
            p += "Meanings:\n" + definitions.enumerated().map { i, d in "(\(letter(i))) \(d)" }.joined(separator: "\n") + "\n"
        }
        if !existing.isEmpty {
            p += "Examples it already has:\n" + existing.map { "- \($0)" }.joined(separator: "\n") + "\n"
        }
        p += "Write up to two new example sentences, one per line."
        return p
    }

    static func parse(_ text: String, meanings: Int, existing: [String]) -> [(index: Int?, text: String)] {
        var seen = Set(existing.map(key))
        var out: [(index: Int?, text: String)] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            var index: Int? = meanings == 1 ? 0 : nil
            if let m = line.firstMatch(of: /^\(([a-z])\)\s*/) {
                let i = Int(m.1.unicodeScalars.first!.value) - 97
                if i >= 0, i < meanings { index = i }
                line = String(line[m.range.upperBound...])
            }
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'")).trimmingCharacters(in: .whitespaces)
            guard line.count > 8, !line.hasSuffix(":"), seen.insert(key(line)).inserted else { continue }
            out.append((index, line))
            if out.count == 2 { break }
        }
        return out
    }

    static func letter(_ i: Int) -> String { String(Array("abcdefghijklmnopqrstuvwxyz")[i % 26]) }
    private static func key(_ s: String) -> String {
        s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }
}

nonisolated enum RelatedPrompt {
    static let instructions = """
    You suggest English words for a fluent, native speaker building an expressive vocabulary. \
    Give single words or very short set phrases only, one per line, lowercase unless a proper \
    noun, with no definitions, numbering, punctuation or preamble.
    """

    static func user(word: String, opposite: Bool, existing: [String]) -> String {
        var p = "Word: \(word)\n"
        if !existing.isEmpty { p += "Already listed: " + existing.joined(separator: ", ") + "\n" }
        p += opposite
            ? "Give up to four words that mean the opposite of it."
            : "Give up to four words that mean nearly the same, from everyday to literary."
        return p
    }

    static func parse(_ text: String, word: String, existing: [String]) -> [String] {
        var seen = Set((existing + [word]).map { $0.lowercased() })
        var out: [String] = []
        let pieces = text.components(separatedBy: CharacterSet(charactersIn: "\n,;"))
        for raw in pieces {
            var w = raw.trimmingCharacters(in: .whitespaces)
            w = w.replacingOccurrences(of: #"^([-•*]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            w = w.trimmingCharacters(in: .punctuationCharacters.union(.whitespaces))
            guard !w.isEmpty, w.split(separator: " ").count <= 3, w.count <= 30,
                  seen.insert(w.lowercased()).inserted else { continue }
            out.append(w)
            if out.count == 4 { break }
        }
        return out
    }
}
