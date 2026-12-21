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
struct FaintHeart: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(HeartCell.cells, id: \.self) { cell in HeartCell(row: cell / 5, column: cell % 5).fill(Color.ink3) }
        }
        .frame(width: 48, height: 48, alignment: .topLeading)
        .scaleEffect(60 / 48, anchor: .topLeading)
        .frame(width: 60, height: 60, alignment: .topLeading)
    }
}
struct Diamond: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: 10, y: 24)); p.addLine(to: CGPoint(x: 24, y: 4)); p.addLine(to: CGPoint(x: 38, y: 24)); p.addLine(to: CGPoint(x: 24, y: 44)); p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX: rect.width / 48, y: rect.height / 48))
    }
}
nonisolated struct HeartIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        path.move(to: p(12, 20))
        path.addCurve(to: p(3, 8.8), control1: p(7.5, 17), control2: p(3, 13.4))
        path.addCurve(to: p(7.6, 4), control1: p(3, 6), control2: p(5.1, 4))
        path.addCurve(to: p(12, 6.6), control1: p(9.4, 4), control2: p(11, 5))
        path.addCurve(to: p(16.4, 4), control1: p(13, 5), control2: p(14.6, 4))
        path.addCurve(to: p(21, 8.8), control1: p(18.9, 4), control2: p(21, 6))
        path.addCurve(to: p(12, 20), control1: p(21, 13.4), control2: p(16.5, 17))
        path.closeSubpath()
        return path
    }
}
nonisolated struct DiamondIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        path.move(to: p(12, 3)); path.addLine(to: p(18.3, 12)); path.addLine(to: p(12, 21)); path.addLine(to: p(5.7, 12))
        path.closeSubpath()
        return path
    }
}
func glyph<G: Shape>(_ g: G, _ c: Color) -> some View {
    FilledIcon(glyph: g, lineWidth: 2).frame(width: 19, height: 19).foregroundStyle(c).frame(width: 60, height: 60)
}
@main struct Render { @MainActor static func main() {
    let out = CommandLine.arguments[1]
    save(CardHeart(size: 60, arriving: false, pink: true), "p-fav", out)
    save(FaintHeart(), "p-fav-faint", out)
    save(CollectionMark(color: .peach, size: 60), "p-lit", out)
    save(Diamond().fill(Color.ink3).frame(width: 60, height: 60), "p-lit-faint", out)
    save(CardHeart(size: 44, arriving: false), "heart-ink", out)
    save(glyph(HeartIcon(), .ink3), "g-fav", out)
    save(glyph(HeartIcon(), .ink), "g-fav-on", out)
    save(glyph(DiamondIcon(), .ink3), "g-lit", out)
    save(glyph(DiamondIcon(), .ink), "g-lit-on", out)
    save(glyph(BookmarkIcon(), .ink), "g-bm-on", out)
}}
extension EnvironmentValues { @Entry var pageObscured = false }
