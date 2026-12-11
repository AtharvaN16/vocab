import Foundation

@main struct CuratedCheck {
    static func main() {
        var fails = 0
        func check(_ c: Bool, _ m: String) { if !c { print("FAIL: \(m)"); fails += 1 } }
        let a = CuratedSense(partOfSpeech: "", definition: "a")
        let b = CuratedSense(partOfSpeech: "", definition: "b")
        let c = CuratedSense(partOfSpeech: "", definition: "c")
        let c1 = CuratedExample(text: "c1", senseID: c.id)
        let a1 = CuratedExample(text: "a1", senseID: a.id)
        let b1 = CuratedExample(text: "b1", senseID: b.id)
        let a2 = CuratedExample(text: "a2", senseID: a.id)
        let cur = Curated(senses: [a, b, c], examples: [c1, a1, b1, a2])
        let g = cur.exampleGroups()
        check(g.count == 4, "groups: 3 senses + loose")
        check(g[0].examples.map(\.text) == ["a1", "a2"], "group a")
        check(g[1].examples.map(\.text) == ["b1"], "group b")
        check(g[2].examples.map(\.text) == ["c1"], "group c")
        var m = cur
        m.senses = [c, a, b]
        check(m.examplesInSenseOrder.map(\.text) == ["c1", "a1", "a2", "b1"], "sense order")
        var n = cur
        n.addExample("loose", to: nil)
        check(n.exampleGroups().last?.examples.map(\.text) == ["loose"], "nil-sense last")
        let orphan = CuratedExample(text: "o", senseID: nil)
        let stale = CuratedExample(text: "s", senseID: UUID())
        let bare = Curated(examples: [orphan]).normalized
        check(bare.examples[0].senseID == nil && bare.examples[0].guessed == nil, "normalizeNoMeanings")
        var wasGuessed = a1
        wasGuessed.guessed = true
        let one = Curated(senses: [a], examples: [orphan, stale, wasGuessed]).normalized
        check(one.examples.map(\.senseID) == [a.id, a.id, a.id], "normalizeOneMeaning links")
        check(one.examples.allSatisfy { $0.guessed == nil }, "normalizeOneMeaning clears guessed")
        let o2 = CuratedExample(text: "o2", senseID: nil), o3 = CuratedExample(text: "o3", senseID: nil)
        let two = Curated(senses: [a, b], examples: [orphan, o2, b1, o3]).normalized
        check(two.examples.map(\.senseID) == [a.id, a.id, b.id, a.id], "normalizeZeroToTwo links")
        check(two.examples.map(\.guessed) == [true, true, nil, true], "normalizeZeroToTwo guessed")
        check(two.guessedExamples.map(\.text) == ["o", "o2", "o3"], "guessedExamples")
        check(two.normalized == two, "normalize is stable")
        let sorted = two.applyingSort([orphan.id: b.id])
        check(sorted.examples[0].senseID == b.id && sorted.examples[0].guessed == nil, "applySort")
        check(two.applyingSort([UUID(): b.id]) == two, "applySortIgnoresVanished example")
        check(two.applyingSort([orphan.id: UUID()]) == two, "applySortIgnoresVanished sense")
        check(two.applyingSort([b1.id: a.id]) == two, "applySortIgnoresVanished not guessed")
        let id = UUID()
        let old = try? JSONDecoder().decode(Curated.self, from: Data(#"{"senses":[],"examples":[{"id":"\#(id)","text":"t"}]}"#.utf8))
        check(old?.examples.first?.id == id && old?.examples.first?.guessed == nil, "decodesOldJSON")
        print(fails == 0 ? "PASS" : "FAILED")
        exit(fails == 0 ? 0 : 1)
    }
}
