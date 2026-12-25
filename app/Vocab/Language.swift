import Foundation

nonisolated enum Language: String, Codable, CaseIterable, Identifiable, Sendable {
    case english = "en"
    case french = "fr"
    case german = "de"
    case korean = "ko"
    case spanish = "es"

    static let foreign: [Language] = [.french, .german, .korean, .spanish]

    var id: String { rawValue }

    var name: String {
        switch self {
        case .english: "English"
        case .french: "French"
        case .german: "German"
        case .korean: "Korean"
        case .spanish: "Spanish"
        }
    }

    var region: String {
        switch self {
        case .english: "en-US"
        case .french: "fr-FR"
        case .german: "de-DE"
        case .korean: "ko-KR"
        case .spanish: "es-ES"
        }
    }

    var isForeign: Bool { self != .english }

    var deckName: String { isForeign ? name : "All words" }

    var usesLatin: Bool { self != .korean }

    var capitalsMatter: Bool { self == .german }

    func plain(_ word: String) -> String { capitalsMatter ? word : word.lowercased() }

    func naming(_ word: String) -> String { isForeign ? "\(word) (\(name))" : word }
}

nonisolated enum WordKey {
    static func token(_ text: String, _ language: Language) -> String {
        language.isForeign ? "\(language.rawValue):\(text)" : text
    }

    static func key(_ text: String, _ language: Language) -> String { language.plain(token(text, language)) }

    static func key(ofToken token: String) -> String { language(ofToken: token).plain(token) }

    static func title(ofToken token: String) -> String {
        for l in Language.foreign where token.hasPrefix(l.rawValue + ":") { return String(token.dropFirst(3)) }
        return token
    }

    static func language(ofToken token: String) -> Language {
        Language.foreign.first { token.hasPrefix($0.rawValue + ":") } ?? .english
    }

    static func language(in senses: Data) -> Language {
        guard let mark = senses.range(of: marker) else { return .english }
        let code = senses[mark.upperBound...].prefix(2)
        return String(data: code, encoding: .utf8).flatMap(Language.init) ?? .english
    }

    private static let marker = Data(#""language":""#.utf8)
}

nonisolated enum Article {
    static func of(_ noun: String, gender: String, in language: Language) -> String? {
        if language == .german { return german(noun, gender) }
        let g = gender.lowercased()
        let plural = g.hasSuffix("-p") || g == "p"
        let male = g.hasPrefix("m"), female = g.hasPrefix("f")
        guard male != female, g != "mf", g != "mfbysense" else { return nil }
        let word = noun.lowercased()
        switch language {
        case .spanish:
            if plural { return male ? "los" : "las" }
            return male || stressedA(word) ? "el" : "la"
        case .french:
            if plural { return "les" }
            return elides(word) ? "l’" : male ? "le" : "la"
        case .english, .german, .korean:
            return nil
        }
    }

    static let fromAdjective: Set<String> = [
        "Abgeordneter", "Angeklagter", "Angestellter", "Arbeitsloser", "Auszubildender", "Beamter", "Behinderter", "Bekannter",
        "Betrunkener", "Blinder", "Deutscher", "Erwachsener", "Freiwilliger", "Fremder", "Gefangener", "Geliebter", "Heiliger",
        "Jugendlicher", "Kranker", "Obdachloser", "Reisender", "Selbständiger", "Studierender", "Süchtiger", "Toter",
        "Überlebender", "Unbekannter", "Verdächtiger", "Verletzter", "Verlobter", "Verwandter", "Vorgesetzter", "Vorsitzender",
        "Wahnsinniger", "Weiser",
    ]

    private static func german(_ noun: String, _ gender: String) -> String? {
        guard !fromAdjective.contains(noun) else { return nil }
        let first = gender.prefix { $0.isLetter || $0 == "-" }
        if first == "p" || first.hasSuffix("-p") { return "die" }
        return ["m": "der", "f": "die", "n": "das"][String(first)]
    }

    static func join(_ article: String?, _ word: String) -> String {
        guard let article, !article.isEmpty else { return word }
        return article.hasSuffix("’") ? article + word : article + " " + word
    }

    static func strip(_ text: String, in language: Language) -> String {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines).replacingOccurrences(of: "'", with: "’")
        let articles: [String] = switch language {
        case .spanish: ["el ", "la ", "los ", "las ", "un ", "una "]
        case .french: ["le ", "la ", "les ", "l’", "un ", "une "]
        case .english: ["the ", "a ", "an ", "to "]
        case .german: ["der ", "die ", "das ", "den ", "dem ", "des ", "ein ", "eine ", "einen ", "einem ", "einer ", "eines ", "sich "]
        case .korean: []
        }
        for a in articles where t.count > a.count && t.lowercased().hasPrefix(a) {
            return String(t.dropFirst(a.count)).trimmingCharacters(in: .whitespaces)
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func stressedA(_ word: String) -> Bool {
        guard !word.contains(" ") else { return false }
        return word.range(of: #"^h?(á|a[iu]?[bcdfghjklmnñpqrstvwxyz]+[iu]?[aeo]$)"#, options: .regularExpression) != nil
    }

    private static func elides(_ word: String) -> Bool {
        guard let first = word.folding(options: .diacriticInsensitive, locale: nil).first else { return false }
        if first == "h" { return mute.contains { word.hasPrefix($0) } || !aspirated.contains { word.hasPrefix($0) } }
        return "aeiouœæ".contains(first) || (first == "y" && ["yeuse", "ypérite"].contains(word))
    }

    private static let mute = ["héroïn", "héroïs", "héroïq", "hallucin", "halogèn", "haltér", "haltèr"]
    private static let aspirated = [
        "hach", "haie", "haillon", "hain", "hall", "halo", "halte", "hamac", "hameau", "hamster", "hanche",
        "handicap", "hangar", "hanneton", "hantise", "harcèlement", "hareng", "haricot", "harnais", "harpe",
        "hasard", "hâte", "hausse", "haut", "héro", "héris", "hernie", "héron", "hêtre", "heurt", "hibou",
        "hiérarchie", "hobby", "hockey", "homard", "honte", "hoquet", "hotte", "houe", "houle", "housse",
        "houx", "hublot", "huée", "huit", "hurlement", "hutte", "hochet", "hold", "hors", "hargne", "hippie",
    ]
}
