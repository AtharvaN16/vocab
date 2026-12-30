import SwiftData
import SwiftUI
import Testing
import UIKit
@testable import Vocab

private final class CutHost<V: View>: _UIHostingView<V> {
    override var safeAreaInsets: UIEdgeInsets { UIEdgeInsets(top: 44, left: 0, bottom: 34, right: 0) }
}

@MainActor private final class Stage {
    let host: UIView
    let step: () -> Void
    let context: ModelContext
    static let size = CGSize(width: 375, height: 812)
    var last: [UInt8] = []
    var steps: [Int] = []

    init(reduce: Bool) throws {
        context = try makeTestContext()
        let all: [(String, String, String, [String])] = [
            ("limpid", "Clear, transparent or bright.", "Unlike the murky pond behind the village, the lake was ____ and inviting to swimmers.", ["perspicacious", "candid", "limpid", "morose"]),
            ("ubiquitous", "Seeming to be everywhere at once.", "Phones are now so ____ that a quiet café feels strange.", ["indolent", "ubiquitous", "limpid", "morose"]),
            ("coda", "The last part of a piece of music.", "The long symphony ends with a quiet ____ for the strings.", ["coda", "candid", "limpid", "morose"])]
        for (n, a) in all.enumerated() {
            let w = makeWord(a.0, in: context, createdAt: Date(timeIntervalSince1970: 1_760_000_000 - Double(n) * 3600), definition: a.1)
            w.store(QuizQuestion(sentence: a.2, answer: a.0, options: a.3))
        }
        try context.save()
        let h = CutHost(rootView: ZStack { Color.black; DeckView() }.modelContainer(context.container)
            .environment(\.colorScheme, .dark).environment(\._accessibilityReduceMotion, reduce))
        h.frame = CGRect(origin: .zero, size: Self.size); h.layoutIfNeeded()
        host = h
        step = { h._renderForTest(interval: 1.0 / 60) }
    }

    func pixels() -> [UInt8] {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let i = UIGraphicsImageRenderer(size: Self.size, format: f).image { host.layer.render(in: $0.cgContext) }.cgImage!
        var out = [UInt8](repeating: 0, count: 375 * 812)
        let c = CGContext(data: &out, width: 375, height: 812, bitsPerComponent: 8, bytesPerRow: 375, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: 0)!
        c.draw(i, in: CGRect(origin: .zero, size: Self.size))
        return out
    }
    func save(_ name: String) {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        let i = UIGraphicsImageRenderer(size: Self.size, format: f).image { host.layer.render(in: $0.cgContext) }
        try? i.pngData()?.write(to: URL(fileURLWithPath: ProcessInfo.processInfo.environment["FILM_OUT"]! + "/cutq-" + name + ".png"))
    }
    static func off(_ a: [UInt8], _ b: [UInt8]) -> Int { zip(a, b).reduce(0) { $0 + (abs(Int($1.0) - Int($1.1)) > 12 ? 1 : 0) } }
    func go(_ frames: Int, film: String? = nil) {
        for n in 0..<frames {
            step()
            if let film { save(film + String(format: "-%02d", n)) }
        }
    }
    func rest() async { go(12); try? await Task.sleep(for: .milliseconds(450)); go(50); try? await Task.sleep(for: .milliseconds(60)); go(12) }
}

@MainActor @Suite(.serialized) struct CutQuiz {
    enum Act { case open, start, right, wrong, next, tap, stop, wait(Int), pause(Double), settle }

    private func run(_ s: Stage, _ acts: [Act], film: String? = nil) async {
        for (n, a) in acts.enumerated() {
            switch a {
            case .open: LabHook.open()
            case .start: LabHook.start()
            case .right: LabHook.answer(true)
            case .wrong: LabHook.answer(false)
            case .next: LabHook.next()
            case .tap: LabHook.tap()
            case .stop: LabHook.stop()
            case .wait(let f): s.go(f, film: film.map { "\($0)-\(n)" })
            case .pause(let t): try? await Task.sleep(for: .seconds(t))
            case .settle: await s.rest()
            }
        }
    }

