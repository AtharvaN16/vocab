import SwiftUI
import UIKit

nonisolated enum LookUpPrompt {
    static let instructions = """
    You get an English word or phrase that is not in the dictionary as typed. It may be misspelled, new, slang or from another language. \
    If people use it in English exactly as typed, define it. If not, give up to \(ClosestWordPrompt.most) real English words that it most \
    likely stands for, the most likely first. Correct a misspelling before you guess at a meaning. Do not invent words or meanings. \
    Output one per line, exactly as: word | definition. The definition is one plain sentence, under 20 words, and does not use the word itself. \
    No numbering, no other text. If nothing fits, output exactly: none
    """

    static func user(_ typed: String) -> String { "WORD: \(typed)" }
}

enum LookUp {
    static let offer = "Word not found. Look up the definition."
    static let missing = "Word not found."
    static let looking = "Looking up…"
    static let none = "No definition found."

    static func find(_ typed: String, ask explainer: (any Explainer)?, guesses: @autoclosure () -> [String],
                     look: (String) async throws -> WordLookup?) async throws -> WordLookup? {
        var failure: Error?
        if let explainer {
            do {
                if let found = try await answer(typed, from: explainer, look: look) { return found }
            } catch {
                failure = error
            }
        }
        for guess in guesses().prefix(ClosestWordPrompt.most) where !same(guess, typed) {
            if let found = try await look(guess) { return found }
        }
        if let failure { throw failure }
        return nil
    }

    private static func answer(_ typed: String, from explainer: any Explainer,
                               look: (String) async throws -> WordLookup?) async throws -> WordLookup? {
        var text = ""
        for try await partial in explainer.respond(instructions: LookUpPrompt.instructions, prompt: LookUpPrompt.user(typed)) {
            text = partial
        }
        for candidate in ClosestWordPrompt.parse(text, language: .english) {
            if !same(candidate.word, typed) {
                if let found = try await look(candidate.word) { return found }
            } else if !candidate.meaning.isEmpty {
                return written(typed, meaning: candidate.meaning)
            }
        }
        return nil
    }

    private static func written(_ word: String, meaning: String) -> WordLookup {
        WordLookup(headword: word, senses: [Sense(partOfSpeech: "", definition: meaning.capitalizedFirst, examples: [])],
                   details: WordDetails(pronunciationsChecked: true, senseTags: []))
    }

    static func same(_ a: String, _ b: String) -> Bool { a.lowercased() == b.lowercased() }

    static func guesses(for typed: String) -> [String] {
        let whole = NSRange(typed.startIndex..., in: typed)
        return UITextChecker().guesses(forWordRange: whole, in: typed, language: "en_US") ?? []
    }

    static func message(for error: Error) -> String {
        if error is ExplainerError { return ClosestWord.message(for: error) }
        return AskFailure(error) == .offline ? ClosestWord.message(for: error) : "The dictionary did not answer"
    }
}

nonisolated struct LinesIn: TextRenderer {
    static let length = 0.8
    private static let first = 0.06
    private static let steps = [0, 0.06, 0.11, 0.15, 0.18]
    private static let each = 0.45

    var elapsed: Double

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    var displayPadding: EdgeInsets { EdgeInsets(top: 8, leading: 0, bottom: 16, trailing: 0) }

    static func shown(line: Int, at elapsed: Double) -> Double {
        let delay = first + steps[min(line, steps.count - 1)]
        return UnitCurve.strongEaseOut.value(at: min(1, max(0, (elapsed - delay) / each)))
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for (i, line) in layout.enumerated() {
            let p = Self.shown(line: i, at: elapsed)
            guard p > 0 else { continue }
            var c = context
            if p < 1 {
                c.opacity = p
                c.translateBy(x: 0, y: 8 * (1 - p))
                c.addFilter(.blur(radius: 6 * (1 - p)))
            }
            c.draw(line)
        }
    }
}

struct LineByLine: ViewModifier {
    let elapsed: Double?

    func body(content: Content) -> some View {
        if let elapsed {
            content.textRenderer(LinesIn(elapsed: elapsed))
        } else {
            content
        }
    }
}
