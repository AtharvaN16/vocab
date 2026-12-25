import Foundation
import SwiftData

nonisolated struct ExampleLines: Codable, Hashable, Sendable {
    var latin: String? = nil
    var english: String? = nil

    var isEmpty: Bool { latin == nil && english == nil }
}

nonisolated struct Sense: Codable, Hashable {
    var partOfSpeech: String
    var definition: String
    var examples: [String]
    var formOf: FormOf? = nil
    var language: Language? = nil
    var article: String? = nil
    var lines: [String: ExampleLines]? = nil

    func marked(_ language: Language, article: String?) -> Sense {
        var s = self
        s.language = language.isForeign ? language : nil
        s.article = article
        return s
    }
}

nonisolated struct FormOf: Codable, Hashable {
    enum Kind: String, Codable {
        case inflection
        case variant
        case other
    }
    var kind: Kind
    var targets: [String]
}

@Model
final class Word {
    var text: String = ""
    var createdAt: Date = Date.now
    var sensesData: Data = Data()
    @Relationship(originalName: "collections") var storedCollections: [WordCollection]?
    var detailsData: Data?
    var curatedData: Data?
    var mnemonic: String?
    @Relationship(deleteRule: .nullify, originalName: "linksOut") var storedLinksOut: [Word]?
    @Relationship(deleteRule: .nullify, originalName: "linksIn", inverse: \Word.storedLinksOut) var storedLinksIn: [Word]?

    var collections: [WordCollection] {
        get { storedCollections ?? [] }
        set { storedCollections = newValue }
    }

    var linksOut: [Word] {
        get { storedLinksOut ?? [] }
        set { storedLinksOut = newValue }
    }

    var linksIn: [Word] {
        get { storedLinksIn ?? [] }
        set { storedLinksIn = newValue }
    }

    var linked: [Word] { linksOut + linksIn.filter { w in !linksOut.contains { $0 === w } } }

    var stability: Double = 0
    var difficulty: Double = 0
    var due: Date = Date.distantPast
    var lastReview: Date?
    var reps: Int = 0
    var lapses: Int = 0

    init(text: String, senses: [Sense], createdAt: Date = .now) {
        self.text = text
        self.createdAt = createdAt
        self.sensesData = (try? JSONEncoder().encode(senses)) ?? Data()
    }

    var senses: [Sense] {
        let raw = (try? JSONDecoder().decode([Sense].self, from: sensesData)) ?? []
        return raw.map { Sense(partOfSpeech: $0.partOfSpeech, definition: Wiktionary.clean($0.definition),
                               examples: $0.examples.map(Wiktionary.clean), formOf: $0.formOf,
                               language: $0.language, article: $0.article, lines: $0.lines) }
    }

    @Transient private var knownLanguage: Language?

    var language: Language {
        if let knownLanguage { return knownLanguage }
        let found = WordKey.language(in: sensesData)
        if !sensesData.isEmpty { knownLanguage = found }
        return found
    }

    var title: String {
        guard language.isForeign else { return text }
        let raw = (try? JSONDecoder().decode([Sense].self, from: sensesData)) ?? []
        return Article.join(raw.first?.article, text)
    }

    var token: String { WordKey.token(text, language) }

    var key: String { WordKey.key(text, language) }

