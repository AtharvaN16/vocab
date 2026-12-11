import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct BackupImportTests {
    static let order = AllWordsBackup(sort: "custom", order: ["luminous"])

    func counts(_ context: ModelContext) throws -> (words: Int, collections: Int, favorites: Int) {
        let collections = try context.fetch(FetchDescriptor<WordCollection>())
        return (try context.fetchCount(FetchDescriptor<Word>()), collections.count,
                collections.count { $0.isFavorites })
    }

    func backup(_ build: (ModelContext) -> Void) throws -> VocabBackup {
        let context = try makeTestContext()
        build(context)
        try context.save()
        return try BackupCodec.snapshot(context, allWords: Self.order)
    }

    @Test func restoresIntoEmptyStore() throws {
        let original = try BackupCodec.snapshot(BackupExportTests().fixture(), allWords: Self.order)
        let context = try makeTestContext()
        let result = BackupImporter.apply(original, to: context)
        #expect(result == ImportResult(added: 2, merged: 0, allWords: Self.order))
        var restored = try BackupCodec.snapshot(context, allWords: Self.order)
        restored.exportedAt = original.exportedAt
        #expect(restored == original)
    }

    @Test func restoringTwiceChangesNothing() throws {
        let original = try BackupCodec.snapshot(BackupExportTests().fixture(), allWords: Self.order)
        let context = try makeTestContext()
        _ = BackupImporter.apply(original, to: context)
        let before = try counts(context)
        let second = BackupImporter.apply(original, to: context)
        #expect(second == ImportResult(added: 0, merged: 2, allWords: nil))
        let after = try counts(context)
        #expect(after.words == before.words)
        #expect(after.collections == before.collections)
        #expect(after.favorites == 1)
    }

    @Test func mergesIntoExistingWords() throws {
        let file = try backup { c in
            let w = makeWord("lambent", in: c)
            w.lastReview = WordStoreTests.day(2)
            w.reps = 1
            w.mnemonic = "lamp"
        }
        let context = try makeTestContext()
        let stored = makeWord("Lambent", in: context)
        stored.lastReview = WordStoreTests.day(5)
        stored.reps = 7
        let result = BackupImporter.apply(file, to: context)
        #expect(result.added == 0)
        #expect(result.merged == 1)
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 1)
        #expect(stored.reps == 7)
        #expect(stored.lastReview == WordStoreTests.day(5))
        #expect(stored.mnemonic == "lamp")
    }

    @Test func skipsBadLinks() throws {
        var file = try backup { c in _ = makeWord("a", in: c) }
        file.words[0].links = ["a", "ghost"]
        let context = try makeTestContext()
        _ = BackupImporter.apply(file, to: context)
        let a = try #require(Word.find("a", in: context))
        #expect(a.linked.isEmpty)
    }

    @Test func oneFavorites() throws {
        let file = try backup { c in
            let f = WordCollection(name: "Favorites", createdAt: .distantPast, isFavorites: true)
            c.insert(f)
            makeWord("y", in: c).collections.append(f)
        }
        let context = try makeTestContext()
        let mine = WordCollection(name: "Favorites", createdAt: .distantPast, isFavorites: true)
        context.insert(mine)
        makeWord("x", in: context).collections.append(mine)
        _ = BackupImporter.apply(file, to: context)
        let favorites = try context.fetch(FetchDescriptor<WordCollection>()).filter(\.isFavorites)
        #expect(favorites.count == 1)
        #expect(Set(favorites.first?.words.map(\.text) ?? []) == ["x", "y"])
    }

    @Test func existingCollectionKeepsItsOrder() throws {
        let file = try backup { c in
            let lit = WordCollection(name: "Literary", order: 3)
            lit.wordOrder = ["b"]
            c.insert(lit)
            makeWord("b", in: c).collections.append(lit)
        }
        let context = try makeTestContext()
        let lit = WordCollection(name: "Literary", order: 1)
        lit.wordOrder = ["a"]
        context.insert(lit)
        makeWord("a", in: context).collections.append(lit)
        _ = BackupImporter.apply(file, to: context)
        #expect(lit.wordOrder == ["a"])
        #expect(Set(lit.words.map(\.text)) == ["a", "b"])
        #expect(try context.fetchCount(FetchDescriptor<WordCollection>()) == 1)
    }

    @Test func refusedFileLeavesStoreAlone() throws {
        var file = try BackupCodec.snapshot(BackupExportTests().fixture(), allWords: Self.order)
        file.version = 2
        let data = try BackupCodec.encode(file)
        let context = try makeTestContext()
        makeWord("kept", in: context)
        #expect(throws: BackupError.newerVersion(2)) { try BackupCodec.decode(data) }
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 1)
    }
}
