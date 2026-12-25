import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
let out = CommandLine.arguments[1]

@MainActor func save<V: View>(_ v: V, _ name: String, scale: CGFloat = 4) {
    let r = ImageRenderer(content: v)
    r.scale = scale
    guard let cg = r.cgImage else { print("fail", name); return }
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

@main struct Main {
    @MainActor static func main() {
        for (kind, name) in [(SectionMotif.Kind.definitions, "def"), (.examples, "ex"), (.synonyms, "syn"), (.antonyms, "ant"), (.origin, "ori")] {
            save(SectionMotif(kind: kind, size: 48, still: true, drawn: true).frame(width: 48, height: 48), "m-" + name, scale: 3)
            save(Ghost(kind: kind).fill(.white).frame(width: 48, height: 48), "g-" + name, scale: 3)
        }
        save(CardHeart(size: 44, arriving: false), "heart")
        func sym(_ n: String, _ size: CGFloat, _ weight: Font.Weight, _ file: String) {
            save(Image(systemName: n).font(.system(size: size, weight: weight)).foregroundStyle(.white).frame(width: 36, height: 36), "s-" + file)
        }
        sym("xmark", 17, .heavy, "x")
        sym("speaker.wave.2.fill", 22, .semibold, "speaker")
        sym("checkmark", 12, .heavy, "check")
        sym("plus", 15, .heavy, "plus")
        save(SparkleShape().fill(.white).frame(width: 22, height: 22).frame(width: 36, height: 36), "s-ask")
        save(FilledIcon(glyph: BookmarkIcon(), lineWidth: 2).foregroundStyle(.white).frame(width: 19, height: 19).frame(width: 36, height: 36), "s-save")
        save(FilledIcon(glyph: EditIcon(), lineWidth: 2).foregroundStyle(.white).frame(width: 19, height: 19).frame(width: 36, height: 36), "s-edit")
        let bar = HStack {
            Text("9:41").font(.system(size: 17, weight: .semibold))
            Spacer()
            HStack(spacing: 6) { Image(systemName: "cellularbars"); Image(systemName: "wifi"); Image(systemName: "battery.100") }.font(.system(size: 15, weight: .semibold))
        }
        save(bar.foregroundStyle(.white).padding(.horizontal, 32).frame(width: 375, height: 44).offset(y: 2), "status", scale: 3)
    }
}
