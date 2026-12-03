import Foundation

@main struct OriginCheck {
    static func main() {
        var fails = 0
        func check(_ c: Bool, _ m: String) { if !c { print("FAIL: \(m)"); fails += 1 } }
        let good = "ORIGIN: From Latin *loquī*, to speak.\nSAME ROOT: eloquent, colloquial, soliloquy"
        let o = OriginPrompt.parse(good, word: "loquacious")
        check(o?.text.hasPrefix("From Latin *loquī*") == true, "text")
        check(o?.relatives == ["eloquent", "colloquial", "soliloquy"], "relatives")
        let messy = "ORIGIN: x\nSAME ROOT: Loquacious, Eloquent, eloquent, a b c d, one, two, three, four, five, six, seven"
        let f = OriginPrompt.parse(messy, word: "loquacious")
        check(f?.relatives == ["eloquent", "one", "two", "three", "four", "five"], "filtered \(f?.relatives ?? [])")
        check(OriginPrompt.parse("no origin here\nSAME ROOT: a", word: "w") == nil, "garbage")
        check(OriginPrompt.parse("ORIGIN: From *x*.", word: "w")?.relatives == [], "no same root")
        check(OriginPrompt.user(word: "w", definitions: ["d"], etymology: "From Latin foo").contains("From Latin foo"), "etym")
        check(OriginPrompt.user(word: "w", definitions: [], etymology: nil).contains("No dictionary history is available."), "none")
        let bold = OriginPrompt.parse("**ORIGIN:** *loquī*, Latin for to speak.\n**SAME ROOT:** eloquent", word: "loquacious")
        check(bold?.text == "*loquī*, Latin for to speak.", "bold label \(bold?.text ?? "nil")")
        check(bold?.relatives == ["eloquent"], "bold relatives")
        let listed = OriginPrompt.parse("1. ORIGIN: From *x*.\n- SAME ROOT: none", word: "w")
        check(listed?.text == "From *x*.", "numbered label")
        check(listed?.relatives == [], "none dropped \(listed?.relatives ?? [])")
        check(OriginPrompt.parse("**ORIGIN**: From *x*.\nSAME ROOT: n/a", word: "w")?.relatives == [], "n/a dropped")
        check(OriginPrompt.parse("ORIGINALLY: no", word: "w") == nil, "not a label")
        print(fails == 0 ? "PASS" : "FAILED")
        exit(fails == 0 ? 0 : 1)
    }
}
