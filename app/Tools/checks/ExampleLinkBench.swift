import Foundation

enum OldExamplePrompt {
    static let instructions = """
    You write natural example sentences that show how a word is used, for a fluent, native \
    English speaker. Each sentence is under 22 words, uses the word exactly once, and sounds \
    like something a good writer would say. Start each sentence with the letter of the meaning \
    it shows, in brackets, like (a). One sentence per line, no quotation marks, no preamble.
    """

    static func user(word: String, definitions: [String]) -> String {
        "Word: \(word)\nMeanings:\n"
            + definitions.enumerated().map { i, d in "(\(MeaningPrompt.letter(i))) \(d)" }.joined(separator: "\n")
            + "\nWrite up to two new example sentences, one per line."
    }

    static func parse(_ text: String, meanings: Int) -> [(index: Int?, text: String)] {
        var out: [(index: Int?, text: String)] = []
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)])\s*"#, with: "", options: .regularExpression)
            var index: Int?
            if let m = line.firstMatch(of: #/^\(([a-z])\)\s*/#) {
                let i = Int(m.1.unicodeScalars.first!.value) - 97
                if i >= 0, i < meanings { index = i }
                line = String(line[m.range.upperBound...])
            }
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'")).trimmingCharacters(in: .whitespaces)
            guard line.count > 8, !line.hasSuffix(":") else { continue }
            out.append((index, line))
            if out.count == 2 { break }
        }
        return out
    }
}

struct Tally {
    var asked = 0, kept = 0, linked = 0, raw = 0, rawWithWord = 0, judged = 0, agreed = 0, refusals = 0, failedCalls = 0
    var misses: [String] = []
    func pct(_ a: Int, _ b: Int) -> String { b == 0 ? "–" : String(format: "%.0f%%", Double(a) * 100 / Double(b)) }
}

@main struct ExampleLinkBench {
    static let generator = "openai/gpt-oss-20b"
    static let judge = "openai/gpt-oss-120b"
    static let words: [(String, [String])] = [
        ("gander", ["a male goose", "a look or glance"]),
        ("perspicuous", ["clearly expressed and easy to understand", "of a person, able to express things clearly"]),
        ("sanguine", ["optimistic, especially in a difficult situation", "blood-red; ruddy in complexion"]),
        ("cleave", ["to split or sever something", "to stick fast to; adhere to"]),
        ("sanction", ["official permission or approval for an action", "a penalty for breaking a law or rule"]),
        ("temper", ["a person's state of mind, especially a tendency to anger", "to harden metal by heating and cooling it", "to make something less severe; moderate"]),
        ("bank", ["the land alongside a river or lake", "a financial institution that keeps money", "of an aircraft, to tilt sideways when turning"]),
        ("fast", ["moving or able to move quickly", "firmly fixed or attached", "to go without food"]),
        ("quail", ["a small, short-tailed game bird", "to feel or show fear"]),
        ("mercurial", ["subject to sudden changes of mood", "containing or relating to the element mercury"]),
        ("buffet", ["a meal where guests serve themselves", "of wind or waves, to strike repeatedly and violently"]),
        ("bolt", ["a metal bar that slides to fasten a door", "to run away suddenly", "to eat food very quickly"]),
        ("cardinal", ["of the greatest importance; fundamental", "a senior priest of the Roman Catholic Church", "a North American songbird, the male bright red"]),
        ("founder", ["a person who establishes an institution", "of a ship, to fill with water and sink", "of a plan, to fail"]),
        ("compound", ["a thing made of two or more separate parts", "an enclosed area containing a group of buildings", "to make a problem worse"]),
        ("entrance", ["a door or opening by which one enters", "to fill someone with wonder and delight"]),
        ("pitch", ["how high or low a sound is", "a talk meant to persuade someone to buy or agree", "to throw something with force"]),
        ("spare", ["additional to what is needed; extra", "to refrain from harming or punishing", "elegantly simple, with nothing excessive"]),
        ("gall", ["bold, impudent behaviour", "to irritate or annoy"]),
        ("harbor", ["a sheltered place where ships can moor", "to keep a thought or feeling in one's mind"]),
    ]

