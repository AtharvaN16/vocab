import Foundation
import SwiftData

/// One flattened dictionary sense, as stored on a saved word.
struct Sense: Codable, Hashable {
    var partOfSpeech: String
    var definition: String
    var examples: [String]
    /// Set when the definition only points at another word ("plural of bramble"). nil on
    /// senses saved before this field existed; `SenseRanker` falls back to the wording.
    var formOf: FormOf? = nil
}

/// A definition that points at another word instead of giving a meaning, read from the
/// links Wiktionary's form-of templates render ("plural of bramble" → bramble).
struct FormOf: Codable, Hashable {
    enum Kind: String, Codable {
        /// An inflection or misspelling: the entry belongs to the word it points at.
        case inflection
        /// Another spelling of the same word ("colour", "untrammelled"): it keeps its spelling.
        case variant
        /// Abbreviations, clippings, contractions and the like: words in their own right.
        case other
    }
    var kind: Kind
    /// The words it points at, in the order the definition names them ("ax and axe").
    var targets: [String]
}

@Model
final class Word {
    @Attribute(.unique) var text: String
    var createdAt: Date
    var sensesData: Data
    var collections: [WordCollection] = []
    /// Encoded WordDetails; nil until the detail page first fetches it.
    var detailsData: Data?
    /// Encoded Curated; nil until the user first edits the definitions or usage.
    var curatedData: Data?
    /// An AI-written memory aid, kept once the user asks for one.
    var mnemonic: String?
    /// Words added from this word's page. Links are two-way: read `linked` for both directions.
    @Relationship(deleteRule: .nullify) var linksOut: [Word] = []
    @Relationship(deleteRule: .nullify, inverse: \Word.linksOut) var linksIn: [Word] = []

    /// Every word explicitly linked to this one, whichever page it was added from.
    var linked: [Word] { linksOut + linksIn.filter { w in !linksOut.contains { $0 === w } } }

