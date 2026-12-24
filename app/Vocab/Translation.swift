import Foundation

nonisolated struct Translation: Hashable, Sendable {
    var word: String
    var article: String?
    var title: String { Article.join(article, word) }
}

nonisolated struct HalfAnswer: Hashable, Sendable {
    var language: Language
    var english: String
    var foreign: Translation

    var search: String { english.hasPrefix("to ") ? String(english.dropFirst(3)) : english }
}

enum TranslationTable {
    static func first(in section: String, for language: Language) -> Translation? {
        let all = tables(in: section, for: language)
        guard var lead = all.first else { return nil }
        for t in all where t.size > lead.size { lead = t }
        return lead.main.map { main in
            all.flatMap(\.found).first { $0.word == main.word && $0.article != nil } ?? main
        }
    }

    private struct Table {
        var size = 0
        var found: [Translation] = []
        var known: Set<String> = []

        var main: Translation? {
            let whole = found.filter { !$0.word.contains("/") }
            return whole.first { known.contains($0.word) } ?? whole.first ?? found.first
        }
    }

    private static func tables(in section: String, for language: Language) -> [Table] {
        let mark = "|\(language.rawValue)|"
        var speech = "", unchecked = false, table = Table(), out: [Table] = []
        func close() {
            if !table.found.isEmpty { out.append(table) }
            table = Table()
        }
        for line in section.split(separator: "\n") {
            if let h = heading(line) {
                if speeches.contains(h) { speech = h }
                unchecked = false
                close()
                continue
            }
            if line.hasPrefix("{{checktrans-top") { close(); unchecked = true }
            if line.hasPrefix("{{trans-top") || line.hasPrefix("{{trans-bottom") { close(); unchecked = false }
            guard !unchecked, line.hasPrefix("*") else { continue }
            if line.contains("{{t") { table.size += 1 }
            guard line.contains(mark) else { continue }
            for t in WikitextEntry.templates(in: String(line), named: ["t", "t+", "tt", "tt+"])
            where t.positional.first == language.rawValue {
                let word = plain(t.positional[safe: 1] ?? "")
                guard !word.isEmpty else { continue }
                if t.name.hasSuffix("+") { table.known.insert(word) }
                let gender = t.positional.dropFirst(2).first { !$0.isEmpty }
                let article = speech == "Noun" ? gender.flatMap { Article.of(word, gender: $0, in: language) } : nil
                table.found.append(Translation(word: word, article: article))
            }
        }
        close()
        return out
    }

    private static let speeches: Set<String> = [
        "Noun", "Proper noun", "Verb", "Adjective", "Adverb", "Pronoun", "Determiner", "Preposition", "Conjunction",
        "Interjection", "Numeral", "Number", "Phrase", "Prepositional phrase", "Idiom", "Proverb", "Article", "Particle",
    ]

    static func elsewhere(in section: String) -> String? {
        for line in section.split(separator: "\n") where line.hasPrefix("{{trans-see|") {
            for t in WikitextEntry.templates(in: String(line), named: ["trans-see"]) {
                guard let gloss = t.positional.first, !gloss.hasPrefix("plural of") else { continue }
                let word = plain(t.positional[safe: 1] ?? gloss)
                if !word.isEmpty { return word }
            }
        }
        return nil
    }

    static func hasSubpage(_ section: String) -> Bool {
        section.contains("/translations") || section.contains("translation subpage")
    }

