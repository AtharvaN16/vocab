import Foundation

/// The two accents the app can speak and spell in. Chosen in the menu.
nonisolated enum SpeechAccent: String, CaseIterable, Sendable {
    case american, british

    var language: String { self == .american ? "en-US" : "en-GB" }
    var title: String { self == .american ? "American" : "British" }

    static var current: SpeechAccent {
        SpeechAccent(rawValue: UserDefaults.standard.string(forKey: "speechAccent") ?? "") ?? .american
    }
}

/// A word's sounds as plain-letter syllables: "loh-KWAY-shuhs".
nonisolated struct Respelling: Equatable, Sendable {
    let syllables: [String]
    let stressed: Int?

    var text: String {
        syllables.enumerated().map { $0.offset == stressed ? $0.element.uppercased() : $0.element }
            .joined(separator: "-")
    }
}

nonisolated enum Pronunciation {
    // MARK: Respelling

    private enum Item {
        case vowel(String)
        case cons(String)
        case primary, secondary, dot
    }

    private static let diphthongs = ["eɪ", "aɪ", "aʊ", "ɔɪ", "oʊ", "əʊ", "ɪə", "ɛə", "ʊə"]
    private static let rColoured = ["əɹ", "ɜɹ", "ɑɹ", "ɔɹ", "ɪɹ", "ɛɹ", "ʊɹ"]
    private static let affricates = ["tʃ", "dʒ"]
    private static let vowelChars = Set("æaɑɒɔəʌɛeɪiʊuɜɝɚoɐ")
    private static let onsets: Set<String> = ["pl", "pr", "bl", "br", "tr", "dr", "kl", "kr", "gl", "gr", "fl", "fr",
                                               "θr", "ʃr", "sp", "st", "sk", "sm", "sn", "sl", "sw", "tw", "kw"]

    private static func norm(_ s: String) -> String {
        s.replacingOccurrences(of: "ɹ", with: "r").replacingOccurrences(of: "ɡ", with: "g")
    }

    private static func tokenise(_ ipa: String, accent: SpeechAccent) -> [Item] {
        // First /…/ or […] span.
        var body = ipa
        for (open, close) in [("/", "/"), ("[", "]")] {
            if let a = ipa.firstIndex(of: Character(open)),
               let b = ipa[ipa.index(after: a)...].firstIndex(of: Character(close)) {
                body = String(ipa[ipa.index(after: a)..<b]); break
            }
        }
        // Drop the "(" ")" around optional sounds (the sound itself stays), combining marks, length marks.
        var scalars = String.UnicodeScalarView()
        for s in body.unicodeScalars where !(0x0300...0x036F).contains(s.value) && s != "(" && s != ")" && s != "ː" {
            scalars.append(s)
        }
        let chars = Array(String(scalars))
        var out: [Item] = []
        var i = 0
        func has(_ list: [String]) -> String? {
            list.first { c in
                let cs = Array(c)
                return i + cs.count <= chars.count && Array(chars[i..<i + cs.count]) == cs
            }
        }
        while i < chars.count {
            let c = chars[i]
            if c == "ˈ" { out.append(.primary); i += 1; continue }
            if c == "ˌ" { out.append(.secondary); i += 1; continue }
            if c == "." { out.append(.dot); i += 1; continue }
            // An r followed straight by a vowel is that syllable's onset ("very" = ve-ree), not r-colouring.
            if accent == .american, let m = has(rColoured),
               !(i + m.count < chars.count && vowelChars.contains(chars[i + m.count])) {
                out.append(.vowel(m)); i += m.count; continue
            }
            if let m = has(diphthongs) { out.append(.vowel(m)); i += m.count; continue }
            if let m = has(affricates) { out.append(.cons(m)); i += m.count; continue }
            if vowelChars.contains(c) { out.append(.vowel(String(c))); i += 1; continue }
            out.append(.cons(String(c))); i += 1
        }
        return out
    }

    private static let vowelMap: [String: String] = [
        "æ": "a", "a": "a", "ɑ": "ah", "ɒ": "o", "ɔ": "aw", "ə": "uh", "ʌ": "uh", "ɐ": "uh",
        "ɛ": "e", "e": "e", "ɪ": "i", "i": "ee", "ʊ": "uu", "u": "oo", "o": "oh",
        "eɪ": "ay", "aɪ": "eye", "aʊ": "ow", "ɔɪ": "oy", "oʊ": "oh", "əʊ": "oh",
        "ɪə": "eer", "ɪɹ": "eer", "ɛə": "air", "ɛɹ": "air", "ʊə": "oor", "ʊɹ": "oor",
        "ɑɹ": "ar", "ɔɹ": "or",
    ]
    private static let consMap: [String: String] = [
        "j": "y", "r": "r", "θ": "th", "ð": "th", "ʃ": "sh", "ʒ": "zh", "tʃ": "ch", "dʒ": "j",
        "ŋ": "ng", "ɾ": "d", "ʔ": "t", "x": "kh", "ɫ": "l", "ç": "h",
        "p": "p", "b": "b", "t": "t", "d": "d", "k": "k", "g": "g", "f": "f", "v": "v",
        "s": "s", "z": "z", "h": "h", "m": "m", "n": "n", "l": "l", "w": "w",
    ]

    private static func spell(vowel: String, stressed: Bool) -> String {
        if ["ɜ", "ɝ", "ɚ", "əɹ", "ɜɹ"].contains(vowel) { return stressed ? "ur" : "er" }
        return vowelMap[vowel] ?? ""
    }

    static func respell(_ ipa: String, accent: SpeechAccent) -> Respelling? {
        let items = tokenise(ipa, accent: accent)
        let vowelIdx = items.indices.filter { if case .vowel = items[$0] { return true } else { return false } }
        guard !vowelIdx.isEmpty else { return nil }

        // onsets[k] / codas[k] are consonant tokens of syllable k.
        var onsetsOf = Array(repeating: [String](), count: vowelIdx.count)
        var codasOf = Array(repeating: [String](), count: vowelIdx.count)
        var stress = Array(repeating: false, count: vowelIdx.count)

        func consonants(_ range: Range<Int>) -> [String] {
            range.compactMap { if case .cons(let c) = items[$0] { return c } else { return nil } }
        }
        // Before the first vowel.
        var lead = 0
        for j in 0..<vowelIdx[0] {
            if case .primary = items[j] { stress[0] = true }
            if case .cons = items[j] { lead += 1 }
        }
        onsetsOf[0] = consonants(0..<vowelIdx[0])
        _ = lead
        // Between vowels.
        for k in 0..<(vowelIdx.count - 1) {
            let range = (vowelIdx[k] + 1)..<vowelIdx[k + 1]
            let cluster = Array(range)
            if let p = cluster.first(where: { if case .cons = items[$0] { return false } else { return true } }) {
                // A hard boundary: split there.
                codasOf[k] = consonants(range.lowerBound..<p)
                onsetsOf[k + 1] = consonants((p + 1)..<range.upperBound)
                if case .primary = items[p] { stress[k + 1] = true }
            } else {
                let cs = consonants(range)
                if cs.count >= 2, onsets.contains(norm(cs[cs.count - 2] + cs[cs.count - 1])) {
                    codasOf[k] = Array(cs.dropLast(2)); onsetsOf[k + 1] = Array(cs.suffix(2))
                } else if cs.count >= 1 {
                    codasOf[k] = Array(cs.dropLast()); onsetsOf[k + 1] = [cs.last!]
                }
            }
        }
        codasOf[vowelIdx.count - 1] = consonants((vowelIdx.last! + 1)..<items.count)

        var syllables: [String] = []
        for k in 0..<vowelIdx.count {
            guard case .vowel(let v) = items[vowelIdx[k]] else { continue }
            let c = { (t: String) in consMap[norm(t)] ?? "" }
            syllables.append(onsetsOf[k].map(c).joined() + spell(vowel: v, stressed: stress[k]) + codasOf[k].map(c).joined())
        }
        let joined = syllables.joined()
        guard !joined.isEmpty else { return nil }
        return Respelling(syllables: syllables, stressed: stress.firstIndex(of: true))
    }

    // MARK: Section IPA

    /// The American and British IPA in a Wiktionary "Pronunciation" section, read from the
    /// raw lines so accent labels are available. A label comes from the IPA template's own
    /// `a=`, else from `{{a|…}}`/`{{accent|…}}` or another template's `a=` on the same line,
    /// else from a labelled line above it at a shallower `*` depth (`* {{a|en|GA}}` then
    /// `** {{IPA|…|a=cot-caught}}`). An unlabelled line fills both as a fallback.
    static func ipas(inSection body: String) -> (us: String?, uk: String?) {
        var us: String?, uk: String?
        var plainUS: String?, plainUK: String?
        var context: [(depth: Int, label: Label)] = []
        for line in body.split(whereSeparator: \.isNewline) {
            let line = String(line)
            let depth = line.prefix { $0 == "*" || $0 == "#" || $0 == ":" }.count
            while let last = context.last, last.depth >= depth { context.removeLast() }
            let inherited = context.last?.label
            let ipa = ipaSpans(in: line).first
            var label = classify(labelTokens(in: line, ipa: ipa))
            if label == .variant || label == .none { label = inherited ?? label }
            if label != .none, depth > 0 { context.append((depth, label)) }
            guard let ipa else { continue }
            switch label {
            case .us: us = us ?? ipa
            case .uk: uk = uk ?? ipa
            case .both: us = us ?? ipa; uk = uk ?? ipa
            case .none, .variant: plainUS = plainUS ?? ipa; plainUK = plainUK ?? ipa
            case .other: break
            }
        }
        return (us ?? plainUS, uk ?? plainUK)
    }

    private enum Label { case us, uk, both, none, variant, other }

    private static let usLabels: Set<String> = ["us", "ga", "genam", "general american", "american", "usa"]
    private static let ukLabels: Set<String> = ["uk", "rp", "ssb", "british", "received pronunciation", "gb",
                                                "standard southern british"]

    /// Whole-token classification: "GA,CA" is American, "Australia" is not.
    private static func classify(_ tokens: [String]) -> Label {
        let ts = tokens.map { $0.trimmingCharacters(in: .whitespaces).lowercased() }.filter { !$0.isEmpty && $0 != "en" }
        guard !ts.isEmpty else { return .none }
        let isUS = ts.contains(where: usLabels.contains), isUK = ts.contains(where: ukLabels.contains)
        if isUS && isUK { return .both }
        if isUS { return .us }
        if isUK { return .uk }
        // Feature labels ("cot-caught", "non-near-square", "Mary-marry-merry") name a variant
        // within the accent above, not a place.
        if ts.allSatisfy({ $0.contains("-") || $0.contains("merger") || $0.contains("rhotic") }) { return .variant }
        return .other
    }

    /// The accent tokens a line carries, best source first.
    private static func labelTokens(in line: String, ipa: String?) -> [String] {
        // Inline modifier on the IPA itself: /ˈwɔː.tə/<a:RP>
        if let ipa, let r = ipa.range(of: "<a:") {
            let tail = ipa[r.upperBound...]
            return tail[..<(tail.firstIndex(of: ">") ?? tail.endIndex)].split(separator: ",").map(String.init)
        }
        // The IPA template's own a=.
        if let ipaArgs = templateArgs(in: line, names: ["IPA"]).first,
           let a = ipaArgs.first(where: { $0.hasPrefix("a=") }) {
            return a.dropFirst(2).split(separator: ",").map(String.init)
        }
        // {{a|en|GA}} / {{accent|en|UK|RP}} on the line.
        let accentArgs: [String] = templateArgs(in: line, names: ["a", "accent"]).joined()
            .filter { !$0.contains("=") }
            .flatMap { arg -> [String] in arg.split(separator: ",").map(String.init) }
        if !accentArgs.isEmpty { return accentArgs }
        // Another template's a= on the same line: {{enPR|târ|a=GA}}, {{IPA|en|/tɛɹ/}}
        for args in templateArgs(in: line, names: nil) {
            if let a = args.first(where: { $0.hasPrefix("a=") }) {
                return a.dropFirst(2).split(separator: ",").map(String.init)
            }
        }
        return []
    }

    /// Arguments (after the name) of each {{name|…}} template in the line; nil names means any.
    private static func templateArgs(in line: String, names: Set<String>?) -> [[String]] {
        var out: [[String]] = []
        var rest = line[...]
        while let r = rest.range(of: "{{") {
            let tail = rest[r.upperBound...]
            let end = tail.range(of: "}}")?.lowerBound ?? tail.endIndex
            let parts = tail[..<end].split(separator: "|", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespaces) }
            if let name = parts.first, names?.contains(name) ?? true { out.append(Array(parts.dropFirst())) }
            rest = tail[end...]
        }
        return out
    }

    /// The first "/…/" or "[…]" argument of each {{IPA|…}} template in the line.
    private static func ipaSpans(in line: String) -> [String] {
        var out: [String] = []
        var rest = line[...]
        while let r = rest.range(of: "{{IPA|") {
            let tail = rest[r.upperBound...]
            let end = tail.range(of: "}}")?.lowerBound ?? tail.endIndex
            let args = tail[..<end].split(separator: "|", omittingEmptySubsequences: false)
            if let a = args.map({ $0.trimmingCharacters(in: .whitespaces) })
                .first(where: { $0.hasPrefix("/") || $0.hasPrefix("[") }) { out.append(a) }
            rest = tail[end...]
        }
        return out
    }
}
