import Foundation
import SwiftData

enum MeaningSorter {
    static var open: Set<String> = []
    private static let pendingKey = "meaningSort.pending"
    private static let scannedKey = "meaningSort.scanned.v1"
    private static let budget = 10
    private static var running = false
    private static var tried: Set<UUID> = []

    private static var pending: [String] {
        get { UserDefaults.standard.stringArray(forKey: pendingKey) ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: pendingKey) }
    }

    static func enqueue(_ text: String) {
        let key = text.lowercased()
        if !pending.contains(key) { pending.append(key) }
    }

    static func sweep(_ context: ModelContext, skipping skip: String? = nil) async {
        guard !running else { return }
        running = true
        defer { running = false }
        if !UserDefaults.standard.bool(forKey: scannedKey) {
            for w in words(context) where !(w.curated?.guessedExamples.isEmpty ?? true) { enqueue(w.text) }
            UserDefaults.standard.set(true, forKey: scannedKey)
        }
        let choice = Engine(rawValue: UserDefaults.standard.string(forKey: "engine") ?? "") ?? .automatic
        let explainer = Engine.resolve(choice)
        guard !(explainer is TemplateExplainer) else { return }
        var spent = 0
        for key in pending {
            guard spent < budget else { return }
            if key == skip?.lowercased() || open.contains(key) { continue }
            guard let word = find(key, context), let c = word.curated else { drop(key); continue }
            var answers: [UUID: UUID] = [:]
            for ex in c.guessedExamples where !tried.contains(ex.id) && spent < budget {
                spent += 1
                let prompt = MeaningPrompt.user(word: word.text, meanings: c.senses.map(\.definition), sentence: ex.text)
                var text = ""
                do {
                    for try await partial in explainer.respond(instructions: MeaningPrompt.instructions, prompt: prompt) {
                        text = partial
                    }
                } catch {
                    if SortRetry.endsSweep(error) {
                        save(answers, to: key, context)
                        return
                    }
                    tried.insert(ex.id)
                    continue
                }
                tried.insert(ex.id)
                if let i = MeaningPrompt.parse(text, meanings: c.senses.count) { answers[ex.id] = c.senses[i].id }
            }
            save(answers, to: key, context)
        }
    }

    private static func save(_ answers: [UUID: UUID], to key: String, _ context: ModelContext) {
        guard let word = find(key, context), let c = word.curated else { return drop(key) }
        if !answers.isEmpty, !open.contains(key) {
            word.curated = c.applyingSort(answers)
            try? context.save()
        }
        if word.curated?.guessedExamples.isEmpty ?? true { drop(key) }
    }

    private static func drop(_ key: String) { pending.removeAll { $0 == key } }

    private static func words(_ context: ModelContext) -> [Word] {
        (try? context.fetch(FetchDescriptor<Word>())) ?? []
    }

    private static func find(_ key: String, _ context: ModelContext) -> Word? {
        words(context).first { $0.text.lowercased() == key && !$0.isDeleted }
    }
}
