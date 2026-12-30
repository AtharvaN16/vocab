import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) final class RenderTests {
    let out = ProcessInfo.processInfo.environment["WOW_OUT"]!
    let card = MiniFan.fullCard

    func save(_ name: String, _ view: some View, scale: CGFloat = 1.4) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, card.width - 64))
        renderer.scale = scale
        let image = try #require(renderer.uiImage)
        try #require(image.pngData()).write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    }

    @Test func parts() throws {
        let words = try JSONDecoder().decode([String: [[String]]].self, from: Data(contentsOf: URL(fileURLWithPath: out + "/../words.json")))
        try save("surface", CardSurface().frame(width: card.width, height: card.height).clipShape(Theme.cardShape))
        try save("shape", Color.white.frame(width: card.width, height: card.height).clipShape(Theme.cardShape))
        for (set, list) in words {
            for (i, w) in list.enumerated() {
                try save("\(set)-\(i)", CardFace(title: w[0], definition: w[1], surface: false).frame(width: card.width, height: card.height))
            }
        }
        try save("skeleton", CardFace(title: " ", definition: nil, loading: 1, surface: false).frame(width: card.width, height: card.height))
        for (name, symbol) in [("undo", "arrow.uturn.backward"), ("plus", "plus"), ("x", "xmark")] {
            try save("g-" + name, Image(systemName: symbol).font(.system(size: 20, weight: Theme.glyphWeight)).foregroundStyle(Color.ink).frame(width: 36, height: 36), scale: 3)
        }
        try save("k-disc", CircleKey { Color.clear.frame(width: 4, height: 4) }, scale: 3)
    }
}
