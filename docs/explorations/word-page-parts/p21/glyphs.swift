import SwiftUI
import AppKit

// The four action glyphs, from SF Symbols at the app's Theme.glyphWeight (heavy), white on clear, 36 pt box at 3x.
@main struct Glyphs {
  @MainActor static func main() {
    let out = URL(fileURLWithPath: CommandLine.arguments[1])
    for (file, symbol, size) in [("rewrite", "arrow.clockwise", 17.0), ("trash", "trash.fill", 16.0), ("plus", "plus", 18.0), ("tick", "checkmark", 17.0)] {
      let r = ImageRenderer(content: Image(systemName: symbol).font(.system(size: size, weight: .heavy)).foregroundStyle(.white).frame(width: 36, height: 36))
      r.scale = 3
      let rep = NSBitmapImageRep(cgImage: r.cgImage!)
      try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(file + ".png"))
    }
  }
}
