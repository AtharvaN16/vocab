import Foundation
import SwiftData

nonisolated struct VocabBackup: Codable, Equatable {
    var format: String
    var version: Int
    var exportedAt: Date
    var allWords: AllWordsBackup
    var languages: [String: AllWordsBackup]? = nil
    var collections: [CollectionBackup]
    var words: [WordBackup]
}

nonisolated struct AllWordsBackup: Codable, Equatable {
    var sort: String
    var order: [String]
}

nonisolated struct CollectionBackup: Codable, Equatable {
    var name: String
    var isFavorites: Bool
    var createdAt: Date
    var order: Int
    var colorKey: String
    var sortKey: String
    var wordOrder: [String]
    var words: [String]
    var uid: String? = nil
}

nonisolated struct WordBackup: Codable, Equatable {
    var text: String
    var createdAt: Date
    var senses: [Sense]
    var details: WordDetails?
    var curated: Curated?
    var origin: WordOrigin?
    var quiz: [QuizQuestion]?
    var mnemonic: String?
    var links: [String]
    var study: StudyBackup

    var key: String { WordKey.key(text, senses.first?.language ?? .english) }
}

nonisolated struct StudyBackup: Codable, Equatable {
    var stability: Double
    var difficulty: Double
    var due: Date
    var lastReview: Date?
    var reps: Int
    var lapses: Int
}

nonisolated enum BackupError: LocalizedError, Equatable {
    case notABackup
    case newerVersion(Int)
    case damaged

    var errorDescription: String? {
        switch self {
        case .notABackup: "This file isn't a Rune backup."
        case .newerVersion: "This backup is from a newer version of Rune. Update the app first."
        case .damaged: "This backup is damaged, so it can't be restored."
        }
    }
}

enum BackupCodec {
    static let format = "vocab-backup"
    static let version = 1

    static func snapshot(_ context: ModelContext, allWords: AllWordsBackup,
                         languages: [String: AllWordsBackup]? = nil, now: Date = .now) throws -> VocabBackup {
        let words = try context.fetch(FetchDescriptor<Word>(sortBy: [SortDescriptor(\.createdAt)]))
        let collections = try context.fetch(FetchDescriptor<WordCollection>(sortBy: WordCollection.userOrder))
        return VocabBackup(
            format: format, version: version, exportedAt: now, allWords: allWords, languages: languages,
            collections: collections.map { c in
                CollectionBackup(name: c.name, isFavorites: c.isFavorites, createdAt: c.createdAt, order: c.order,
                                 colorKey: c.colorKey, sortKey: c.sortKey, wordOrder: c.wordOrder,
                                 words: c.words.sorted { $0.createdAt < $1.createdAt }.map(\.token),
                                 uid: c.uid.isEmpty ? nil : c.uid)
            },
            words: words.map(backup))
    }

    static func backup(_ w: Word) -> WordBackup {
        let quiz = w.quiz
        return WordBackup(
            text: w.text, createdAt: w.createdAt,
            senses: (try? JSONDecoder().decode([Sense].self, from: w.sensesData)) ?? [],
            details: w.details, curated: w.curated, origin: w.origin,
            quiz: quiz.isEmpty ? nil : quiz, mnemonic: w.mnemonic,
            links: w.linksOut.map(\.token),
            study: StudyBackup(stability: w.stability, difficulty: w.difficulty, due: w.due,
                               lastReview: w.lastReview, reps: w.reps, lapses: w.lapses))
    }

