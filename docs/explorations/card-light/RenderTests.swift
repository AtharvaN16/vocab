import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    let out = ProcessInfo.processInfo.environment["CARD_LIGHT_OUT"]!
    let size = CGSize(width: 327, height: 327 * 1.4)
    let words = [("Lambent", "Brushing or flickering gently over a surface."),
                 ("Aplomb", "Self-confidence; poise; composure."),
                 ("Petrichor", "The smell of earth after rain."),
                 ("Halcyon", "Calm and peaceful, often of a time past."),
                 ("Laconic", "Using very few words."),
                 ("Susurrus", "A soft murmuring or rustling sound."),
                 ("Pellucid", "Translucently clear in meaning or style.")]

    func save(_ name: String, _ view: some View) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, 263))
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        try #require(image.pngData()).write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    }

    func card(_ view: some View) -> some View { view.frame(width: size.width, height: size.height).padding(12) }

    func svg(_ path: Path) -> String {
        var d = ""
        func p(_ q: CGPoint) -> String { String(format: "%.2f %.2f", q.x, q.y) }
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

    @Test func parts() throws {
        let rect = CGRect(origin: .zero, size: size)
        try "{\"card\":\"\(svg(Theme.cardShape.path(in: rect)))\",\"rim\":\"\(svg(Theme.cardShape.inset(by: 0.5).path(in: rect)))\"}"
            .write(toFile: out + "/paths.json", atomically: true, encoding: .utf8)
        try save("screen", screen)
        try save("base", card(CardSurface().clipShape(Theme.cardShape).background { CardCast() }))
        try save("near", card(Theme.cardShape.fill(Theme.stackNear).modifier(PileCast())))
        try save("far", card(Theme.cardShape.fill(Theme.stackFar).modifier(PileCast())))
        for (i, w) in words.enumerated() {
            try save("text-\(i)", CardFace(title: w.0, definition: w.1, surface: false, favorited: i == 1)
                .frame(width: size.width, height: size.height))
        }
        for (name, drag, boost) in [("rest", 0.0, 1.0), ("left", -114.45, 1), ("right", 114.45, 1), ("left3", -114.45, 3)] {
            MockLight.drag = drag
            MockLight.boost = boost
            try save("ref-" + name, card(CardFace(title: words[1].0, definition: words[1].1, restingLight: true, favorited: true)
                .background { CardCast() }).background(Theme.page))
        }
    }

    var screen: some View {
        ZStack(alignment: .topLeading) {
            Theme.page
            CircleKey { DeckLeadGlyph(back: false) }.offset(x: 20, y: 52)
            CircleKey(inked: 1) { PlusCloseGlyph(morph: 0) }.offset(x: 307, y: 52)
            Text("All words").font(.system(size: WordFanOverlay.titleSize, weight: .bold)).foregroundStyle(.ink)
                .frame(width: 375, height: 48).offset(y: 52)
            DeckKey { CardsCrossGlyph(cross: 0) }.foregroundStyle(.ink).offset(x: 20, y: 710)
            ShuffleGlyph().foregroundStyle(.ink)
                .frame(width: DeckKeys.shuffle.width, height: DeckKeys.shuffle.height)
                .background(Theme.control, in: Capsule()).offset(x: 123.5, y: 706)
            PracticeKey().foregroundStyle(.ink).offset(x: 299, y: 710)
        }
        .frame(width: 375, height: 812)
    }
}
