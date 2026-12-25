import Foundation

enum StudyPlan {
    static let newPerDay = 10
    private static let key = "studyNewWords", dayKey = "day"

    static func queue(from words: [Word], all: Bool, now: Date = .now, store: UserDefaults = .standard) -> [Word] {
        if all { return words.sorted { $0.due < $1.due } }
        return split(words, now: now, store: store).queue
    }

    static func held(from words: [Word], now: Date = .now, store: UserDefaults = .standard) -> Int {
        split(words, now: now, store: store).held
    }

    static func started(_ language: Language, now: Date = .now, store: UserDefaults = .standard) {
        var log = today(now, store)
        log[language.rawValue, default: 0] += 1
        log[dayKey] = day(now)
        store.set(log, forKey: key)
    }

    static func left(_ language: Language, now: Date = .now, store: UserDefaults = .standard) -> Int {
        max(0, newPerDay - (today(now, store)[language.rawValue] ?? 0))
    }

    private static func split(_ words: [Word], now: Date, store: UserDefaults) -> (queue: [Word], held: Int) {
        let reviews = words.filter { $0.reps > 0 && $0.due <= now }.sorted { $0.due < $1.due }
        let fresh = words.filter { $0.reps == 0 }.sorted { $0.createdAt > $1.createdAt }
        var room = Dictionary(uniqueKeysWithValues: Language.allCases.map { ($0, left($0, now: now, store: store)) })
        let taken = fresh.filter { word in
            guard let n = room[word.language], n > 0 else { return false }
            room[word.language] = n - 1
            return true
        }
        return (reviews + taken, fresh.count - taken.count)
    }

    private static func today(_ now: Date, _ store: UserDefaults) -> [String: Int] {
        let log = store.dictionary(forKey: key) as? [String: Int] ?? [:]
        return log[dayKey] == day(now) ? log : [:]
    }

    private static func day(_ now: Date) -> Int {
        let d = Calendar.current.dateComponents([.year, .month, .day], from: now)
        return (d.year ?? 0) * 10_000 + (d.month ?? 0) * 100 + (d.day ?? 0)
    }
}
