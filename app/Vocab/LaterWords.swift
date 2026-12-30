import Foundation
import SwiftData

enum LaterWords {
    static let key = "wordsForLater"
    private static var collecting = false

    static func waiting(in defaults: UserDefaults = .standard) -> [String] {
        defaults.stringArray(forKey: key) ?? []
    }

    static func add(_ word: String, in defaults: UserDefaults = .standard) {
        let word = word.trimmingCharacters(in: .whitespacesAndNewlines)
        var all = waiting(in: defaults)
        guard !word.isEmpty, !all.contains(where: { LookUp.same($0, word) }) else { return }
        all.append(word)
        defaults.set(all, forKey: key)
    }

    static func collect(in context: ModelContext, defaults: UserDefaults = .standard,
                        look: (String) async -> QuickAnswer = QuickSearch.dictionary,
                        notify: (Toast) -> Void = { Toaster.shared.show($0) }) async {
        guard !collecting else { return }
        collecting = true
        defer { collecting = false }
        for word in waiting(in: defaults) {
            switch await look(word) {
            case .offline: return
            case .missing: notify(.failed("Couldn’t find \(word)"))
            case .found(let entry):
                if Word.save(entry.headword, senses: entry.senses, details: entry.details, leading: nil, in: context) != nil {
                    try? context.save()
                    notify(.done("Added \(entry.headword.capitalizedFirst)"))
                }
            }
            defaults.set(waiting(in: defaults).filter { $0 != word }, forKey: key)
        }
    }
}
