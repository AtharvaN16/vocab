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

    static func regex(for word: String) -> NSRegularExpression? {
        if let hit = compiled.object(forKey: word as NSString) { return hit }
        guard let regex = compile(word) else { return nil }
        compiled.setObject(regex, forKey: word as NSString)
        return regex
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

    static func contains(_ word: String, in sentence: String) -> Bool {
        guard let regex = regex(for: word) else { return false }
        return regex.firstMatch(in: sentence, range: NSRange(location: 0, length: (sentence as NSString).length)) != nil
    }
}

nonisolated struct ExampleSlot: Equatable {
    let senseID: UUID?
    let count: Int
}

nonisolated enum ExampleSlots {
    static func pick(_ c: Curated, total: Int = 2) -> [ExampleSlot] {
        guard c.senses.count > 1 else { return [ExampleSlot(senseID: c.senses.first?.id, count: total)] }
        let counts = c.senses.enumerated().map { i, s in (i, c.examples.filter { $0.senseID == s.id }.count) }
        let chosen = counts.sorted { $0.1 != $1.1 ? $0.1 < $1.1 : $0.0 < $1.0 }.prefix(total).map(\.0).sorted()
        return chosen.map { ExampleSlot(senseID: c.senses[$0].id, count: 1) }
    }

    static func assemble(_ results: [(slot: ExampleSlot, sentences: [String])], into c: Curated) -> [CuratedExample] {
        let known = Set(c.senses.map(\.id))
        var seen = Set(c.examples.map { key($0.text) })
        var out: [CuratedExample] = []
        for (slot, sentences) in results {
            if let id = slot.senseID, !known.contains(id) { continue }
            for s in sentences where seen.insert(key(s)).inserted {
                out.append(CuratedExample(text: s, senseID: slot.senseID))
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
    static let instructions = """
    You write natural example sentences that show how a word is used, for a fluent, native \
    English speaker. Each sentence is under 22 words, uses the word exactly once in the meaning \
    you are given, and sounds like something a good writer would say. One sentence per line, \
    no quotation marks, no letters or numbering, no preamble.
    """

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

    static func parse(_ text: String, word: String, existing: [String], count: Int) -> [String] {
        var seen = Set(existing.map(ExampleSlots.key))
        var out: [String] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            line = line.replacingOccurrences(of: #"^\([a-zA-Z]\)\s*"#, with: "", options: .regularExpression)
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'")).trimmingCharacters(in: .whitespaces)
            guard line.count > 8, !line.hasSuffix(":"), WordForms.contains(word, in: line),
                  seen.insert(ExampleSlots.key(line)).inserted else { continue }
            out.append(line)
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
