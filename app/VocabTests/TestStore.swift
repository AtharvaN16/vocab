import Foundation
import SwiftData
@testable import Vocab

@MainActor
func makeTestContext() throws -> ModelContext {
    let config = ModelConfiguration(isStoredInMemoryOnly: true, cloudKitDatabase: .none)
    let container = try ModelContainer(for: Word.self, WordCollection.self, configurations: config)
    let context = ModelContext(container)
    retained.append(container)
    return context
}

@MainActor private var retained: [ModelContainer] = []

@MainActor
func makeWord(_ text: String, in context: ModelContext, createdAt: Date = Date(timeIntervalSince1970: 1_760_000_000),
              definition: String = "A definition") -> Word {
    let w = Word(text: text, senses: [Sense(partOfSpeech: "Adjective", definition: definition, examples: ["An example."])],
                 createdAt: createdAt)
    context.insert(w)
    return w
}
