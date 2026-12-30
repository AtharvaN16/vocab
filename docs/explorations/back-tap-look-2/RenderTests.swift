import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    static let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"

    @Test func parts() throws {
        var high: [String: Double] = [:]
        for dark in [false, true] {
            for name in Part4.names {
                let r = ImageRenderer(content: Part4(name: name, dark: dark).environment(\.colorScheme, dark ? .dark : .light)); r.scale = 3
                let image = try #require(r.uiImage), file = name + (dark ? "D" : "")
                try image.pngData()?.write(to: URL(fileURLWithPath: Self.out + file + ".png")); high[file] = Double(image.size.height)
            }
        }
        try JSONEncoder().encode(high).write(to: URL(fileURLWithPath: Self.out + "high.json"))
    }
}
