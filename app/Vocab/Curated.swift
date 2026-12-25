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
    var lines: ExampleLines? = nil
}

nonisolated struct Curated: Codable, Hashable {
    var senses: [CuratedSense] = []
    var examples: [CuratedExample] = []
    var translated: Bool? = nil

    var normalized: Curated {
        let known = Set(senses.map(\.id))
        let first = senses.first?.id
        var c = self
        for i in c.examples.indices {
            let linked = c.examples[i].senseID.map(known.contains) ?? false
            if !linked {
                c.examples[i].senseID = first
                c.examples[i].guessed = senses.count > 1 ? true : nil
            } else if senses.count == 1 {
                c.examples[i].guessed = nil
            }
        }
        return c
    }

    var guessedExamples: [CuratedExample] { examples.filter { $0.guessed == true } }

    func applyingSort(_ answers: [UUID: UUID]) -> Curated {
        let known = Set(senses.map(\.id))
        var c = self
        for i in c.examples.indices where c.examples[i].guessed == true {
            guard let sense = answers[c.examples[i].id], known.contains(sense) else { continue }
            c.examples[i].senseID = sense
            c.examples[i].guessed = nil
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

    mutating func addExample(_ text: String, to senseID: UUID?, lines: ExampleLines? = nil) {
        examples.append(CuratedExample(text: text, senseID: senseID, lines: lines))
    }
}
