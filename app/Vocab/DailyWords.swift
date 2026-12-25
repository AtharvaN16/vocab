import Foundation

nonisolated struct DailyWordEntry: Codable, Equatable {
    var word: String
    var since: Int
    var removed: Bool? = nil

    var key: String { word.lowercased() }
    var isLive: Bool { removed != true }
}

nonisolated struct DailyWordList: Codable, Equatable {
    var version: Int
    var words: [DailyWordEntry]

    static let empty = DailyWordList(version: 0, words: [])

    static func decode(_ data: Data) -> DailyWordList? {
        try? JSONDecoder().decode(DailyWordList.self, from: data)
    }

    static func bundled(_ bundle: Bundle = .main) -> DailyWordList {
        guard let url = bundle.url(forResource: "DailyWords", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return .empty }
        return decode(data) ?? .empty
    }

    func isLive(_ word: String) -> Bool {
        let key = word.lowercased()
        return words.contains { $0.key == key && $0.isLive }
    }

    func newWords(since seen: Int) -> [DailyWordEntry] {
        words.filter { $0.isLive && $0.since > seen }
    }
}

nonisolated struct DailyWordState: Codable, Equatable {
    var shown: [String: String] = [:]
    var skipped: Set<String> = []
    var seenVersion: Int = 0

    mutating func skip(_ word: String) { skipped.insert(word.lowercased()) }
}

nonisolated enum DailyWordPicker {
    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let d = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }

    static func word(on day: String, list: DailyWordList, saved: Set<String>, state: inout DailyWordState) -> String? {
        if let kept = state.shown[day], list.isLive(kept) { return state.skipped.contains(kept.lowercased()) ? nil : kept }
        let used = Set(state.shown.filter { $0.key != day }.values.map { $0.lowercased() })
        let savedKeys = Set(saved.map { $0.lowercased() })
        guard let next = list.words.first(where: { e in
            e.isLive && !used.contains(e.key) && !state.skipped.contains(e.key) && !savedKeys.contains(e.key)
        }) else {
            state.shown[day] = nil
            return nil
        }
        state.shown[day] = next.word
        return next.word
    }
}

@MainActor enum DailyWords {
    static let stateKey = "dailyWords.state"

    static var state: DailyWordState {
        get {
            UserDefaults.standard.data(forKey: stateKey)
                .flatMap { try? JSONDecoder().decode(DailyWordState.self, from: $0) } ?? DailyWordState()
        }
        set { UserDefaults.standard.set(try? JSONEncoder().encode(newValue), forKey: stateKey) }
    }

    static func today(saved: Set<String>, list: DailyWordList = .bundled(), now: Date = .now) -> String? {
        var s = state
        let word = DailyWordPicker.word(on: DailyWordPicker.dayKey(now), list: list, saved: saved, state: &s)
        if s != state { state = s }
        return word
    }
}