    static func base(of section: String) -> (word: String, isVerb: Bool)? {
        for line in section.split(separator: "\n") where line.hasPrefix("# ") {
            guard let m = line.firstMatch(of: /\{\{([a-z][a-z -]* (?:of|form of)|infl of)\|en\|([^|{}]+)/) else { return nil }
            let kind = String(m.1)
            return (plain(String(m.2)), !["plural", "comparative", "superlative"].contains { kind.contains($0) })
        }
        return nil
    }

    private static func heading(_ line: Substring) -> String? {
        guard line.hasPrefix("===") else { return nil }
        return line.trimmingCharacters(in: CharacterSet(charactersIn: "= "))
    }

    private static func plain(_ raw: String) -> String {
        WikitextEntry.word(raw.replacingOccurrences(of: #"\[\[(?:[^\]|]*\|)?([^\]]*)\]\]"#, with: "$1",
                                                    options: .regularExpression)
            .replacingOccurrences(of: #"\(\p{Han}[^)]*\)|\x{200B}"#, with: "", options: .regularExpression))
    }
}

enum Gloss {
    private struct Key: Hashable {
        var senses: [Sense]
        var tags: [SenseTag]?
    }

    private static var cache: [Key: [Sense]] = [:]
    private static let longestPiece = 4

    static func meanings(_ senses: [Sense], tags: [SenseTag]?) -> [Sense] {
        let key = Key(senses: senses, tags: tags)
        if let hit = cache[key] { return hit }
        var kept: [Sense] = []
        for sense in SenseRanker.different(senses, tags: tags, headword: "").map({ tidy($0) })
        where !kept.contains(where: { same($0.definition, sense.definition) }) { kept.append(sense) }
        if cache.count > 500 { cache.removeAll() }
        cache[key] = kept
        return kept
    }

    static func tidy(_ sense: Sense, keeping english: String? = nil) -> Sense {
        var s = sense
        s.definition = tidy(sense.definition, keeping: english)
        return s
    }

    static func tidy(_ definition: String, keeping english: String? = nil) -> String {
        let plain = definition.replacingOccurrences(of: #"\s*\[[^\]]*\]"#, with: "", options: .regularExpression)
        let parts = pieces(plain)
        guard parts.count > 1, isShort(parts[0]) else { return plain }
        let wanted = bare(english ?? "")
        let rest = parts.dropFirst().filter(isShort)
        guard let second = rest.first(where: { !wanted.isEmpty && bare($0) == wanted }) ?? (isShort(parts[1]) ? parts[1] : nil)
        else { return parts[0] }
        return parts[0] + ", " + second
    }

    private static func isShort(_ piece: String) -> Bool {
        piece.replacingOccurrences(of: #"\s*\([^()]*\)"#, with: "", options: .regularExpression)
            .split(separator: " ").count <= longestPiece
    }

    static func same(_ a: String, _ b: String) -> Bool {
        guard let x = pieces(a).first, let y = pieces(b).first else { return a == b }
        return bare(x) == bare(y)
    }

    private static func pieces(_ text: String) -> [String] {
        var out = [""], depth = 0
        for c in text {
            if c == "(" { depth += 1 } else if c == ")" { depth = max(0, depth - 1) }
            if depth == 0, c == "," || c == ";" { out.append("") } else { out[out.count - 1].append(c) }
        }
        return out.map { $0.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: "."))) }
            .filter { !$0.isEmpty }
    }

    static func short(_ definition: String) -> String {
        let bare = definition.replacingOccurrences(of: #"\s*\([^()]*\)"#, with: "", options: .regularExpression)
        let first = bare.split(whereSeparator: { ",;:".contains($0) }).first.map(String.init) ?? bare
        let trimmed = first.trimmingCharacters(in: .whitespacesAndNewlines.union(CharacterSet(charactersIn: ".")))
        guard let c = trimmed.first, trimmed.dropFirst().first?.isLowercase ?? true, trimmed != "I" else { return trimmed }
        return c.lowercased() + trimmed.dropFirst()
    }

    static func pick(_ senses: [Sense], meaning english: String, noun: Bool = false, tags: [SenseTag]?) -> Sense? {
        let own = senses.filter { SenseRanker.isOwnMeaning($0, tags: tags) }
        let pool = own.isEmpty ? senses : own
        let wanted = bare(english)
        guard !wanted.isEmpty else { return pool.first }
        func score(_ s: Sense) -> Int {
            let pieces = s.definition.replacingOccurrences(of: #"\s*\([^()]*\)"#, with: "", options: .regularExpression)
                .split(whereSeparator: { ",;".contains($0) }).map { bare(String($0)) }
            if pieces.first == wanted { return 4 }
            if pieces.contains(wanted) { return 3 }
            let words = Set(s.definition.lowercased().split { !$0.isLetter }.map(String.init))
            if Set(wanted.split(separator: " ").map(String.init)).isSubset(of: words) { return 2 }
            return words.contains { $0.hasPrefix(wanted) } ? 1 : 0
        }
        var best: (sense: Sense, score: Int)?
        for s in senses where s.formOf == nil {
            let match = score(s), mine = pool.contains(s)
            guard match > 0, mine || match >= 3 else { continue }
            let n = match * 4 + (noun && s.partOfSpeech.lowercased() == "noun" ? 2 : 0) + (mine ? 1 : 0)
            if n > (best?.score ?? 0) { best = (s, n) }
        }
        return best?.sense
    }

    private static func bare(_ s: String) -> String {
        var t = s.lowercased().trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        for lead in ["to ", "a ", "an ", "the "] where t.hasPrefix(lead) { t = String(t.dropFirst(lead.count)); break }
        return t
    }
}

struct ForeignEntry {
    var headword: String
    var article: String?
    var senses: [Sense]
    var lead: Sense
    var details: WordDetails?

    init?(_ found: WordLookup?, word: String, language: Language, article: String?, english: String?) {
        let article = article ?? found?.article
        var senses = (found?.senses ?? []).map { $0.marked(language, article: article) }
        if let match = Gloss.pick(senses, meaning: english ?? "", noun: article != nil, tags: found?.details?.senseTags) {
            lead = Gloss.tidy(match, keeping: english)
        } else if let english, !english.isEmpty {
            lead = Sense(partOfSpeech: article == nil ? "" : "Noun", definition: english, examples: [])
                .marked(language, article: article)
            senses.insert(lead, at: 0)
        } else {
            return nil
        }
        self.headword = found?.headword ?? word
        self.article = article
        self.senses = senses
        self.details = found?.details
    }
}

extension Wiktionary {
    static func answer(english typed: String, in language: Language) async throws -> HalfAnswer? {
        let whole = typed.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        let bare = Article.strip(whole, in: .english)
        for word in bare == whole ? [whole] : [whole, bare] where !word.isEmpty {
            if let found = try await translation(of: word, in: language) {
                return HalfAnswer(language: language, english: word, foreign: found)
            }
        }
        return nil
    }

    static func answer(foreign typed: String, in language: Language) async throws -> HalfAnswer? {
        let word = Article.strip(typed.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters)), in: language)
        guard !word.isEmpty, let entry = try await entry(for: word, in: language) else { return nil }
        guard let sense = Gloss.pick(entry.senses, meaning: "", tags: entry.details?.senseTags) else { return nil }
        let english = Gloss.short(sense.definition)
        guard !english.isEmpty else { return nil }
        return HalfAnswer(language: language, english: english,
                          foreign: Translation(word: entry.headword, article: entry.article))
    }

    private static func translation(of word: String, in language: Language) async throws -> Translation? {
        guard let own = try await section(of: word) else { return nil }
        guard let base = TranslationTable.base(of: own), base.word.lowercased() != word.lowercased() else {
            return try await table(word, own, language)
        }
        if !base.isVerb, let found = try await table(word, own, language) { return found }
        if let next = try await section(of: base.word), let found = try await table(base.word, next, language) { return found }
        return base.isVerb ? try await table(word, own, language) : nil
    }

    private static func table(_ word: String, _ section: String, _ language: Language) async throws -> Translation? {
        if TranslationTable.hasSubpage(section), let more = try await wikitext(word + "/translations"),
           let found = TranslationTable.first(in: more, for: language) { return found }
        if let found = TranslationTable.first(in: section, for: language) { return found }
        guard let other = TranslationTable.elsewhere(in: section), other.lowercased() != word.lowercased(),
              let next = try await self.section(of: other) else { return nil }
        return TranslationTable.first(in: next, for: language)
    }

    private static func section(of word: String) async throws -> String? {
        let key = word.lowercased()
        if let hit = PageCache.shared[key] { return hit.isEmpty ? nil : hit }
        for candidate in word == key ? [word] : [key, word] {
            if let page = try await wikitext(candidate), let section = WikitextEntry.section(of: page, in: .english) {
                PageCache.shared[key] = section
                return section
            }
        }
        PageCache.shared[key] = ""
        return nil
    }

    private static func entry(for word: String, in language: Language) async throws -> WordLookup? {
        if let hit = try await known(word, in: language) { return hit }
        let plain = folded(word)
        for title in try await suggestions(for: word) where folded(title) == plain && title.lowercased() != word.lowercased() {
            if let hit = try await known(title, in: language) { return hit }
        }
        return nil
    }

    private static func known(_ word: String, in language: Language) async throws -> WordLookup? {
        do { return try await resolve(word, in: language) } catch LookupError.notFound { return nil }
    }

    nonisolated static func folded(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
    }
}

final class PageCache {
    static let shared = PageCache()
    private var pages: [String: String] = [:]
    private var order: [String] = []
    private static let most = 40

    subscript(_ key: String) -> String? {
        get { pages[key] }
        set {
            if pages[key] == nil { order.append(key) }
            pages[key] = newValue
            if order.count > Self.most { pages[order.removeFirst()] = nil }
        }
    }
}
