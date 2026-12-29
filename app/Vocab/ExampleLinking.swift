import Foundation

nonisolated enum ExplainerError: LocalizedError {
    case unavailable(String)
    case noKey(String)
    case rateLimited(String)
    var errorDescription: String? {
        switch self { case .unavailable(let m), .noKey(let m), .rateLimited(let m): m }
    }
}

nonisolated enum SortRetry {
    static func endsSweep(_ error: Error) -> Bool {
        if error is URLError { return true }
        switch error as? ExplainerError {
        case .rateLimited, .noKey: return true
        default: return false
        }
    }
}

nonisolated enum WordForms {
    nonisolated(unsafe) private static let compiled: NSCache<NSString, NSRegularExpression> = {
        let cache = NSCache<NSString, NSRegularExpression>()
        cache.countLimit = 256
        return cache
    }()

    static func regex(for word: String, in language: Language = .english) -> NSRegularExpression? {
        let key = WordKey.token(word, language) as NSString
        if let hit = compiled.object(forKey: key) { return hit }
        guard let regex = language.isForeign ? compile(word, language) : compile(word) else { return nil }
        compiled.setObject(regex, forKey: key)
        return regex
    }

    private static func compile(_ word: String, _ language: Language) -> NSRegularExpression? {
        var tokens = language.plain(word).split(whereSeparator: \.isWhitespace).map(String.init)
        if language == .german, tokens.count > 1 { tokens.removeAll { $0 == "sich" } }
        guard !tokens.isEmpty else { return nil }
        let body = tokens.map { token in
            switch language {
            case .korean: hangul(token)
            case .german: GermanForms.pattern(NSRegularExpression.escapedPattern(for: token))
            default: romance(token, language)
            }
        }.joined(separator: "\\s+")
        let edge = language == .korean ? "(?<![가-힣])" : "(?<![\\p{L}\\p{M}])"
        let end = language == .korean ? "" : "(?![\\p{L}\\p{M}])"
        return try? NSRegularExpression(pattern: edge + body + end, options: .caseInsensitive)
    }

    private static let accents: [Character: String] = [
        "a": "[aáàâä]", "e": "[eéèêë]", "i": "[iíìîï]", "o": "[oóòôö]", "u": "[uúùûü]", "c": "[cç]", "n": "[nñ]",
    ]

    private static func romance(_ word: String, _ language: Language) -> String {
        let cut = word.count >= 6 ? 2 : word.count >= 4 ? 1 : 0
        let stem = word.folding(options: .diacriticInsensitive, locale: nil).dropLast(cut)
        var out = ""
        for (i, c) in stem.enumerated() {
            if i == stem.count - 1, c == "z" { out += "[zc]"; continue }
            if language == .spanish, i > 0, c == "o" { out += "(?:[oó]|ue|ué)"; continue }
            if language == .spanish, i > 0, c == "e" { out += "(?:[eéií]|ie|ié)"; continue }
            out += accents[c] ?? NSRegularExpression.escapedPattern(for: String(c)).replacingOccurrences(of: "'", with: "['’]")
        }
        return out + (cut == 0 ? "(?:e?s|x)?" : "\\p{L}{0,6}")
    }

    private static func hangul(_ word: String) -> String {
        guard word.count > 1, word.hasSuffix("다"), let last = word.dropLast().last,
              let code = last.unicodeScalars.first?.value, (0xAC00...0xD7A3).contains(code) else {
            return NSRegularExpression.escapedPattern(for: word)
        }
        let vowel = (code - 0xAC00) % 588 / 28, lead = (code - 0xAC00) / 588
        let contracted: [UInt32: UInt32] = [0: 1, 8: 9, 13: 14, 18: 4, 20: 6]
        let spans = [vowel, contracted[vowel]].compactMap { $0 }.map { v -> String in
            let first = 0xAC00 + lead * 588 + v * 28
            return "\(Character(UnicodeScalar(first)!))-\(Character(UnicodeScalar(first + 27)!))"
        }
        let stem = NSRegularExpression.escapedPattern(for: String(word.dropLast(2)))
        return stem + "[" + spans.joined() + "][가-힣]*"
    }

    private static func compile(_ word: String) -> NSRegularExpression? {
        let tokens = word.lowercased().split(whereSeparator: \.isWhitespace).map { "(?:" + forms(String($0)).joined(separator: "|") + ")" }
        guard !tokens.isEmpty else { return nil }
        return try? NSRegularExpression(pattern: "\\b" + tokens.joined(separator: "\\s+") + "\\b", options: .caseInsensitive)
    }

    private static let looseFrom = 7

    private static func loose(_ s: String) -> String {
        var out = "", previous: Character?
        for c in s {
            if c == previous, c.isLetter, !"aeiou".contains(c) { continue }
            previous = c
            let one = NSRegularExpression.escapedPattern(for: String(c)).replacingOccurrences(of: "'", with: "['’]")
            out += c.isLetter && !"aeiou".contains(c) ? one + "{1,2}" : one
        }
        return out
    }

    private static func forms(_ base: String) -> [String] {
        let forgiving = base.count >= looseFrom
        func esc(_ s: String) -> String {
            forgiving ? loose(s) : NSRegularExpression.escapedPattern(for: s).replacingOccurrences(of: "'", with: "['’]")
        }
        var forms = [esc(base) + "(?:s|es|ed|d|ing|ly|ness|er|ers|est|n)?"]
        if base.hasSuffix("e") {
            forms.append(esc(String(base.dropLast())) + "(?:ing|ed|er|est|ion|ions)")
        }
        if base.hasSuffix("ie") {
            forms.append(esc(String(base.dropLast(2))) + "ying")
        }
        if base.hasSuffix("y") {
            forms.append(esc(String(base.dropLast())) + "(?:ies|ied|ier|iest|ily|iness)")
        }
        if base.hasSuffix("ic") {
            forms.append(esc(base) + "ally")
        }
        if base.hasSuffix("le") {
            forms.append(esc(String(base.dropLast())) + "y")
        }
        let stem = base.hasSuffix("e") ? String(base.dropLast()) : base
        if let last = stem.last, "bdgklmnprt".contains(last) {
            forms.append(esc(stem) + String(last) + "(?:ed|ing|er|ers|al|en)")
        }
        return forms
    }

    static func contains(_ word: String, in sentence: String, language: Language = .english) -> Bool {
        guard let regex = regex(for: word, in: language) else { return false }
        return regex.firstMatch(in: sentence, range: NSRange(location: 0, length: (sentence as NSString).length)) != nil
    }
}

