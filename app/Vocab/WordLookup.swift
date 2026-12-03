import Foundation

/// A searched word resolved to the entry worth showing and saving.
struct WordLookup {
    /// The word to show and save: the searched word, or the word its entry points at
    /// ("brambles" → bramble). A spelling variant keeps the spelling searched ("colour").
    var headword: String
    var senses: [Sense]
    var details: WordDetails?
    /// The word as searched, when the headword is another word ("brambles" for bramble).
    var searched: String?
}

extension Wiktionary {
    /// Looks a word up and follows it to the entry with the meanings: an inflection with no
    /// meanings of its own to the word it inflects ("brambles", "went", "mice"), a spelling
    /// variant to the main spelling's definitions ("colour"), a few hops at most ("colours"
    /// → colour → color). An inflection with meanings of its own stays ("glasses": spectacles).
    /// A capitalised page that only points elsewhere ("Brambles": plural of the surname)
    /// gives way to its lowercase twin.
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

    /// The word's definitions and the rest of its page, fetched side by side. Lowercase first
    /// for a capitalised word whose own page has no meanings of its own.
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

    /// Where an entry leads instead of its own meanings: its main (first) sense points at
    /// another word, and nothing it means in its own right, as the same part of speech, is
    /// strong enough to keep it. "glasses" keeps spectacles; "ran" (simple past of run)
    /// doesn't stay for a sailing noun from an unrelated etymology.
    private static func target(of page: Page) -> (word: String, kind: FormOf.Kind)? {
        // The first real sense: not a language code or symbol ("ran": ISO 639-3 for Riantana).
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
