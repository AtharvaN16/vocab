// Draws the big word (in the strong and the soft ink) and the big icon: swiftc -parse-as-library pieces.swift, then <binary> <AppIcon.png> <folder>. No window.
import SwiftUI
@main struct Main {
    @MainActor static func main() throws {
        let icon = NSImage(contentsOfFile: CommandLine.arguments[1])!, out = CommandLine.arguments[2]
        func save(_ view: some View, _ name: String) throws {
            let r = ImageRenderer(content: view); r.scale = 3
            try NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
        }
        func word(_ ink: Double) -> some View { Text("Caprice").font(.system(size: 40, weight: .heavy)).tracking(-1).foregroundStyle(Color(white: ink)).frame(width: 200, height: 56, alignment: .leading) }
        try save(word(0), "wordInk"); try save(word(0.36), "wordSoft"); try save(word(0.93), "wordInkD"); try save(word(0.62), "wordSoftD")
        try save(Image(nsImage: icon).resizable().interpolation(.high).frame(width: 84, height: 84).clipShape(RoundedRectangle(cornerRadius: 19.5, style: .continuous)), "iconBig")
    }
}