nonisolated struct ExampleSlot: Equatable {
    let senseID: UUID?
    let count: Int
}

nonisolated struct WrittenExample: Equatable {
    var text: String
    var lines: ExampleLines? = nil

    init(_ reply: String, language: Language) {
        let parts = reply.split(separator: "|").map { $0.trimmingCharacters(in: Self.wrapping) }.filter { !$0.isEmpty }
        guard language.isForeign, let first = parts.first else { text = reply; return }
        text = first
        guard parts.count > 1 else { return }
        lines = ExampleLines(latin: language.usesLatin || parts.count < 3 ? nil : parts[1], english: parts.last)
    }

    init(spoken reply: String, language: Language) {
        guard language.isForeign, let hit = reply.wholeMatch(of: #/(.+?)\s*[(（]([^()（）]+)[)）]\.?/#) else { text = reply; return }
        text = String(hit.1)
        lines = ExampleLines(english: String(hit.2))
    }

    private static let wrapping = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "\"“”"))
}

nonisolated enum ExampleSlots {
    static func pick(_ c: Curated, total: Int = 2) -> [ExampleSlot] {
        guard c.senses.count > 1 else { return [ExampleSlot(senseID: c.senses.first?.id, count: total)] }
        let counts = c.senses.enumerated().map { i, s in (i, c.examples.filter { $0.senseID == s.id }.count) }
        let chosen = counts.sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 < $1.0 }.prefix(total).map(\.0).sorted()
        return chosen.map { ExampleSlot(senseID: c.senses[$0].id, count: 1) }
    }

    static func assemble(_ results: [(slot: ExampleSlot, sentences: [WrittenExample])], into c: Curated) -> [CuratedExample] {
        let known = Set(c.senses.map(\.id))
        var seen = Set(c.examples.map { key($0.text) })
        var out: [CuratedExample] = []
        for (slot, sentences) in results {
            if let id = slot.senseID, !known.contains(id) { continue }
            for s in sentences where seen.insert(key(s.text)).inserted {
                out.append(CuratedExample(text: s.text, senseID: slot.senseID, lines: s.lines))
            }
        }
        return out
    }

    static func keeping(_ new: [CuratedExample], in c: Curated) -> [CuratedExample] {
        let known = Set(c.senses.map(\.id))
        return new.filter { $0.senseID.map(known.contains) ?? true }
    }

    static func key(_ s: String) -> String {
        s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
    }
}

