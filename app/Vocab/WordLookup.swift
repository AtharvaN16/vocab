import Foundation

struct WordLookup {
    var headword: String
    var senses: [Sense]
    var details: WordDetails?
    var searched: String?
}

extension Wiktionary {
    static func resolve(_ query: String) async throws -> WordLookup {
        let typed = query.trimmingCharacters(in: .whitespaces)
        var entry = try await page(typed)
        var headword = entry.title
        var visited: Set<String> = [headword.lowercased()]

        for _ in 0..<3 {
            guard let next = target(of: entry), visited.insert(next.word.lowercased()).inserted,
                  let found = try? await page(next.word), !found.senses.isEmpty else { break }
            if next.kind == .inflection { headword = found.title }
            entry = found
        }
        let changed = headword.lowercased() != typed.lowercased()
        return WordLookup(headword: headword, senses: entry.senses, details: entry.details,
                          searched: changed ? typed : nil)
    }

    private struct Page {
        var title: String
        var senses: [Sense]
        var details: WordDetails?
    }

    private static func page(_ word: String) async throws -> Page {
        let lower = word.lowercased()
        var exact: Page?
        if word != lower {
            exact = try await load(word)
            if let exact, exact.senses.contains(where: { $0.formOf == nil }) { return exact }
        }
        if let page = try await load(lower) { return page }
        if let exact { return exact }
        throw LookupError.notFound
    }

    private static func load(_ word: String) async throws -> Page? {
        async let details = try? Wiktionary.details(for: word)
        guard let senses = try await fetch(word), !senses.isEmpty else { return nil }
        return Page(title: word, senses: senses, details: await details)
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
