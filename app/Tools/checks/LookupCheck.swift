import Foundation

/// Live check of `Wiktionary.resolve` against words whose entries point elsewhere.
/// Needs the network. From app/Vocab, with `Sense`/`FormOf` copied out of Models.swift
/// (it pulls in SwiftData) and a stub for the `Color.ink*` tokens PronunciationLine uses:
///   awk '/^struct Sense/{p=1} /^@Model/{exit} p' Models.swift | cat <(echo "import Foundation") - > /tmp/S.swift
///   printf 'import SwiftUI\nextension Color { static let ink = Color.black; static let ink2 = Color.gray; static let ink3 = Color.gray }\n' > /tmp/Ink.swift
///   swiftc -parse-as-library -default-isolation MainActor -o /tmp/lookupcheck ../Tools/checks/LookupCheck.swift \
///     Wiktionary.swift WordLookup.swift SenseRanker.swift WordDetails.swift Respelling.swift PronunciationLine.swift \
///     /tmp/S.swift /tmp/Ink.swift && /tmp/lookupcheck
@main struct LookupCheck {
    static func main() async {
        var fails = 0
        // (searched, expected headword, expected searched note)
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
            ("colours", "colours", nil),  // its own meaning: a ship's flag
            ("untrammelled", "untrammelled", nil),
            ("sanguine", "sanguine", nil),
            ("ran", "run", "ran"),
            ("children", "child", "children"),
            ("spirits", "spirits", nil),
            ("left", "left", nil),
            ("found", "found", nil),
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
