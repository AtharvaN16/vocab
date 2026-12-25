import SwiftData

extension Toaster {
    func added(_ word: Word, to place: String? = nil, after delay: Double = 0, in context: ModelContext,
               undo: @escaping () -> Void) {
        show(.done("Added to", place ?? word.language.deckName), after: delay, undo: {
            guard !word.isDeleted, word.modelContext != nil else { return }
            undo()
            try? context.save()
        })
    }

    func alreadyAdded(_ word: Word) {
        show(.done("Already in", word.language.deckName))
    }
}
