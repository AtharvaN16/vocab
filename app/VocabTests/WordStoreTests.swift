import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct WordStoreTests {
    static func day(_ n: Double) -> Date { Date(timeIntervalSince1970: 1_760_000_000 + n * 86_400) }

    func words(_ context: ModelContext) throws -> [Word] { try context.fetch(FetchDescriptor<Word>()) }

    @Test func findIgnoresCase() throws {
        let context = try makeTestContext()
        let stored = makeWord("Lambent", in: context)
        #expect(Word.find("lambent", in: context) === stored)
        #expect(Word.find("lamb", in: context) == nil)
    }

    @Test func survivorIsOldest() throws {
        let context = try makeTestContext()
        makeWord("Tacit", in: context, createdAt: Self.day(0).addingTimeInterval(10))
        let older = makeWord("tacit", in: context, createdAt: Self.day(0))
        #expect(WordMerge.mergeDuplicateWords(in: context) == 1)
        let left = try words(context)
        #expect(left.count == 1)
        #expect(left.first === older)
    }

    @Test func studyStateMovesTogether() throws {
        let context = try makeTestContext()
        let older = makeWord("Tacit", in: context, createdAt: Self.day(0))
        older.lastReview = Self.day(1); older.reps = 5; older.stability = 9; older.difficulty = 4
        older.lapses = 2; older.due = Self.day(10)
        let newer = makeWord("tacit", in: context, createdAt: Self.day(0).addingTimeInterval(5))
        newer.lastReview = Self.day(3); newer.reps = 1; newer.stability = 2; newer.difficulty = 6
        newer.lapses = 0; newer.due = Self.day(4)
        _ = WordMerge.mergeDuplicateWords(in: context)
        #expect(older.reps == 1)
        #expect(older.stability == 2)
        #expect(older.difficulty == 6)
        #expect(older.lapses == 0)
        #expect(older.due == Self.day(4))
        #expect(older.lastReview == Self.day(3))
    }

    @Test func neverStudiedCopyLosesStudyState() throws {
        let context = try makeTestContext()
        let older = makeWord("Tacit", in: context, createdAt: Self.day(0))
        older.lastReview = Self.day(1); older.reps = 5
        let newer = makeWord("tacit", in: context, createdAt: Self.day(0).addingTimeInterval(5))
        newer.reps = 0
        _ = WordMerge.mergeDuplicateWords(in: context)
        #expect(older.reps == 5)
        #expect(older.lastReview == Self.day(1))
    }

    @Test func blobsPreferSurvivorThenFirstNonNil() throws {
        let context = try makeTestContext()
        let older = makeWord("Tacit", in: context, createdAt: Self.day(0))
        var a = Curated(); a.senses = [CuratedSense(partOfSpeech: "", definition: "A")]
        older.curated = a
        let newer = makeWord("tacit", in: context, createdAt: Self.day(1))
        var b = Curated(); b.senses = [CuratedSense(partOfSpeech: "", definition: "B")]
        newer.curated = b
        newer.mnemonic = "m"
        _ = WordMerge.mergeDuplicateWords(in: context)
        #expect(older.mnemonic == "m")
        #expect(older.curated == a)
    }

    @Test func collectionsAndLinksUnion() throws {
        let context = try makeTestContext()
        let favorites = WordCollection(name: "Favorites", createdAt: .distantPast, isFavorites: true)
        let literary = WordCollection(name: "Literary", order: 1)
        context.insert(favorites); context.insert(literary)
        let survivor = makeWord("Tacit", in: context, createdAt: Self.day(0))
        let dup = makeWord("tacit", in: context, createdAt: Self.day(1))
        let x = makeWord("x", in: context), y = makeWord("y", in: context)
        survivor.collections.append(favorites)
        survivor.linksOut.append(x)
        dup.collections.append(literary)
        dup.linksOut.append(y)
        dup.linksOut.append(survivor)
        let z = makeWord("z", in: context)
        z.linksOut.append(dup)
        _ = WordMerge.mergeDuplicateWords(in: context)
        #expect(z.linksOut.contains { $0 === survivor })
        #expect(Set(survivor.collections.map(\.name)) == ["Favorites", "Literary"])
        #expect(Set(survivor.linked.map(\.text)) == ["x", "y", "z"])
        #expect(try words(context).count == 4)
    }

    @Test func skipsOnScreen() throws {
        let context = try makeTestContext()
        makeWord("Belie", in: context, createdAt: Self.day(0))
        makeWord("belie", in: context, createdAt: Self.day(1))
        #expect(WordMerge.mergeDuplicateWords(in: context, skipping: ["belie"]) == 0)
        #expect(try words(context).count == 2)
    }

    @Test func takeAppliesBackupRules() throws {
        let context = try makeTestContext()
        let w = makeWord("tacit", in: context, createdAt: Self.day(0))
        w.lastReview = Self.day(5); w.reps = 3
        var backup = BackupCodec.backup(makeWord("other", in: context))
        backup.text = "tacit"
        backup.mnemonic = "quiet"
        backup.study = StudyBackup(stability: 1, difficulty: 1, due: Self.day(2), lastReview: Self.day(2), reps: 1, lapses: 0)
        WordMerge.take(backup, into: w)
        #expect(w.mnemonic == "quiet")
        #expect(w.reps == 3)
        #expect(w.lastReview == Self.day(5))
    }

    @Test func favoritesMerge() throws {
        let context = try makeTestContext()
        let f1 = WordCollection(name: "Favorites", createdAt: .distantPast, isFavorites: true)
        let f2 = WordCollection(name: "Favorites", createdAt: .distantPast, isFavorites: true)
        context.insert(f1); context.insert(f2)
        let a = makeWord("a", in: context), b = makeWord("b", in: context)
        a.collections.append(f1); b.collections.append(f2)
        try context.save()
        #expect(WordMerge.mergeFavorites(in: context) == 1)
        let left = try context.fetch(FetchDescriptor<WordCollection>())
        #expect(left.count == 1)
        #expect(Set(left.first?.words.map(\.text) ?? []) == ["a", "b"])
        #expect(WordMerge.mergeFavorites(in: context) == 0)
    }

    @Test func undoTakesTheNewWordAway() throws {
        let context = try makeTestContext()
        let sense = Sense(partOfSpeech: "Adjective", definition: "Easy to understand", examples: [])
        let (word, undo) = try #require(Word.save("lucid", senses: [sense], details: nil, leading: nil, in: context))
        let literary = WordCollection(name: "Literary")
        context.insert(literary)
        word.collections.append(literary)
        try context.save()
        #expect(Word.save("Lucid", senses: [sense], details: nil, leading: nil, in: context) == nil)
        undo()
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 0)
        #expect(literary.words.isEmpty)
        #expect(try context.fetchCount(FetchDescriptor<WordCollection>()) == 1)
    }
}
