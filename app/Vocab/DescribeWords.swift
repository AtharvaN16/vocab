import Foundation
import NaturalLanguage

nonisolated enum DescribePrompt {
    struct Candidate: Hashable, Sendable {
        var word: String
        var meaning: String
    }

    static let lead = "You build a word list for a vocabulary app from the user's description."

    static func instructions(_ count: Int) -> String {
        """
        \(lead) List \(count) different English words that fit it. The user wants to learn, so mix words most people know with \
        richer, less common ones, and use nouns, adjectives and verbs where they fit. Every word must be real, be listed in a \
        dictionary, and fit the description. Never list slurs. Leave out swear words and sexual words unless the description \
        asks for them. Prefer single words; use a short fixed phrase only when it is itself a dictionary entry. Give the form a \
        dictionary lists: nouns singular, verbs without "to". No names of people, places or brands. Think of at least \(count) \
        words before you answer. Output one per line, exactly as: word | meaning. The meaning is plain English, under 8 words, \
        and says what the word means in this description. No numbering, no title, no other text.
        """
    }

    static func user(_ description: String, count: Int, seen: [String]) -> String {
        let topic = description.lowercased().hasPrefix("words ") ? description : "words for \(description)"
        let ask = "DESCRIPTION: \(topic)\nHOW MANY: \(count)"
        return seen.isEmpty ? ask : ask + "\nALREADY HAVE, do not repeat: " + seen.joined(separator: ", ")
    }

    static func parse(_ text: String, seen: [String] = []) -> [Candidate] {
        var taken = Set(seen.map { $0.lowercased() }), out: [Candidate] = []
        for line in text.components(separatedBy: .newlines) {
            let parts = line.split(separator: "|", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: edges) }
            guard parts.count >= 2, !parts[0].isEmpty, parts[0].count <= TextLimit.relatedWord,
                  parts[0].contains(where: \.isLetter), !parts[0].contains(where: { "[]{}<>#".contains($0) }),
                  taken.insert(parts[0].lowercased()).inserted else { continue }
            out.append(Candidate(word: parts[0].replacing("’", with: "'"), meaning: parts[1]))
        }
        return out
    }

    private static let edges = CharacterSet.whitespaces.union(CharacterSet(charactersIn: "-•*0123456789.)\"“”"))
}

nonisolated enum RudeWords {
    private static let rude: Set<String> = ["vulgar", "taboo", "obscene", "coarse", "profane", "offensive"]
    private static let softened: Set<String> = ["mildly", "slightly", "somewhat", "sometimes", "occasionally", "formerly", "once", "potentially"]
    private static let asking = ["swear", "curs", "cuss", "rude", "vulgar", "dirty", "naughty", "obscen", "profan", "explicit"]
    private static let alsoAsking: Set<String> = ["sex", "sexy", "sexual"]

    static func asked(in description: String) -> Bool {
        description.lowercased().split { !$0.isLetter }.contains { word in
            alsoAsking.contains(String(word)) || asking.contains { word.hasPrefix($0) }
        }
    }

    static func hides(_ labels: [String], asked: Bool) -> Bool {
        for (i, label) in labels.enumerated() {
            let words = label.lowercased().split { !$0.isLetter }.map(String.init)
            if words.contains("slur") || words.contains("slurs") { return true }
            guard !asked, !rude.isDisjoint(with: words) else { continue }
            let before = i > 0 ? Set(labels[i - 1].lowercased().split { !$0.isLetter }.map(String.init)) : []
            if softened.isDisjoint(with: words), softened.isDisjoint(with: before) { return true }
        }
        return false
    }

    static func hides(_ page: [[String]], lead: Int, asked: Bool) -> Bool {
        let rude = page.indices.filter { hides(page[$0], asked: asked) }
        return rude.contains(0) || rude.contains(lead) || rude.count >= 3
    }
}

nonisolated struct DescribedWord: Hashable, Sendable {
    var text: String
    var lead: Sense
    var others: [Sense] = []
    var senses: [Sense]
}

