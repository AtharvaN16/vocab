import Foundation

final class MeaningQuiz {
    private struct Card {
        let title: String
        let text: String
        let partOfSpeech: String
        let meaning: String
        let gist: Set<String>
        let similar: Set<String>
        let example: String?
    }

    private static let longest = 28
    private static let looks = 60
    private static let wrong = 3
    private let pool: [Word]
    private var cards: [String: Card?] = [:]

    init(pool: [Word]) {
        self.pool = pool
    }

    func question(for word: Word) -> QuizQuestion? {
        guard let mine = card(word) else { return nil }
        let linked = Set(word.linked.map(\.token))
        var close: [String] = [], loose: [String] = [], looked = 0
        for other in pool.shuffled() where other !== word && other.language == word.language && !linked.contains(other.token) {
            looked += 1
            if looked > Self.looks, close.count + loose.count >= Self.wrong { break }
            guard let theirs = card(other), Self.differ(mine, theirs), !(close + loose).contains(theirs.title) else { continue }
            if mine.partOfSpeech == theirs.partOfSpeech { close.append(theirs.title) } else { loose.append(theirs.title) }
            if close.count == Self.wrong { break }
        }
        var others = Array((close + loose).prefix(Self.wrong))
        if others.count < Self.wrong {
            for opposite in word.details?.antonyms ?? [] where others.count < Self.wrong && opposite.count <= Self.longest {
                if opposite.lowercased() != mine.title.lowercased(), !others.contains(where: { $0.lowercased() == opposite.lowercased() }) {
                    others.append(opposite)
                }
            }
        }
        guard !others.isEmpty else { return nil }
        return QuizQuestion(sentence: Self.masked(mine.meaning, word: word), answer: mine.title,
                            options: (others + [mine.title]).shuffled(), asksMeaning: true, example: mine.example)
    }

    private func card(_ word: Word) -> Card? {
        if let known = cards[word.token] { return known }
        let made = make(word)
        cards[word.token] = .some(made)
        return made
    }

    private func make(_ word: Word) -> Card? {
        let title = word.title
        guard title.count <= Self.longest,
              let sense = word.shownSenses(tags: word.details?.senseTags).first(where: { !$0.definition.isEmpty }) else { return nil }
        return Card(title: title, text: word.text.lowercased(), partOfSpeech: sense.partOfSpeech.lowercased(),
                    meaning: sense.definition, gist: Set(QuizMaker.tokens(sense.definition).filter { $0.count > 3 }),
                    similar: QuizMaker.similar(word), example: sense.examples.first { !$0.isEmpty })
    }

    private static func differ(_ a: Card, _ b: Card) -> Bool {
        guard a.title.lowercased() != b.title.lowercased(), a.meaning.lowercased() != b.meaning.lowercased(),
              !a.similar.contains(b.text), !b.similar.contains(a.text), a.similar.isDisjoint(with: b.similar) else { return false }
        let shared = a.gist.intersection(b.gist).count, least = min(a.gist.count, b.gist.count)
        return least == 0 || shared * 2 < least
    }

    static func masked(_ meaning: String, word: Word) -> String {
        let text = meaning.capitalizedFirst
        guard !word.language.isForeign, let regex = WordForms.regex(for: word.text) else { return text }
        let hits = regex.matches(in: text, range: NSRange(text.startIndex..., in: text))
        var out = text
        for (n, hit) in hits.enumerated().reversed() {
            guard let range = Range(hit.range, in: out) else { continue }
            out.replaceSubrange(range, with: n == 0 ? QuizQuestion.blank : "…")
        }
        return out
    }
}
