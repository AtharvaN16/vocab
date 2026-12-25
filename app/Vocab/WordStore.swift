import Foundation
import SwiftData

@MainActor extension Word {
    static func find(_ text: String, in context: ModelContext) -> Word? {
        let key = text.lowercased()
        let all = (try? context.fetch(FetchDescriptor<Word>())) ?? []
        return all.filter { $0.text.lowercased() == key }.sorted { WordMerge.older($0, $1) }.first
    }

    static func findOrInsert(_ text: String, senses: [Sense], in context: ModelContext) -> (word: Word, inserted: Bool) {
        if let existing = find(text, in: context) { return (existing, false) }
        let word = Word(text: text, senses: senses)
        context.insert(word)
        return (word, true)
    }

    static func delete(_ words: [Word], in context: ModelContext) {
        let ids = Set(words.map(\.persistentModelID))
        let kept = Set(((try? context.fetch(FetchDescriptor<Word>())) ?? []).filter { !ids.contains($0.persistentModelID) }.map(\.text))
        let gone = Set(words.map(\.text)).subtracting(kept)
        if !gone.isEmpty {
            for c in (try? context.fetch(FetchDescriptor<WordCollection>())) ?? [] where c.wordOrder.contains(where: gone.contains) {
                c.wordOrder.removeAll(where: gone.contains)
            }
            let all = AllWordsOrder.shared
            if all.order.contains(where: gone.contains) { all.order.removeAll(where: gone.contains) }
        }
        for word in words { context.delete(word) }
    }
}

enum WordMerge {
    static func older(_ a: Word, _ b: Word) -> Bool {
        a.createdAt != b.createdAt ? a.createdAt < b.createdAt : a.persistentModelID < b.persistentModelID
    }

    static func absorb(_ dup: Word, into survivor: Word, context: ModelContext) {
        guard dup !== survivor else { return }
        if isLater(dup.lastReview, than: survivor.lastReview) {
            survivor.stability = dup.stability
            survivor.difficulty = dup.difficulty
            survivor.due = dup.due
            survivor.lastReview = dup.lastReview
            survivor.reps = dup.reps
            survivor.lapses = dup.lapses
        }
        if survivor.senses.isEmpty { survivor.sensesData = dup.sensesData }
        if survivor.curatedData == nil { survivor.curatedData = dup.curatedData }
        if survivor.mnemonic == nil { survivor.mnemonic = dup.mnemonic }
        if survivor.detailsData == nil { survivor.detailsData = dup.detailsData }
        if survivor.originData == nil { survivor.originData = dup.originData }
        if survivor.quizData == nil { survivor.quizData = dup.quizData }
        for c in dup.collections where !survivor.collections.contains(where: { $0 === c }) {
            survivor.collections.append(c)
        }
        let outs = dup.linksOut, ins = dup.linksIn
        dup.linksOut = []
        dup.linksIn = []
        dup.collections = []
        context.delete(dup)
        for w in outs { link(survivor, w) }
        for w in ins { link(w, survivor) }
    }

    @discardableResult
    static func take(_ incoming: WordBackup, into survivor: Word) -> Bool {
        let before = BackupCodec.backup(survivor)
        if incoming.createdAt < survivor.createdAt { survivor.createdAt = incoming.createdAt }
        if isLater(incoming.study.lastReview, than: survivor.lastReview) {
            survivor.stability = incoming.study.stability
            survivor.difficulty = incoming.study.difficulty
            survivor.due = incoming.study.due
            survivor.lastReview = incoming.study.lastReview
            survivor.reps = incoming.study.reps
            survivor.lapses = incoming.study.lapses
        }
        if survivor.senses.isEmpty, !incoming.senses.isEmpty {
            survivor.sensesData = (try? JSONEncoder().encode(incoming.senses)) ?? survivor.sensesData
        }
        if survivor.curatedData == nil { survivor.curated = incoming.curated }
        if survivor.mnemonic == nil { survivor.mnemonic = incoming.mnemonic }
        if survivor.detailsData == nil { survivor.details = incoming.details }
        if survivor.originData == nil { survivor.origin = incoming.origin }
        if survivor.quizData == nil, let quiz = incoming.quiz { survivor.quiz = quiz }
        return BackupCodec.backup(survivor) != before
    }

    @discardableResult
    static func link(_ a: Word, _ b: Word) -> Bool {
        guard a !== b, a.text.lowercased() != b.text.lowercased(), !a.linked.contains(where: { $0 === b }) else { return false }
        a.linksOut.append(b)
        return true
    }

    static func mergeDuplicateWords(in context: ModelContext, skipping: Set<String> = []) -> Int {
        let all = (try? context.fetch(FetchDescriptor<Word>())) ?? []
        var removed = 0
        for (key, group) in Dictionary(grouping: all, by: { $0.text.lowercased() })
        where group.count > 1 && !skipping.contains(key) {
            let sorted = group.sorted { older($0, $1) }
            for dup in sorted.dropFirst() {
                absorb(dup, into: sorted[0], context: context)
                removed += 1
            }
        }
        return removed
    }

    static func mergeFavorites(in context: ModelContext) -> Int {
        let all = (try? context.fetch(FetchDescriptor<WordCollection>(predicate: #Predicate { $0.isFavorites }))) ?? []
        guard all.count > 1 else { return 0 }
        let sorted = all.sorted(by: WordCollection.older)
        let survivor = sorted[0]
        for other in sorted.dropFirst() {
            for w in other.words where !w.collections.contains(where: { $0 === survivor }) {
                w.collections.append(survivor)
            }
            other.words = []
            context.delete(other)
        }
        return sorted.count - 1
    }

    private static func isLater(_ a: Date?, than b: Date?) -> Bool {
        guard let a else { return false }
        guard let b else { return true }
        return a > b
    }
}
