import SwiftUI
import AppKit

func grey(_ w: CGFloat) -> Color { Color(nsColor: NSColor(white: w, alpha: 1)) }
enum T {
    static let page = grey(0.06), control = grey(0.18), cardControl = grey(0.24)
    static let raisedTop = grey(0.25), raisedBottom = grey(0.19)
    static let ink = grey(0.88)
    static let aiKey = Color(nsColor: NSColor(srgbRed: 0xA8/255, green: 0x9A/255, blue: 0xCC/255, alpha: 1))
    static let aiKeyInk = grey(0)
    static let key: CGFloat = 48
    static let pillFont = Font.system(size: 18, weight: .semibold)
}

struct RaisedFace<S: InsettableShape>: View {
    let shape: S
    var body: some View {
        shape.fill(LinearGradient(colors: [T.raisedTop, T.raisedBottom], startPoint: .top, endPoint: .bottom))
            .overlay { shape.strokeBorder(LinearGradient(colors: [.white.opacity(0.16), .clear, .black.opacity(0.35)], startPoint: .top, endPoint: .bottom), lineWidth: 1) }
            .overlay { shape.strokeBorder(.white.opacity(0.07), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.35), radius: 0.5, y: 1)
            .shadow(color: .black.opacity(0.28), radius: 1.5, y: 2)
    }
}

struct PlusShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY))
        return p
    }
}

enum Glyph: String, CaseIterable { case plus, lens }
@ViewBuilder func searchGlyph(_ g: Glyph, _ c: Color) -> some View {
    switch g {
    case .plus: PlusShape().stroke(c, style: StrokeStyle(lineWidth: 2.8, lineCap: .round)).frame(width: 20, height: 20)
    case .lens: Image(systemName: "magnifyingglass").font(.system(size: 19, weight: .heavy)).foregroundStyle(c)
    }
}

enum KeyLook: String, CaseIterable { case lighter, raised, lilac, capsule }
struct SearchKey: View {
    let look: KeyLook; let glyph: Glyph
    var body: some View {
        switch look {
        case .lighter: ZStack { Circle().fill(T.cardControl); searchGlyph(glyph, T.ink) }.frame(width: T.key, height: T.key)
        case .raised: ZStack { RaisedFace(shape: Circle()); searchGlyph(glyph, T.ink) }.frame(width: T.key, height: T.key)
        case .lilac: ZStack { Circle().fill(T.aiKey); searchGlyph(glyph, T.aiKeyInk) }.frame(width: T.key, height: T.key)
        case .capsule:
            HStack(spacing: 6) {
                searchGlyph(glyph, T.ink).scaleEffect(0.78)
                Text("Search").font(.system(size: 15, weight: .semibold)).foregroundStyle(T.ink)
            }
            .padding(.leading, 10).padding(.trailing, 15)
            .frame(height: T.key)
            .background(T.cardControl, in: Capsule())
        }
    }
}

enum StudyGlyph: String, CaseIterable { case play, cards, cap }
func studySymbol(_ g: StudyGlyph) -> String {
    switch g { case .play: "play.fill"; case .cards: "rectangle.stack.fill"; case .cap: "graduationcap.fill" }
}
enum StudyLook: String, CaseIterable { case glyph, raised, key }
struct Study: View {
    let look: StudyLook; let glyph: StudyGlyph
    var label: some View {
        HStack(spacing: 8) {
            Image(systemName: studySymbol(glyph)).font(.system(size: glyph == .play ? 15 : 17, weight: .heavy))
            Text("Study").font(T.pillFont)
        }
        .foregroundStyle(T.ink)
        .padding(.leading, 20).padding(.trailing, 24)
        .frame(height: 48)
    }
    var body: some View {
        switch look {
        case .glyph: label.background(T.control, in: Capsule())
        case .raised: label.background { RaisedFace(shape: Capsule()) }
        case .key:
            ZStack { Circle().fill(T.control); Image(systemName: studySymbol(glyph)).font(.system(size: 19, weight: .heavy)).foregroundStyle(T.ink) }
                .frame(width: T.key, height: T.key)
        }
    }
}

@MainActor func save<V: View>(_ v: V, _ size: CGSize, _ align: Alignment, _ path: String) {
    let r = ImageRenderer(content: v.frame(width: size.width, height: size.height, alignment: align).padding(0))
    r.scale = 3
    guard let cg = r.cgImage else { print("fail", path); return }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

@main struct Main {
    @MainActor static func main() {
        let out = CommandLine.arguments[1]
        for l in KeyLook.allCases { for g in Glyph.allCases {
            save(SearchKey(look: l, glyph: g).padding(.trailing, 8), CGSize(width: 140, height: 64), .trailing, "\(out)/key-\(l.rawValue)-\(g.rawValue).png")
        } }
        for l in StudyLook.allCases { for g in StudyGlyph.allCases {
            save(Study(look: l, glyph: g).padding(.trailing, 8), CGSize(width: 180, height: 64), .trailing, "\(out)/study-\(l.rawValue)-\(g.rawValue).png")
        } }
        save(Rectangle().fill(T.page), CGSize(width: 2, height: 2), .center, "\(out)/page.png")
        save(Rectangle().fill(T.control), CGSize(width: 2, height: 2), .center, "\(out)/control.png")
    }
}