    @Test func cuts() async throws {
        let part = ProcessInfo.processInfo.environment["FILM_PART"]!
        let reduce = part == "r"
        let q: [Act] = [.settle, .start, .settle]
        if part == "n" || part == "o" {
            let r = part == "o"
            let last: [Act] = q + [.right, .settle, .next, .settle, .right, .settle, .next, .settle, .right, .settle]
            let runs: [(String, [Act], [(Int, Act)])] = [
                ("answer uncut", q, [(0, .wrong)]),
                ("next at 30%", q, [(0, .wrong), (5, .next)]),
                ("next at 70%", q, [(0, .wrong), (13, .next)]),
                ("answer at 30% of turn", q + [.right, .settle], [(0, .next), (5, .wrong)]),
                ("close at 70% of turn", q + [.right, .settle], [(0, .next), (13, .stop)]),
                ("results", last, [(0, .next)]),
                ("open cut twice", [.settle], [(0, .open), (6, .stop), (12, .open)])]
            for (k, c) in runs.enumerated() {
                let s = try Stage(reduce: r); await run(s, c.1)
                var old = s.pixels(), line: [String] = []
                for n in 0..<26 {
                    if let a = c.2.first(where: { $0.0 == n }) { await run(s, [a.1]); line.append("|") }
                    s.go(1); let now = s.pixels()
                    line.append(String(format: "%.1f", Double(zip(old, now).reduce(0) { $0 + abs(Int($1.0) - Int($1.1)) }) / Double(old.count)))
                    old = now; s.save("\(part)\(k)-" + String(format: "%02d", n))
                }
                print("CUT JUMP \(part) \(c.0):", line.joined(separator: " "))
            }
            print("FILMED"); return
        }
        let refs: [String: [Act]] = [
            "deck": [.settle],
            "q1": q,
            "q1right": q + [.right, .settle],
            "q2": q + [.right, .settle, .next, .settle],
            "q2right": q + [.right, .settle, .next, .settle, .right, .settle],
            "results": q + [.right, .settle, .next, .settle, .right, .settle, .next, .settle, .right, .settle, .next, .settle]]
        var shots: [String: [UInt8]] = [:], states: [String: String] = [:]
        for (name, acts) in refs {
            let s = try Stage(reduce: reduce); await run(s, acts); shots[name] = s.pixels(); states[name] = LabHook.state(); s.save("\(part)-ref-\(name)")
        }
        let last: [Act] = q + [.right, .settle, .next, .settle, .right, .settle, .next, .settle, .right, .settle]
        var cases: [(String, String, [Act])] = [
            ("next at 30% of the answer", "q2", q + [.right, .wait(5), .next, .settle]),
            ("next at 70% of the answer", "q2", q + [.right, .wait(13), .next, .settle]),
            ("answer at 30% of the turn", "q2right", q + [.right, .settle, .next, .wait(5), .right, .settle]),
            ("answer at 70% of the turn", "q2right", q + [.right, .settle, .next, .wait(13), .right, .settle]),
            ("close at 30% of the answer", "deck", q + [.right, .wait(5), .stop, .settle]),
            ("close at 70% of the turn", "deck", q + [.right, .settle, .next, .wait(13), .stop, .settle]),
            ("close at 30% of the results", "deck", last + [.next, .wait(5), .stop, .settle]),
            ("close at 70% of the results", "deck", last + [.next, .wait(13), .stop, .settle]),
            ("close at 30% of the opening", "deck", [.settle, .open, .wait(5), .stop, .settle]),
            ("close at 70% of the opening", "deck", [.settle, .open, .wait(20), .stop, .settle]),
            ("open at 30% of the closing", "q1", q + [.stop, .wait(5), .open, .settle]),
            ("open at 70% of the closing", "q1", q + [.stop, .wait(14), .open, .settle]),
            ("five toggles, ends open", "q1", [.settle, .open, .wait(6), .stop, .wait(6), .open, .wait(6), .stop, .wait(6), .open, .settle]),
            ("six toggles, ends closed", "deck", [.settle, .open, .wait(6), .stop, .wait(6), .open, .wait(6), .stop, .wait(6), .open, .wait(6), .stop, .settle]),
            ("three answers in a second", "results", q + [.right, .wait(6), .next, .wait(6), .right, .wait(6), .next, .wait(6), .right, .wait(6), .next, .settle]),
            ("next pressed twice", "q2", q + [.right, .settle, .next, .next, .wait(3), .next, .settle]),
            ("double tap on an answer", "q1right", q + [.right, .tap, .wait(2), .tap, .settle]),
            ("tap after the answer has settled", "q2", q + [.right, .settle, .tap, .settle]),
        ]
        if part == "k" { cases = Array(cases.prefix(9)) } else if part == "m" { cases = Array(cases.dropFirst(9)) }
        for (n, c) in cases.enumerated() {
            let s = try Stage(reduce: reduce)
            await run(s, c.2)
            let d = Stage.off(s.pixels(), shots[c.1]!)
            let ok = d < 60 && LabHook.state() == states[c.1]!
            print("CUT \(part) \(ok ? "same " : "OTHER") \(c.0) -> \(c.1): \(d) px differ, \(LabHook.state())")
            if !ok { s.save("\(part)-bad-\(n)") }
        }
        print("FILMED")
    }
}
