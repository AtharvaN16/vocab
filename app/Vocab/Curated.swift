import Foundation

/// The definitions and examples a user has kept for a word, in their order. Made from
/// what the page showed the first time the word was edited, and from then on the only
/// source for that word: Wiktionary's senses stay underneath, untouched.
nonisolated struct CuratedSense: Codable, Hashable, Identifiable {
    var id = UUID()
    /// Empty for definitions written by the user or the AI.
    var partOfSpeech: String
    var definition: String
}

nonisolated struct CuratedExample: Codable, Hashable, Identifiable {
    var id = UUID()
    var text: String
    /// The definition it illustrates; its letter follows that definition's position. nil
    /// for an example added on its own, which carries no letter.
    var senseID: UUID?
}

nonisolated struct Curated: Codable, Hashable {
    var senses: [CuratedSense] = []
    /// In the order the Usage page shows them, which may differ from the definitions'.
    var examples: [CuratedExample] = []

    /// Removes a definition and the examples that belong to it.
    mutating func removeSense(_ id: UUID) {
        senses.removeAll { $0.id == id }
        examples.removeAll { $0.senseID == id }
    }

    /// One group per definition in definition order (empty groups kept), then examples added
    /// on their own (`senseID == nil`) last.
    func exampleGroups() -> [(senseID: UUID?, examples: [CuratedExample])] {
        var groups: [(senseID: UUID?, examples: [CuratedExample])] = senses.map { s in
            (senseID: s.id, examples: examples.filter { $0.senseID == s.id })
        }
        let known = Set(senses.map(\.id))
        let loose = examples.filter { $0.senseID == nil || !known.contains($0.senseID!) }
        groups.append((senseID: nil, examples: loose))
        return groups
    }

    var examplesInSenseOrder: [CuratedExample] { exampleGroups().flatMap(\.examples) }

    /// Moves an example to a position within its own group; the other groups are untouched.
    mutating func moveExample(_ id: UUID, toIndexInGroup index: Int) {
        guard let moving = examples.first(where: { $0.id == id }) else { return }
        let known = Set(senses.map(\.id))
        let key: UUID? = moving.senseID.flatMap { known.contains($0) ? $0 : nil }
        func inGroup(_ e: CuratedExample) -> Bool {
            (e.senseID.flatMap { known.contains($0) ? $0 : nil }) == key
        }
        var group = examples.filter(inGroup)
        guard let from = group.firstIndex(where: { $0.id == id }) else { return }
        group.remove(at: from)
        group.insert(moving, at: max(0, min(index, group.count)))
        var it = group.makeIterator()
        examples = examples.map { inGroup($0) ? it.next()! : $0 }
    }

    /// Appends an example to a definition's group (nil: on its own, with no letter).
    mutating func addExample(_ text: String, to senseID: UUID?) {
        examples.append(CuratedExample(text: text, senseID: senseID))
    }
}
