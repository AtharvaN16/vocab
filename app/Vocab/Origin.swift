import Foundation

/// Where a word comes from, in a sentence or two, and common words that share its root.
/// Root words in `text` are wrapped in `*…*`.
nonisolated struct WordOrigin: Codable, Hashable, Sendable {
    var text: String
    var relatives: [String]
}

nonisolated enum OriginPrompt {
    static let instructions = """
    You write the origin of an English word for a fluent native speaker. \
    Use the dictionary history you are given as the source of truth for the root, and never invent a different root. \
    If no history is given, say only what you are confident of. \
    Write about the word in the third person, like a dictionary: never write "I", "me" or "you", \
    and never say what you know or don't know. \
    If neither the history nor what you are confident of gives the root, reply with exactly ORIGIN: UNKNOWN and nothing else. \
    Write one or two plain sentences, wrapping each root word in *asterisks*. \
    Then name only real, common English words that share that root, never the word itself and never a phrase. \
    Reply in exactly two lines, with nothing before or after:
    ORIGIN: <one or two plain sentences, root words in *asterisks*>
    SAME ROOT: <comma-separated English words>
    """

    /// For a retry when there is a dictionary history: retell only what it says, so the
    /// answer needs nothing from the model's memory of the word.
    static let retellInstructions = """
    You retell a dictionary's history of an English word for a fluent native speaker. \
    Use only what the dictionary history says; add nothing from memory. \
    Write about the word in the third person, like a dictionary: never write "I", "me" or "you". \
    Write one or two plain sentences, wrapping each root word in *asterisks*. \
    Then name only real, common English words that share that root, never the word itself and never a phrase. \
    Reply in exactly two lines, with nothing before or after:
    ORIGIN: <one or two plain sentences, root words in *asterisks*>
    SAME ROOT: <comma-separated English words>
    """

    static func user(word: String, definitions: [String], etymology: String?) -> String {
        var lines = ["Word: \(word)"]
        if !definitions.isEmpty {
            lines.append("Meanings:")
            lines += definitions.map { "- \($0)" }
        }
        if let etymology, !etymology.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            lines.append("Dictionary history: \(etymology)")
        } else {
            lines.append("No dictionary history is available.")
        }
        return lines.joined(separator: "\n")
    }

    static func parse(_ text: String, word: String) -> WordOrigin? {
        var origin: String?
        var same: String?
        for raw in text.split(whereSeparator: \.isNewline) {
            let line = String(raw)
            if origin == nil, let v = value(of: "ORIGIN", in: line) {
                origin = v
            } else if same == nil, let v = value(of: "SAME ROOT", in: line) {
                same = v
            }
        }
        // No root, or the model talking about itself ("I am not aware of its origin"):
        // nothing to show, so Generate says it couldn't, and the same-root words that came
        // with it aren't trusted either.
        guard let origin, !origin.isEmpty, !Self.isRefusal(origin) else { return nil }
        let own = word.lowercased()
        var seen: Set<String> = [own]
        var relatives: [String] = []
        for part in (same ?? "").split(separator: ",") {
            let w = part.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
                .trimmingCharacters(in: CharacterSet(charactersIn: ".*"))
            guard !w.isEmpty, !w.contains(" "), !Self.noneWords.contains(w), seen.insert(w).inserted else { continue }
            relatives.append(w)
            if relatives.count == 6 { break }
        }
        return WordOrigin(text: origin, relatives: relatives)
    }

    /// The model declining or speaking for itself rather than giving an origin. "Of unknown
    /// origin" is a real etymology and passes; a first-person sentence or a bare UNKNOWN doesn't.
    static func isRefusal(_ text: String) -> Bool {
        let plain = text.replacingOccurrences(of: "*", with: "").trimmingCharacters(in: .whitespacesAndNewlines)
        if plain.trimmingCharacters(in: .punctuationCharacters).caseInsensitiveCompare("unknown") == .orderedSame { return true }
        // "I" speaking: "I'm", "I've", or "I" before a lowercase word ("I am", "I don't").
        // A regnal "Henry I." and words like "Italian" don't count.
        if plain.range(of: #"(^|[^\p{L}])(I['’]m|I['’]ve|I [a-z])"#, options: .regularExpression) != nil { return true }
        let lower = plain.lowercased()
        return ["not aware", "no information", "don't know", "don’t know", "do not know", "not sure",
                "cannot", "can't", "can’t", "unable to", "as an ai", " me ", " my "]
            .contains { lower.contains($0) }
    }

    /// "Nothing" written as a word, which isn't a relative.
    private static let noneWords: Set<String> = ["none", "n/a", "na", "-", "—", "nil", "nothing"]

    /// The text after `label:` on a line, allowing the decoration small models add: a bullet,
    /// a number or a heading mark before it ("- ORIGIN:", "1. ORIGIN:", "## ORIGIN:"), and
    /// bold around the label ("**ORIGIN:**", "**ORIGIN**:"). Asterisks in the value itself
    /// (its *root* marks) are kept.
    private static func value(of label: String, in line: String) -> String? {
        var rest = Substring(line).drop { " \t-•#>0123456789.)".contains($0) }
        let bold = rest.hasPrefix("**")
        rest = rest.drop { $0 == "*" || $0 == "_" }
        guard let r = rest.range(of: label, options: [.anchored, .caseInsensitive]) else { return nil }
        rest = rest[r.upperBound...].drop { $0 == "*" || $0 == "_" || $0 == " " }
        guard rest.first == ":" else { return nil }
        rest = rest.dropFirst()
        if bold, rest.hasPrefix("**") { rest = rest.dropFirst(2) }
        return rest.trimmingCharacters(in: .whitespaces)
    }
}
