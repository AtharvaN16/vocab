import Foundation

enum LessonCards {
    static let words: [Word] = LessonPlan.order.map { gesture in
        Word(text: gesture.title, senses: [Sense(partOfSpeech: "", definition: gesture.line, examples: [])])
    }

    static func gesture(for word: Word) -> DeckGesture? {
        words.firstIndex { $0 === word }.map { LessonPlan.order[$0] }
    }

    static func contains(_ word: Word) -> Bool {
        words.contains { $0 === word }
    }
}
