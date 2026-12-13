import SwiftUI
import AppKit

typealias UIColor = NSColor
extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) }; static var ink: Color { Color(white: 0.96) } }
extension EnvironmentValues { @Entry var pageObscured = false }

@MainActor func save<V: View>(_ v: V, _ name: String, _ out: String) {
    let r = ImageRenderer(content: v.environment(\.colorScheme, .dark))
    r.scale = 3
    guard let cg = r.cgImage else { print("fail", name); return }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
}

@main struct Render { @MainActor static func main() {
    let out = CommandLine.arguments[1]
    save(SectionMotif(kind: .allWords, size: 32, still: true), "motif-allwords", out)
    save(SectionMotif(kind: .favorites, size: 32, still: true), "motif-favorites", out)
    save(SectionMotif(kind: .collections, size: 36, still: true).frame(width: 24, height: 24), "motif-collections", out)
    for c in CollectionColor.allCases { save(CollectionMark(color: c), "mark-" + c.rawValue, out) }
}
}
