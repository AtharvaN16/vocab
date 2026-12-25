import Foundation

nonisolated enum RootWord {
    static let scheme = "rune-root"

    static func find(in definition: String, headword: String) -> Range<String.Index>? {
        let head = headword.lowercased()
        guard head.count >= 4, head.allSatisfy(\.isLetter) else { return nil }
        var first: Range<String.Index>?
        for clause in definition.split(whereSeparator: { $0 == ";" || $0 == "." })
        where clause.contains(where: \.isLetter) {
            let known = first.map { definition[$0].lowercased() }
            guard let hit = words(in: clause).first(where: { range in
                let word = clause[range].lowercased()
                return isRoot(word, of: head) || known.map { word.hasPrefix($0) } == true
            }) else { return nil }
            if first == nil { first = hit }
        }
        return first
    }

    static func isRoot(_ word: String, of head: String) -> Bool {
        guard word != head, word.count >= 3 else { return false }
        let shared = zip(word, head).prefix { $0 == $1 }.count
        return shared >= max(3, Int(Double(word.count) * 0.7))
    }

    static func url(for word: String) -> URL? {
        var c = URLComponents()
        c.scheme = scheme
        c.host = "word"
        c.queryItems = [URLQueryItem(name: "w", value: word)]
        return c.url
    }

    static func word(from url: URL) -> String? {
        guard url.scheme == scheme else { return nil }
        return URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first { $0.name == "w" }?.value
    }

    private static func words(in text: Substring) -> [Range<String.Index>] {
        var out: [Range<String.Index>] = []
        var start: String.Index?
        var i = text.startIndex
        while i < text.endIndex {
            if text[i].isLetter {
                if start == nil { start = i }
            } else if let s = start {
                out.append(s..<i)
                start = nil
            }
            i = text.index(after: i)
        }
        if let s = start { out.append(s..<text.endIndex) }
        return out
    }
}
