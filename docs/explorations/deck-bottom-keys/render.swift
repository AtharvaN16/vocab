import SwiftUI
import AppKit

func g(_ w: CGFloat) -> Color { Color(nsColor: NSColor(white: w, alpha: 1)) }
let out = CommandLine.arguments[1]
let grain: NSImage = { let i = NSImage(contentsOfFile: CommandLine.arguments[2])!; i.size = NSSize(width: 128, height: 128); return i }()
let cardShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

struct RestingLight: View {
    static let falloff: [(at: Double, strength: Double)] = stride(from: 0.0, through: 1.0, by: 0.125).map { t in
        let s = 1 - t
        return (t, s * s * (3 - 2 * s))
    }
    var body: some View {
        let cx = -0.3, cy = -0.3
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, radius = 0.95 * hypot(w, h)
            RadialGradient(stops: Self.falloff.map { .init(color: .white.opacity(0.05 * $0.strength), location: $0.at) },
                           center: .center, startRadius: 0, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: w / 2, y: h / 2)
                .offset(x: cx * w, y: cy * h)
        }
        .overlay {
            let len = hypot(cx, cy)
            let from = UnitPoint(x: 0.5 + cx / len * 0.5, y: 0.5 + cy / len * 0.5)
            let to = UnitPoint(x: 0.5 - cx / len * 0.5, y: 0.5 - cy / len * 0.5)
            cardShape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.08), location: 0),
                                                          .init(color: .white.opacity(0), location: 0.4)],
                                                  startPoint: from, endPoint: to), lineWidth: 1)
        }
    }
}

struct Surface: View {
    var body: some View {
        ZStack {
            Image(nsImage: grain).resizable(resizingMode: .tile)
            RestingLight()
        }
        .clipShape(cardShape)
        .frame(width: 327, height: 458)
    }
}

@MainActor func save<V: View>(_ v: V, _ name: String, scale: CGFloat = 4) {
    let r = ImageRenderer(content: v)
    r.scale = scale
    guard let cg = r.cgImage else { print("fail", name); return }
    try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

@main struct Main {
    @MainActor static func main() {
        save(Surface(), "card", scale: 2)
        save(CardHeart(size: 44, arriving: false), "heart", scale: 3)
        func sym(_ n: String, _ size: CGFloat, _ weight: Font.Weight, _ file: String) {
            save(Image(systemName: n).font(.system(size: size, weight: weight)).foregroundStyle(.white).frame(width: 36, height: 36), "s-" + file)
        }
        sym("ellipsis", 18, .heavy, "ellipsis")
        for (n, size, file) in [("graduationcap.fill", 17.5, "cap"), ("book.fill", 17.5, "book"), 
                                ("brain.fill", 18, "brain"), ("dumbbell.fill", 16, "dumbbell"), ("puzzlepiece.fill", 18, "puzzle"),
                                ("rectangle.portrait.on.rectangle.portrait.angled.fill", 17, "cards"), 
                                ("target", 19, "target")] as [(String, CGFloat, String)] {
            sym(n, size, .heavy, "study-" + file)
        }
        sym("magnifyingglass", 17, .semibold, "lens")
        sym("arrow.up.arrow.down", 17, .black, "sort")
        save(FilledIcon(glyph: EditIcon(), lineWidth: 2).foregroundStyle(.white).frame(width: 19, height: 19).frame(width: 36, height: 36), "s-pencil")
    }
}
