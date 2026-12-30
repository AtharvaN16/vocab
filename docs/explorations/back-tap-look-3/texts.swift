// Draws the question of the box, light and dark, with a bold and a plain name: swift texts.swift <folder>. No window.
import SwiftUI
@main struct Main {
    @MainActor static func main() throws {
        let out = CommandLine.arguments.last!
        for dark in [false, true] {
            for bold in [false, true] {
                let text = Text("Search in ") + Text("Rune").fontWeight(bold ? .bold : .regular)
                let r = ImageRenderer(content: text.font(.system(size: 18)).foregroundStyle(dark ? .white : .black).frame(width: 321, height: 34, alignment: .leading).padding(.leading, 14))
                r.scale = 3
                let image = NSBitmapImageRep(cgImage: r.cgImage!)
                try image.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + (bold ? "askBold" : "askPlain") + (dark ? "D" : "") + ".png"))
            }
        }
    }
}
