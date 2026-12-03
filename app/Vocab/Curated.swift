import Foundation

nonisolated struct CuratedSense: Codable, Hashable, Identifiable {
    var id = UUID()
    var partOfSpeech: String
    var definition: String
}

nonisolated struct CuratedExample: Codable, Hashable, Identifiable {
    var id = UUID()
    var text: String
    var senseID: UUID?
}

nonisolated struct Curated: Codable, Hashable {
    var senses: [CuratedSense] = []
    var examples: [CuratedExample] = []

    mutating func removeSense(_ id: UUID) {
        senses.removeAll { $0.id == id }
        examples.removeAll { $0.senseID == id }
    }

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

    mutating func addExample(_ text: String, to senseID: UUID?) {
        examples.append(CuratedExample(text: text, senseID: senseID))
    }
}
