import SwiftUI
import AppKit

typealias UIColor = NSColor
extension Color {
    init(uiColor: NSColor) { self.init(nsColor: uiColor) }
    static var ink: Color { Color(white: 0.96) }
    static var ink3: Color { Color(white: 0.60) }
}
extension ShapeStyle where Self == Color {
    static var ink: Color { Color(white: 0.96) }
}
extension Animation {
    static func strongEaseOut(_ duration: Double) -> Animation { .timingCurve(0.23, 1, 0.32, 1, duration: duration) }
}
enum Theme {
    static let page = Color(white: 0)
    static let cardActionShape = RoundedRectangle(cornerRadius: 16, style: .continuous)
    static let aiGlow: (hi: Color, mid: Color, low: Color) = (Color(uiColor: hex(0xE0DBF0)), Color(uiColor: hex(0xA89ACC)), Color(uiColor: hex(0x8677B4)))
}

@MainActor func save<V: View>(_ v: V, _ name: String, _ out: String) {
    let r = ImageRenderer(content: v.environment(\.colorScheme, .dark))
    r.scale = 3
    guard let cg = r.cgImage else { print("fail", name); return }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
    print(name, cg.width / 3, cg.height / 3)
}

@main struct Render { @MainActor static func main() {
    let out = CommandLine.arguments[1]
    save(AISparkle(size: 50, muted: true).frame(width: 60, height: 60), "sparkle-muted", out)
    save(AISparkle(size: 50).frame(width: 60, height: 60), "sparkle-lit", out)
    save(CollectMotif(progress: 0, armed: false, size: 60), "bookmark-grey", out)
    save(CollectMotif(progress: 1, armed: false, size: 60), "bookmark-on", out)
    save(CollectMotif(progress: 1, armed: true, size: 60), "bookmark-armed", out)
    let toasts: [(String, String, String)] = [
        ("toast-counter", "hand.tap", "Hold to see every word"),
        ("toast-title", "hand.tap", "Hold or pinch for collections"),
        ("toast-up", "arrow.up", "Pull further to ask AI"),
        ("toast-down", "arrow.down", "Pull further to collect"),
    ]
    for (n, g, t) in toasts {
        save(ToastView(glyph: g, text: t, onDismiss: {}).fixedSize().padding(24), n, out)
    }
}
}
