import SwiftUI
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
func hira(_ t: String, _ s: CGFloat) -> some View { Text(verbatim: t).font(.custom("HiraginoSans-W6", size: s)) }
func sym(_ n: String, _ s: CGFloat, _ w: Font.Weight = .semibold) -> some View { Image(systemName: n).font(.system(size: s, weight: w)) }

@MainActor func save(_ v: some View, _ name: String, _ w: CGFloat = 44, _ h: CGFloat = 44) {
  let r = ImageRenderer(content: v.foregroundStyle(.white).frame(width: w, height: h).environment(\.colorScheme, .dark)); r.scale = 4
  try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name + ".png"))
}
@main struct Main {
  @MainActor static func main() {
    save(hira("\u{3042}", 22), "glyph-kana")
    save(sym("chevron.up.chevron.down", 13, .heavy), "chev", 16, 20)
    save(ZStack { Circle(); sym("checkmark", 10, .bold).blendMode(.destinationOut) }.compositingGroup().frame(width: 20, height: 20), "check", 20, 20)
  }
}
