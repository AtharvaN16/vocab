import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    static let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"

    @Test func parts() throws {
        let container = try VocabStore.inMemory(), context = container.mainContext
        for (i, (word, text)) in [("solace", "Comfort or consolation in a time of loneliness or distress."), ("aplomb", "Self-confidence; poise."), ("caprice", Shot.meaning)].enumerated() {
            let w = Word(text: word, senses: [Sense(partOfSpeech: "Noun", definition: text, examples: [])]); w.createdAt = Date(timeIntervalSince1970: Double(i) * 1000); context.insert(w)
        }
        try context.save()
        var boxes: [String: [Double]] = [:]
        for part in Part.allCases where part != .home {
            Shot.found = part != .sheetWait; Shot.added = part == .sheetAdded
            let r = ImageRenderer(content: PartView(part: part).modelContainer(container)); r.scale = 3
            guard let image = r.uiImage, let cg = image.cgImage else { continue }
            try image.pngData()?.write(to: URL(fileURLWithPath: Self.out + part.rawValue + ".png")); boxes[part.rawValue] = Self.box(cg)
        }
        try JSONEncoder().encode(boxes).write(to: URL(fileURLWithPath: Self.out + "boxes.json"))
        func widths(_ font: UIFont, _ kern: Double) -> [Double] { (0...Shot.word.count).map { Double((String(Shot.word.prefix($0)) as NSString).size(withAttributes: [.font: font, .kern: kern]).width) } }
        try JSONEncoder().encode(["search": widths(.systemFont(ofSize: 30, weight: .bold), -0.2), "box": widths(.systemFont(ofSize: 20), 0)]).write(to: URL(fileURLWithPath: Self.out + "widths.json"))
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
