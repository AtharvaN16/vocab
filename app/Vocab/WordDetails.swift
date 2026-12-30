import Foundation

nonisolated struct WordDetails: Codable, Hashable {
    var ipa: String?
    var ipaUS: String?
    var ipaUK: String?
    var pronunciationsChecked: Bool?
    var syllables: [String] = []
    var register: [String] = []
    var synonyms: [String] = []
    var antonyms: [String] = []
    var family: [String] = []
    var etymology: String?
    var usage: String?
    var senseTags: [SenseTag]?
    var userAdded: [String]?
    var gender: String?
}

extension WordDetails {
    nonisolated static func isTerm(_ text: String) -> Bool { text.contains(where: \.isLetter) }

    mutating func dropNonTerms() -> Bool {
        let before = (synonyms, antonyms, family)
        synonyms.removeAll { !Self.isTerm($0) }
        antonyms.removeAll { !Self.isTerm($0) }
        family.removeAll { !Self.isTerm($0) }
        return before != (synonyms, antonyms, family)
    }

    func ipa(for accent: SpeechAccent) -> String? {
        switch accent {
        case .american: return ipaUS ?? ipaUK ?? ipa
        case .british: return ipaUK ?? ipaUS ?? ipa
        }
    }
}

nonisolated enum RelatedList {
    static let opposites = 4

    static func shown(_ words: [String], of word: String, pinned: [String], linked: [String], limit: Int,
                      strict: Bool) -> [String] {
        let own = word.lowercased(), pinned = Set(pinned.map { $0.lowercased() }), linked = Set(linked.map { $0.lowercased() })
        let plain = words.map { $0.lowercased() }.filter { $0 != own && !pinned.contains($0) }
        let ranked = strict ? plain.filter(linked.contains) + plain.filter { !linked.contains($0) } : plain
        var kept = Set(ranked.prefix(limit)).union(pinned)
        if !strict { kept.formUnion(linked) }
        return words.filter { $0.lowercased() != own && kept.contains($0.lowercased()) }
    }
}

nonisolated struct SenseTag: Codable, Hashable {
    var words: Set<String>
    var labels: [String]
    var isGroup: Bool?
    var synonyms: [String]?
    var antonyms: [String]?
}

extension WordDetails {
    func narrowed(to sense: Sense, among senses: [Sense]) -> WordDetails {
        guard let tags = senseTags else { return self }
        let tag = tags.count == senses.count ? senses.firstIndex(of: sense).map { tags[$0] }
            : SenseRanker.bestTag(for: sense, in: tags)
        guard let tag else { return self }
        func own(_ all: [String], _ list: (SenseTag) -> [String]?) -> [String] {
            let mine = list(tag) ?? [], others = Set(tags.flatMap { list($0) ?? [] })
            return mine + all.filter { !others.contains($0) }
        }
        var d = self
        d.synonyms = own(synonyms) { $0.synonyms }
        d.antonyms = own(antonyms) { $0.antonyms }
        return d
    }

    mutating func keep(_ words: [String], asOpposites opposite: Bool) {
        var mine = userAdded ?? []
        for w in words {
            let key = w.lowercased()
            if !(opposite ? antonyms : synonyms).contains(where: { $0.lowercased() == key }) {
                if opposite { antonyms.append(w) } else { synonyms.append(w) }
            }
            if !mine.contains(key) { mine.append(key) }
        }
        userAdded = mine
    }

    func keepingOwn(of old: WordDetails?) -> WordDetails {
        guard var old, let mine = old.userAdded else { return self }
        old.synonyms.removeAll { !mine.contains($0.lowercased()) }
        old.antonyms.removeAll { !mine.contains($0.lowercased()) }
        var d = joined(with: old)
        d.userAdded = mine
        return d
    }

    func joined(with other: WordDetails?) -> WordDetails {
        guard let other else { return self }
        var d = self
        d.synonyms += other.synonyms.filter { !synonyms.contains($0) }
        d.antonyms += other.antonyms.filter { !antonyms.contains($0) }
        return d
    }
}

