import Foundation
import Observation

nonisolated struct QuizQuestion: Codable, Hashable, Identifiable, Sendable {
    var id = UUID()
    var sentence: String
    var answer: String
    var options: [String]
    var createdAt = Date.now
    var shownAt: Date?
    var asksMeaning: Bool? = nil
    var example: String? = nil

    static let blank = "____"

    var parts: (before: String, after: String) {
        let pieces = sentence.components(separatedBy: Self.blank)
        return (pieces.first ?? sentence, pieces.dropFirst().joined(separator: Self.blank))
    }
}

extension Word {
    var quiz: [QuizQuestion] {
        get { quizData.flatMap { try? JSONDecoder().decode([QuizQuestion].self, from: $0) } ?? [] }
        set { quizData = newValue.isEmpty ? nil : try? JSONEncoder().encode(newValue) }
    }

    var unseenQuestion: QuizQuestion? { quiz.first { $0.shownAt == nil } }

    func store(_ question: QuizQuestion) {
        var list = quiz
        list.append(question)
        let unseen = list.filter { $0.shownAt == nil }
        let seen = list.filter { $0.shownAt != nil }.sorted { ($0.shownAt ?? .distantPast) > ($1.shownAt ?? .distantPast) }
        quiz = unseen + seen.prefix(max(0, QuizMaker.keep - unseen.count))
    }

    func markShown(_ id: UUID) {
        var list = quiz
        guard let i = list.firstIndex(where: { $0.id == id }) else { return }
        list[i].shownAt = .now
        quiz = list
    }
}

nonisolated struct QuizOption: Sendable {
    var word: String
    var gloss: String
}

enum QuizPrompt {
    static let writeInstructions = "You write vocabulary quiz questions. You follow the requested output format exactly."

    static func write(word: String, partOfSpeech: String, meaning: String, others: [QuizOption],
                      language: Language = .english) -> String {
        let pos = partOfSpeech.isEmpty ? "" : " (\(partOfSpeech.lowercased()))"
        let excluded = others.map { "- \($0.word): \($0.gloss)" }.joined(separator: "\n")
        let tongue = language.isForeign ? "\(language.name) " : ""
        let length = language == .korean ? "7 to 16" : "12 to 25"
        return """
        Target word: \(language.naming(word))\(pos): \(meaning)

        Write ONE natural \(tongue)sentence of \(length) words with exactly one blank, written as \(QuizQuestion.blank), where "\(word)" fits.
        The blank must take "\(word)" exactly as written, with no change of form.
        Put a clear clue in the sentence (a contrast, a cause, or a restatement) that points to this meaning.
        Each of these words must clearly NOT fit the blank:
        \(excluded)
        Do not use "\(word)", any of the words above, or any form of them anywhere in the sentence.

        Reply with only this line:
        SENTENCE: <the sentence>
        """
    }

    static let checkInstructions = "You are a strict editor checking vocabulary test questions."

    static func check(sentence: String, options: [QuizOption]) -> String {
        let list = options.map { "- \($0.word): \($0.gloss)" }.joined(separator: "\n")
        return """
        Sentence: \(sentence)

        For each word below, decide whether putting it in the blank gives a natural, sensible sentence that fits every clue in the context. Meanings are given to help.
        \(list)

        Reply with one line per word, exactly "word: YES" or "word: NO", and nothing else.
        """
    }

    static func sentence(in text: String) -> String? {
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.replacingOccurrences(of: "**", with: "").trimmingCharacters(in: .whitespaces)
            guard line.uppercased().hasPrefix("SENTENCE:") else { continue }
            let value = line.dropFirst("SENTENCE:".count)
                .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\"“”*")))
            return value.replacingOccurrences(of: #"_{3,}"#, with: QuizQuestion.blank, options: .regularExpression)
        }
        return nil
    }

    static func verdicts(in text: String, options: [String]) -> [String: Bool]? {
        var out: [String: Bool] = [:]
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.lowercased().replacingOccurrences(of: "*", with: "")
                .trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "-•")))
            guard let colon = line.firstIndex(of: ":") else { continue }
            let word = line[..<colon].trimmingCharacters(in: .whitespaces)
            let verdict = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            if let option = options.first(where: { $0.lowercased() == word }) { out[option] = verdict.hasPrefix("yes") }
        }
        return out.count == options.count ? out : nil
    }

    static func passesRules(_ sentence: String, options: [String], language: Language = .english) -> Bool {
        guard sentence.components(separatedBy: QuizQuestion.blank).count == 2 else { return false }
        let words = sentence.split(whereSeparator: \.isWhitespace).count
        guard (language == .korean ? 4...24 : 8...35).contains(words) else { return false }
        let lower = sentence.lowercased()
        return !options.map({ $0.lowercased() }).contains { o in
            lower.contains(o) || (o.count > 6 && lower.contains(o.dropLast(2)))
        }
    }
}

enum QuizMaker {
    nonisolated static let keep = 3
    static let attempts = 2

    static func tokens(_ s: String) -> Set<String> {
        Set(s.lowercased().split { !$0.isLetter }.map(String.init))
    }

    static func usable(_ text: String) -> Bool {
        !text.contains(" ") && text.count <= 16 && text.allSatisfy { $0.isLetter || $0 == "-" }
    }

    private static let little: Set<String> = ["to", "be", "a", "an", "the", "of", "or", "and", "in", "on"]

    static func similar(_ word: Word) -> Set<String> {
        let details = word.details
        let listed: [String] = details?.synonyms ?? []
        let added: [String] = details?.userAdded ?? []
        return Set((listed + added).map { $0.lowercased() })
    }

    struct Target {
        var word: String
        var partOfSpeech: String
        var meaning: String
        var others: [QuizOption]
        var language: Language = .english
    }

