import CoreText
import SwiftData
import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    let out = ProcessInfo.processInfo.environment["CARD_OPEN_OUT"]!
    let size = CGSize(width: 327, height: 327 * 1.4)
    let screen = CGSize(width: 375, height: 812)

    func write(_ name: String, crop: Bool = false, _ view: some View) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, 263))
        renderer.scale = 3
        let image = try #require(renderer.uiImage?.cgImage)
        let box = crop ? Self.ink(image) : CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard !box.isEmpty, let cut = image.cropping(to: box) else { return }
        Self.rects[name] = [box.minX / 3, box.minY / 3, box.width / 3, box.height / 3].map(Double.init)
        try #require(UIImage(cgImage: cut).pngData()).write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    }

    static var rects: [String: [Double]] = [:]

    static func ink(_ image: CGImage) -> CGRect {
        let w = image.width, h = image.height
        var px = [UInt8](repeating: 0, count: w * h)
        let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                            bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        var x0 = w, y0 = h, x1 = -1, y1 = -1
        for y in 0..<h { for x in 0..<w where px[y * w + x] > 0 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
        return x1 < 0 ? .zero : CGRect(x: x0, y: y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }

    func svg(_ path: Path) -> String {
        var d = ""
        func p(_ q: CGPoint) -> String { String(format: "%.3f %.3f", q.x, q.y) }
        path.forEach {
            switch $0 {
            case .move(let a): d += "M\(p(a))"
            case .line(let a): d += "L\(p(a))"
            case .quadCurve(let a, let c): d += "Q\(p(c)) \(p(a))"
            case .curve(let a, let c, let e): d += "C\(p(c)) \(p(e)) \(p(a))"
            case .closeSubpath: d += "Z"
            }
        }
        return d
    }

    func glyphs(_ text: String, size: CGFloat) -> String {
        let font = UIFont.systemFont(ofSize: size, weight: .heavy)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, .kern: -1.1]))
        var items: [String] = []
        for run in CTLineGetGlyphRuns(line) as! [CTRun] {
            let n = CTRunGetGlyphCount(run)
            var ids = [CGGlyph](repeating: 0, count: n), at = [CGPoint](repeating: .zero, count: n)
            CTRunGetGlyphs(run, CFRange(location: 0, length: n), &ids)
            CTRunGetPositions(run, CFRange(location: 0, length: n), &at)
            let ct = unsafeBitCast(CFDictionaryGetValue(CTRunGetAttributes(run), Unmanaged.passUnretained(kCTFontAttributeName).toOpaque()), to: CTFont.self)
            for i in 0..<n {
                var flip = CGAffineTransform(scaleX: 1, y: -1)
                let path = CTFontCreatePathForGlyph(ct, ids[i], &flip).map { svg(Path($0)) } ?? ""
                items.append(String(format: "{\"x\":%.3f,\"d\":\"%@\"}", at[i].x, path))
            }
        }
        return "[" + items.joined(separator: ",") + "]"
    }

    func word(in context: ModelContext) -> Word {
        let defs = ["Brushing or flickering gently over a surface.", "Softly bright; glowing without heat."]
        let examples = [["Lambent flames played along the dry logs.", "The candles threw a lambent light on the old walls."],
                        ["A lambent moon hung over the bay."]]
        let w = Word(text: "lambent", senses: zip(defs, examples).map { Sense(partOfSpeech: "Adjective", definition: $0, examples: $1) })
        var c = Curated()
        for (d, e) in zip(defs, examples) {
            let s = CuratedSense(partOfSpeech: "Adjective", definition: d)
            c.senses.append(s)
            c.examples += e.map { CuratedExample(text: $0, senseID: s.id) }
        }
        w.curated = c
        var d = WordDetails()
        d.synonyms = ["glowing", "luminous", "radiant", "flickering", "lucent", "soft"]
        d.antonyms = ["dull", "harsh", "glaring", "dim"]
        d.senseTags = []
        w.details = d
        w.origin = WordOrigin(text: "From Latin *lambere*, to lick, as a low flame seems to lick what it touches.", relatives: ["lambency"])
        context.insert(w)
        for t in ["luminous", "harsh"] {
            context.insert(Word(text: t, senses: [Sense(partOfSpeech: "Adjective", definition: "Saved.", examples: [])]))
        }
        try? context.save()
        return w
    }

    func page(_ name: String, section: String = "meaning", slot: Int = 0, only: Set<String> = []) throws {
        let container = try VocabStore.inMemory()
        let w = word(in: container.mainContext)
        Mock.section = section
        Mock.only = only
        Mock.track = CardTrack()
        Mock.track.fit(count: 4, pages: 2)
        Mock.track.jump(to: slot)
        try write(name, crop: !only.isEmpty, WordDetailView(word: w)
            .safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
            .frame(width: screen.width, height: screen.height).modelContainer(container))
        Mock.only = []
    }

    func stage(_ name: String, _ x: CGFloat, _ y: CGFloat, _ view: some View) throws {
        try write(name, crop: true, ZStack(alignment: .topLeading) { Color.clear; view.offset(x: x, y: y) }
            .frame(width: screen.width, height: screen.height))
    }

    @Test func parts() throws {
        let card = Theme.cardShape.path(in: CGRect(origin: .zero, size: size))
        let rest = Theme.cardShape.path(in: CGRect(x: 0, y: 0, width: 327, height: 470))
        let json = "{\"card\":\"\(svg(card))\",\"page\":\"\(svg(rest))\",\"w44\":\(glyphs("Lambent", size: 44)),\"w40\":\(glyphs("Lambent", size: 40))}"
        try json.write(toFile: out + "/paths.json", atomically: true, encoding: .utf8)

        try stage("d-lead", 20, 52, CircleKey { DeckLeadGlyph(back: false) })
        try stage("d-plus", 307, 52, CircleKey(inked: 1) { PlusCloseGlyph(morph: 0) })
        try stage("d-title", 0, 52, Text("All words").font(.system(size: WordFanOverlay.titleSize, weight: .bold)).foregroundStyle(.ink)
            .frame(width: 375, height: 48))
        try stage("d-cards", 20, 710, DeckKey { CardsCrossGlyph(cross: 0) }.foregroundStyle(.ink))
        try stage("d-shuffle", 123.5, 706, ShuffleGlyph().foregroundStyle(.ink)
            .frame(width: DeckKeys.shuffle.width, height: DeckKeys.shuffle.height).background(Theme.control, in: Capsule()))
        try stage("d-study", 299, 710, PracticeKey().foregroundStyle(.ink))

        func framed(_ view: some View) -> some View { view.frame(width: size.width, height: size.height).padding(24) }
        try write("grain", CardSurface().frame(width: size.width, height: size.height))
        try write("cast", framed(CardSurface().clipShape(Theme.cardShape).background { CardCast() }))
        try write("light", CardLightPool(live: false).frame(width: size.width, height: size.height))
        try write("near", framed(Theme.cardShape.fill(Theme.stackNear).modifier(PileCast())))
        try write("far", framed(Theme.cardShape.fill(Theme.stackFar).modifier(PileCast())))
        let container = try VocabStore.inMemory()
        let w = word(in: container.mainContext)
        for (name, part) in [("c-text", CardFacePart.text), ("c-meaning", .meaning)] {
            try write(name, crop: true, CardFace(word: w, surface: false).environment(\.cardFacePart, part)
                .frame(width: size.width, height: size.height).modelContainer(container))
        }
        try write("c-heart", CardHeart(size: 44, arriving: false).frame(width: 44, height: 44))

        try page("p-full")
        for part in ["bg", "x", "ask", "save", "edit", "word", "speaker", "plate", "top", "foot", "dots", "tile", "tab0", "tab1", "tab2", "tab3"] {
            try page("p-" + part, only: [part])
        }
        for (i, id) in ["synonyms", "antonyms", "origin"].enumerated() {
            try page("s-\(id)", section: id, slot: i + 1, only: ["plate", "top", "foot"])
            try page("s-\(id)-full", section: id, slot: i + 1)
        }
        try JSONSerialization.data(withJSONObject: Self.rects, options: [.sortedKeys, .prettyPrinted])
            .write(to: URL(fileURLWithPath: out + "/rects.json"))
    }
}
