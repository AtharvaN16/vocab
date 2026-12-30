import Foundation

enum Wiktionary {
    static let userAgent = "Vocab/0.1 (https://github.com/AtharvaN16/vocab)"

    enum LookupError: LocalizedError {
        case notFound, unanswered
        var errorDescription: String? {
            switch self {
            case .notFound: "Word not found."
            case .unanswered: "The dictionary did not answer"
            }
        }
    }

    static func suggestions(for query: String) async throws -> [String] {
        let q = query.trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        var c = URLComponents(string: "https://en.wiktionary.org/w/api.php")!
        c.queryItems = [
            .init(name: "action", value: "opensearch"),
            .init(name: "search", value: q),
            .init(name: "limit", value: "10"),
            .init(name: "namespace", value: "0"),
            .init(name: "format", value: "json"),
        ]
        let data = try await get(c.url!)
        let json = try JSONSerialization.jsonObject(with: data) as? [Any]
        return oneCasing((json?[safe: 1] as? [String]) ?? [], typed: q)
    }

    nonisolated static func oneCasing(_ titles: [String], typed: String) -> [String] {
        let capitalised = typed != typed.lowercased()
        let lowercasePages = Set(titles.filter { $0 == $0.lowercased() })
        var seen: Set<String> = [], out: [String] = []
        for t in titles {
            let key = t.lowercased()
            if !capitalised, t != key, lowercasePages.contains(key) { continue }
            if seen.insert(key).inserted { out.append(t) }
        }
        return out
    }

    static func lookup(_ word: String) async throws -> [Sense] {
        let trimmed = word.trimmingCharacters(in: .whitespaces)
        for candidate in [trimmed, trimmed.lowercased()] {
            if let senses = try await fetch(candidate), !senses.isEmpty { return senses }
        }
        throw LookupError.notFound
    }

    static func fetch(_ word: String, in language: Language = .english) async throws -> [Sense]? {
        let path = word.replacingOccurrences(of: " ", with: "_")
            .addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(["/"])) ?? word
        let url = URL(string: "https://en.wiktionary.org/api/rest_v1/page/definition/\(path)")!
        var req = URLRequest(url: url)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        guard try found(status: (response as? HTTPURLResponse)?.statusCode) else { return nil }
        guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let entries = json[language.rawValue] as? [[String: Any]] else { return nil }

        var senses: [Sense] = []
        for group in entries {
            let pos = group["partOfSpeech"] as? String ?? ""
            for def in group["definitions"] as? [[String: Any]] ?? [] {
                let raw = def["definition"] as? String ?? ""
                let text = clean(raw)
                guard !text.isEmpty else { continue }
                let examples = (def["examples"] as? [String] ?? []).map(clean).filter { !$0.isEmpty }
                senses.append(Sense(partOfSpeech: pos, definition: text, examples: examples,
                                    formOf: formOf(html: raw, text: text),
                                    language: language.isForeign ? language : nil,
                                    lines: language.isForeign ? lines(def["parsedExamples"]) : nil))
            }
        }
        return senses
    }

    nonisolated static func found(status: Int?) throws -> Bool {
        switch status {
        case 200: return true
        case 400, 404: return false
        default: throw LookupError.unanswered
        }
    }

    static func lacks(_ word: String) async -> Bool {
        do {
            _ = try await page(word, in: .english) { typed in
                guard let senses = try await fetch(typed), !senses.isEmpty else { return nil }
                return Page(title: typed, senses: senses)
            }
            return false
        } catch {
            return error as? LookupError == .notFound
        }
    }

    static func lines(_ parsed: Any?) -> [String: ExampleLines]? {
        var out: [String: ExampleLines] = [:]
        for item in parsed as? [[String: Any]] ?? [] {
            func text(_ key: String) -> String? { (item[key] as? String).map(clean).flatMap { $0.isEmpty ? nil : $0 } }
            guard let example = text("example") else { continue }
            let lines = ExampleLines(latin: text("transliteration"), english: text("translation"))
            if !lines.isEmpty { out[example] = lines }
        }
        return out.isEmpty ? nil : out
    }

    static func get(_ url: URL) async throws -> Data {
        var req = URLRequest(url: url)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        return try await URLSession.shared.data(for: req).0
    }

    nonisolated static func formOf(html: String, text: String) -> FormOf? {
        guard html.contains("form-of-definition") else { return nil }
        var targets: [String] = []
        var rest = html[...]
        while let mark = rest.range(of: "form-of-definition-link") {
            rest = rest[mark.upperBound...]
            guard let href = rest.range(of: "href=\"/wiki/") else { break }
            let after = rest[href.upperBound...]
            guard let end = after.firstIndex(where: { $0 == "\"" || $0 == "#" }) else { break }
            let page = String(after[..<end]).replacingOccurrences(of: "_", with: " ")
            let target = page.removingPercentEncoding ?? page
            if !target.isEmpty, !target.contains(":"), !targets.contains(target) { targets.append(target) }
            rest = after[end...]
        }
        guard !targets.isEmpty else { return nil }
        return FormOf(kind: formKind(text), targets: targets)
    }

    nonisolated static func formKind(_ text: String) -> FormOf.Kind {
        let lead = text.lowercased().components(separatedBy: " of ").first ?? ""
        let words = Set(lead.split { !$0.isLetter }.map(String.init))
        if lead.contains("misspelling") { return .inflection }
        let outdated: Set<String> = ["archaic", "obsolete", "dated", "rare", "nonstandard", "uncommon"]
        if words.contains("spelling"), !words.isDisjoint(with: outdated) { return .inflection }
        let inflection: Set<String> = [
            "plural", "participle", "past", "present", "person", "singular", "comparative",
            "superlative", "inflection", "subjunctive", "indicative", "imperative", "gerund",
        ]
        if !words.isDisjoint(with: inflection) { return .inflection }
        if words.contains("spelling") || words.contains("form") { return .variant }
        return .other
    }

    nonisolated static func clean(_ html: String) -> String {
        var s = html.replacingOccurrences(of: "(?is)<(style|script)[^>]*>.*?</\\1>", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "\\.mw-parser-output[^{}]*\\{[^}]*\\}", with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (entity, char) in ["&amp;": "&", "&quot;": "\"", "&#39;": "'", "&nbsp;": " ", "&lt;": "<", "&gt;": ">"] {
            s = s.replacingOccurrences(of: entity, with: char)
        }
        s = decodeNumericEntities(s).replacingOccurrences(of: "\u{200E}", with: "")
        return s.replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension Wiktionary {
    nonisolated static func decodeNumericEntities(_ s: String) -> String {
        guard s.contains("&#") else { return s }
        var out = "", rest = Substring(s)
        while let amp = rest.range(of: "&#") {
            out += rest[..<amp.lowerBound]
            let after = rest[amp.upperBound...]
            if let semi = after.firstIndex(of: ";"), after.distance(from: after.startIndex, to: semi) <= 8 {
                let body = after[..<semi]
                let value = body.first == "x" || body.first == "X"
                    ? UInt32(body.dropFirst(), radix: 16) : UInt32(body)
                if let value, let scalar = Unicode.Scalar(value) {
                    out.unicodeScalars.append(scalar)
                    rest = after[after.index(after: semi)...]
                    continue
                }
            }
            out += "&#"
            rest = after
        }
        return out + rest
    }
}

extension Array {
    nonisolated subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