    static func target(for word: Word, pool: [Word]) -> Target? {
        let sense = word.shownSenses(tags: word.details?.senseTags).first
        guard let sense, usable(word.text) else { return nil }
        let pos = sense.partOfSpeech.lowercased()
        let mine = similar(word)
        let myTokens = tokens(sense.definition)
        let language = word.language
        let gist = language.isForeign ? tokens(Gloss.short(sense.definition)).subtracting(Self.little) : []
        let linked = Set(word.linked.map { (w: Word) -> String in w.text })
        var others: [QuizOption] = []
        for other in pool.shuffled() where other.language == language && other.text != word.text && usable(other.text) && !linked.contains(other.text) {
            guard let theirSense = other.shownSenses(tags: other.details?.senseTags).first else { continue }
            let theirPos = theirSense.partOfSpeech.lowercased()
            if !pos.isEmpty, !theirPos.isEmpty, pos != theirPos { continue }
            let theirs = similar(other)
            if mine.contains(other.text.lowercased()) || theirs.contains(word.text.lowercased()) { continue }
            if !mine.isDisjoint(with: theirs) { continue }
            if !gist.isDisjoint(with: tokens(theirSense.definition)) { continue }
            if !mine.isDisjoint(with: tokens(theirSense.definition)) || !theirs.isDisjoint(with: myTokens) { continue }
            others.append(QuizOption(word: language.plain(other.text), gloss: theirSense.definition))
            if others.count == 3 { break }
        }
        if others.count < 3 {
            for opposite in word.details?.antonyms ?? [] where usable(opposite) && others.count < 3 {
                let w = language.plain(opposite)
                guard !others.contains(where: { $0.word == w }), w != language.plain(word.text) else { continue }
                others.append(QuizOption(word: w, gloss: "opposite in meaning to \(word.text)"))
            }
        }
        guard others.count == 3 else { return nil }
        return Target(word: language.plain(word.text), partOfSpeech: pos, meaning: sense.definition, others: others,
                      language: language)
    }

    static func make(_ t: Target, with explainer: any Explainer) async throws -> QuizQuestion? {
        let all = [QuizOption(word: t.word, gloss: t.meaning)] + t.others
        let names = all.map { $0.word }
        for _ in 0..<attempts {
            try Task.checkCancellation()
            let raw = try await collect(explainer.respond(
                instructions: QuizPrompt.writeInstructions,
                prompt: QuizPrompt.write(word: t.word, partOfSpeech: t.partOfSpeech, meaning: t.meaning, others: t.others,
                                          language: t.language)))
            guard let sentence = QuizPrompt.sentence(in: raw), QuizPrompt.passesRules(sentence, options: names, language: t.language) else { continue }
            let order = all.shuffled()
            let reply = try await collect(explainer.respond(
                instructions: QuizPrompt.checkInstructions,
                prompt: QuizPrompt.check(sentence: sentence, options: order)))
            guard let verdicts = QuizPrompt.verdicts(in: reply, options: names),
                  Set(verdicts.filter { $0.value }.map { $0.key }) == [t.word] else { continue }
            return QuizQuestion(sentence: sentence, answer: t.word, options: names.shuffled())
        }
        return nil
    }

    private static func collect(_ stream: AsyncThrowingStream<String, Error>) async throws -> String {
        var text = ""
        for try await partial in stream { text = partial }
        return text
    }
}

@MainActor @Observable
final class QuizFeed {
    private(set) var questions: [String: QuizQuestion] = [:]
    private(set) var failed: [String] = []
    private(set) var problem: String?
    private var task: Task<Void, Never>?

    func question(for word: Word) -> QuizQuestion? { questions[word.token] }

    func start(queue: [Word], pool: [Word], explainer: (any Explainer)?, save: @escaping () -> Void) {
        stop()
        questions = [:]
        failed = []
        problem = nil
        var missing: [Word] = []
        for word in queue {
            if let ready = word.unseenQuestion {
                questions[word.token] = ready
            } else {
                missing.append(word)
            }
        }
        let meanings = MeaningQuiz(pool: pool)
        guard let explainer else {
            if let first = missing.first {
                ask(first, meanings)
                missing.removeFirst()
            }
            task = Task { [weak self] in
                try? await Task.sleep(for: .seconds(0.4))
                for word in missing {
                    try? await Task.sleep(for: .milliseconds(5))
                    guard !Task.isCancelled else { return }
                    self?.ask(word, meanings)
                }
            }
            return
        }
        task = Task { [weak self] in
            for word in missing {
                guard !Task.isCancelled else { return }
                let text = word.token
                await Task.yield()
                guard self?.problem == nil, let target = QuizMaker.target(for: word, pool: pool) else {
                    self?.ask(word, meanings)
                    continue
                }
                var made: QuizQuestion?
                for wait in [0, 15, 30] {
                    if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                    guard !Task.isCancelled else { return }
                    do {
                        made = try await QuizMaker.make(target, with: explainer)
                        break
                    } catch is CancellationError {
                        return
                    } catch {
                        let message = error.localizedDescription
                        if message.contains("rate-limiting") { continue }
                        self?.problem = message
                        break
                    }
                }
                guard let self, !Task.isCancelled else { return }
                if let made {
                    word.store(made)
                    save()
                    questions[text] = made
                } else {
                    ask(word, meanings)
                }
            }
        }
    }

    private func ask(_ word: Word, _ meanings: MeaningQuiz) {
        if let question = meanings.question(for: word) {
            questions[word.token] = question
        } else {
            failed.append(word.token)
        }
    }

    func stop() {
        task?.cancel()
        task = nil
    }

    typealias Target = QuizMaker.Target
}
