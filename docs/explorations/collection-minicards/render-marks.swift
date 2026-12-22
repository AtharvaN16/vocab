import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
@MainActor func save<V: View>(_ v: V, _ name: String, _ out: String) {
    let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = 3
    guard let cg = r.cgImage else { print("fail", name); return }
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    print(name, cg.width / 3, cg.height / 3)
}
@main struct R { @MainActor static func main() {
    let out = CommandLine.arguments[1]
    for c in CollectionColor.allCases { save(CollectionMark(color: c, size: 24), "mark-" + c.rawValue, out) }
    save(SectionMotif(kind: .favorites, size: 24, still: true, drawn: true).frame(width: 24, height: 24), "motif-fav", out)
    save(SectionMotif(kind: .allWords, size: 24, still: true, drawn: true).frame(width: 24, height: 24), "motif-all", out)
} }
