import Foundation

@main struct LessonsCheck {
    static func main() {
        var fails = 0
        func check(_ c: Bool, _ m: String) { if !c { print("FAIL: \(m)"); fails += 1 } }
        check(DeckGesture.allCases.map(\.title) == ["Swipe", "Swipe up", "Pull down", "Hold", "Hold the count", "Pinch"], "copyIsExact titles")
        check(DeckGesture.allCases.map(\.line) == ["Left or right for the next word.", "To ask AI about the word.", "On a card to add it to a collection.",
                                                   "To favorite or delete it.", "To search through the collection.", "To see your collections."], "copyIsExact lines")
        check(DeckGesture.allCases.map(\.actionName) == ["Next word", "Ask AI", "Collect", "Favorite or delete", "Search", "Collections"], "actionName")
        check(DeckGesture.allCases.map(\.gestureName) == ["Swipe", "Swipe up", "Pull down", "Hold", "Hold the count", "Pinch"], "gestureName")
        check(LessonPlan.order == DeckGesture.allCases, "order")
        check(LessonPlan.advance(from: 1, after: .ask) == 2, "matchingGestureAdvances ask")
        check(LessonPlan.advance(from: 4, after: .count) == 5, "matchingGestureAdvances count")
        check(LessonPlan.advance(from: 1, after: .collect) == nil, "wrongGestureStays")
        check(LessonPlan.advance(from: 5, after: .collections) == nil, "lastLessonStays")
        check(LessonPlan.advance(from: 9, after: .ask) == nil, "outOfRangeStays high")
        check(LessonPlan.advance(from: -1, after: .next) == nil, "outOfRangeStays low")
        print(fails == 0 ? "PASS" : "FAILED \(fails)")
        exit(fails == 0 ? 0 : 1)
    }
}