    // FSRS scheduling state (one schedule per word, shared across collections).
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
        // Re-clean on read so entries saved before a cleaner fix still display correctly.
        return raw.map { Sense(partOfSpeech: $0.partOfSpeech, definition: Wiktionary.clean($0.definition),
                               examples: $0.examples.map(Wiktionary.clean), formOf: $0.formOf) }
    }

    var details: WordDetails? {
        get { detailsData.flatMap { try? JSONDecoder().decode(WordDetails.self, from: $0) } }
        set { detailsData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    /// Encoded WordOrigin; nil until an origin is first written.
    var originData: Data?

    var origin: WordOrigin? {
        get { originData.flatMap { try? JSONDecoder().decode(WordOrigin.self, from: $0) } }
        set { originData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    var curated: Curated? {
        get { curatedData.flatMap { try? JSONDecoder().decode(Curated.self, from: $0) } }
        set { curatedData = newValue.flatMap { try? JSONEncoder().encode($0) } }
    }

    /// The definitions to show, in order, each with its examples: the user's own list once
    /// they've edited the word, otherwise the ranked lead sense and up to two others.
    @MainActor
    func shownSenses(tags: [SenseTag]?) -> [Sense] {
        if let c = curated {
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

    /// The definition a card leads with.
    @MainActor
    var primaryDefinition: String? { shownSenses(tags: details?.senseTags).first?.definition }

    /// The user's list, or a snapshot of what the page shows now (each definition with its
    /// first example), ready to be edited.
    @MainActor
    func curate(tags: [SenseTag]?) -> Curated {
        if let curated { return curated }
        var c = Curated()
        for s in shownSenses(tags: tags) {
            let sense = CuratedSense(partOfSpeech: s.partOfSpeech, definition: s.definition)
            c.senses.append(sense)
            if let ex = s.examples.first { c.examples.append(CuratedExample(text: ex, senseID: sense.id)) }
        }
        return c
    }

    /// Plain-text facts handed to the explainer so it stays grounded: the definitions, then
    /// Wiktionary's usage notes when the word has any (the page doesn't show them; Ask uses them).
    @MainActor
    var facts: String {
        var out = (curated == nil ? senses : shownSenses(tags: nil)).prefix(8).map { s in
            // Definitions the user or the AI wrote have no part of speech.
            let pos = s.partOfSpeech.isEmpty ? "" : "(\(s.partOfSpeech.lowercased())) "
            var line = "- \(pos)\(s.definition)"
            if let ex = s.examples.first { line += " Example: \"\(ex)\"" }
            return line
        }.joined(separator: "\n")
        if let notes = details?.usage?
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
            .trimmingCharacters(in: .whitespaces), !notes.isEmpty {
            // Capped, so a long note can't crowd out the question.
            out += "\nUsage notes: " + (notes.count > 700 ? String(notes.prefix(700)) + "…" : notes)
        }
        return out
    }
}

@Model
final class WordCollection {
    var name: String
    var createdAt: Date
    /// Position in user-ordered lists (the "Save to" grid, Collections).
    var order: Int = 0
    /// The built-in Favorites collection: always present, can't be deleted.
    var isFavorites: Bool = false
    /// A `CollectionColor` raw value; empty until one is assigned (see `ensureDefaults`).
    var colorKey: String = ""
    /// A `WordSort` raw value: the order of this collection's deck and edit sheet.
    var sortKey: String = WordSort.newest.rawValue
    /// The custom order, as word texts (unique). Words added since go on top.
    var wordOrder: [String] = []
    @Relationship(inverse: \Word.collections) var words: [Word] = []

    init(name: String, createdAt: Date = .now, order: Int = 0, isFavorites: Bool = false,
         color: CollectionColor? = nil) {
        self.name = name
        self.createdAt = createdAt
        self.order = order
        self.isFavorites = isFavorites
        self.colorKey = color?.rawValue ?? ""
    }

    var color: CollectionColor {
        get { CollectionColor(rawValue: colorKey) ?? .peach }
        set { colorKey = newValue.rawValue }
    }

    /// User order first; creation date breaks ties for collections made before ordering existed.
    static let userOrder = [SortDescriptor(\WordCollection.order), SortDescriptor(\WordCollection.createdAt)]

    /// Makes sure Favorites exists and is pinned at the top of the list, and that
    /// every other collection has a colour (older ones get one in list order).
    static func ensureDefaults(in context: ModelContext) {
        let all = (try? context.fetch(FetchDescriptor<WordCollection>(sortBy: userOrder))) ?? []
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

    /// The least-used colour among `collections`, earliest in the palette on a tie.
    static func nextColor(among collections: [WordCollection]) -> CollectionColor {
        let used = collections.compactMap { CollectionColor(rawValue: $0.colorKey) }
        return CollectionColor.allCases.min { a, b in
            used.count(where: { $0 == a }) < used.count(where: { $0 == b })
        } ?? .peach
    }

    /// The next slot at the end of the user's order.
    static func nextOrder(in context: ModelContext) -> Int {
        let all = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
        return (all.map(\.order).max() ?? 0) + 1
    }
}

/// What the deck shows when it isn't home: every word, or one collection. Both
/// get a title, a back chevron and Study.
enum DeckScope: Hashable {
    case all
    case collection(WordCollection)

    var title: String {
        switch self {
        case .all: return "All words"
        case .collection(let c): return c.name
        }
    }

    /// This scope's words, in its sort.
    func words(from allWords: [Word]) -> [Word] {
        let mine: [Word]
        switch self {
        case .all:
            mine = allWords
        case .collection(let c):
            let id = c.persistentModelID
            mine = allWords.filter { $0.collections.contains { $0.persistentModelID == id } }
        }
        return sort.apply(to: mine, custom: customOrder)
    }

    var sort: WordSort {
        switch self {
        case .all: return AllWordsOrder.shared.sort
        case .collection(let c): return WordSort(rawValue: c.sortKey) ?? .newest
        }
    }

    var customOrder: [String] {
        switch self {
        case .all: return AllWordsOrder.shared.order
        case .collection(let c): return c.wordOrder
        }
    }

    /// Picks a sort. Custom brings back the last custom order (words added since on top).
    func setSort(_ sort: WordSort) {
        switch self {
        case .all: AllWordsOrder.shared.sort = sort
        case .collection(let c): c.sortKey = sort.rawValue
        }
    }

    /// Saves a dragged order and switches to it.
    func setCustomOrder(_ texts: [String]) {
        switch self {
        case .all:
            AllWordsOrder.shared.order = texts
            AllWordsOrder.shared.sort = .custom
        case .collection(let c):
            c.wordOrder = texts
            c.sortKey = WordSort.custom.rawValue
        }
    }
}

/// How a scope's words are ordered, in its deck and in its edit sheet.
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

    /// Custom: the words in `custom`'s order, with any not in it (added since) on top,
    /// newest first.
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
            let fresh = words.filter { rank[$0.text] == nil }.sorted { $0.createdAt > $1.createdAt }
            let placed = words.compactMap { w in rank[w.text].map { (w, $0) } }
                .sorted { $0.1 < $1.1 }.map(\.0)
            return fresh + placed
        }
    }
}

/// All words isn't a collection, so its sort and custom order live in the app's
/// settings. Observable, so the deck follows a change made in the edit sheet.
@Observable
final class AllWordsOrder {
    static let shared = AllWordsOrder()
    private static let sortKey = "allWordsSort", orderKey = "allWordsOrder"

    var sort: WordSort {
        didSet { UserDefaults.standard.set(sort.rawValue, forKey: Self.sortKey) }
    }
    var order: [String] {
        didSet { UserDefaults.standard.set(order, forKey: Self.orderKey) }
    }

    private init() {
        let d = UserDefaults.standard
        sort = d.string(forKey: Self.sortKey).flatMap(WordSort.init) ?? .newest
        order = d.stringArray(forKey: Self.orderKey) ?? []
    }
}
