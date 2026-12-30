import Foundation

nonisolated enum DeckGesture: String, CaseIterable, Sendable {
    case next, ask, collect, hold, count, collections

    var title: String {
        switch self {
        case .next: "Swipe"
        case .ask: "Swipe up"
        case .collect: "Pull down"
        case .hold: "Hold"
        case .count: "Tap the cards"
        case .collections: "Pinch"
        }
    }

    var line: String {
        switch self {
        case .next: "Left or right for the next word."
        case .ask: "To ask AI about the word."
        case .collect: "On a card to add it to a collection."
        case .hold: "To favorite or delete it."
        case .count: "To search through the collection."
        case .collections: "Once for your words, twice for your collections."
        }
    }

    var actionName: String {
        switch self {
        case .next: "Next word"
        case .ask: "Ask AI"
        case .collect: "Collect"
        case .hold: "Favorite or delete"
        case .count: "Search"
        case .collections: "Collections"
        }
    }

    var gestureName: String { title }
}

nonisolated enum LessonPlan {
    static let order = DeckGesture.allCases

    static func advance(from index: Int, after gesture: DeckGesture) -> Int? {
        guard order.indices.contains(index), index < order.count - 1, order[index] == gesture else { return nil }
        return index + 1
    }
}

nonisolated struct FirstStart: Equatable, Sendable {
    private static let key = "lessonsSeen"
    static let quiet = 1.5

    private(set) var lessonsWait: Bool
    private var still = 0.0

    init(lessonsWait: Bool) {
        self.lessonsWait = lessonsWait
    }

    static func load() -> FirstStart {
        #if DEBUG
        if ProcessInfo.processInfo.arguments.contains("-firstStart") { return FirstStart(lessonsWait: true) }
        #endif
        return FirstStart(lessonsWait: !UserDefaults.standard.bool(forKey: key))
    }

    static func remember() {
        UserDefaults.standard.set(true, forKey: key)
    }

    mutating func wordsArrived(from old: Int, to new: Int) {
        if old == 0, new > 1 { lessonsWait = false }
    }

    mutating func passed(_ seconds: Double, idle: Bool) -> Bool {
        guard lessonsWait else { return false }
        still = idle ? still + seconds : 0
        guard still >= Self.quiet else { return false }
        lessonsWait = false
        return true
    }
}
