typealias Line = [CGPoint]
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func dia(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> Line { [P(cx, cy - r), P(cx + r, cy), P(cx, cy + r), P(cx - r, cy), P(cx, cy - r)] }

struct Piece { let lines: [Line]; let tone: Int }
let cut: [String: [Piece]] = [
    "spark": [Piece(lines: [[P(24, 9), P(24, 39)]], tone: 0),
              Piece(lines: [[P(13.4, 13.4), P(34.6, 34.6)], [P(34.6, 13.4), P(13.4, 34.6)]], tone: 1)],
    "quotes": [Piece(lines: [[P(8, 39), P(8, 21), P(20, 9), P(20, 39)]], tone: 0),
               Piece(lines: [[P(28, 39), P(28, 21), P(40, 9), P(40, 39)]], tone: 1)],
    "blocks": [Piece(lines: [[P(8, 39), P(8, 21), P(20, 9), P(20, 39), P(8, 39)]], tone: 0),
               Piece(lines: [[P(28, 39), P(28, 21), P(40, 9), P(40, 39), P(28, 39)]], tone: 1)],
    "diamonds": [Piece(lines: [dia(17.5, 24, 12)], tone: 0), Piece(lines: [dia(30.5, 24, 12)], tone: 1)],
    "halves": [Piece(lines: [[P(22, 9), P(22, 39), P(7, 24), P(22, 9)]], tone: 0),
               Piece(lines: [[P(26, 9), P(26, 39), P(41, 24), P(26, 9)]], tone: 2)],
    "fork": [Piece(lines: [[P(24, 9), P(24, 24)]], tone: 0),
             Piece(lines: [[P(9, 39), P(24, 24), P(39, 39)]], tone: 1)],
    "seeds": [Piece(lines: [dia(24, 15.75, 7)], tone: 0),
              Piece(lines: [dia(14.75, 32.25, 7), dia(33.25, 32.25, 7)], tone: 1)],
]

struct Lines: Shape {
    let lines: [Line]
    func path(in _: CGRect) -> Path {
        Path { p in
            for l in lines {
                p.move(to: l[0]); l.dropFirst().forEach { p.addLine(to: $0) }
                if l.count > 2, l.first == l.last { p.closeSubpath() }
            }
        }
    }
}

struct CutMotif: View {
    let pieces: [Piece]; let section: String; let style: String; let weight: CGFloat
    var body: some View {
        let c = fills(section)
        let st = StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)
        ZStack {
            ForEach(pieces.indices, id: \.self) { i in
                let shape = Lines(lines: pieces[i].lines)
                switch style {
                case "colour": shape.stroke(c.deep, style: st)
                case "two": shape.stroke([c.deep, c.middle, c.light][pieces[i].tone], style: st).blendMode(i == 0 ? .normal : .screen)
                default: shape.stroke(Color(white: 0.96), style: st)
                }
            }
        }
        .frame(width: 48, height: 48).compositingGroup()
    }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
    let r = ImageRenderer(content: v.frame(width: 48, height: 48))
    r.scale = 4
    try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

let picks: [(String, [String])] = [
    ("definitions", ["spark"]), ("examples", ["blocks", "quotes"]), ("synonyms", ["diamonds"]),
    ("antonyms", ["halves"]), ("origin", ["fork", "seeds"]),
]
MainActor.assumeIsolated {
    for (section, names) in picks {
        save(Today(section: section), "today-\(section)")
        for name in names { for style in ["colour", "two", "ink"] { for (wn, w) in [("icon", 3.6), ("bold", 5.4), ("heavy", 7.2)] as [(String, CGFloat)] {
            save(CutMotif(pieces: cut[name]!, section: section, style: style, weight: w), "\(name)-\(style)-\(wn)")
        } } }
    }
}
print("ok")