    var details: WordDetails? {
        get { detailsData.flatMap { try? JSONDecoder().decode(WordDetails.self, from: $0) } }
        set { detailsData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var originData: Data?
    var quizData: Data?

    var origin: WordOrigin? {
        get { originData.flatMap { try? JSONDecoder().decode(WordOrigin.self, from: $0) } }
        set { originData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var curated: Curated? {
        get { curatedData.flatMap { try? JSONDecoder().decode(Curated.self, from: $0) }?.normalized }
        set { curatedData = newValue.flatMap { try? JSONEncoder().encode($0.normalized) } }
    }

    @MainActor
    func shownSenses(tags: [SenseTag]?) -> [Sense] {
        if let c = language.isForeign ? translations : curated {
            return c.senses.map { s in
                Sense(partOfSpeech: s.partOfSpeech, definition: s.definition,
                      examples: c.examples.filter { $0.senseID == s.id }.map(\.text))
            }
        }
        let all = senses
        guard let primary = SenseRanker.primary(all, tags: tags) else { return [] }
        let others = SenseRanker.rank(all, tags: tags).shown.filter { $0.definition != primary.definition }.prefix(2)
        return [primary] + others
    }

    @MainActor
    var primaryDefinition: String? {
        let shown = shownSenses(tags: details?.senseTags).map(\.definition)
        return language.isForeign && !shown.isEmpty ? shown.joined(separator: ", ") : shown.first
    }

    @MainActor
    func curate(tags: [SenseTag]?) -> Curated {
        if language.isForeign { return translations }
        if let curated { return curated }
        var c = Curated()
        for s in shownSenses(tags: tags) {
            let sense = CuratedSense(partOfSpeech: s.partOfSpeech, definition: s.definition)
            c.senses.append(sense)
            if let ex = s.examples.first { c.examples.append(CuratedExample(text: ex, senseID: sense.id)) }
        }
        return c
    }

    @MainActor
    func curate(leading sense: Sense, tags: [SenseTag]?) -> Curated {
        let base = curate(tags: tags)
        let definition = Wiktionary.clean(sense.definition)
        let lead = CuratedSense(partOfSpeech: sense.partOfSpeech, definition: definition)
        var c = Curated()
        c.senses = [lead] + base.senses.filter { $0.definition != definition }.prefix(2)
        if let ex = sense.examples.first {
            c.examples.append(CuratedExample(text: Wiktionary.clean(ex), senseID: lead.id))
        }
        c.examples += base.examples.filter { e in c.senses.contains { $0.id == e.senseID } }
        return c
    }

    @MainActor
    var facts: String {
        let known = curated == nil || language.isForeign ? senses : shownSenses(tags: nil)
        var out = ((language.isForeign ? shownSenses(tags: nil) : []) + known).prefix(8).map { s in
            let pos = s.partOfSpeech.isEmpty ? "" : "(\(s.partOfSpeech.lowercased())) "
            var line = "- \(pos)\(s.definition)"
            if let ex = s.examples.first { line += " Example: \"\(ex)\"" }
            return line
        }.joined(separator: "\n")
        if let notes = details?.usage?
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces), !notes.isEmpty {
            out += "\nUsage notes: " + (notes.count > 700 ? String(notes.prefix(700)) + "…" : notes)
        }
        return out
    }
}

@Model
final class WordCollection {
    var uid: String = ""
    var name: String = ""
    var createdAt: Date = Date.now
    var order: Int = 0
    var isFavorites: Bool = false
    var colorKey: String = ""
    var sortKey: String = WordSort.newest.rawValue
    var wordOrder: [String] = []
    @Relationship(originalName: "words", inverse: \Word.storedCollections) var storedWords: [Word]?

    var words: [Word] {
        get { storedWords ?? [] }
        set { storedWords = newValue }
    }

    init(name: String, createdAt: Date = .now, order: Int = 0, isFavorites: Bool = false,
         color: CollectionColor? = nil) {
        self.name = name
        self.createdAt = createdAt
        self.order = order
        self.isFavorites = isFavorites
        self.colorKey = color?.rawValue ?? ""
        self.uid = UUID().uuidString
    }

    static func older(_ a: WordCollection, _ b: WordCollection) -> Bool {
        if a.createdAt != b.createdAt { return a.createdAt < b.createdAt }
        if a.uid != b.uid { return a.uid < b.uid }
        return a.persistentModelID < b.persistentModelID
    }

    var color: CollectionColor {
        get { CollectionColor(rawValue: colorKey) ?? .orange }
        set { colorKey = newValue.rawValue }
    }

    static let userOrder = [SortDescriptor(\WordCollection.order), SortDescriptor(\WordCollection.createdAt)]

    static func ensureDefaults(in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<WordCollection>(sortBy: userOrder))) ?? []
        for c in all where c.uid.isEmpty { c.uid = UUID().uuidString }
        let others = all.filter { !$0.isFavorites }
        let top = (others.map(\.order).min() ?? 0) - 1
        if let favorites = all.first(where: \.isFavorites) {
            if favorites.order > top { favorites.order = top }
        } else {
            context.insert(WordCollection(name: "Favorites", createdAt: .distantPast, order: top, isFavorites: true))
        }
        for c in others where CollectionColor(rawValue: c.colorKey) == nil {
            c.colorKey = nextColor(among: others).rawValue
        }
    }

    static func nextColor(among collections: [WordCollection]) -> CollectionColor {
        let used = collections.compactMap { CollectionColor(rawValue: $0.colorKey) }
        return CollectionColor.allCases.min { a, b in
            used.count(where: { $0 == a }) < used.count(where: { $0 == b })
        } ?? .orange
    }

    static func nextOrder(in context: ModelContext) -> Int {
        let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
        return (all.map(\.order).max() ?? 0) + 1
    }
}

enum DeckScope: Hashable {
    case all
    case language(Language)
    case collection(WordCollection)
    case lessons

    var title: String {
        switch self {
        case .all: return Language.english.deckName
        case .language(let l): return l.deckName
        case .collection(let c): return c.name
        case .lessons: return "Gesture guide"
        }
    }

    var isLessons: Bool { self == .lessons }

    func words(from allWords: [Word]) -> [Word] {
        let mine: [Word]
        switch self {
        case .lessons:
            return LessonCards.words
        case .all:
            mine = allWords.filter { !$0.language.isForeign }
        case .language(let l):
            mine = allWords.filter { $0.language == l }
        case .collection(let c):
            let id = c.persistentModelID
            mine = allWords.filter { $0.collections.contains { $0.persistentModelID == id } }
        }
        return sort.apply(to: mine, custom: customOrder)
    }

    var sort: WordSort {
        switch self {
        case .all: return AllWordsOrder.shared.sort
        case .language(let l): return AllWordsOrder.of(l).sort
        case .collection(let c): return WordSort(rawValue: c.sortKey) ?? .newest
        case .lessons: return .custom
        }
    }