    static func main() async {
        guard let key = ProcessInfo.processInfo.environment["GROQ_API_KEY"], !key.isEmpty else {
            print("GROQ_API_KEY missing")
            exit(2)
        }
        var new = Tally(), old = Tally()
        var rows: [String] = []
        for (word, meanings) in words {
            var n = Tally(), o = Tally()
            for (i, meaning) in meanings.enumerated() {
                let others = meanings.enumerated().filter { $0.offset != i }.map(\.element)
                let prompt = ExamplePrompt.user(word: word, meaning: meaning, otherMeanings: others, existing: [], count: 1)
                n.asked += 1
                guard let reply = await call(generator, ExamplePrompt.instructions, prompt, key) else { n.failedCalls += 1; continue }
                countRaw(reply, word: word, into: &n)
                let kept = ExamplePrompt.parse(reply, word: word, existing: [], count: 1).map(\.text)
                if kept.isEmpty {
                    n.refusals += 1
                    n.misses.append("\(word) (\(MeaningPrompt.letter(i))): nothing kept — \(reply.prefix(60))")
                    continue
                }
                n.kept += 1
                n.linked += 1
                await judgeOne(word, meanings, kept[0], slot: i, key, into: &n)
            }
            o.asked += 2
            if let reply = await call(generator, OldExamplePrompt.instructions, OldExamplePrompt.user(word: word, definitions: meanings), key) {
                countRaw(reply, word: word, into: &o)
                let parsed = OldExamplePrompt.parse(reply, meanings: meanings.count)
                if parsed.isEmpty { o.refusals += 1 }
                for p in parsed {
                    o.kept += 1
                    guard let slot = p.index else { o.misses.append("\(word): no letter — \(p.text)"); continue }
                    o.linked += 1
                    await judgeOne(word, meanings, p.text, slot: slot, key, into: &o)
                }
            } else { o.failedCalls += 1 }
            rows.append("| \(word) | \(meanings.count) | \(n.kept)/\(n.asked) | \(n.agreed)/\(n.judged) | \(o.linked)/\(o.kept) | \(o.agreed)/\(o.judged) |")
            merge(n, into: &new)
            merge(o, into: &old)
        }
        print("| Word | Meanings | New kept | New judge agrees | Old linked | Old judge agrees |")
        print("| --- | --- | --- | --- | --- | --- |")
        rows.forEach { print($0) }
        print("")
        print("| Path | Sentences kept | Linked | Headword in raw lines | Judge agrees | Empty replies | Failed calls |")
        print("| --- | --- | --- | --- | --- | --- | --- |")
        for (name, t) in [("New (one request per meaning)", new), ("Old (letter in reply)", old)] {
            print("| \(name) | \(t.kept)/\(t.asked) | \(t.pct(t.linked, t.kept)) | \(t.pct(t.rawWithWord, t.raw)) | \(t.pct(t.agreed, t.judged)) | \(t.refusals) | \(t.failedCalls) |")
        }
        print("")
        print("Misses (new):")
        new.misses.prefix(12).forEach { print("- \($0)") }
        print("Misses (old):")
        old.misses.prefix(12).forEach { print("- \($0)") }
        let pass = new.linked == new.kept && new.kept > 0 && Double(new.judged) >= 0.9 * Double(new.kept)
            && Double(new.agreed) >= 0.9 * Double(new.judged)
        print(pass ? "PASS" : "MISSED BAR")
        exit(pass ? 0 : 1)
    }

    static func countRaw(_ reply: String, word: String, into t: inout Tally) {
        for line in reply.components(separatedBy: .newlines) {
            let l = line.trimmingCharacters(in: .whitespaces)
            guard l.count > 8, !l.hasSuffix(":") else { continue }
            t.raw += 1
            if WordForms.contains(word, in: l) { t.rawWithWord += 1 }
        }
    }

    static func judgeOne(_ word: String, _ meanings: [String], _ sentence: String, slot: Int, _ key: String, into t: inout Tally) async {
        guard let reply = await call(judge, MeaningPrompt.instructions,
                                     MeaningPrompt.user(word: word, meanings: meanings, sentence: sentence), key) else {
            t.failedCalls += 1
            t.misses.append("\(word) (\(MeaningPrompt.letter(slot))): judge call failed — \(sentence)")
            return
        }
        guard let pick = MeaningPrompt.parse(reply, meanings: meanings.count) else {
            t.misses.append("\(word) (\(MeaningPrompt.letter(slot))): judge unparsed “\(reply.prefix(40))” — \(sentence)")
            return
        }
        t.judged += 1
        if pick == slot { t.agreed += 1 } else {
            t.misses.append("\(word): asked (\(MeaningPrompt.letter(slot))), judge says (\(MeaningPrompt.letter(pick))) — \(sentence)")
        }
    }

    static func merge(_ a: Tally, into t: inout Tally) {
        t.asked += a.asked; t.kept += a.kept; t.linked += a.linked; t.raw += a.raw; t.rawWithWord += a.rawWithWord
        t.judged += a.judged; t.agreed += a.agreed; t.refusals += a.refusals; t.failedCalls += a.failedCalls
        t.misses += a.misses
    }

    static func call(_ model: String, _ instructions: String, _ prompt: String, _ key: String) async -> String? {
        var req = URLRequest(url: URL(string: "https://api.groq.com/openai/v1/chat/completions")!)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        let body: [String: Any] = ["model": model, "stream": false,
                                   "messages": [["role": "system", "content": instructions], ["role": "user", "content": prompt]]]
        req.httpBody = try? JSONSerialization.data(withJSONObject: body)
        for attempt in 0..<5 {
            try? await Task.sleep(for: .seconds(2))
            guard let (data, response) = try? await URLSession.shared.data(for: req),
                  let http = response as? HTTPURLResponse else { continue }
            if http.statusCode == 429 {
                let wait = Double(http.value(forHTTPHeaderField: "retry-after") ?? "") ?? Double(5 * (attempt + 1))
                try? await Task.sleep(for: .seconds(wait))
                continue
            }
            guard http.statusCode == 200,
                  let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let message = (json["choices"] as? [[String: Any]])?.first?["message"] as? [String: Any],
                  let text = message["content"] as? String else {
                print("call \(model) failed: HTTP \(http.statusCode) \(String(decoding: data.prefix(160), as: UTF8.self))")
                return nil
            }
            return text.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }
}
