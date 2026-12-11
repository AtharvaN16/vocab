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
    var guessed: Bool? = nil
}

nonisolated struct Curated: Codable, Hashable {
    var senses: [CuratedSense] = []
    var examples: [CuratedExample] = []

    var adoptingLooseExamples: Curated {
        guard let first = senses.first?.id else { return self }
        let known = Set(senses.map(\.id))
        var c = self
        for i in c.examples.indices where !(c.examples[i].senseID.map(known.contains) ?? false) {
            c.examples[i].senseID = first
        }
        return c
    }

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

    mutating func addExample(_ text: String, to senseID: UUID?) {
        examples.append(CuratedExample(text: text, senseID: senseID))
    }
}