    var customOrder: [String] {
        switch self {
        case .all: return AllWordsOrder.shared.order
        case .language(let l): return AllWordsOrder.of(l).order
        case .collection(let c): return c.wordOrder
        case .lessons: return []
        }
    }

    func setSort(_ sort: WordSort) {
        switch self {
        case .all: AllWordsOrder.shared.sort = sort
        case .language(let l): AllWordsOrder.of(l).sort = sort
        case .collection(let c): c.sortKey = sort.rawValue
        case .lessons: break
        }
    }

    func setCustomOrder(_ texts: [String]) {
        switch self {
        case .all:
            AllWordsOrder.shared.order = texts
            AllWordsOrder.shared.sort = .custom
        case .language(let l):
            AllWordsOrder.of(l).order = texts
            AllWordsOrder.of(l).sort = .custom
        case .collection(let c):
            c.wordOrder = texts
            c.sortKey = WordSort.custom.rawValue
        case .lessons: break
        }
    }
}

enum WordSort: String, CaseIterable, Identifiable {
    case custom, newest, oldest, alphabetical

    var id: Self { self }

    var title: String {
        switch self {
        case .custom: return "Custom order"
        case .newest: return "Newest first"
        case .oldest: return "Oldest first"
        case .alphabetical: return "A to Z"
        }
    }

    func apply(to words: [Word], custom: [String]) -> [Word] {
        switch self {
        case .newest:
            return words.sorted { $0.createdAt > $1.createdAt }
        case .oldest:
            return words.sorted { $0.createdAt < $1.createdAt }
        case .alphabetical:
            return words.sorted { $0.text.localizedStandardCompare($1.text) == .orderedAscending }
        case .custom:
            let rank = Dictionary(custom.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
            let fresh = words.filter { rank[$0.token] == nil }.sorted { $0.createdAt > $1.createdAt }
            let placed = words.compactMap { w in rank[w.token].map { (w, $0) } }
                .sorted { $0.1 < $1.1 }.map(\.0)
            return fresh + placed
        }
    }
}

@Observable
final class AllWordsOrder {
    static let shared = AllWordsOrder(.english)
    private static let foreign = Dictionary(uniqueKeysWithValues: Language.foreign.map { ($0, AllWordsOrder($0)) })

    static func of(_ language: Language) -> AllWordsOrder { foreign[language] ?? shared }

    private let sortKey: String, orderKey: String

    var sort: WordSort {
        didSet { UserDefaults.standard.set(sort.rawValue, forKey: sortKey) }
    }
    var order: [String] {
        didSet { UserDefaults.standard.set(order, forKey: orderKey) }
    }

    var backup: AllWordsBackup {
        get { AllWordsBackup(sort: sort.rawValue, order: order) }
        set {
            order = newValue.order
            sort = WordSort(rawValue: newValue.sort) ?? .newest
        }
    }

    private init(_ language: Language) {
        let d = UserDefaults.standard, end = language.isForeign ? "." + language.rawValue : ""
        sortKey = "allWordsSort" + end
        orderKey = "allWordsOrder" + end
        sort = d.string(forKey: sortKey).flatMap(WordSort.init) ?? .newest
        order = d.stringArray(forKey: orderKey) ?? []
    }
}

enum SchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [Word.self, WordCollection.self] }

    @Model
    final class Word {
        var text: String = ""
        var createdAt: Date = Date.now
        var sensesData: Data = Data()
        @Relationship(originalName: "collections") var storedCollections: [WordCollection]?
        var detailsData: Data?
        var curatedData: Data?
        var mnemonic: String?
        @Relationship(deleteRule: .nullify, originalName: "linksOut") var storedLinksOut: [Word]?
        @Relationship(deleteRule: .nullify, originalName: "linksIn", inverse: \Word.storedLinksOut) var storedLinksIn: [Word]?
        var stability: Double = 0
        var difficulty: Double = 0
        var due: Date = Date.distantPast
        var lastReview: Date?
        var reps: Int = 0
        var lapses: Int = 0
        var originData: Data?
        var quizData: Data?

        init(text: String, createdAt: Date) {
            self.text = text
            self.createdAt = createdAt
        }
    }

    @Model
    final class WordCollection {
        var name: String = ""
        var createdAt: Date = Date.now
        var order: Int = 0
        var isFavorites: Bool = false
        var colorKey: String = ""
        var sortKey: String = WordSort.newest.rawValue
        var wordOrder: [String] = []
        @Relationship(originalName: "words", inverse: \Word.storedCollections) var storedWords: [Word]?

        init(name: String, createdAt: Date) {
            self.name = name
            self.createdAt = createdAt
        }
    }
}

enum SchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] { [Word.self, WordCollection.self] }
}

enum VocabMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SchemaV1.self, SchemaV2.self] }
    static var stages: [MigrationStage] { [.lightweight(fromVersion: SchemaV1.self, toVersion: SchemaV2.self)] }
}
