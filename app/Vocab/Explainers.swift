import Foundation
import FoundationModels

protocol Explainer {
    var label: String { get }
    func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error>
    func answer(word: String, facts: String, question: String, language: Language) -> AsyncThrowingStream<String, Error>
}

extension Explainer {
    func answer(word: String, facts: String, question: String, language: Language) -> AsyncThrowingStream<String, Error> {
        respond(instructions: TutorPrompt.instructions(for: language),
                prompt: TutorPrompt.user(word: language.naming(word), facts: facts, question: question))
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
    static func instructions(for language: Language) -> String {
        guard language.isForeign else { return english }
        return english.replacingOccurrences(of: "bring precise, literary words into their active vocabulary",
                                            with: language.revising) + " " + language.voice
    }

    private static let english = """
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
        "what do you call", "synonym", "way to say",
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

    func answer(word: String, facts: String, question: String, language: Language) -> AsyncThrowingStream<String, Error> {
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

nonisolated extension Language {
    var revising: String { "revise \(name) words they are learning" }

    var voice: String {
        """
        The word is \(name). Write every explanation, meaning and heading in English. Write every example \
        sentence, synonym, opposite and similar word in \(name), never in English, and put the English \
        meaning of each \(name) sentence after it in round brackets.
        """
    }
}

nonisolated enum DefinitionPrompt {
    static func instructions(for language: Language) -> String {
        guard language.isForeign else { return instructions }
        return instructions + " The word is \(language.name); write its definitions in English."
    }

    static let fix = AIAsk.Fix.note("Each line repeated a definition the word already has, or was not a definition. "
        + "Write new definitions, one per line, and nothing else.")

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

nonisolated enum RelatedPrompt {
    static func instructions(for language: Language) -> String {
        guard language.isForeign else { return instructions }
        let casing = language.capitalsMatter ? "nouns with a capital letter and all other words lowercase"
            : "lowercase unless a proper noun"
        return """
        You suggest \(language.name) words for an English speaker who is learning \(language.name). \
        The word you are given is \(language.name). Reply with \(language.name) words only, never English ones, \
        in their dictionary form and without an article. \
        Give single words or very short set phrases only, one per line, \(casing), \
        with no definitions, translations, numbering, punctuation or preamble.
        """
    }

    static let instructions = """
    You suggest English words for a fluent, native speaker building an expressive vocabulary. \
    Give single words or very short set phrases only, one per line, lowercase unless a proper \
    noun, with no definitions, numbering, punctuation or preamble.
    """

    static let fix = AIAsk.Fix.note("Every word in it was already listed, was the word itself, or was not a short word. "
        + "Give different words, one per line, and nothing else.")

    static func ask(word: String, meanings: [String], opposite: Bool, existing: [String], language: Language) -> AIAsk {
        AIAsk(instructions: instructions(for: language),
              prompt: user(word: word, meanings: meanings, opposite: opposite, existing: existing), fix: fix)
    }

    static func user(word: String, meanings: [String] = [], opposite: Bool, existing: [String]) -> String {
        var p = "Word: \(word)\n"
        if !meanings.isEmpty {
            p += "Use only \(meanings.count == 1 ? "this meaning" : "these meanings") of it:\n"
                + meanings.map { "- \($0)" }.joined(separator: "\n") + "\n"
        }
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
