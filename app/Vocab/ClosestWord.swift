import Foundation

nonisolated enum ClosestWordPrompt {
    static let most = 3

    struct Candidate: Hashable, Sendable {
        var word: String
        var meaning: String
    }

    static func instructions(for language: Language, foreign: Bool, example: Bool) -> String {
        let name = language.name
        let task = foreign
            ? "You get \(name) text that is not in the dictionary as written. Find the \(name) dictionary word it comes from, or the closest one."
            : "You find the closest \(name) word for an English word or phrase that has no direct translation in the dictionary."
        let rules = """
        \(task) Suggest \(most) real \(name) words that native speakers use, the closest in meaning first. \
        Give the form a dictionary lists: \(forms(language)). Prefer a single word. Do not invent words. \
        Output one per line, exactly as: word | meaning. The meaning is in English, under 5 words, and says \
        what the \(name) word itself means. No numbering, no other text.
        """
        guard example else { return rules }
        return rules + " Example of one line: \(line(language)). The \(name) word always comes first, never an English word."
    }

    static func user(_ typed: String, foreign: Bool, in language: Language) -> String {
        "\((foreign ? language : .english).name.uppercased()): \(typed)"
    }

    static func parse(_ text: String, language: Language) -> [Candidate] {
        var seen: Set<String> = [], out: [Candidate] = []
        for line in text.components(separatedBy: .newlines) {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: edges) }
            guard parts.count >= 2 else { continue }
            let word = Article.strip(parts[0], in: language)
            guard !word.isEmpty, word.count < 40, seen.insert(language.plain(word)).inserted else { continue }
            out.append(Candidate(word: word, meaning: parts[1]))
            if out.count == most { break }
        }
        return out
    }

    private static let edges = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "-•*0123456789.)\"“”"))

    private static func forms(_ language: Language) -> String {
        switch language {
        case .german: "nouns singular with a capital and without an article, verbs in the infinitive, adjectives without an ending"
        case .korean: "nouns without particles, verbs and adjectives ending in 다, written in Hangul"
        case .english, .french, .spanish: "nouns singular without an article, verbs in the infinitive, adjectives masculine singular"
        }
    }

    private static func line(_ language: Language) -> String {
        switch language {
        case .english: "sea | large body of water"
        case .french: "maison | house"
        case .german: "Haus | house"
        case .korean: "바다 | sea"
        case .spanish: "mesa | table"
        }
    }
}

enum ClosestWord {
    static let none = "No close match found"

    static func find(_ typed: String, foreign: Bool, in language: Language, ask explainer: any Explainer,
                     look: (String) async throws -> WordLookup?) async throws -> ForeignEntry? {
        let instructions = ClosestWordPrompt.instructions(for: language, foreign: foreign, example: explainer is AppleExplainer)
        var text = ""
        for try await partial in explainer.respond(instructions: instructions,
                                                   prompt: ClosestWordPrompt.user(typed, foreign: foreign, in: language)) {
            text = partial
        }
        var ownPage: ForeignEntry?, formOnly: ForeignEntry?
        for candidate in ClosestWordPrompt.parse(text, language: language) {
            guard let found = try await look(candidate.word) else { continue }
            let meanings = (foreign ? [] : [typed]) + pieces(candidate.meaning)
            let hint = meanings.first { Gloss.pick(found.senses, meaning: $0, tags: found.details?.senseTags) != nil }
            guard let entry = ForeignEntry(found, word: candidate.word, language: language, article: nil,
                                           english: nil, hint: hint) else { continue }
            if hint != nil { return entry }
            if language.plain(entry.headword) == language.plain(candidate.word) {
                ownPage = ownPage ?? entry
            } else {
                formOnly = formOnly ?? entry
            }
        }
        return ownPage ?? formOnly
    }

    private static func pieces(_ meaning: String) -> [String] {
        meaning.split(whereSeparator: { ",;/".contains($0) })
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .map { $0.hasPrefix("be ") ? String($0.dropFirst(3)) : $0.hasPrefix("to be ") ? String($0.dropFirst(6)) : $0 }
            .filter { !$0.isEmpty }
    }

    static func message(for error: Error) -> String {
        if let error = error as? Wiktionary.LookupError { return error.localizedDescription }
        return switch AskFailure(error) {
        case .offline: "No connection"
        case .busy: "The AI is busy. Try again in a moment."
        case .noKey: "The AI key did not work"
        case .other: "The AI did not answer"
        }
    }
}

extension Engine {
    static func working(_ explainer: any Explainer) -> Bool {
        if explainer is TemplateExplainer { return false }
        if explainer is AppleExplainer { return AppleExplainer.isAvailable }
        if let cloud = explainer as? CloudExplainer { return !cloud.key.isEmpty }
        return true
    }

    static func forClosestWord() -> (any Explainer)? {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-fakeAI") { return FakeQuizAI.shared }
        #endif
        let chosen = resolve(Engine(rawValue: UserDefaults.standard.string(forKey: "engine") ?? "") ?? .automatic)
        return working(chosen) ? chosen : nil
    }
}
