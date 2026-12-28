import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite struct RenderTests {
    @Test func layers() throws {
        let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"
        let container = try VocabStore.inMemory()
        for layer in Layer.allCases {
            let renderer = ImageRenderer(content: LayerView(layer: layer).modelContainer(container).environment(\.colorScheme, .dark))
            renderer.scale = 3
            try renderer.uiImage?.pngData()?.write(to: URL(fileURLWithPath: out + layer.rawValue + ".png"))
        }
        let font = UIFont.systemFont(ofSize: 30, weight: .bold), word = "triade"
        let widths = (0...word.count).map { Double((String(word.prefix($0)) as NSString).size(withAttributes: [.font: font, .kern: -0.2]).width) }
        try JSONEncoder().encode(widths).write(to: URL(fileURLWithPath: out + "widths.json"))
    }
}