extension Wiktionary {
    static func details(for word: String, in language: Language = .english) async throws -> WordDetails {
        let trimmed = word.trimmingCharacters(in: .whitespaces)
        for candidate in [trimmed, trimmed.lowercased()] {
            guard let wikitext = try await wikitext(candidate),
                  let section = WikitextEntry.section(of: wikitext, in: language) else { continue }
            let entry = WikitextEntry(section, language: language)
            var details = entry.structured
            let (etymology, usage) = try await render(etymology: entry.etymologyWikitext,
                                                      usage: entry.usageWikitext, title: candidate)
            details.etymology = etymology
            details.usage = usage
            return details
        }
        throw LookupError.notFound
    }

    static func wikitext(_ page: String) async throws -> String? {
        var c = URLComponents(string: "https://en.wiktionary.org/w/api.php")!
        c.queryItems = [
            .init(name: "action", value: "parse"),
            .init(name: "page", value: page),
            .init(name: "prop", value: "wikitext"),
            .init(name: "redirects", value: "1"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        var req = URLRequest(url: c.url!)
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession.shared.data(for: req)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else { throw URLError(.badServerResponse) }
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        return (json?["parse"] as? [String: Any])?["wikitext"] as? String
    }

    private static func render(etymology: String?, usage: String?, title: String) async throws -> (String?, String?) {
        let marker = "VOCABSECTIONBREAK"
        guard etymology != nil || usage != nil else { return (nil, nil) }
        let source = stripReferences("\(etymology ?? "")\n\n\(marker)\n\n\(usage ?? "")")

        var form = URLComponents()
        form.queryItems = [
            .init(name: "action", value: "parse"),
            .init(name: "text", value: source),
            .init(name: "title", value: title),
            .init(name: "contentmodel", value: "wikitext"),
            .init(name: "prop", value: "text"),
            .init(name: "disablelimitreport", value: "1"),
            .init(name: "disableeditsection", value: "1"),
            .init(name: "format", value: "json"),
            .init(name: "formatversion", value: "2"),
        ]
        var req = URLRequest(url: URL(string: "https://en.wiktionary.org/w/api.php")!)
        req.httpMethod = "POST"
        req.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = form.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B").data(using: .utf8)
        let (data, _) = try await URLSession.shared.data(for: req)
        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]
        let html = (json?["parse"] as? [String: Any])?["text"] as? String ?? ""
        let parts = clean(html).components(separatedBy: marker)
        func tidy(_ s: String?) -> String? {
            guard let s = s?.trimmingCharacters(in: .whitespacesAndNewlines), !s.isEmpty else { return nil }
            return s
        }
        return (tidy(parts[safe: 0]), tidy(parts[safe: 1]))
    }
}

extension Wiktionary {
    nonisolated static func stripReferences(_ wikitext: String) -> String {
        wikitext
            .replacingOccurrences(of: "(?is)<ref[^>/]*>.*?</ref>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(?i)<ref[^>]*/>", with: "", options: .regularExpression)
            .replacingOccurrences(of: "(?i)<references\\s*/>|\\{\\{reflist[^}]*\\}\\}", with: "", options: .regularExpression)
    }
}

nonisolated struct WikitextEntry {
    let sections: [(heading: String, body: String)]
    let full: String
    let language: Language

    static func section(of wikitext: String, in language: Language) -> String? {
        guard let start = wikitext.range(of: "==\(language.name)==") else { return nil }
        let rest = wikitext[start.upperBound...]
        if let next = rest.range(of: "\n==[^=]", options: .regularExpression) {
            return String(rest[..<next.lowerBound])
        }
        return String(rest)
    }

    init(_ section: String, language: Language = .english) {
        full = section
        self.language = language
        var result: [(String, String)] = []
        var heading = ""
        var body: [Substring] = []
        for line in section.split(separator: "\n", omittingEmptySubsequences: false) {
            if let h = Self.heading(line) {
                result.append((heading, body.joined(separator: "\n")))
                heading = h
                body = []
            } else {
                body.append(line)
            }
        }
        result.append((heading, body.joined(separator: "\n")))
        sections = result
    }

    private static func heading(_ line: Substring) -> String? {
        let t = line.trimmingCharacters(in: .whitespaces)
        guard t.hasPrefix("==="), t.hasSuffix("===") else { return nil }
        return t.trimmingCharacters(in: CharacterSet(charactersIn: "= "))
    }

    private func bodies(_ prefix: String) -> [String] {
        sections.filter { $0.heading.hasPrefix(prefix) }.map(\.body)
    }

    var structured: WordDetails {
        var d = WordDetails()
        let ipa = Self.templates(in: full, named: ["IPA"]).first?.positional.dropFirst()
            .first { $0.hasPrefix("/") || $0.hasPrefix("[") }
        d.ipa = ipa
        if let body = bodies("Pronunciation").first {
            let found = Pronunciation.ipas(inSection: body)
            d.ipaUS = found.us
            d.ipaUK = found.uk
        }
        d.pronunciationsChecked = true
        if let hyph = Self.templates(in: full, named: ["hyphenation", "hyph"]).first {
            d.syllables = Array(hyph.positional.dropFirst().prefix { !$0.isEmpty })
        }
        d.synonyms = relations(templates: ["syn", "synonyms"], section: "Synonyms")
        d.antonyms = relations(templates: ["ant", "antonyms"], section: "Antonyms")
        d.family = Self.unique(bodies("Derived terms").flatMap(Self.terms) + bodies("Related terms").flatMap(Self.terms))
        d.register = registerLabels
        d.senseTags = senseTags
        if language.isForeign {
            d.gender = Self.templates(in: full, named: ["\(language.rawValue)-noun"]).first?.positional.first
            d.synonyms = d.synonyms.map(Self.withoutHanja)
            d.antonyms = d.antonyms.map(Self.withoutHanja)
            d.family = d.family.map(Self.withoutHanja)
            d.senseTags = relatedPerSense
        }
        return d
    }

    private func relations(templates names: Set<String>, section: String) -> [String] {
        let inline = Self.templates(in: full, named: names).flatMap { $0.positional.dropFirst() }
        return Self.unique(inline.map(Self.word) + bodies(section).flatMap(Self.terms))
    }

    static let registers: Set<String> = [
        "formal", "informal", "literary", "poetic", "archaic", "obsolete", "dated", "rare",
        "colloquial", "slang", "humorous", "figurative", "uncommon", "pejorative", "derogatory",
    ]

    private var registerLabels: [String] {
        let defLines = String(full.split(separator: "\n").first { $0.hasPrefix("# ") } ?? "")
        let labels = Self.templates(in: defLines, named: ["lb", "lbl", "label"]).flatMap { $0.positional.dropFirst() }
        return Self.unique(labels.map { $0.lowercased() }.filter(Self.registers.contains))
    }

    private var relatedPerSense: [SenseTag] {
        var tags = senseTags, at = -1
        for line in full.split(separator: "\n") {
            if line.hasPrefix("# ") || line.hasPrefix("## ") { at += 1 }
            guard tags.indices.contains(at), line.hasPrefix("#:") || line.hasPrefix("##:") else { continue }
            func words(_ names: Set<String>) -> [String] {
                Self.unique(Self.templates(in: String(line), named: names).flatMap { $0.positional.dropFirst() }.map(Self.word))
                    .map(Self.withoutHanja)
            }
            let same = words(["syn", "synonyms"]), opposite = words(["ant", "antonyms"])
            if !same.isEmpty { tags[at].synonyms = (tags[at].synonyms ?? []) + same }
            if !opposite.isEmpty { tags[at].antonyms = (tags[at].antonyms ?? []) + opposite }
        }
        return tags
    }

    private var senseTags: [SenseTag] {
        var tags: [SenseTag] = []
        var parent: Int?
        for line in full.split(separator: "\n") {
            let isSub = line.hasPrefix("## ")
            guard isSub || line.hasPrefix("# ") else { continue }
            let text = String(line.dropFirst(isSub ? 3 : 2))
            var labels = Self.templates(in: text, named: ["lb", "lbl", "label"])
                .flatMap { $0.positional.dropFirst() }.map { $0.lowercased() }
            let words = SenseRanker.words(Self.plain(text))
            if isSub, let p = parent {
                labels = tags[p].labels + labels
                tags[p].isGroup = true
                tags[p].words.formUnion(words)
            }
            tags.append(SenseTag(words: words, labels: labels))
            if !isSub { parent = tags.count - 1 }
        }
        return tags
    }

    static func plain(_ wikitext: String) -> String {
        var s = wikitext
        let nonGloss = "\\{\\{(?:n-g|ng|ngd|non-gloss|non-gloss definition)\\|([^{}|]*)\\}\\}"
        while true {
            if let r = s.range(of: nonGloss, options: .regularExpression) {
                s.replaceSubrange(r, with: s[r].replacingOccurrences(of: nonGloss, with: "$1", options: .regularExpression))
            } else if let r = s.range(of: "\\{\\{[^{}]*\\}\\}", options: .regularExpression) {
                s.removeSubrange(r)
            } else { break }
        }
        s = s.replacingOccurrences(of: "\\[\\[(?:[^\\]|]*\\|)?([^\\]]*)\\]\\]", with: "$1", options: .regularExpression)
        return s.replacingOccurrences(of: "'", with: "")
    }

    var etymologyWikitext: String? {
        guard let body = bodies("Etymology").first else { return nil }
        let kept = body.split(separator: "\n").filter { line in
            let t = line.trimmingCharacters(in: .whitespaces)
            if t.hasPrefix("{{ety"), t.contains("text=") { return true }
            return !t.isEmpty && !["{{ety", "{{root", "{{was wotd", "{{wikipedia", "[[File:", "[[Image:", "{{rfe", "{{PIE word"]
                .contains { t.hasPrefix($0) }
        }
        let text = kept.joined(separator: "\n").replacingOccurrences(of: "|tree=1", with: "")
        return text.isEmpty ? nil : text
    }

    var usageWikitext: String? {
        guard let body = bodies("Usage notes").first?.trimmingCharacters(in: .whitespacesAndNewlines),
              !body.isEmpty else { return nil }
        return body
    }

    struct Template { let name: String; let positional: [String] }

    static func templates(in text: String, named names: Set<String>) -> [Template] {
        var out: [Template] = []
        let chars = Array(text)
        var i = 0
        while i < chars.count - 1 {
            guard chars[i] == "{", chars[i + 1] == "{" else { i += 1; continue }
            var depth = 0, j = i
            var args: [String] = [], current = ""
            while j < chars.count - 1 {
                let pair = String(chars[j...j + 1])
                if pair == "{{" || pair == "[[" { depth += 1; if depth > 1 { current += pair }; j += 2; continue }
                if pair == "}}" || pair == "]]" {
                    depth -= 1
                    if depth == 0 { break }
                    current += pair; j += 2; continue
                }
                if chars[j] == "|", depth == 1 { args.append(current); current = "" } else { current.append(chars[j]) }
                j += 1
            }
            args.append(current)
            let name = args.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if names.contains(name) {
                let positional = args.dropFirst().map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.contains("=") || $0.hasPrefix("/") }
                out.append(Template(name: name, positional: positional))
                i = j + 2
            } else {
                i += 2
            }
        }
        return out
    }

