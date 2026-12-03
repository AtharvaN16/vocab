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
        var cur = Curated(senses: [a, b, c], examples: [c1, a1, b1, a2])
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
        cur.moveExample(a2.id, toIndexInGroup: 0)
        let h = cur.exampleGroups()
        check(h[0].examples.map(\.text) == ["a2", "a1"], "a reordered")
        check(h[1].examples.map(\.text) == ["b1"] && h[2].examples.map(\.text) == ["c1"], "others unchanged")
        print(fails == 0 ? "PASS" : "FAILED")
        exit(fails == 0 ? 0 : 1)
    }
}
