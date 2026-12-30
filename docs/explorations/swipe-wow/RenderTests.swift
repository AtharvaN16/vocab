import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    let out = ProcessInfo.processInfo.environment["WOW_OUT"]!
    let size = CGSize(width: 327, height: 327 * 1.4)
    let words = [("Lambent", "Brushing or flickering gently over a surface."),
                 ("Aplomb", "Self-confidence; poise; composure."),
                 ("Petrichor", "The smell of earth after rain."),
                 ("Halcyon", "Calm and peaceful, often of a time past."),
                 ("Laconic", "Using very few words."),
                 ("Susurrus", "A soft murmuring or rustling sound."),
                 ("Pellucid", "Translucently clear in meaning or style."),
                 ("Ephemeral", "Lasting for a very short time."),
                 ("Precarious", "Not held securely; likely to fall."),
                 ("Sonorous", "Deep, full and rich in sound."),
                 ("Limpid", "Clear and calm; easy to see through."),
                 ("Reticent", "Slow to share thoughts or feelings."),
                 ("Gossamer", "Very light, thin and delicate."),
                 ("Languid", "Slow and relaxed, with little energy."),
                 ("Verdant", "Green with grass or growing plants."),
                 ("Sanguine", "Hopeful, even in a hard situation."),
                 ("Nascent", "Just starting to exist or grow."),
                 ("Ineffable", "Too great to put into words."),
                 ("Zenith", "The highest point."),
                 ("Taciturn", "Saying very little; reserved.")]

    func save(_ name: String, _ view: some View) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, 263))
        renderer.scale = 2
        let image = try #require(renderer.uiImage)
        try #require(image.pngData()).write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    }

    @Test func parts() throws {
        for (i, w) in words.enumerated() {
            try save("text-\(i)", CardFace(title: w.0, definition: w.1, surface: false, favorited: i == 1)
                .frame(width: size.width, height: size.height))
        }
    }
}
