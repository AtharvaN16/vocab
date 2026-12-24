import Foundation

nonisolated enum PageKind: Equatable {
    case use, compare, synonyms, sentences, quiz, origin, general, open

    static func of(_ question: String, aboutWord: Bool) -> PageKind {
        guard aboutWord else { return .open }
        let q = question.lowercased()
        if q.contains("quiz") { return .quiz }
        if q.contains("differ") || q.contains("compare") || q.contains(" vs") { return .compare }
        if q.contains("synonym") || q.contains("similar word") { return .synonyms }
        if q.contains("sentence") { return .sentences }
        if q.contains("come from") || q.contains("origin") || q.contains("etymolog") { return .origin }
        if q.contains("conversation") || q.contains("how would i use") || q.contains("how do i use") { return .use }
        return .general
    }
}

nonisolated struct QuizItem: Hashable {
    var prompt: String
    var options: [String]
    var answer: Int
    var means: [String]
}

nonisolated struct PageItem: Hashable {
    enum Kind: Hashable { case example, word, pair, note }
    var kind: Kind
    var head: String
    var text: String
}

nonisolated struct PageSection: Hashable {
    var label: String?
    var lead: String?
    var items: [PageItem] = []
}

nonisolated struct PageAnswer: Equatable {
    var sections: [PageSection] = []
    var quiz: [QuizItem] = []
    var origin: WordOrigin?

    var isEmpty: Bool { sections.isEmpty && quiz.isEmpty && origin == nil }

    var units: Int {
        if !quiz.isEmpty { return 1 }
        if let origin { return 2 + origin.relatives.count }
        return sections.reduce(0) { $0 + ($1.lead == nil ? 0 : 1) + ($1.label == nil ? 0 : 1) + $1.items.count }
    }

    static func parse(_ text: String, complete: Bool, kind: PageKind, word: String) -> PageAnswer {
        if kind == .origin {
            guard complete else { return PageAnswer() }
            if let origin = OriginPrompt.parse(text, word: word) { return PageAnswer(origin: origin) }
            return PageAnswer(sections: [PageSection(items: [PageItem(kind: .note, head: "", text: "Its origin isn’t known.")])])
        }
        var lines = text.components(separatedBy: .newlines)
        if !complete { lines.removeLast() }
        var out = PageAnswer()
        var label: String?
        var question: QuizItem?

        func push(_ item: PageItem) {
            if let next = label {
                out.sections.append(PageSection(label: next, items: [item]))
                label = nil
            } else if let last = out.sections.last, last.lead == nil, last.items.last?.kind == item.kind {
                out.sections[out.sections.count - 1].items.append(item)
            } else {
                out.sections.append(PageSection(label: defaultLabel(item.kind, kind), items: [item]))
            }
        }

        func finishQuestion() {
            guard var q = question, q.options.count >= 2 else { question = nil; return }
            let n = q.options.count
            q.means += Array(repeating: "", count: max(0, n - q.means.count))
            q.means = Array(q.means.prefix(n))
            let spot = (out.quiz.count * 3 + q.prompt.count) % n
            q.options.swapAt(0, spot)
            q.means.swapAt(0, spot)
            q.answer = spot
            out.quiz.append(q)
            question = nil
        }

        for raw in lines {
            let line = clean(raw)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("#") {
                label = upper(line.trimmingCharacters(in: CharacterSet(charactersIn: "#: ")))
                continue
            }
            guard let (tag, value) = tagged(line) else {
                if line.hasSuffix(":"), line.split(separator: " ").count <= 3 {
                    label = upper(String(line.dropLast()))
                } else {
                    push(PageItem(kind: .note, head: "", text: line))
                }
                continue
            }
            let parts = value.split(separator: "|", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            switch tag {
            case "LEAD":
                if let last = out.sections.last, let lead = last.lead, out.sections.count == 1 {
                    out.sections[0].lead = lead + " " + value
                } else {
                    out.sections.append(PageSection(lead: value))
                }
            case "EX":
                push(PageItem(kind: .example, head: "", text: unquoted(value)))
            case "W":
                guard let w = parts.first, !w.isEmpty else { continue }
                push(PageItem(kind: .word, head: upper(w.replacingOccurrences(of: "*", with: "")),
                              text: parts.dropFirst().joined(separator: " ")))
            case "CMP", "SYN":
                guard let w = parts.first, !w.isEmpty else { continue }
                var rest = parts.dropFirst().joined(separator: " ")
                if let end = rest.last, !".!?".contains(end) { rest += "." }
                push(PageItem(kind: .pair, head: upper(w.replacingOccurrences(of: "*", with: "")), text: rest))
            case "NOTE":
                if parts.count > 1 {
                    push(PageItem(kind: .note, head: parts[0], text: parts.dropFirst().joined(separator: " ")))
                } else {
                    push(PageItem(kind: .note, head: "", text: value))
                }
            case "Q":
                finishQuestion()
                question = QuizItem(prompt: value, options: [], answer: 0, means: [])
            case "O":
                question?.options = parts.filter { !$0.isEmpty }.map { upper($0.replacingOccurrences(of: "*", with: "")) }
            case "M":
                question?.means = parts.map { upper($0) }
            default:
                push(PageItem(kind: .note, head: "", text: value))
            }
        }
        if complete { finishQuestion() }
        if kind == .quiz, !complete { out.quiz = [] }
        return out
    }

    private static func upper(_ s: String) -> String { s.prefix(1).uppercased() + s.dropFirst() }

    private static let tags = ["LEAD", "EX", "W", "CMP", "SYN", "NOTE", "Q", "O", "M"]

    private static func tagged(_ line: String) -> (String, String)? {
        guard let colon = line.firstIndex(of: ":"), line.distance(from: line.startIndex, to: colon) <= 5 else { return nil }
        let tag = line[..<colon].trimmingCharacters(in: CharacterSet(charactersIn: "*_ ")).uppercased()
        guard tags.contains(tag) else { return nil }
        let value = line[line.index(after: colon)...].trimmingCharacters(in: CharacterSet(charactersIn: " _"))
        return (tag, value.hasPrefix("** ") ? String(value.dropFirst(3)) : value)
    }

    private static func clean(_ raw: String) -> String {
        var s = raw.trimmingCharacters(in: .whitespaces)
        if let r = s.range(of: #"^([-•]|\d+[.)])\s+"#, options: .regularExpression) { s.removeSubrange(r) }
        return s
    }

    private static func unquoted(_ s: String) -> String {
        s.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”"))
    }

    private static func defaultLabel(_ item: PageItem.Kind, _ kind: PageKind) -> String? {
        switch item {
        case .example: "Examples"
        case .word: "Words"
        case .pair: kind == .synonyms ? "Closest first" : "Closest words"
        case .note: nil
        }
    }
}

nonisolated enum PagePrompt {
    private static let tags = """
    Reply only in tagged lines, one item per line, with no blank lines, numbering, bullets or other markdown. \
    The tags are:
    LEAD: one or two short sentences that answer the question
    ## Label (one or two words in sentence case that head the lines after it)
    EX: an example sentence
    W: word | a gloss of under 10 words
    CMP: word | one sentence about that word
    NOTE: a short point, or NOTE: heading | a short point
    Wrap the word being discussed in **double asterisks** inside LEAD and EX lines. \
    Outside example sentences, never write "I", "me" or "my".
    """

    private static let tutor = """
    You help a fluent, native English speaker bring precise, literary words into their active vocabulary. \
    Base every claim about the word's meaning on the DICTIONARY FACTS provided. \
    If the facts do not settle something, say so rather than guess. Keep the whole reply under 150 words.
    """

    private static let ungrounded = """
    You help a fluent, native English speaker bring precise, literary words into their active vocabulary. \
    If you are unsure of a fact about the word, say so rather than guess. Keep the whole reply under 150 words.
    """

    static func instructions(_ kind: PageKind, grounded: Bool = true, language: Language) -> String {
        let base = instructions(kind, grounded: grounded)
        guard language.isForeign else { return base }
        return base.replacingOccurrences(of: "bring precise, literary words into their active vocabulary", with: language.revising)
            + "\n" + language.voice + (kind == .quiz ? " The quiz is the exception: write its sentences and options in \(language.name) with no translation, and the M: line in English." : "")
    }

    static func instructions(_ kind: PageKind, grounded: Bool = true) -> String {
        if kind == .open { return open }
        let task: String = switch kind {
        case .use:
            "Write LEAD: on when the word fits, then ## Examples with 2 EX: lines of natural conversation, then ## Avoid with 1 NOTE: line on a common misuse."
        case .compare:
            "Write LEAD: on what sets the word apart, then ## Closest words with 3 or 4 CMP: lines, the closest synonym first. Each CMP sentence starts with a verb so it reads on from the word, like: Hopeful | is softer and still admits doubt."
        case .synonyms:
            "Write ## Closest first, then 5 or 6 CMP: lines, the closest synonym first, each with a plain definition of under 10 words."
        case .sentences:
            "Write ## Examples, then exactly 3 EX: lines that use the word well, each in a different setting."
        case .quiz:
            """
            Write exactly 3 questions and nothing else. Each question is three lines:
            Q: a sentence or question with ___ where the answer goes
            O: the correct answer | wrong option | wrong option | wrong option
            M: a short meaning of each option, in the same order, separated by |
            The first question is a sentence the word completes. The second asks which option is closest in meaning to the word. \
            The third asks for its opposite. Options are single real words, capitalised, with clearly different meanings.
            """
        default:
            "Start with LEAD:, and add EX:, CMP:, W: or NOTE: groups only when they help answer the question."
        }
        return (grounded ? tutor : ungrounded) + "\n" + tags + "\n" + task
    }

    private static let open = """
    You help a fluent, native English speaker express themselves with precise, literary words. \
    Keep the whole reply under 150 words. If you are unsure of a fact, say so rather than guess.
    """ + "\n" + tags + "\n" + """
    Start with LEAD:. Put words the reader could learn in W: lines, corrected or sample sentences in EX: lines, \
    and advice in NOTE: lines, each group under a ## label. In a corrected sentence, wrap the replaced words in \
    ~~double tildes~~ and the new words in **double asterisks**.
    """
}
