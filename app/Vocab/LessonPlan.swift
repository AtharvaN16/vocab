import Foundation

nonisolated enum DeckGesture: String, CaseIterable, Sendable {
    case next, ask, collect, hold, count, collections

    var title: String {
        switch self {
        case .next: "Swipe"
        case .ask: "Swipe up"
        case .collect: "Pull down"
        case .hold: "Hold"
        case .count: "Hold the count"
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
        case .collections: "To see your collections."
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