nonisolated enum ExamplePrompt {
    static func instructions(for language: Language) -> String {
        guard language.isForeign else { return instructions }
        return """
        You write natural \(language.name) example sentences that show how a \(language.name) word is used, \
        for an English speaker who is learning \(language.name). Each sentence is under 16 words, in everyday \
        \(language.name), uses the word exactly once in the meaning you are given, and may change its form to \
        fit the grammar. Output one sentence per line, exactly as: \(pattern(for: language)) \
        No quotation marks, no letters or numbering, no preamble.
        """
    }

    static func pattern(for language: Language) -> String {
        "sentence | " + (language.usesLatin ? "" : "the same sentence in Latin letters | ") + "its English translation"
    }

    static let instructions = """
    You write natural example sentences that show how a word is used, for a fluent, native \
    English speaker. Each sentence is under 22 words, uses the word exactly once in the meaning \
    you are given, and sounds like something a good writer would say. One sentence per line, \
    no quotation marks, no letters or numbering, no preamble.
    """

    static func fix(_ word: String) -> AIAsk.Fix {
        .note("Each sentence left out the word \(word) or repeated an example. "
            + "Write new sentences that contain \(word), one per line, and nothing else.")
    }

    static func user(word: String, meaning: String?, otherMeanings: [String], existing: [String], count: Int) -> String {
        var p = "Word: \(word)\n"
        if let meaning { p += "Meaning to show: \(meaning)\n" }
        if !otherMeanings.isEmpty {
            p += "Do not use these other meanings:\n" + otherMeanings.map { "- \($0)" }.joined(separator: "\n") + "\n"
        }
        if !existing.isEmpty {
            p += "Examples it already has:\n" + existing.map { "- \($0)" }.joined(separator: "\n") + "\n"
        }
        p += "Write \(count) new example \(count == 1 ? "sentence" : "sentences"), one per line."
        return p
    }

    static func parse(_ text: String, word: String, existing: [String], count: Int, language: Language = .english) -> [WrittenExample] {
        var seen = Set(existing.map(ExampleSlots.key))
        var out: [WrittenExample] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            line = line.replacingOccurrences(of: #"^\([a-zA-Z]\)\s*"#, with: "", options: .regularExpression)
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'")).trimmingCharacters(in: .whitespaces)
            let new = WrittenExample(line, language: language)
            guard new.text.count > (language.usesLatin ? 8 : 4), !line.hasSuffix(":"),
                  WordForms.contains(word, in: new.text, language: language),
                  seen.insert(ExampleSlots.key(new.text)).inserted else { continue }
            out.append(new)
            if out.count == count { break }
        }
        return out
    }
}

nonisolated enum MeaningPrompt {
    static let instructions = """
    You match an example sentence to the meaning of a word it uses. Reply with the letter of the meaning only.
    """

    static func user(word: String, meanings: [String], sentence: String) -> String {
        var p = "Word: \(word)\nMeanings:\n"
        p += meanings.enumerated().map { i, m in "(\(letter(i))) \(m)" }.joined(separator: "\n")
        p += "\nSentence: \(sentence)"
        return p
    }

    static func parse(_ text: String, meanings: Int) -> Int? {
        let reply = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard let m = reply.firstMatch(of: #/^\(?([a-z])(?![a-z])/#) else { return nil }
        let i = Int(m.1.unicodeScalars.first!.value) - 97
        return i < meanings ? i : nil
    }

    static func letter(_ i: Int) -> String { String(Array("abcdefghijklmnopqrstuvwxyz")[i % 26]) }
}
