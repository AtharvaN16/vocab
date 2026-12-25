import SwiftUI
import AppKit
@main struct R { @MainActor static func main() {
  let v = Image(systemName: "speaker.wave.2.fill").font(.system(size: 24, weight: .semibold))
    .foregroundStyle(Color(.sRGB, red: 0.56, green: 0.56, blue: 0.56)).environment(\.colorScheme, .dark)
  let r = ImageRenderer(content: v); r.scale = 2
  let cg = r.cgImage!
  try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
  print(cg.width, cg.height)
} }
