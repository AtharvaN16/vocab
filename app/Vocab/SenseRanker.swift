import Foundation
import NaturalLanguage

enum SenseRanker {
    struct Result: Equatable {
        var shown: [Sense]
        var hidden: [Sense]
    }

    static let outOfUse: Set<String> = [
        "obsolete", "archaic", "dated", "rare", "nonstandard", "historical",
        "uncommon", "nonce word", "proscribed", "now rare", "rare or obsolete",
    ]

    static let duplicateDistance = 0.5
    static let duplicateOverlap = 0.6

    private struct Key: Hashable {
        var senses: [Sense]
        var tags: [SenseTag]?
        var limit: Int
    }

    private static var cache: [Key: Result] = [:]

    static func rank(_ senses: [Sense], tags: [SenseTag]?, limit: Int = 3) -> Result {
        let key = Key(senses: senses, tags: tags, limit: limit)
        if let hit = cache[key] { return hit }
        let result = computeRank(senses, tags: tags, limit: limit)
        if cache.count > 500 { cache.removeAll() }
        cache[key] = result
        return result
    }

    private static func computeRank(_ senses: [Sense], tags: [SenseTag]?, limit: Int) -> Result {
        guard !senses.isEmpty else { return Result(shown: [], hidden: []) }
        let current = senses.filter { !isOutOfUse($0, tags: tags) && !isNoise($0) }
        let pool = current.isEmpty ? senses : current

        var distinct = Distinct(pool)
        let main = distinct.pos[0]
        var firstOfOthers: [Sense] = []
        var seenPOS: Set<String> = [main]
        for i in pool.indices where !seenPOS.contains(distinct.pos[i]) {
            guard distinct.contains(i) else { continue }
            seenPOS.insert(distinct.pos[i])
            firstOfOthers.append(pool[i])
        }
        var chosen: [Sense] = []
        let mainLimit = firstOfOthers.isEmpty ? limit : limit - 1
        for i in pool.indices where distinct.pos[i] == main {
            guard chosen.count < mainLimit else { break }
            if distinct.contains(i) { chosen.append(pool[i]) }
        }
        chosen += firstOfOthers.prefix(limit - chosen.count)
        for i in pool.indices {
            guard chosen.count < limit else { break }
            if distinct.contains(i), !chosen.contains(pool[i]) { chosen.append(pool[i]) }
        }

        var shown: [Sense] = [], hidden: [Sense] = []
        for s in senses {
            if chosen.contains(s), !shown.contains(s) { shown.append(s) }
            else if !shown.contains(s), !hidden.contains(s) { hidden.append(s) }
        }
        return Result(shown: shown, hidden: hidden)
    }

    static func different(_ senses: [Sense], tags: [SenseTag]?, headword: String, limit: Int = 3) -> [Sense] {
        var kept: [Sense] = []
        for sense in rank(senses, tags: tags, limit: limit + 1).shown where kept.count < limit {
            if kept.isEmpty || !repeats(sense, kept, headword: headword.lowercased()) { kept.append(sense) }
        }
        return kept
    }

    private static func repeats(_ sense: Sense, _ kept: [Sense], headword: String) -> Bool {
        if refersBack(sense.definition) || usesHeadword(sense, kept, headword) { return true }
        let own = stems(sense.definition)
        return kept.contains { other in
            let theirs = stems(other.definition)
            let common = own.intersection(theirs).count
            let small = min(own.count, theirs.count)
            let share = small == 0 ? 0 : Double(common) / Double(small)
            if common >= 3, share >= 0.3 { return true }
            guard let distance = embedding?.distance(between: other.definition, and: sense.definition) else { return share >= 0.6 }
            return distance < 0.72 || distance - 0.6 * share < 0.6
        }
    }

