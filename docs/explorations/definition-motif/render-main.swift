import SwiftUI
import AppKit

typealias UIColor = NSColor
extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) }; static var ink: Color { Color(white: 0.96) } }
extension EnvironmentValues { @Entry var pageObscured = false }

@MainActor func save<V: View>(_ v: V, _ name: String, _ out: String) {
    let r = ImageRenderer(content: v.environment(\.colorScheme, .dark))
    r.scale = 3
    guard let cg = r.cgImage else { print("fail", name); return }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + ".png"))
}

func tone(_ v: UInt32, _ lift: Double) -> Color {
    func ch(_ s: UInt32) -> Double { let x = Double(v >> s & 0xFF) / 255; return x + (1 - x) * lift }
    return Color(red: ch(16), green: ch(8), blue: ch(0))
}
func sweep(_ a: Color, _ b: Color) -> LinearGradient { LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing) }
let light = tone(0xA9C6FF, 0.15), middle = tone(0x6F8DF5, 0.12), deep = tone(0x3A4ED2, 0.25)
let deepFill = sweep(light, deep), middleFill = sweep(light, middle), lightFill = sweep(.white, light)

struct Grid48: Shape {
    let draw: (inout Path) -> Void
    func path(in r: CGRect) -> Path {
        var p = Path(); draw(&p)
        return p.applying(CGAffineTransform(scaleX: r.width / 48, y: r.height / 48))
    }
}
func poly(_ pts: [(Double, Double)]) -> Grid48 { Grid48 { p in p.addLines(pts.map { CGPoint(x: $0.0, y: $0.1) }); p.closeSubpath() } }
func line(_ pts: [(Double, Double)]) -> Grid48 { Grid48 { p in p.addLines(pts.map { CGPoint(x: $0.0, y: $0.1) }) } }
func disc(_ cx: Double, _ cy: Double, _ r: Double) -> Grid48 { Grid48 { p in p.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r)) } }
func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> Grid48 { Grid48 { p in p.addRect(CGRect(x: x, y: y, width: w, height: h)) } }
func dia(_ cx: Double, _ cy: Double, _ hw: Double, _ hh: Double) -> Grid48 { poly([(cx, cy - hh), (cx + hw, cy), (cx, cy + hh), (cx - hw, cy)]) }
func arc(_ cx: Double, _ cy: Double, _ r: Double, _ a0: Double, _ a1: Double) -> Grid48 {
    Grid48 { p in p.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false) }
}
func quarter(_ cx: Double, _ cy: Double, _ r: Double, _ a0: Double) -> Grid48 {
    Grid48 { p in p.move(to: CGPoint(x: cx, y: cy)); p.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(a0), endAngle: .degrees(a0 + 90), clockwise: false); p.closeSubpath() }
}
let vesica = Grid48 { p in
    let R = 18.0625, d = 10.0625
    var a = Path(); a.addEllipse(in: CGRect(x: 24 - d - R, y: 24 - R, width: 2 * R, height: 2 * R))
    var b = Path(); b.addEllipse(in: CGRect(x: 24 + d - R, y: 24 - R, width: 2 * R, height: 2 * R))
    p.addPath(a.intersection(b))
}

enum Paint { case deep, middle, light }
enum Piece { case fill(Grid48, Paint), stroke(Grid48, Paint), clipped(Grid48, Grid48, Paint) }
let cut = StrokeStyle(lineWidth: 6.6, lineCap: .round, lineJoin: .round)
func fillFor(_ p: Paint) -> LinearGradient { switch p { case .deep: deepFill; case .middle: middleFill; case .light: lightFill } }

struct Motif: View {
    let pieces: [Piece]
    var size: CGFloat = 64
    var body: some View {
        ZStack {
            ForEach(Array(pieces.enumerated()), id: \.offset) { _, piece in
                switch piece {
                case .fill(let s, let p): s.fill(fillFor(p))
                case .stroke(let s, let p): s.stroke(fillFor(p), style: cut)
                case .clipped(let s, let clip, let p): s.fill(fillFor(p)).mask(clip.fill(.white))
                }
            }
        }
        .compositingGroup()
        .frame(width: size, height: size)
    }
}

let r3 = 3.0.squareRoot()
let hx = 15 * r3 / 2
let top: [(Double, Double)] = [(24, 9), (24 + hx, 16.5), (24, 24), (24 - hx, 16.5)]
let left: [(Double, Double)] = [(24 - hx, 16.5), (24, 24), (24, 39), (24 - hx, 31.5)]
let right: [(Double, Double)] = [(24, 24), (24 + hx, 16.5), (24 + hx, 31.5), (24, 39)]
func shift(_ pts: [(Double, Double)], _ dx: Double, _ dy: Double) -> [(Double, Double)] { pts.map { ($0.0 + dx, $0.1 + dy) } }
func dome(_ cx: Double, _ cy: Double, _ r: Double) -> Grid48 {
    Grid48 { p in p.addArc(center: CGPoint(x: cx, y: cy), radius: r, startAngle: .degrees(180), endAngle: .degrees(360), clockwise: false); p.closeSubpath() }
}

let options: [(String, [Piece])] = [
    ("lit-edge", [.fill(disc(24, 24, 15), .light), .clipped(disc(29, 24, 15), disc(24, 24, 15), .deep)]),
    ("daybreak", [.fill(dome(24, 27, 15), .deep), .fill(rect(9, 30, 30, 6), .middle)]),
    ("cube", [.fill(poly(top), .light), .fill(poly(left), .middle), .fill(poly(right), .deep)]),
    ("cube-open", [.fill(poly(shift(top, 0, -1.5)), .light), .fill(poly(shift(left, -1.3, 0.75)), .middle), .fill(poly(shift(right, 1.3, 0.75)), .deep)]),
    ("crystal", [.fill(poly([(24, 9), (24, 39), (15, 33), (15, 15)]), .middle), .fill(poly([(24, 9), (33, 15), (33, 33), (24, 39)]), .deep)]),
    ("slab", [.fill(poly([(24, 10.35), (39, 19), (24, 27.7), (9, 19)]), .light), .fill(poly([(9, 19), (24, 27.7), (24, 37.7), (9, 29)]), .middle), .fill(poly([(24, 27.7), (39, 19), (39, 29), (24, 37.7)]), .deep)]),
    ("open-fold", [.fill(poly([(9, 15), (24, 21), (24, 39), (9, 33)]), .light), .fill(poly([(24, 21), (39, 15), (39, 33), (24, 39)]), .deep)]),
    ("pyramid", [.fill(poly([(24, 9), (9, 39), (24, 39)]), .light), .fill(poly([(24, 9), (24, 39), (39, 39)]), .deep)]),
]

@main struct Render { @MainActor static func main() {
    let out = CommandLine.arguments[1]
    for (name, pieces) in options { save(Motif(pieces: pieces), "opt-" + name, out) }
    for (n, k) in [("definitions", SectionMotif.Kind.definitions), ("examples", .examples), ("synonyms", .synonyms), ("antonyms", .antonyms), ("origin", .origin)] {
        save(SectionMotif(kind: k, size: 64, still: true), "today-" + n, out)
    }
}
}
