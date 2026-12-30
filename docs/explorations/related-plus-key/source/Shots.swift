import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct Shots {
    static let out = (ProcessInfo.processInfo.environment["FILM_OUT"] ?? NSTemporaryDirectory()) + "/"
    static let part = ProcessInfo.processInfo.environment["PART"] ?? "stills"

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

    static func render(_ view: some View, _ container: ModelContainer, opaque: Bool) -> ImageRenderer<AnyView> {
        let r = ImageRenderer(content: AnyView(ZStack {
            if opaque { Color.black }
            view.safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
        }.frame(width: 375, height: 812).clipped().modelContainer(container).environment(\.colorScheme, .dark)))
        r.scale = 2
        r.isOpaque = opaque
        for _ in 0..<16 { _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.025)) }
        return r
    }
    static func shot(_ r: ImageRenderer<AnyView>, _ name: String) throws {
        RunLoop.main.run(until: Date().addingTimeInterval(0.01)); _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.005))
        try r.uiImage?.pngData()?.write(to: URL(fileURLWithPath: out + name))
    }

    static func spring(_ d: Double, _ b: Double, _ t: Double) -> Double {
        if t <= 0 { return 0 }
        let w = 2 * Double.pi / d, z = 1 - b
        if z >= 1 { return 1 - (1 + w * t) * exp(-w * t) }
        let wd = w * (1 - z * z).squareRoot()
        return 1 - exp(-z * w * t) * (cos(wd * t) + z * w / wd * sin(wd * t))
    }

    @Test func shots() throws {
        try? FileManager.default.createDirectory(atPath: Self.out, withIntermediateDirectories: true)
        Lab.pile = PileTrack(cards: CardTrack())
        Lab.pile.cards.step = PilePlan(page: CGSize(width: 375, height: 558), box: CGSize(width: 327, height: 470), texts: []).step
        let container = try VocabStore.inMemory()
        let word = Self.seed(container.mainContext)
        if Self.part == "stills" {
            let r = Self.render(WordDetailView(word: word), container, opaque: true)
            try Self.shot(r, "page.png")
            for i in 0..<5 { Lab.pile.open(i); Lab.pile.lift.jump(to: 1); try Self.shot(r, "o\(i).png"); Lab.pile.close(); Lab.pile.lift.jump(to: 0) }
            let s = Self.render(SearchWordStage(pick: SearchPick(text: "buoyant"), onAsk: { _ in }, onDone: {}), container, opaque: false)
            try Self.shot(s, "sheet.png")
            Lab.it.added = true
            let a = Self.render(SearchWordStage(pick: SearchPick(text: "buoyant"), onAsk: { _ in }, onDone: {}), container, opaque: false)
            try Self.shot(a, "sheet-added.png")
            Lab.it.added = false
            let t = Self.render(LabToast().frame(maxWidth: .infinity, maxHeight: .infinity), container, opaque: false)
            try Self.shot(t, "toast.png")
            let q = Self.render(LabPill(), container, opaque: false)
            try Self.shot(q, "pill.png")
        } else if let i = Int(Self.part) {
            let r = Self.render(WordDetailView(word: word), container, opaque: true)
            Lab.pile.open(i); Lab.pile.lift.jump(to: 1)
            try Self.shot(r, "page.png")
            Lab.it.hide = Lab.target; try Self.shot(r, "hide.png"); Lab.it.hide = nil
            for k in 0...10 { Lab.it.fill = 0; Lab.it.kept = 0; Lab.it.press = CGFloat(k) / 10; try Self.shot(r, String(format: "press-%02d.png", k)) }
            Lab.it.press = 0
            for f in 0..<60 {
                let t = Double(f) / 60, up = 0.1
                Lab.it.fill = 0
                Lab.it.press = t < up ? Self.spring(0.12, 0, t) : (1 - Self.spring(0.2, 0, t - up)) * Self.spring(0.12, 0, up)
                Lab.it.morph = Self.spring(0.35, 0.2, t - up)
                Lab.it.lit = min(1, Self.spring(0.3, 0, t - up))
                Lab.it.kept = min(1, Self.spring(0.3, 0, t - up - 0.4))
                try Self.shot(r, String(format: "tap-%02d.png", f))
            }
            Lab.it.press = 0; Lab.it.morph = 0; Lab.it.lit = 0
            for k in 0...20 { Lab.it.fill = CGFloat(k) / 20; Lab.it.kept = 0; try Self.shot(r, String(format: "sweep-%02d.png", k)) }
            for k in 0...20 { Lab.it.fill = 1; Lab.it.kept = CGFloat(k) / 20; try Self.shot(r, String(format: "settle-%02d.png", k)) }
        }
    }
}
