import Foundation

nonisolated enum OriginTrail {
    struct Step: Equatable, Sendable {
        var word: String
        var history: String
    }

    static let hops = 3
    private static let longest = 280

    static func parent(in history: String) -> String? {
        guard !settles(history) else { return nil }
        let plain = history.replacingOccurrences(of: #"\([^)]*\)|\x{200E}"#, with: "", options: .regularExpression)
        if let hit = plain.firstMatch(of: #/(?i:clipping|short|shortening|shortened form|abbreviation|variant|alteration|contraction) (?i:of|for|from)\s+([\p{L}’'-]+)/#) {
            return String(hit.1)
        }
        let sentence = plain.prefix { !".;\n".contains($0) }
        guard sentence.contains("+") else { return nil }
        return sentence.split(separator: "+").lazy
            .compactMap { $0.split(whereSeparator: { $0.isWhitespace || $0 == "," }).last { $0.lowercased() != "from" } }
            .map(String.init)
            .first { !$0.hasPrefix("-") && !$0.hasSuffix("-") && $0.contains(where: \.isLetter) }
    }

    static func settles(_ history: String) -> Bool {
        namesSource(history)
            || history.range(of: #"(?i)\b(coined|named after|imitative|onomatopoe\w+|unknown|uncertain|obscure)\b"#,
                             options: .regularExpression) != nil
    }

    static func namesSource(_ text: String) -> Bool {
        text.range(of: #"\b(Latin|Greek|French|German|Germanic|Norse|Dutch|Italian|Spanish|Portuguese|Sanskrit|Hindi|Arabic|Hebrew|Persian|Turkish|Japanese|Chinese|Russian|Celtic|Irish|Welsh|Gaelic|Norman|Scots|Yiddish|Swedish|Danish|Norwegian|Icelandic|(Old|Middle) English|Proto-[\p{L}-]+)\b"#,
                   options: .regularExpression) != nil
    }

    @MainActor
    static func follow(_ history: String, of word: String,
                       look: (String) async throws -> String?) async -> [Step] {
        var steps: [Step] = [], at = history
        var seen: Set<String> = [word.lowercased()]
        while steps.count < hops, let next = parent(in: at), seen.insert(next.lowercased()).inserted,
              let found = try? await look(next), !found.isEmpty {
            steps.append(Step(word: next, history: found))
            at = found
        }
        return steps
    }

    @MainActor
    static func follow(_ history: String?, of word: String, in language: Language) async -> [Step] {
        guard let history, !history.isEmpty else { return [] }
        return await follow(history, of: word) { try await Wiktionary.details(for: $0, in: language).etymology }
    }

    static func shallow(_ origin: String, trail: [Step]) -> Bool {
        guard let last = trail.last, namesSource(last.history) else { return false }
        return !namesSource(origin)
    }

    @MainActor
    static func dictionaryText(_ history: String, trail: [Step]) -> String {
        var text = short(history)
        if let last = trail.last { text += " \(last.word.capitalizedFirst): \(short(last.history))" }
        return text.replacingOccurrences(of: "*", with: "\u{2217}").replacingOccurrences(of: "\u{200E}", with: "")
    }

    private static func short(_ history: String) -> String {
        let first = history.trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        var out = ""
        first.enumerateSubstrings(in: first.startIndex..., options: .bySentences) { part, _, _, stop in
            guard let part else { return }
            if !out.isEmpty, out.count + part.count > longest { stop = true } else { out += part }
        }
        out = out.trimmingCharacters(in: .whitespaces)
        guard let end = out.last, !".!?".contains(end) else { return out }
        return out + "."
    }
}
