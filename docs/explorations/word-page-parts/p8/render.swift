import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
enum Theme { static let raisedTop = Color(white: 0.25), raisedBottom = Color(white: 0.19) }

@main struct Main {
    @MainActor static func main() {
        let key = ZStack {
            RaisedFace(shape: Circle())
            MorphGlyph(lines: AddMark.plus.lines).stroke(Color.ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)).frame(width: 11, height: 11)
        }.frame(width: 28, height: 28).frame(width: 40, height: 40)
        let r = ImageRenderer(content: key); r.scale = 4
        try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1] + "/add.png"))
    }
}
