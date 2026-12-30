import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct PartsShots {
    static let out = (ProcessInfo.processInfo.environment["FILM_OUT"] ?? NSTemporaryDirectory()) + "/"
    static func part(_ name: String, _ size: CGSize, pad: CGFloat = 60, scale: CGFloat = 2, _ view: some View) throws {
        let r = ImageRenderer(content: view.frame(width: size.width, height: size.height, alignment: .topLeading).padding(pad).environment(\.colorScheme, .dark))
        r.scale = scale; r.isOpaque = false
        for _ in 0..<8 { _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
        try r.uiImage?.pngData()?.write(to: URL(fileURLWithPath: out + name + ".png"))
    }

    @Test func parts() throws {
        try? FileManager.default.createDirectory(atPath: Self.out, withIntermediateDirectories: true)
        var info: [String] = []
        func rect(_ r: CGRect) -> String { "[\(r.minX), \(r.minY), \(r.width), \(r.height)]" }
        LabParts.card = true; LabParts.pile = true; LabParts.white = false
        try EntryShots.stage(deck: true) { shot in
            try shot("deck.png")
            LabParts.card = false; RunLoop.main.run(until: Date().addingTimeInterval(0.02))
        }
        for (name, pile) in [("deck-pile", true), ("deck-bare", false)] {
            LabParts.card = false; LabParts.pile = pile
            try EntryShots.stage(deck: true) { shot in try shot(name + ".png") }
        }
        LabParts.card = true; LabParts.pile = true
        try EntryShots.stage(deck: true) { shot in
            LabStage.openTop()
            for _ in 0..<60 { LabClock.step(1.0 / 60); RunLoop.main.run(until: Date().addingTimeInterval(0.01)); try shot("tmp.png") }
            let o = LabStage.opening
            info.append("\"deck\": \(rect(o.origin.card)), \"land\": \(rect(o.card)), \"word\": \(rect(o.word)), \"rise\": \(o.rise), \"growth\": \(o.growth), \"slide\": \(o.slide), \"scale\": \(o.scale), \"lean\": \(o.lean), \"title\": \(o.origin.titleSize ?? 0)")
            try shot("opened.png")
        }
        try EntryShots.stage(deck: false) { shot in
            try shot("page.png")
            let k = LabStage.pile, plan = LabParts.plan!, above = k.first.midY - plan.rest(0).middle.y
            let n = LabParts.copies.count
            info.append("\"above\": \(above), \"box\": [\(plan.box.width), \(plan.box.height)], \"rests\": [" + (0..<n).map { let r = plan.rest($0); return "[\(r.middle.x), \(r.middle.y + above), \(r.lean)]" }.joined(separator: ", ") + "]")
        }
        for (name, pile, white) in [("page-bare", false, false), ("page-white", false, true)] {
            LabParts.pile = pile; LabParts.white = white
            try EntryShots.stage(deck: false) { shot in try shot(name + ".png") }
        }
        LabParts.pile = true; LabParts.white = false
        let box = LabParts.plan!.box, deck = CGSize(width: 327, height: 458)
        try Self.part("small", box, ZStack {
            Theme.cardShape.fill(Theme.tabCard).shadow(color: .black.opacity(0.35), radius: 20, y: 10)
            CardSurface(paper: .pile).clipShape(Theme.cardShape)
        })
        try Self.part("big", deck, ZStack {
            Theme.cardShape.fill(Theme.card).modifier(PileCast())
            ZStack { CardSurface(); CardLightPool() }.clipShape(Theme.cardShape)
        })
        for (i, view) in LabParts.copies { try Self.part("copy\(i)", box, pad: 0, view) }
        let container = try VocabStore.inMemory(), word = EntryShots.seed(container.mainContext)
        try Self.part("face", deck, pad: 0, CardFace(word: word, surface: false).environment(\.cardFacePart, .text).modelContainer(container))
        try Self.part("meaning", deck, pad: 0, CardFace(word: word, surface: false).environment(\.cardFacePart, .meaning).modelContainer(container))
        info.append("\"deckTop\": \(CardTitle.definitionTop), \"line\": [\(UIFont.systemFont(ofSize: 30, weight: .semibold).lineHeight), \(UIFont.systemFont(ofSize: 28, weight: .semibold).lineHeight)]")
        try ("{" + info.joined(separator: ", ") + "}").write(toFile: Self.out + "info.json", atomically: true, encoding: .utf8)
    }
}
