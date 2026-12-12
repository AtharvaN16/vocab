import Foundation

@main struct LookupCheck {
    static func main() async {
        var fails = 0
        let cases: [(String, String, String?)] = [
            ("brambles", "bramble", "brambles"),
            ("Brambles", "bramble", "Brambles"),
            ("bramble", "bramble", nil),
            ("mice", "mouse", "mice"),
            ("went", "go", "went"),
            ("were", "be", "were"),
            ("leaves", "leaf", "leaves"),
            ("does", "do", "does"),
            ("gotten", "get", "gotten"),
            ("glasses", "glasses", nil),
            ("data", "data", nil),
            ("better", "better", nil),
            ("smitten", "smitten", nil),
            ("felt", "felt", nil),
            ("colour", "colour", nil),
            ("colours", "colours", nil),
            ("untrammelled", "untrammelled", nil),
            ("sanguine", "sanguine", nil),
            ("ran", "run", "ran"),
            ("children", "child", "children"),
            ("spirits", "spirits", nil),
            ("left", "left", nil),
            ("found", "found", nil),
            ("flabergast", "flabbergast", "flabergast"),
        ]
        for (q, head, note) in cases {
            do {
                let r = try await Wiktionary.resolve(q)
                let lead = SenseRanker.primary(r.senses, tags: r.details?.senseTags)?.definition ?? "-"
                let ok = r.headword == head && r.searched == note
                if !ok { fails += 1 }
                print(ok ? "ok  " : "FAIL", q, "→", r.headword, r.searched.map { "(from \($0))" } ?? "", "|", lead.prefix(70))
            } catch {
                fails += 1
                print("FAIL", q, "threw", error)
            }
        }
        let s = Wiktionary.oneCasing(["brambles", "Brambles", "bramble", "Bramley"], typed: "bram")
        if s != ["brambles", "bramble", "Bramley"] { fails += 1; print("FAIL casing", s) }
        let c = Wiktionary.oneCasing(["Brambles", "brambles"], typed: "Brambles")
        if c != ["Brambles"] { fails += 1; print("FAIL casing caps", c) }
        print(fails == 0 ? "PASS" : "FAILED \(fails)")
        exit(fails == 0 ? 0 : 1)
    }
}
