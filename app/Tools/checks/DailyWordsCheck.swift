import Foundation

@main struct DailyWordsCheck {
    static func main() {
        var fails = 0
        func check(_ c: Bool, _ m: String) { if !c { print("FAIL: \(m)"); fails += 1 } }
        func entry(_ w: String, _ v: Int = 1, removed: Bool? = nil) -> DailyWordEntry { DailyWordEntry(word: w, since: v, removed: removed) }
        let v1 = DailyWordList(version: 1, words: [entry("laconic"), entry("sanguine"), entry("limn")])

        var s = DailyWordState()
        check(DailyWordPicker.word(on: "2026-12-23", list: v1, saved: [], state: &s) == "laconic", "firstDayFirstWord")
        check(DailyWordPicker.word(on: "2026-12-23", list: v1, saved: [], state: &s) == "laconic", "sameDaySameWord")
        check(DailyWordPicker.word(on: "2026-12-24", list: v1, saved: [], state: &s) == "sanguine", "nextDayNextWord")

        var saved = DailyWordState()
        check(DailyWordPicker.word(on: "2026-12-23", list: v1, saved: ["Laconic"], state: &saved) == "sanguine", "skipsSavedWordsIgnoringCase")

        var skip = DailyWordState()
        _ = DailyWordPicker.word(on: "2026-12-23", list: v1, saved: [], state: &skip)
        skip.skip("Laconic")
        check(DailyWordPicker.word(on: "2026-12-23", list: v1, saved: [], state: &skip) == nil, "skippedTodayStaysHiddenToday")
        check(DailyWordPicker.word(on: "2026-12-24", list: v1, saved: [], state: &skip) == "sanguine", "skippedNeverReturns")

        var grow = DailyWordState()
        _ = DailyWordPicker.word(on: "2026-12-23", list: v1, saved: [], state: &grow)
        _ = DailyWordPicker.word(on: "2026-12-24", list: v1, saved: [], state: &grow)
        let v2 = DailyWordList(version: 2, words: [entry("laconic"), entry("sanguine", removed: true), entry("limn"), entry("tacit", 2)])
        check(DailyWordPicker.word(on: "2026-12-24", list: v2, saved: [], state: &grow) == "limn", "removedWordIsReplacedToday")
        check(DailyWordPicker.word(on: "2026-12-25", list: v2, saved: [], state: &grow) == "tacit", "addedWordsComeAfterOld")
        check(DailyWordPicker.word(on: "2026-12-26", list: v2, saved: [], state: &grow) == nil, "runsOutQuietly")
        check(grow.shown["2026-12-26"] == nil, "runningOutRecordsNothing")
        check(DailyWordPicker.word(on: "2026-12-23", list: v2, saved: [], state: &grow) == "laconic", "historyKeepsByWord")

        check(v2.newWords(since: 1).map(\.word) == ["tacit"], "newWordsSinceVersion")
        check(v2.newWords(since: 2).isEmpty, "noNewWordsWhenSeen")

        let file = #"{"version":3,"words":[{"word":"laconic","since":1},{"word":"limn","since":3,"removed":true}]}"#
        let decoded = DailyWordList.decode(Data(file.utf8))
        check(decoded?.version == 3 && decoded?.words.count == 2, "decodesFile")
        check(decoded?.words[0].removed == nil && decoded?.words[1].isLive == false, "removedIsOptional")
        check(DailyWordList.decode(Data("nope".utf8)) == nil, "badFileIsNil")

        var c = DateComponents()
        c.year = 2026; c.month = 1; c.day = 5; c.hour = 23
        let cal = Calendar(identifier: .gregorian)
        check(DailyWordPicker.dayKey(cal.date(from: c)!, calendar: cal) == "2026-01-05", "dayKeyIsLocalDate")

        print(fails == 0 ? "PASS" : "FAILED \(fails)")
        exit(fails == 0 ? 0 : 1)
    }
}