    static func terms(_ body: String) -> [String] {
        var words: [String] = []
        for t in templates(in: body, named: ["col", "col2", "col3", "col4", "col5", "der2", "der3", "der4",
                                             "rel2", "rel3", "rel4", "col-auto", "der-top"]) {
            words += t.positional.dropFirst().map(word)
        }
        for t in templates(in: body, named: ["l", "link", "l-self"]) {
            if let w = t.positional[safe: 1] { words.append(word(w)) }
        }
        if words.isEmpty {
            let link = try! Regex(#"\[\[([^\]|#]+)(?:\|[^\]]*)?\]\]"#, as: (Substring, Substring).self)
            words += body.matches(of: link).map { String($0.1) }
        }
        return words.flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
    }

    static func word(_ raw: String) -> String {
        var w = raw
        if let lt = w.firstIndex(of: "<") { w = String(w[..<lt]) }
        w = w.replacingOccurrences(of: "[[", with: "").replacingOccurrences(of: "]]", with: "")
        return w.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func withoutHanja(_ word: String) -> String {
        word.replacingOccurrences(of: #"\s*\([^)]*\)"#, with: "", options: .regularExpression)
    }

    static func unique(_ words: [String]) -> [String] {
        var seen = Set<String>()
        return words.filter { w in
            guard WordDetails.isTerm(w), !w.hasPrefix("Thesaurus:"), !w.contains(":"), !w.contains("{") else { return false }
            return seen.insert(w.lowercased()).inserted
        }
    }
}
