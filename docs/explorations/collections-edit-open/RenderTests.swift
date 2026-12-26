import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) final class RenderTests {
    let out = ProcessInfo.processInfo.environment["WOW_OUT"]!
    var sizes: [String: [Double]] = [:]

    func save(_ name: String, _ view: some View) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark))
        renderer.scale = 3
        let image = try #require(renderer.uiImage)
        sizes[name] = [Double(image.size.width), Double(image.size.height)]
        try #require(image.pngData()).write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    }

    struct Tile { let id: String, name: String, count: Int, icon: StackTile.Icon, minis: [(String, String)] }

    let tiles: [Tile] = [
        Tile(id: "all", name: "All words", count: 128, icon: .motif(.allWords), minis: [("Halcyon", "Calm, peaceful and happy."), ("Lambent", "Softly glowing or flickering."), ("Sanguine", "Cheerfully hopeful, even when things look bad."), ("Laconic", "Using very few words.")]),
        Tile(id: "fav", name: "Favorites", count: 14, icon: .motif(.favorites), minis: [("Petrichor", "The smell of earth after rain."), ("Aplomb", "Calm confidence under pressure."), ("Limerence", "The state of being in love."), ("Sonder", "Seeing that each stranger has a full life.")]),
        Tile(id: "de", name: Language.german.deckName, count: 24, icon: .flag(.german), minis: [("Fernweh", "A longing for far places"), ("Gem\u{FC}tlich", "Cosy, friendly"), ("Heimat", "Home, homeland"), ("Zeitgeist", "Spirit of the age")]),
        Tile(id: "es", name: Language.spanish.deckName, count: 31, icon: .flag(.spanish), minis: [("Sobremesa", "Talk after a meal"), ("Madrugada", "The hours before dawn"), ("Luz", "Light"), ("Casa", "House")]),
        Tile(id: "guide", name: DeckScope.lessons.title, count: LessonCards.words.count, icon: .guide, minis: LessonCards.words.prefix(4).map { ($0.title, $0.primaryDefinition ?? "") }),
        Tile(id: "c0", name: "Rhetoric", count: 9, icon: .mark(.blue), minis: [("Anaphora", "Repeating a word at the start of lines."), ("Litotes", "Understatement by denying the opposite."), ("Zeugma", "One word applied to two others."), ("Chiasmus", "A reversal in the order of words.")]),
        Tile(id: "c1", name: "Poetry", count: 12, icon: .mark(.green), minis: [("Lilt", "A gentle rise and fall in the voice."), ("Plangent", "Loud, deep and mournful in sound."), ("Gossamer", "Very light, thin and delicate."), ("Susurrus", "A soft murmuring or rustling.")]),
        Tile(id: "c2", name: "Philosophy", count: 6, icon: .mark(.violet), minis: [("Telos", "An ultimate aim or purpose."), ("Qualia", "How an experience feels from inside."), ("Aporia", "A state of puzzled doubt."), ("Praxis", "Practice, as distinct from theory.")]),
        Tile(id: "c3", name: "Travel", count: 4, icon: .mark(.teal), minis: [("Peripatetic", "Travelling from place to place."), ("Sojourn", "A temporary stay."), ("Wanderlust", "A strong wish to travel."), ("Hiraeth", "Longing for a home you can't return to.")]),
        Tile(id: "c4", name: "Science", count: 7, icon: .mark(.orange), minis: [("Entropy", "A gradual decline into disorder."), ("Isotope", "A form of an element."), ("Albedo", "How much light a surface reflects."), ("Catalyst", "Something that speeds up change.")]),
        Tile(id: "c5", name: "Law", count: 11, icon: .mark(.stone), minis: [("Tort", "A wrong that leads to a claim."), ("Estoppel", "A bar on denying an earlier claim."), ("Lien", "A right to hold property for a debt."), ("Moot", "Open to argument.")]),
    ]

    @Test func parts() throws {
        for t in tiles {
            try save("icon-" + t.id, StackTileIcon(icon: t.icon, size: StackMetrics.titleIconSize))
            try save("name-" + t.id, Text(t.name).font(StackMetrics.titleFont).foregroundStyle(Color.ink).fixedSize())
            try save("count-" + t.id, Text(t.count.formatted()).monospacedDigit().font(StackMetrics.titleFont).foregroundStyle(Color.ink4).fixedSize())
            for (i, m) in t.minis.enumerated() {
                try save("mini-\(t.id)-\(i)", MiniCard(mini: StackMini(word: m.0, meaning: m.1)).padding(14))
            }
            guard t.id.hasPrefix("c") else { continue }
            try save("row-" + t.id, Text(t.name).font(StackMetrics.editNameFont).foregroundStyle(Color.ink).fixedSize())
        }
        try save("grip", GripDots().foregroundStyle(Color.ink4))
        try save("trash", Image(systemName: "trash.fill").font(.body).foregroundStyle(Color.ink3).frame(width: 44, height: 44))
        try save("t-browse", Text("Collections").font(.system(size: WordFanOverlay.titleSize, weight: .bold)).foregroundStyle(Color.ink).fixedSize())
        try save("t-edit", Text("Edit").font(.system(size: WordFanOverlay.titleSize, weight: .bold)).foregroundStyle(Color.ink).fixedSize())
        try save("k-close", CircleKey { PlusCloseGlyph(morph: 1) })
        try save("g-pencil", FilledIcon(glyph: EditIcon(), lineWidth: 2).frame(width: 18, height: 18).foregroundStyle(Color.ink).padding(6))
        try save("g-check", Image(systemName: "checkmark").font(.system(size: 17, weight: Theme.glyphWeight)).foregroundStyle(Theme.page).padding(6))
        try save("new", Button {} label: {
            Label("New collection", systemImage: "plus").font(.headline).foregroundStyle(.ink).frame(width: 327, height: 56)
        }.buttonStyle(RaisedButtonStyle(shape: Capsule())).padding(20))
        let ink = [Color.ink, .ink2, .ink3, .ink4].map { Double($0.resolve(in: { var e = EnvironmentValues(); e.colorScheme = .dark; return e }()).red) }
        sizes["ink"] = ink
        sizes["h"] = [Double(StackMetrics.browseHeight), Double(StackMetrics.cardsTop), Double(StackMetrics.listTop), Double(MiniFan.height)]
        try JSONEncoder().encode(sizes).write(to: URL(fileURLWithPath: out + "/size.json"))
    }
}
