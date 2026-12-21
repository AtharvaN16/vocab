import SwiftUI
import AppKit
typealias UIColor = NSColor
extension Color {
    init(uiColor: NSColor) { self.init(nsColor: uiColor) }
    static var ink: Color { Color(white: 0.88) }
    static var ink3: Color { Color(white: 0.56) }
}
nonisolated func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}
@MainActor func save<V: View>(_ v: V, _ name: String, _ out: String) {
    let r = ImageRenderer(content: v.environment(\.colorScheme, .dark))
    r.scale = 3
    guard let cg = r.cgImage else { print("fail", name); return }
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
}
@main struct Render { @MainActor static func main() {
    let out = CommandLine.arguments[1]
    save(CollectMotif(progress: 1, armed: false, size: 60), "bookmark", out)
    save(CollectMotif(progress: 1, armed: true, size: 60), "bookmark-armed", out)
    save(CollectMotif(progress: 0, armed: false, size: 60), "bookmark-faint", out)
    save(SectionMotif(kind: .allWords, size: 32, still: true), "motif-allwords", out)
    save(SectionMotif(kind: .favorites, size: 32, still: true), "fav", out)
    save(CardHeart(size: 44, arriving: false), "heart-grey", out)
    save(CardHeart(size: 44, arriving: false, pink: true), "heart-pink", out)
    save(Image(systemName: "xmark").font(.system(size: 18, weight: .heavy)).foregroundStyle(.white).frame(width: 24, height: 24), "sym-xmark", out)
    save(FilledIcon(glyph: EditIcon()).foregroundStyle(.white).frame(width: 22, height: 22), "sym-pencil", out)
    for c in CollectionColor.allCases { save(CollectionMark(color: c, size: 24), "mark-" + c.rawValue, out) }
}}
extension EnvironmentValues { @Entry var pageObscured = false }
