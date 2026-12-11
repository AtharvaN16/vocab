import Foundation
import SwiftData
@testable import Vocab

@MainActor
func makeTestContext() throws -> ModelContext {
    let container = try VocabStore.inMemory()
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