nonisolated enum MeaningPick {
    private static let unnamed: Set<String> = ["symbol", "letter", "character", "number", "numeral", "proper noun", "prefix",
                                               "suffix", "interfix", "infix", "punctuation mark", "diacritical mark"]
    private static let outOfUse: Set<String> = ["obsolete", "archaic", "dated", "rare", "nonce word", "historical", "uncommon"]
    private static let fields: Set<String> = [
        "algebra", "anatomy", "architecture", "astronomy", "aviation", "ballistics", "baseball", "biology", "botany", "chemistry",
        "chess", "computing", "cricket", "finance", "geology", "geometry", "golf", "grammar", "heraldry", "law", "linguistics",
        "logic", "mathematics", "mechanics", "medicine", "military", "mineralogy", "music", "nautical", "philosophy", "physics",
        "poker", "printing", "programming", "sports", "statistics", "systems theory", "topology", "typography", "zoology",
    ]
    private static let small: Set<String> = [
        "a", "an", "the", "of", "to", "or", "and", "in", "on", "by", "for", "with", "as", "at", "be", "is", "someone", "something",
        "person", "very", "who", "that",
    ]

    static func best(_ senses: [Sense], tags: [SenseTag], meaning: String, description: String,
                     model: NLEmbedding?) -> Int? {
        let hint = meaning.lowercased(), wanted = words(hint), about = SenseRanker.words(description + " " + meaning)
        let aim = model?.vector(for: hint)
        func usable(_ i: Int) -> Bool {
            let sense = senses[i]
            return !sense.definition.isEmpty && !unnamed.contains(sense.partOfSpeech.lowercased())
                && (sense.formOf.map { $0.kind == .other } ?? true) && tags[safe: i]?.isGroup != true
        }
        func score(_ i: Int) -> Double {
            let sense = senses[i], own = words(sense.definition), labels = Set(tags[safe: i]?.labels ?? [])
            let shared = wanted.isEmpty ? 0 : Double(wanted.intersection(own).count) / Double(wanted.count)
            var total = distance(aim, model?.vector(for: sense.definition.lowercased())) - 0.5 * shared + 0.012 * Double(min(i, 10))
            if sense.formOf != nil { total += 0.25 }
            if !labels.isDisjoint(with: outOfUse) { total += 0.12 }
            if !labels.intersection(fields).isSubset(of: about) { total += 0.1 }
            return total
        }
        return senses.indices.filter(usable).map { ($0, score($0)) }.min { $0.1 < $1.1 }?.0
    }

    static func others(than lead: Int, _ senses: [Sense], tags: [SenseTag], asked: Bool) -> [Int] {
        var kept = [lead]
        for i in senses.indices where kept.count < 3 && i != lead {
            let sense = senses[i], labels = tags[safe: i]?.labels ?? [], own = words(sense.definition)
            guard !own.isEmpty, sense.formOf == nil, tags[safe: i]?.isGroup != true,
                  !unnamed.contains(sense.partOfSpeech.lowercased()),
                  outOfUse.union(fields).isDisjoint(with: labels), !RudeWords.hides(labels, asked: asked),
                  !kept.contains(where: { alike(own, words(senses[$0].definition)) }) else { continue }
            kept.append(i)
        }
        return Array(kept.dropFirst())
    }

    private static func alike(_ a: Set<String>, _ b: Set<String>) -> Bool {
        Double(a.intersection(b).count) / Double(max(1, min(a.count, b.count))) >= 0.5
    }

    private static func words(_ text: String) -> Set<String> { SenseRanker.words(text).subtracting(small) }

    private static func distance(_ a: [Double]?, _ b: [Double]?) -> Double {
        guard let a, let b, a.count == b.count else { return 1 }
        var dot = 0.0, na = 0.0, nb = 0.0
        for (x, y) in zip(a, b) {
            dot += x * y
            na += x * x
            nb += y * y
        }
        return na > 0 && nb > 0 ? (2 * max(0, 1 - dot / (na * nb).squareRoot())).squareRoot() : 1
    }
}

struct DescribeRequest: Equatable {
    var description: String
    var count = DescribeRequest.count
    var seen: [String] = []

    static let count = 20
    static let more = 10
    static let longest = 160

