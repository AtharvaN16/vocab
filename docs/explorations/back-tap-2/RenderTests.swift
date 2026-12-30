import SwiftUI
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    static let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"

    @Test func parts() throws {
        var boxes: [String: [Double]] = [:]
        for part in Part2.allCases {
            let r = ImageRenderer(content: Part2View(part: part)); r.scale = 3
            let image = try #require(r.uiImage), cg = try #require(image.cgImage)
            try image.pngData()?.write(to: URL(fileURLWithPath: Self.out + part.rawValue + ".png")); boxes[part.rawValue] = Self.box(cg)
        }
        try JSONEncoder().encode(boxes).write(to: URL(fileURLWithPath: Self.out + "boxes.json"))
        let widths = (0...Shot.word.count).map { Double((String(Shot.word.prefix($0)) as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: 17)]).width) }
        try JSONEncoder().encode(["field": widths]).write(to: URL(fileURLWithPath: Self.out + "widths.json"))
    }

    /// The part of the picture that is not empty, in points.
    static func box(_ cg: CGImage) -> [Double] {
        let w = cg.width, h = cg.height; var px = [UInt8](repeating: 0, count: w * h * 4)
        CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        var a = w, b = h, c = 0, d = 0
        for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 8 { a = min(a, x); c = max(c, x); b = min(b, y); d = max(d, y) } }
        return [Double(a) / 3, Double(b) / 3, Double(c - a + 1) / 3, Double(d - b + 1) / 3]
    }
}
