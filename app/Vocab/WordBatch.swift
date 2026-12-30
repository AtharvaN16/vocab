import Foundation

nonisolated struct BatchPage: Hashable, Sendable {
    struct Line: Hashable, Sendable {
        var part: String
        var labels: [String]
        var wikitext: String
        var example: String?
        var isGroup = false
    }

    var title: String
    var lines: [Line]

    static let mostLines = 24
    private static let parts: Set<String> = [
        "Noun", "Proper noun", "Verb", "Adjective", "Adverb", "Interjection", "Pronoun", "Preposition", "Conjunction", "Determiner",
        "Article", "Numeral", "Number", "Particle", "Participle", "Contraction", "Phrase", "Prepositional phrase", "Proverb", "Idiom",
        "Adverbial phrase", "Adjectival phrase", "Verb phrase", "Noun phrase", "Initialism", "Acronym", "Abbreviation", "Symbol",
        "Letter", "Prefix", "Suffix", "Interfix", "Infix",
    ]

    init?(title: String, wikitext: String) {
        guard let section = WikitextEntry.section(of: wikitext, in: .english) else { return nil }
        self.title = title
        lines = Self.lines(of: section)
    }

    private static func lines(of section: String) -> [Line] {
        var out: [Line] = [], parent: Int?
        for (heading, body) in WikitextEntry(Wiktionary.stripReferences(section)).sections where parts.contains(heading) {
            for raw in body.split(separator: "\n") {
                let isSub = raw.hasPrefix("## ")
                if isSub || raw.hasPrefix("# ") {
                    guard out.count < mostLines else { return out }
                    let text = String(raw.dropFirst(isSub ? 3 : 2))
                    let (own, rest) = labels(in: text)
                    var line = Line(part: heading, labels: own, wikitext: rest)
                    if isSub, let parent {
                        line.labels = out[parent].labels + own
                        out[parent].isGroup = true
                    }
                    out.append(line)
                    if !isSub { parent = out.count - 1 }
                } else if raw.hasPrefix("#:") || raw.hasPrefix("##:"), let last = out.indices.last, out[last].example == nil {
                    let example = WikitextEntry.templates(in: String(raw), named: ["ux", "uxi", "usex"]).first
                    out[last].example = example?.positional[safe: 1].flatMap { $0.isEmpty ? nil : $0 }
                }
            }
        }
        return out
    }

    private static func labels(in text: String) -> (labels: [String], rest: String) {
        let found = WikitextEntry.templates(in: text, named: ["lb", "lbl", "label"])
            .flatMap { $0.positional.dropFirst() }.map { WikitextEntry.plain($0).lowercased() }
        var rest = text
        while let open = rest.range(of: #"\{\{(lb|lbl|label|senseno|rf[a-z]+(-sense)?|tea room sense)[|}]"#, options: .regularExpression),
              let end = close(of: open.lowerBound, in: rest) {
            rest.removeSubrange(open.lowerBound..<end)
        }
        return (found, rest.trimmingCharacters(in: .whitespaces))
    }

    private static func close(of start: String.Index, in text: String) -> String.Index? {
        var depth = 0, i = start
        while i < text.endIndex {
            if text[i...].hasPrefix("{{") { depth += 1; i = text.index(i, offsetBy: 2); continue }
            if text[i...].hasPrefix("}}") {
                depth -= 1
                i = text.index(i, offsetBy: 2)
                if depth == 0 { return i }
                continue
            }
            i = text.index(after: i)
        }
        return nil
    }
}

enum WordBatch {
    static let most = 50
    nonisolated private static let mark = "VOCABNEXTPIECE"
    private static let api = URL(string: "https://en.wiktionary.org/w/api.php")!

    static func pages(_ titles: [String]) async throws -> [String: BatchPage] {
        var found: [String: BatchPage] = [:]
        for start in stride(from: 0, to: titles.count, by: most) {
            let some = Array(titles[start..<min(start + most, titles.count)])
            var form = URLComponents(url: api, resolvingAgainstBaseURL: false)!
            form.queryItems = [
                .init(name: "action", value: "query"),
                .init(name: "prop", value: "revisions"),
                .init(name: "rvprop", value: "content"),
                .init(name: "rvslots", value: "main"),
                .init(name: "titles", value: some.joined(separator: "|")),
                .init(name: "redirects", value: "1"),
                .init(name: "format", value: "json"),
                .init(name: "formatversion", value: "2"),
            ]
            found.merge(try await read(try await answer(to: URLRequest(url: form.url!)), asked: some)) { a, _ in a }
        }
        return found
    }

    static func render(_ pieces: [String]) async throws -> [String] {
        guard !pieces.isEmpty else { return [] }
        var form = URLComponents()
        form.queryItems = [
            .init(name: "action", value: "parse"),
            .init(name: "text", value: pieces.map(Self.whole).joined(separator: "\n\n\(mark)\n\n")),
            .init(name: "title", value: "Word"),
            .init(name: "contentmodel", value: "wikitext"),
            .init(name: "prop", value: "text"),
            .init(name: "disablelimitreport", value: "1"),
            .init(name: "disableeditsection", value: "1"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        var request = URLRequest(url: api)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
        return try await split(try await answer(to: request), into: pieces)
    }

    private static func answer(to request: URLRequest) async throws -> Data {
        var request = request
        request.setValue(Wiktionary.userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw Wiktionary.LookupError.unanswered }
        return data
    }

    nonisolated static func whole(_ piece: String) -> String {
        let text = piece.replacingOccurrences(of: "(?s)<!--.*?(-->|$)", with: "", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        func even(_ open: String, _ close: String) -> Bool {
            text.components(separatedBy: open).count == text.components(separatedBy: close).count
        }
        let broken = !even("{{", "}}") || !even("[[", "]]") || !even("<ref", "</ref>") || !even("<nowiki>", "</nowiki>")
        guard broken else { return text }
        return WikitextEntry.plain(text).filter { !"{}[]<>|".contains($0) }
    }

    @concurrent nonisolated static func read(_ data: Data, asked: [String]) async throws -> [String: BatchPage] {
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let query = json["query"] as? [String: Any] else { throw Wiktionary.LookupError.unanswered }
        var moved: [String: String] = [:]
        for key in ["normalized", "redirects"] {
            for step in query[key] as? [[String: Any]] ?? [] {
                if let from = step["from"] as? String, let to = step["to"] as? String { moved[from] = to }
            }
        }
        var pages: [String: BatchPage] = [:]
        for page in query["pages"] as? [[String: Any]] ?? [] {
            guard let title = page["title"] as? String,
                  let slots = (page["revisions"] as? [[String: Any]])?.first?["slots"] as? [String: Any],
                  let wikitext = (slots["main"] as? [String: Any])?["content"] as? String else { continue }
            pages[title] = BatchPage(title: title, wikitext: wikitext)
        }
        var out: [String: BatchPage] = [:]
        for word in asked {
            var title = word
            for _ in 0..<3 { title = moved[title] ?? title }
            out[word] = pages[title]
        }
        return out
    }

    @concurrent nonisolated private static func split(_ data: Data, into pieces: [String]) async throws -> [String] {
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let html = (json?["parse"] as? [String: Any])?["text"] as? String ?? ""
        let parts = html.components(separatedBy: mark)
        return parts.count == pieces.count ? parts : pieces.map(WikitextEntry.plain)
    }
}
