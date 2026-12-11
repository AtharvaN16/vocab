import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct BackupExportTests {
    static let reviewed = Date(timeIntervalSince1970: 1_765_000_000.123)

    func fixture() throws -> ModelContext {
        let context = try makeTestContext()
        let lambent = makeWord("lambent", in: context)
        let luminous = makeWord("luminous", in: context, createdAt: Date(timeIntervalSince1970: 1_760_000_100))
        var details = WordDetails()
        details.synonyms = ["luminous"]
        lambent.details = details
        var curated = Curated()
        curated.senses = [CuratedSense(partOfSpeech: "", definition: "Softly bright")]
        lambent.curated = curated
        lambent.mnemonic = "lamp"
        lambent.stability = 3.5
        lambent.reps = 2
        lambent.lastReview = Self.reviewed
        lambent.linksOut.append(luminous)
        let favorites = WordCollection(name: "Favorites", createdAt: .distantPast, order: 0, isFavorites: true)
        let literary = WordCollection(name: "Literary", order: 1)
        context.insert(favorites)
        context.insert(literary)
        lambent.collections.append(favorites)
        lambent.collections.append(literary)
        luminous.collections.append(literary)
        literary.wordOrder = ["luminous", "lambent"]
        try context.save()
        return context
    }

    @Test func exportCapturesEverything() throws {
        let context = try fixture()
        let b = try BackupCodec.snapshot(context, allWords: .init(sort: "custom", order: ["luminous"]))
        #expect(b.format == "vocab-backup")
        #expect(b.version == 1)
        #expect(b.words.count == 2)
        let lambent = try #require(b.words.first { $0.text == "lambent" })
        let luminous = try #require(b.words.first { $0.text == "luminous" })
        #expect(lambent.links == ["luminous"])
        #expect(luminous.links == [])
        #expect(lambent.study.stability == 3.5)
        #expect(lambent.study.reps == 2)
        #expect(lambent.study.lastReview == Self.reviewed)
        #expect(lambent.mnemonic == "lamp")
        #expect(lambent.curated?.senses.first?.definition == "Softly bright")
        #expect(lambent.details?.synonyms == ["luminous"])
        #expect(lambent.senses.first?.definition == "A definition")
        let favorites = try #require(b.collections.first { $0.isFavorites })
        #expect(favorites.words == ["lambent"])
        let literary = try #require(b.collections.first { $0.name == "Literary" })
        #expect(Set(literary.words) == ["lambent", "luminous"])
        #expect(literary.wordOrder == ["luminous", "lambent"])
        #expect(b.allWords == AllWordsBackup(sort: "custom", order: ["luminous"]))
    }

    @Test func roundTripIsExact() throws {
        let context = try fixture()
        let fresh = makeWord("tacit", in: context)
        #expect(fresh.due == .distantPast)
        #expect(fresh.lastReview == nil)
        try context.save()
        let b = try BackupCodec.snapshot(context, allWords: .init(sort: "newest", order: []))
        let again = try BackupCodec.decode(BackupCodec.encode(b))
        #expect(try BackupCodec.decode(BackupCodec.encode(again)) == again)
        #expect(again.words.map(\.text) == b.words.map(\.text))
        let reviewed = try #require(again.words.first { $0.text == "lambent" }?.study.lastReview)
        #expect(abs(reviewed.timeIntervalSince(Self.reviewed)) < 0.001)
        #expect(again.collections.first { $0.isFavorites }?.createdAt == .distantPast)
        #expect(again.words.first { $0.text == "tacit" }?.study.due == .distantPast)
    }

    @Test func jsonIsReadable() throws {
        let context = try fixture()
        let data = try BackupCodec.encode(BackupCodec.snapshot(context, allWords: .init(sort: "newest", order: [])))
        let json = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        #expect(json["format"] as? String == "vocab-backup")
        #expect(json["version"] as? Int == 1)
        let words = try #require(json["words"] as? [[String: Any]])
        #expect(words.contains { $0["details"] is [String: Any] })
    }

    @Test func refusesOtherFiles() throws {
        #expect(throws: BackupError.notABackup) { try BackupCodec.decode(Data("hello".utf8)) }
        #expect(throws: BackupError.notABackup) {
            try BackupCodec.decode(Data(#"{"format":"other","version":1}"#.utf8))
        }
        let context = try fixture()
        var b = try BackupCodec.snapshot(context, allWords: .init(sort: "newest", order: []))
        b.version = 2
        let newer = try BackupCodec.encode(b)
        #expect(throws: BackupError.newerVersion(2)) { try BackupCodec.decode(newer) }
    }

    @Test func fileNameUsesDate() {
        let date = Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 10, hour: 12))!
        #expect(BackupCodec.fileName(for: date) == "Vocab-2026-12-10.json")
    }
}