    var asked: Int { count + max(3, count / 5) }
}

struct DescribeDictionary {
    var pages: ([String]) async throws -> [String: BatchPage] = WordBatch.pages
    var render: ([String]) async throws -> [String] = WordBatch.render
}

enum DescribeWords {
    static let none = "No words found"

    static func find(_ request: DescribeRequest, ask explainer: any Explainer,
                     dictionary: DescribeDictionary = DescribeDictionary(),
                     heard: (Int) -> Void = { _ in }) async throws -> [DescribedWord] {
        var text = ""
        for try await partial in explainer.respond(
            instructions: DescribePrompt.instructions(request.asked),
            prompt: DescribePrompt.user(request.description, count: request.asked, seen: request.seen)) {
            text = partial
            heard(DescribePrompt.parse(partial, seen: request.seen).count)
        }
        let candidates = Array(DescribePrompt.parse(text, seen: request.seen).prefix(WordBatch.most))
        guard !candidates.isEmpty else { return [] }
        let found = try await look(candidates, in: dictionary)
        let pieces = found.flatMap { $0.page.lines.flatMap { [$0.wikitext, $0.example ?? ""] } }
        let html = try await dictionary.render(pieces)
        try Task.checkCancellation()
        let chosen = await choose(found, html: html, description: request.description)
        var seen = Set(request.seen.map { $0.lowercased() })
        return Array(chosen.filter { seen.insert($0.text.lowercased()).inserted }.prefix(request.count))
    }

    private static func look(_ candidates: [DescribePrompt.Candidate],
                             in dictionary: DescribeDictionary) async throws -> [Found] {
        let small = try await dictionary.pages(candidates.map { $0.word.lowercased() })
        let own = candidates.map(\.word).filter { small[$0.lowercased()].map(\.lines.isEmpty) ?? true && $0 != $0.lowercased() }
        let exact = own.isEmpty ? [:] : try await dictionary.pages(own)
        return candidates.compactMap { candidate in
            guard let page = exact[candidate.word] ?? small[candidate.word.lowercased()], !page.lines.isEmpty else { return nil }
            return Found(page: page, meaning: candidate.meaning)
        }
    }

    nonisolated struct Found: Sendable {
        var page: BatchPage
        var meaning: String
    }

    nonisolated static func tidy(_ definition: String) -> String {
        definition.replacing(/\s*\[(from|since|by|late|early|mid|c\.|\d)[^\]]*\]\s*$/.ignoresCase(), with: "")
            .replacing(/[;,:]\s*$/, with: ".")
    }

    @concurrent nonisolated static func choose(_ found: [Found], html: [String],
                                               description: String) async -> [DescribedWord] {
        let model = NLEmbedding.sentenceEmbedding(for: .english), asked = RudeWords.asked(in: description)
        var at = 0
        return found.compactMap { item in
            let lines = item.page.lines, mine = html[at..<min(html.count, at + 2 * lines.count)]
            at += 2 * lines.count
            guard mine.count == 2 * lines.count, !Task.isCancelled else { return nil }
            let parts = Array(mine)
            let senses = lines.indices.map { i in
                let text = tidy(Wiktionary.clean(parts[2 * i])), example = Wiktionary.clean(parts[2 * i + 1])
                return Sense(partOfSpeech: lines[i].part, definition: text, examples: example.isEmpty ? [] : [example],
                             formOf: Wiktionary.formOf(html: parts[2 * i], text: text))
            }
            let tags = lines.indices.map { i in
                SenseTag(words: SenseRanker.words(senses[i].definition), labels: lines[i].labels, isGroup: lines[i].isGroup ? true : nil)
            }
            guard let best = MeaningPick.best(senses, tags: tags, meaning: item.meaning, description: description, model: model),
                  !RudeWords.hides(lines.map(\.labels), lead: best, asked: asked) else { return nil }
            let others = MeaningPick.others(than: best, senses, tags: tags, asked: asked)
            return DescribedWord(text: item.page.title, lead: senses[best], others: others.map { senses[$0] },
                                 senses: senses.filter { !$0.definition.isEmpty })
        }
    }
}