    private static func refersBack(_ definition: String) -> Bool {
        let text = definition.replacing(try! Regex(#"\(Can we [^)]*\)"#), with: "")
        let list = text.lowercased().split { !$0.isLetter }
        return list.indices.contains { i in
            if list[i] == "this" || list[i] == "these" { return true }
            return list[i] == "such" && i + 1 < list.count && list[i + 1] != "as" && list[i + 1] != "that"
        }
    }

    private static func usesHeadword(_ sense: Sense, _ kept: [Sense], _ headword: String) -> Bool {
        guard headword.count > 2, headword.allSatisfy(\.isLetter) else { return false }
        let own = words(sense.definition)
        let bases = [headword, String(headword.dropLast()), headword + headword.suffix(1)]
        if !own.isDisjoint(with: bases.flatMap { [$0 + "ing", $0 + "ed"] }) { return true }
        let newPOS = !kept.contains { $0.partOfSpeech.lowercased() == sense.partOfSpeech.lowercased() }
        return newPOS && !own.isDisjoint(with: [headword, headword + "s", headword + "es"])
    }

    private static let fillers = stopWords.union([
        "are", "was", "this", "such", "any", "used", "using", "use", "being", "having", "have", "make", "made",
        "especially", "usually", "often", "who", "person", "thing", "very", "more", "so", "into", "other", "etc",
        "their", "his", "her", "they", "than", "but",
    ])
    private static let endings = [
        "ingly", "edly", "ness", "ment", "ing", "ied", "ies", "ous", "ful", "ity", "ion", "ive",
        "ed", "es", "ly", "en", "er", "al", "s", "y", "e", "t",
    ]

    private static func stems(_ text: String) -> Set<String> {
        Set(words(text).subtracting(fillers).filter { $0.count > 1 }.map(stem))
    }

    private static func stem(_ word: String) -> String {
        var word = word
        while let end = endings.first(where: { word.hasSuffix($0) && word.count - $0.count >= 4 }) {
            word.removeLast(end.count)
        }
        return word
    }

    static func primary(_ senses: [Sense], tags: [SenseTag]?) -> Sense? {
        rank(senses, tags: tags).shown.first ?? senses.first
    }

    static func isOutOfUse(_ sense: Sense, tags: [SenseTag]?) -> Bool {
        guard let tag = bestTag(for: sense, in: tags) else { return false }
        return tag.isGroup == true || tag.labels.contains { outOfUse.contains($0) }
    }

    static let noisePOS: Set<String> = ["symbol", "letter", "character", "number", "numeral"]
    private static let formOfWording = try! Regex(
        #"(?i)^(present participle|past participle|simple past|plural|third-person|comparative|superlative|alternative (form|spelling)|obsolete (form|spelling)|archaic (form|spelling)|misspelling|abbreviation|initialism)\b.*\bof\b"#)

    private static let inflectionWording = try! Regex(
        #"(?i)^(inflection of\b|(first|second|third)(/(first|second|third))*-person\b.*\b(singular|plural)\b)"#)

    static let narrow: Set<String> = [
        "slang", "fandom", "internet", "dialectal", "dialect", "regional", "eye dialect",
        "bermuda", "mle", "aave", "scouse", "geordie", "cockney", "appalachia", "northern england",
        "scotland", "scottish", "wales", "welsh", "jamaica", "caribbean", "nigeria", "singapore",
        "philippines", "india", "indian", "south africa", "hong kong",
    ]

    static func isOwnMeaning(_ sense: Sense, tags: [SenseTag]?) -> Bool {
        guard sense.formOf == nil, !noisePOS.contains(sense.partOfSpeech.lowercased()),
              !isOutOfUse(sense, tags: tags), !sense.definition.contains(inflectionWording) else { return false }
        guard let labels = bestTag(for: sense, in: tags)?.labels else { return true }
        return !labels.contains { l in
            narrow.contains(l) || l.contains("in combination") || l.contains("in the form")
        }
    }

    private static func isNoise(_ sense: Sense) -> Bool {
        if noisePOS.contains(sense.partOfSpeech.lowercased()) { return true }
        if let f = sense.formOf, f.kind != .other { return true }
        return sense.definition.contains(formOfWording) || sense.definition.contains(inflectionWording)
    }

    static func bestTag(for sense: Sense, in tags: [SenseTag]?) -> SenseTag? {
        guard let tags, !tags.isEmpty else { return nil }
        let w = words(sense.definition)
        let best = tags.max { overlap(w, $0.words) < overlap(w, $1.words) }
        return best.flatMap { overlap(w, $0.words) >= 0.5 ? $0 : nil }
    }

    private static func wordingDuplicate(_ a: Sense, _ b: Sense) -> Bool? {
        if a.definition == b.definition { return true }
        guard a.partOfSpeech.lowercased() == b.partOfSpeech.lowercased() else { return false }
        let wa = contentWords(a.definition), wb = contentWords(b.definition)
        if overlap(wa, wb) >= duplicateOverlap { return true }
        let small = wa.count <= wb.count ? wa : wb, big = wa.count <= wb.count ? wb : wa
        if !small.isEmpty, Double(small.intersection(big).count) / Double(small.count) >= 0.8 { return true }
        return nil
    }

    private struct Distinct {
        let pool: [Sense]
        let pos: [String]
        private var known: [Bool?]
        private var vectors: [Int: [Double]?] = [:]

        init(_ pool: [Sense]) {
            self.pool = pool
            pos = pool.map { $0.partOfSpeech.lowercased() }
            known = Array(repeating: nil, count: pool.count)
        }

        mutating func contains(_ i: Int) -> Bool {
            if let k = known[i] { return k }
            var result = true
            for j in 0..<i where pos[j] == pos[i] || pool[j].definition == pool[i].definition {
                if contains(j), duplicate(j, i) {
                    result = false
                    break
                }
            }
            known[i] = result
            return result
        }

        private mutating func duplicate(_ a: Int, _ b: Int) -> Bool {
            if let decided = SenseRanker.wordingDuplicate(pool[a], pool[b]) { return decided }
            guard let distance = distance(a, b) else { return false }
            return distance < SenseRanker.duplicateDistance
        }

        private mutating func distance(_ a: Int, _ b: Int) -> Double? {
            guard let embedding = SenseRanker.embedding else { return nil }
            if let va = vector(a), let vb = vector(b), va.count == vb.count {
                var dot = 0.0, na = 0.0, nb = 0.0
                for (x, y) in zip(va, vb) {
                    dot += x * y
                    na += x * x
                    nb += y * y
                }
                if na > 0, nb > 0 {
                    return (2 * max(0, 1 - dot / (na * nb).squareRoot())).squareRoot()
                }
            }
            return embedding.distance(between: pool[a].definition, and: pool[b].definition)
        }

        private mutating func vector(_ i: Int) -> [Double]? {
            if let cached = vectors[i] { return cached }
            let v = SenseRanker.embedding?.vector(for: pool[i].definition)
            vectors[i] = .some(v)
            return v
        }
    }

    private static let embedding = NLEmbedding.sentenceEmbedding(for: .english)

    nonisolated static func words(_ text: String) -> Set<String> {
        Set(text.lowercased().split { !$0.isLetter }.map(String.init))
    }

    private static let stopWords: Set<String> = [
        "a", "an", "the", "of", "to", "or", "and", "in", "on", "by", "for", "with", "as", "at",
        "be", "is", "something", "someone", "one", "that", "which", "its", "it", "from", "not",
    ]

    private static func contentWords(_ text: String) -> Set<String> { words(text).subtracting(stopWords) }

    private static func overlap(_ a: Set<String>, _ b: Set<String>) -> Double {
        let union = a.union(b).count
        return union == 0 ? 0 : Double(a.intersection(b).count) / Double(union)
    }
}
