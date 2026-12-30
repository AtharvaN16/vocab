import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) final class RenderTests {
    let out = ProcessInfo.processInfo.environment["WOW_OUT"]!
    let card = MiniFan.fullCard

    func save(_ name: String, _ view: some View, scale: CGFloat = 1.6) throws {
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .dark).environment(\.cardTitleHint, card.width - 64))
        renderer.scale = scale
        let image = try #require(renderer.uiImage)
        try #require(image.pngData()).write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    }

    @Test func parts() throws {
        let words = try JSONDecoder().decode([[String]].self, from: Data(contentsOf: URL(fileURLWithPath: out + "/../words.json")))
        for (i, w) in words.enumerated() {
            try save("w-\(i)", CardFace(title: w[0], definition: w[1], surface: false).frame(width: card.width, height: card.height)
                .background { CardSurface() }.clipShape(Theme.cardShape))
        }
        try save("g-close", PlusCloseGlyph(morph: 1).foregroundStyle(Color.ink).frame(width: 36, height: 36), scale: 4)
        try save("g-edit", FilledIcon(glyph: EditIcon(), lineWidth: 2.4).frame(width: 22, height: 22).foregroundStyle(Color.ink).frame(width: 36, height: 36), scale: 4)
        try save("g-undo", Image(systemName: "arrow.uturn.backward").font(.system(size: 20, weight: .bold)).foregroundStyle(Color.ink).frame(width: 36, height: 36), scale: 4)
    }
}
