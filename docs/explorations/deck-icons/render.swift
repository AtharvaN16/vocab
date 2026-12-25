import SwiftUI
import AppKit

@main struct Main {
    @MainActor static func main() {
        let out = CommandLine.arguments[1]
        let all: [(String, CGFloat, CGFloat, String)] = [
            ("dumbbell.fill", 18.5, 42, "dumbbell"), ("bolt.fill", 21, 42, "bolt"), ("stopwatch.fill", 21, 42, "stopwatch"),
            ("figure.strengthtraining.traditional", 21, 42, "lifter"), ("trophy.fill", 18.5, 42, "trophy"),
            ("book.closed.fill", 20, 42, "book"), ("character.book.closed.fill", 20, 42, "dictionary"),
            ("ellipsis", 18, 36, "ellipsis"), ("gearshape.fill", 19, 36, "gearshape"), ("gear", 19, 36, "gear"),
            ("slider.horizontal.3", 18, 36, "sliders"), ("slider.vertical.3", 18, 36, "faders"), ("switch.2", 17, 36, "switches"),
            ("line.3.horizontal", 18, 36, "lines"), ("wrench.adjustable.fill", 18, 36, "wrench")]
        for (name, size, box, file) in all {
            guard NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil else { print("missing", name); continue }
            let r = ImageRenderer(content: Image(systemName: name).font(.system(size: size, weight: .heavy))
                .foregroundStyle(.white).frame(width: box, height: box))
            r.scale = 4
            try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
                .write(to: URL(fileURLWithPath: "\(out)/\(file).png"))
        }
    }
}