    static func encode(_ b: VocabBackup) throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var c = encoder.singleValueContainer()
            try c.encode(stamp(date))
        }
        return try encoder.encode(b)
    }

    static func decode(_ data: Data) throws -> VocabBackup {
        guard let header = try? JSONDecoder().decode(Header.self, from: data),
              header.format == format, let v = header.version else { throw BackupError.notABackup }
        guard v <= version else { throw BackupError.newerVersion(v) }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let c = try decoder.singleValueContainer()
            let s = try c.decode(String.self)
            if let d = try? fractional.parse(s) { return d }
            if let d = try? Date.ISO8601FormatStyle().parse(s) { return d }
            throw DecodingError.dataCorruptedError(in: c, debugDescription: "Not an ISO 8601 date: \(s)")
        }
        guard let b = try? decoder.decode(VocabBackup.self, from: data) else { throw BackupError.damaged }
        return b
    }

    static func fileName(for date: Date) -> String {
        let d = Calendar.current.dateComponents([.year, .month, .day], from: date)
        return String(format: "Rune-%04d-%02d-%02d.json", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }

    private nonisolated static func stamp(_ date: Date) -> String {
        let ms = (date.timeIntervalSince1970 * 1000).rounded()
        let whole = (ms / 1000).rounded(.down)
        let seconds = Date(timeIntervalSince1970: whole).formatted(Date.ISO8601FormatStyle())
        return String(seconds.dropLast()) + String(format: ".%03dZ", Int(ms - whole * 1000))
    }

    private nonisolated static let fractional = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    private nonisolated struct Header: Decodable {
        var format: String?
        var version: Int?
    }
}

nonisolated struct ImportResult: Equatable {
    var added: Int
    var updated: Int
    var allWords: AllWordsBackup?
    var languages: [String: AllWordsBackup]? = nil
}

enum BackupImporter {
    static func apply(_ backup: VocabBackup, to context: ModelContext) throws -> ImportResult {
        var index: [String: Word] = [:]
        for w in try context.fetch(FetchDescriptor<Word>()) {
            let key = w.key
            if let kept = index[key], WordMerge.older(kept, w) { continue }
            index[key] = w
        }
        let wasEmpty = index.isEmpty
        var added = Set<String>(), changed = Set<String>()
        for b in backup.words {
            let key = b.key
            if let existing = index[key] {
                if WordMerge.take(b, into: existing) { changed.insert(key) }
            } else {
                index[key] = insert(b, into: context)
                added.insert(key)
            }
        }
        for b in backup.words {
            guard let w = index[b.key] else { continue }
            for target in b.links {
                if let other = index[WordKey.key(ofToken: target)], WordMerge.link(w, other) { changed.insert(w.key) }
            }
        }
        var collections = try context.fetch(FetchDescriptor<WordCollection>())
        for cb in backup.collections {
            let c: WordCollection
            if let found = collections.first(where: { cb.uid != nil && $0.uid == cb.uid })
                ?? collections.first(where: { cb.isFavorites ? $0.isFavorites : (!$0.isFavorites && $0.name == cb.name) }) {
                c = found
            } else {
                c = create(cb, in: context)
                collections.append(c)
            }
            for text in cb.words {
                let key = WordKey.key(ofToken: text)
                guard let w = index[key], !w.collections.contains(where: { $0 === c }) else { continue }
                w.collections.append(c)
                changed.insert(key)
            }
        }
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
        return ImportResult(added: added.count, updated: changed.subtracting(added).count,
                            allWords: wasEmpty ? backup.allWords : nil,
                            languages: wasEmpty ? backup.languages : nil)
    }

    private static func insert(_ b: WordBackup, into context: ModelContext) -> Word {
        let w = Word(text: b.text, senses: b.senses, createdAt: b.createdAt)
        context.insert(w)
        w.details = b.details
        w.curated = b.curated
        w.origin = b.origin
        if let quiz = b.quiz { w.quiz = quiz }
        w.mnemonic = b.mnemonic
        w.stability = b.study.stability
        w.difficulty = b.study.difficulty
        w.due = b.study.due
        w.lastReview = b.study.lastReview
        w.reps = b.study.reps
        w.lapses = b.study.lapses
        return w
    }

    private static func create(_ cb: CollectionBackup, in context: ModelContext) -> WordCollection {
        let c = WordCollection(name: cb.name, createdAt: cb.createdAt, order: cb.order, isFavorites: cb.isFavorites)
        c.colorKey = cb.colorKey
        c.sortKey = cb.sortKey
        c.wordOrder = cb.wordOrder
        if let uid = cb.uid, !uid.isEmpty { c.uid = uid }
        context.insert(c)
        return c
    }
}
