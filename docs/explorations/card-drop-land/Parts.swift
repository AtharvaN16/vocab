import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct Parts {
    let out = (ProcessInfo.processInfo.environment["PARTS_OUT"] ?? NSTemporaryDirectory()) + "/"

    func write(_ r: ImageRenderer<some View>, _ name: String) throws {
        try #require(r.uiImage?.pngData()).write(to: URL(fileURLWithPath: out + name + ".png"))
    }
    func save(_ name: String, _ view: some View, scale: CGFloat = 3) throws {
        let r = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, 327 - 64))
        r.scale = scale
        try write(r, name)
    }
    func deck(_ name: String, bare: Bool, flat: Bool) throws {
        PartsMode.bare = bare; PartsMode.flat = flat
        LabStage.opening = PageOpening(); LabStage.it.word = nil
        let box = try VocabStore.inMemory(), c = box.mainContext
        for (i, w) in [("laconic", "Using very few words."), ("halcyon", "Calm and peaceful."), ("ruddy", "Having a healthy red colour."), ("lambent", "Glowing or flickering softly over a surface.")].enumerated() {
            let word = Word(text: w.0, senses: [Sense(partOfSpeech: "Adjective", definition: w.1, examples: [])])
            word.createdAt = Date(timeIntervalSinceNow: Double(i) * 3600 - 90000)
            c.insert(word)
        }
        try c.save()
        let r = ImageRenderer(content: ZStack {
            Theme.page
            DeckView().safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
        }.frame(width: 375, height: 812).clipped().modelContainer(box).environment(\.colorScheme, .dark))
        r.scale = 2.5
        for _ in 0..<16 { _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.025)) }
        try write(r, name)
    }

    @Test func all() throws {
        try deck("deck", bare: false, flat: false)
        try deck("deck-pile", bare: true, flat: false)
        try deck("deck-bare", bare: true, flat: true)
        try save("card", CardFace(title: "lambent", definition: "Glowing or flickering softly over a surface.", surface: false).frame(width: 327, height: 458)
            .background { CardSurface() }.clipShape(Theme.cardShape))
        let rows: [(String, String, Int, CollectionColor)] = [("fav", "Favorites", 3, .orange), ("lit", "Literary", 16, .orange), ("gre", "GRE", 5, .yellow), ("poe", "Poetry", 8, .green),
            ("law", "Law", 12, .blue), ("sea", "Sea words", 7, .teal), ("let", "Letters", 9, .violet), ("odd", "Odd ones", 4, .stone)]
        for (id, name, n, color) in rows {
            for on in [false, true] {
                try save("row-\(id)-\(on ? "on" : "off")", CollectionRow(name: name, count: n + (on ? 1 : 0), favorite: id == "fav", color: color) {
                    Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.title3).foregroundStyle(on ? Color.ink : Color.ink4)
                }.foregroundStyle(Color.ink).frame(width: 327))
            }
        }
        for (id, name, _, _) in rows { try save("toast-\(id)", ToastView(toast: .done("Added to", name), undo: nil, onDismiss: {}).padding(40)) }
        try save("bm-0", CollectMotif(progress: 0, armed: false), scale: 4)
        try save("bm-1", CollectMotif(progress: 1, armed: false), scale: 4)
        try save("bm-2", CollectMotif(progress: 1, armed: true), scale: 4)
    }
}
