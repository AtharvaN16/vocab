import Foundation

struct WordLookup {
    var headword: String
    var senses: [Sense]
    var details: WordDetails?
    var searched: String?
    var article: String?
}

extension Wiktionary {
    static func resolve(_ query: String, in language: Language = .english) async throws -> WordLookup {
        let typed = query.trimmingCharacters(in: .whitespaces)
        var entry = try await page(typed, in: language)
        var headword = entry.title
        var visited: Set<String> = [headword.lowercased()]

        for _ in 0..<3 {
            guard let next = target(of: entry), visited.insert(next.word.lowercased()).inserted,
                  let found = try? await page(next.word, in: language), !found.senses.isEmpty else { break }
            headword = Self.headword(of: found.title, from: headword, kind: next.kind, in: language)
            entry = found
        }
        let changed = headword.lowercased() != typed.lowercased()
        let article = article(for: headword, senses: entry.senses, details: entry.details, in: language)
        let senses = language.isForeign ? entry.senses.map { $0.marked(language, article: article) } : entry.senses
        return WordLookup(headword: headword, senses: senses, details: entry.details,
                          searched: changed ? typed : nil, article: article)
    }

    static func headword(of base: String, from shown: String, kind: FormOf.Kind, in language: Language) -> String {
        let swiss = language == .german && base != shown && base.replacingOccurrences(of: "ß", with: "ss") == shown
        return kind == .inflection || swiss ? base : shown
    }

    private static func article(for word: String, senses: [Sense], details: WordDetails?, in language: Language) -> String? {
        guard let gender = details?.gender,
              senses.first(where: { $0.formOf == nil })?.partOfSpeech.lowercased() == "noun" else { return nil }
        return Article.of(word, gender: gender, in: language)
    }

    struct Page {
        var title: String
        var senses: [Sense]
        var details: WordDetails?

        var hasOwnMeaning: Bool {
            senses.contains { s in s.formOf == nil && !senses.contains { $0.formOf != nil && $0.definition.contains(s.definition) } }
        }
    }

    static func page(_ word: String, in language: Language) async throws -> Page {
        try await page(word, in: language) { try await load($0, in: language) }
    }

    static func page(_ word: String, in language: Language, load: (String) async throws -> Page?) async throws -> Page {
        let lower = word.lowercased()
        if language.capitalsMatter, word == lower {
            let small = try await load(lower)
            if let small, small.hasOwnMeaning || small.senses.first?.formOf?.kind == .variant { return small }
            if let noun = try await load(word.capitalizedFirst), small == nil || noun.hasOwnMeaning { return noun }
            if let small { return small }
            throw LookupError.notFound
        }
        var exact: Page?
        if word != lower {
            exact = try await load(word)
            if let exact, exact.hasOwnMeaning { return exact }
        }
        if let page = try await load(lower) { return page }
        if let exact { return exact }
        throw LookupError.notFound
    }

    private static func load(_ word: String, in language: Language) async throws -> Page? {
        async let details = try? Wiktionary.details(for: word, in: language)
        guard let senses = try await fetch(word, in: language), !senses.isEmpty else { return nil }
        var found = await details
        if found == nil, language.isForeign { found = try? await Wiktionary.details(for: word, in: language) }
        return Page(title: word, senses: senses, details: found)
    }

    private static func target(of page: Page) -> (word: String, kind: FormOf.Kind)? {
        let real = page.senses.first { !SenseRanker.noisePOS.contains($0.partOfSpeech.lowercased()) }
        guard let first = real, let form = first.formOf, form.kind != .other,
              let word = form.targets.first(where: { $0.lowercased() != page.title.lowercased() })
        else { return nil }
        let tags = page.details?.senseTags
        let pos = first.partOfSpeech.lowercased()
        if page.senses.contains(where: {
            $0.partOfSpeech.lowercased() == pos && SenseRanker.isOwnMeaning($0, tags: tags)
        }) { return nil }
        return (word, form.kind)
    }
}
