import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct EntryShots {
    static let out = (ProcessInfo.processInfo.environment["FILM_OUT"] ?? NSTemporaryDirectory()) + "/"

    @discardableResult
    static func word(_ c: ModelContext, _ text: String, _ defs: [(String, String)], ex: [[String]] = [], syn: [String] = [], ant: [String] = [],
                     origin: String? = nil, roots: [String] = [], age: Double = 0) -> Word {
        let w = Word(text: text, senses: defs.enumerated().map { Sense(partOfSpeech: $0.element.0, definition: $0.element.1, examples: ex.indices.contains($0.offset) ? ex[$0.offset] : []) })
        var k = Curated()
        for (i, d) in defs.enumerated() {
            let s = CuratedSense(partOfSpeech: d.0, definition: d.1)
            k.senses.append(s)
            if ex.indices.contains(i) { k.examples += ex[i].map { CuratedExample(text: $0, senseID: s.id) } }
        }
        w.curated = k
        var d = WordDetails(); d.senseTags = []; d.synonyms = syn; d.antonyms = ant
        w.details = d
        if let origin { w.origin = WordOrigin(text: origin, relatives: roots) }
        w.createdAt = Date(timeIntervalSinceNow: -age * 3600)
        c.insert(w)
        return w
    }
    static func seed(_ c: ModelContext) -> Word {
        word(c, "laconic", [("Adjective", "Using very few words.")], age: 3)
        word(c, "halcyon", [("Adjective", "Calm and peaceful.")], age: 2)
        word(c, "ruddy", [("Adjective", "Having a healthy red colour.")], age: 1)
        let w = word(c, "sanguine", [("Adjective", "Cheerfully hopeful, even when things look bad."), ("Adjective", "Of a deep blood red.")],
             ex: [["She stayed sanguine all through the trial.", "He took a sanguine view of his debts."], ["A sanguine light filled the hall at dusk."]],
             syn: ["hopeful", "buoyant", "optimistic", "assured", "ruddy", "florid", "rosy", "confident"], ant: ["despondent", "gloomy", "pallid", "wan"],
             origin: "From Latin *sanguis*, blood, which was once thought to make people cheerful.", roots: ["sangfroid", "sangria", "consanguinity"])
        try? c.save()
        return w
    }

    static func stage(deck: Bool, _ body: ((String) throws -> Void) throws -> Void) throws {
        LabStage.pile = PileTrack(cards: CardTrack()); LabStage.opening = PageOpening()
        LabStage.pile.cards.step = PilePlan(page: CGSize(width: 375, height: 558), box: CGSize(width: 327, height: 470), texts: []).step
        LabStage.it.word = nil; LabStage.it.down = 0
        let container = try VocabStore.inMemory()
        let word = seed(container.mainContext)
        let r = ImageRenderer(content: AnyView(ZStack {
            Color.black
            if deck {
                DeckView().safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
                LabShade()
                LabPage().safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
            } else {
                WordDetailView(word: word).safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
            }
            LabHand()
        }.frame(width: 375, height: 812).clipped().modelContainer(container).environment(\.colorScheme, .dark)))
        r.scale = 2
        for _ in 0..<16 { _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.025)) }
        try body { name in
            RunLoop.main.run(until: Date().addingTimeInterval(0.004)); _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.002))
            guard let image = r.uiImage else { return }
            let data = name.hasSuffix(".png") ? image.pngData() : image.jpegData(compressionQuality: 0.96)
            try data?.write(to: URL(fileURLWithPath: out + name))
        }
        LabStage.it.word = nil
    }

    final class Script {
        var fired: Set<String> = [], draw: () -> Bool = { true }
        func once(_ key: String, _ t: Double, _ at: Double, _ run: () -> Void) { if t >= at - 0.001, !fired.contains(key) { fired.insert(key); run() } }
    }
    static func ease(_ k: CGFloat) -> CGFloat { let k = min(1, max(0, k)); return k * k * (3 - 2 * k) }
    static func finger(_ t: Double, _ at: Double, _ p: CGPoint) {
        let d = t - at; if d > -0.1, d < 0.32 { LabStage.it.at = p; LabStage.it.down = d < 0.12 ? ease(CGFloat(d + 0.1) / 0.12) : 1 - ease(CGFloat(d - 0.12) / 0.18) }
    }
    static func drag(_ s: Script, _ t: Double, _ at: Double, _ long: Double, _ a: CGPoint, _ b: CGPoint, move: (CGFloat) -> Void, end: () -> Void) {
        let d = t - at
        guard d > -0.12, d < long + 0.24 else { return }
        if d < 0 { LabStage.it.at = a; LabStage.it.down = ease(CGFloat(d + 0.12) / 0.1); return }
        if d <= long {
            let k = ease(CGFloat(d / long)), p = CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
            LabStage.it.at = p; LabStage.it.down = 1; move(p.y - a.y)
        } else {
            s.once("end", t, at + long, end)
            LabStage.it.at = b; LabStage.it.down = 1 - ease(CGFloat(d - long) / 0.2)
        }
    }
    func film(_ name: String, _ seconds: Double, _ script: (Script, Double) -> Void) throws {
        try? FileManager.default.createDirectory(atPath: Self.out + name, withIntermediateDirectories: true)
        try Self.stage(deck: name.hasPrefix("deck")) { shot in
            let s = Script()
            for f in 0..<Int(seconds * 60) {
                script(s, Double(f) / 60)
                LabClock.step(1.0 / 60)
                try shot(name + String(format: "/%04d.jpg", f))
            }
        }
    }

    static let wants = (ProcessInfo.processInfo.environment["PART"] ?? "").split(separator: ",").map(String.init)

    @Test func films() throws {
        try? FileManager.default.createDirectory(atPath: Self.out, withIntermediateDirectories: true)
        for w in Self.wants {
            let bits = w.split(separator: "-").map(String.init)
            LabMode.new = bits.contains("new")
            switch bits[0] {
            case "still":
                try Self.stage(deck: true) { shot in
                    try shot("still-deck.png")
                    LabStage.openTop()
                    print("DECK", LabStage.count, LabStage.opening.origin, LabStage.it.up)
                    for f in 0..<40 { LabClock.step(1.0 / 60); RunLoop.main.run(until: Date().addingTimeInterval(0.01)); if [4, 8, 12, 39].contains(f) { try shot("still-open\(f).png"); print("DECK", f, LabStage.opening.stage, LabStage.opening.open, LabStage.opening.card, LabStage.opening.word) } }
                }
                try Self.stage(deck: false) { shot in
                    try shot("still-page.png")
                    for i in 0..<5 { LabStage.pile.open(i); LabStage.pile.lift.jump(to: 1); try shot("still-o\(i).png"); LabStage.pile.close(); LabStage.pile.lift.jump(to: 0) }
                }
            case "pile": try film(w, 3.4) { s, t in
                let k = LabStage.pile, tap = CGPoint(x: 128, y: 560)
                Self.finger(t, 0.5, tap)
                s.once("open", t, 0.62) { k.open(2) }
                Self.drag(s, t, 1.95, 0.45, CGPoint(x: 188, y: 330), CGPoint(x: 194, y: 330 + 165)) { k.dragBack(max(0, $0 - 12)) } end: { k.letBack(120) }
            }
            case "deck": try film(w, 3.0) { s, t in
                Self.finger(t, 0.5, CGPoint(x: 190, y: 420))
                s.once("open", t, 0.62) {
                    LabStage.openTop()
                    for _ in 0..<40 where LabStage.opening.stage != .flying { _ = s.draw(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
                }
                Self.finger(t, 1.88, CGPoint(x: 42, y: 74))
                s.once("close", t, 2.0) { LabStage.opening.close { LabStage.it.word = nil } }
            }
            default: break
            }
            print("FRAMES", w)
        }
    }
}
