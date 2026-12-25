import Foundation
import SwiftData
import Testing
@testable import Vocab

enum Legacy {
    @Model
    final class Word {
        @Attribute(.unique) var text: String
        var createdAt: Date
        var sensesData: Data
        var collections: [WordCollection] = []
        var detailsData: Data?
        var curatedData: Data?
        var mnemonic: String?
        @Relationship(deleteRule: .nullify) var linksOut: [Word] = []
        @Relationship(deleteRule: .nullify, inverse: \Word.linksOut) var linksIn: [Word] = []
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
            self.sensesData = Data()
        }
    }

    @Model
    final class WordCollection {
        var name: String
        var createdAt: Date
        var order: Int = 0
        var isFavorites: Bool = false
        var colorKey: String = ""
        var sortKey: String = "newest"
        var wordOrder: [String] = []
        @Relationship(inverse: \Word.collections) var words: [Word] = []

        init(name: String, createdAt: Date) {
            self.name = name
            self.createdAt = createdAt
        }
    }
}

@MainActor
@Suite struct SchemaTests {
    @Test(arguments: [SchemaV1.self, SchemaV2.self] as [any VersionedSchema.Type])
    func schemaIsCloudKitLegal(_ version: any VersionedSchema.Type) {
        let schema = Schema(versionedSchema: version)
        #expect(Set(schema.entities.map(\.name)) == ["Word", "WordCollection"])
        for entity in schema.entities {
            #expect(entity.uniquenessConstraints.isEmpty, "\(entity.name) has a unique constraint")
            for r in entity.relationships {
                #expect(r.isOptional, "\(entity.name).\(r.name) isn't optional")
                #expect(r.inverseName != nil, "\(entity.name).\(r.name) has no inverse")
            }
        }
    }

    @Test func wrappersReadAndWrite() throws {
        let context = ModelContext(try VocabStore.inMemory())
        let c = WordCollection(name: "Literary")
        context.insert(c)
        let a = makeWord("a", in: context), b = makeWord("b", in: context)
        a.collections.append(c)
        a.linksOut.append(b)
        try context.save()
        #expect(c.words.map(\.text) == ["a"])
        #expect(b.linksIn.map(\.text) == ["a"])
        #expect(a.linked.map(\.text) == ["b"])
        #expect(b.linked.map(\.text) == ["a"])
    }

    @Test func exactDuplicatesMerge() throws {
        let context = try makeTestContext()
        makeWord("tacit", in: context, createdAt: WordStoreTests.day(0))
        makeWord("tacit", in: context, createdAt: WordStoreTests.day(1))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 2)
        #expect(WordMerge.mergeDuplicateWords(in: context) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 1)
    }

    @Test func noDuplicateOnSecondAdd() throws {
        let context = try makeTestContext()
        let first = Word.findOrInsert("Tacit", senses: [], in: context)
        let second = Word.findOrInsert("tacit", senses: [], in: context)
        #expect(first.inserted)
        #expect(!second.inserted)
        #expect(second.word === first.word)
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 1)
    }

    @Test func upgradesTodaysStore() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "legacy-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "default.store")
        let reviewed = WordStoreTests.day(3)
        do {
            let config = ModelConfiguration(url: url, cloudKitDatabase: .none)
            let old = try ModelContainer(for: Legacy.Word.self, Legacy.WordCollection.self, configurations: config)
            let context = ModelContext(old)
            let favorites = Legacy.WordCollection(name: "Favorites", createdAt: .distantPast)
            favorites.isFavorites = true
            let literary = Legacy.WordCollection(name: "Literary", createdAt: WordStoreTests.day(0))
            literary.wordOrder = ["lambent", "tacit"]
            let a = Legacy.Word(text: "lambent", createdAt: WordStoreTests.day(0))
            let b = Legacy.Word(text: "tacit", createdAt: WordStoreTests.day(1))
            [favorites, literary].forEach(context.insert)
            [a, b].forEach(context.insert)
            a.collections = [favorites, literary]
            b.collections = [literary]
            a.linksOut = [b]
            a.reps = 4
            a.lastReview = reviewed
            a.mnemonic = "lamp"
            try context.save()
        }
        #expect(VocabStore.isUnversioned(at: url))
        let context = ModelContext(try VocabStore.open(at: url))
        #expect(!VocabStore.isUnversioned(at: url))
        let words = try context.fetch(FetchDescriptor<Word>(sortBy: [SortDescriptor(\.createdAt)]))
        #expect(words.map(\.text) == ["lambent", "tacit"])
        let a = try #require(words.first), b = try #require(words.last)
        #expect(a.reps == 4)
        #expect(a.lastReview == reviewed)
        #expect(a.mnemonic == "lamp")
        #expect(b.due == .distantPast)
        #expect(a.linksOut.map(\.text) == ["tacit"])
        #expect(b.linksIn.map(\.text) == ["lambent"])
        #expect(Set(a.collections.map(\.name)) == ["Favorites", "Literary"])
        let collections = try context.fetch(FetchDescriptor<WordCollection>(sortBy: [SortDescriptor(\.createdAt)]))
        #expect(collections.map(\.name) == ["Favorites", "Literary"])
        #expect(collections.first?.isFavorites == true)
        #expect(collections.last?.wordOrder == ["lambent", "tacit"])
        #expect(Set(collections.last?.words.map(\.text) ?? []) == ["lambent", "tacit"])
        makeWord("Lambent", in: context)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 3)
    }

    @Test func upgradesV1StoreAndGivesCollectionsIDs() throws {
        let dir = FileManager.default.temporaryDirectory.appending(path: "v1-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let url = dir.appending(path: "default.store")
        do {
            let schema = Schema(versionedSchema: SchemaV1.self)
            let config = ModelConfiguration(schema: schema, url: url, cloudKitDatabase: .none)
            let old = try ModelContainer(for: schema, configurations: config)
            let context = ModelContext(old)
            let favorites = SchemaV1.WordCollection(name: "Favorites", createdAt: .distantPast)
            favorites.isFavorites = true
            let literary = SchemaV1.WordCollection(name: "Literary", createdAt: WordStoreTests.day(0))
            literary.wordOrder = ["lambent"]
            let a = SchemaV1.Word(text: "lambent", createdAt: WordStoreTests.day(0))
            context.insert(favorites); context.insert(literary); context.insert(a)
            a.storedCollections = [favorites, literary]
            a.reps = 2
            try context.save()
        }
        #expect(!VocabStore.isUnversioned(at: url))
        let context = ModelContext(try VocabStore.open(at: url))
        #expect(!VocabStore.isUnversioned(at: url))
        let words = try context.fetch(FetchDescriptor<Word>())
        #expect(words.map(\.text) == ["lambent"])
        #expect(words.first?.reps == 2)
        #expect(Set(words.first?.collections.map(\.name) ?? []) == ["Favorites", "Literary"])
        var collections = try context.fetch(FetchDescriptor<WordCollection>(sortBy: [SortDescriptor(\.createdAt)]))
        #expect(collections.map(\.uid) == ["", ""])
        #expect(collections.last?.wordOrder == ["lambent"])
        WordCollection.ensureDefaults(in: context)
        try context.save()
        collections = try context.fetch(FetchDescriptor<WordCollection>(sortBy: [SortDescriptor(\.createdAt)]))
        #expect(collections.allSatisfy { !$0.uid.isEmpty })
        #expect(Set(collections.map(\.uid)).count == 2)
        let kept = collections.map(\.uid)
        WordCollection.ensureDefaults(in: context)
        #expect(collections.map(\.uid) == kept)
    }
}
