import SwiftUI
import AppKit

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."

func color(_ v: UInt32, lift: Double) -> Color {
    func ch(_ s: UInt32) -> Double { let x = Double(v >> s & 0xFF) / 255; return x + (1 - x) * lift }
    return Color(red: ch(16), green: ch(8), blue: ch(0))
}
func sweep(_ a: Color, _ b: Color) -> LinearGradient { LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing) }

struct Fills { let deep, middle, light: LinearGradient }
let tones: [String: (UInt32, UInt32, UInt32)] = [
    "definitions": (0xA9C6FF, 0x6F8DF5, 0x3A4ED2),
    "examples": (0xFFDDA0, 0xF2B04F, 0xD9801A),
    "synonyms": (0xBDEED2, 0x6CC99D, 0x2A9068),
    "antonyms": (0xFFC2C6, 0xEE5A66, 0xB71C33),
    "origin": (0xFFD6C2, 0xE2906A, 0xB0582F),
]
func fills(_ section: String) -> Fills {
    let (a, m, b) = tones[section]!
    let light = color(a, lift: 0.15), middle = color(m, lift: 0.12), deep = color(b, lift: 0.25)
    return Fills(deep: sweep(light, deep), middle: sweep(light, middle), light: sweep(.white, light))
}

struct Starburst: Shape {
    func path(in _: CGRect) -> Path {
        Path { p in
            for k in 0..<16 {
                let a = Double.pi * Double(k) / 8 - .pi / 2
                let r: Double = k.isMultiple(of: 2) ? 21 : 13.5
                let pt = CGPoint(x: 24 + cos(a) * r, y: 24 + sin(a) * r)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
    }
}
struct QuoteMark: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 23))
            p.addArc(center: CGPoint(x: x + 15, y: 23), radius: 15, startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: x + 15, y: 40)); p.addLine(to: CGPoint(x: x, y: 40)); p.closeSubpath()
        }
    }
}
struct Diamond: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 24)); p.addLine(to: CGPoint(x: x + 12, y: 9))
            p.addLine(to: CGPoint(x: x + 24, y: 24)); p.addLine(to: CGPoint(x: x + 12, y: 39)); p.closeSubpath()
        }
    }
}
struct HalfDisc: Shape {
    let left: Bool
    func path(in _: CGRect) -> Path {
        Path { p in
            let cx: CGFloat = left ? 22.5 : 25.5
            p.move(to: CGPoint(x: cx, y: 9))
            p.addArc(center: CGPoint(x: cx, y: 24), radius: 15, startAngle: .degrees(270), endAngle: .degrees(90), clockwise: left)
            p.closeSubpath()
        }
    }
}
struct Dot: Shape {
    let x: CGFloat, y: CGFloat
    func path(in _: CGRect) -> Path { Path(ellipseIn: CGRect(x: x - 8.5, y: y - 8.5, width: 17, height: 17)) }
}

struct Today: View {
    let section: String
    var body: some View {
        let c = fills(section)
        ZStack(alignment: .topLeading) {
            switch section {
            case "definitions": Starburst().fill(c.deep)
            case "examples": QuoteMark(x: 7).fill(c.deep); QuoteMark(x: 26).fill(c.middle)
            case "synonyms": Diamond(x: 4).fill(c.deep); Diamond(x: 20).fill(c.middle).blendMode(.screen)
            case "antonyms": HalfDisc(left: true).fill(c.deep); HalfDisc(left: false).fill(c.light)
            default: Dot(x: 24, y: 15.75).fill(c.deep); Dot(x: 14.75, y: 32.25).fill(c.middle); Dot(x: 33.25, y: 32.25).fill(c.middle)
            }
        }
        .frame(width: 48, height: 48).compositingGroup()
    }
}

typealias Line = [CGPoint]
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

struct Rune { let staves: [Line]; let branches: [Line] }
let runes: [String: Rune] = [
    "ansuz": Rune(staves: [[P(18, 9), P(18, 39)]], branches: [[P(18, 9), P(31, 17)], [P(18, 18.5), P(31, 26.5)]]),
    "kenaz": Rune(staves: [], branches: [[P(30, 9), P(17, 24), P(30, 39)]]),
    "mannaz": Rune(staves: [[P(13, 9), P(13, 39)], [P(35, 9), P(35, 39)]], branches: [[P(13, 9), P(35, 27)], [P(35, 9), P(13, 27)]]),
    "raido": Rune(staves: [[P(17, 9), P(17, 39)]], branches: [[P(17, 9), P(31, 18), P(20, 24.5), P(31, 39)]]),
    "gebo": Rune(staves: [[P(12, 9), P(36, 39)]], branches: [[P(36, 9), P(12, 39)]]),
    "ehwaz": Rune(staves: [[P(12, 9), P(12, 39)], [P(36, 9), P(36, 39)]], branches: [[P(12, 9), P(24, 21), P(36, 9)]]),
    "dagaz": Rune(staves: [[P(10, 9), P(10, 39)], [P(38, 9), P(38, 39)]], branches: [[P(10, 9), P(38, 39)], [P(38, 9), P(10, 39)]]),
    "othala": Rune(staves: [[P(14, 19), P(24, 9), P(34, 19)]], branches: [[P(14, 19), P(34, 39)], [P(34, 19), P(14, 39)]]),
    "ingwaz": Rune(staves: [[P(24, 10), P(38, 24), P(24, 38), P(10, 24), P(24, 10)]], branches: []),
]

struct Lines: Shape {
    let lines: [Line]
    func path(in _: CGRect) -> Path {
        Path { p in for l in lines { p.move(to: l[0]); l.dropFirst().forEach { p.addLine(to: $0) } } }
    }
}

struct RuneMotif: View {
    let rune: Rune; let section: String; let style: String; let weight: CGFloat
    var body: some View {
        let c = fills(section)
        let st = StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)
        let all = Lines(lines: rune.staves + rune.branches)
        ZStack {
            switch style {
            case "colour":
                all.stroke(c.deep, style: st)
            case "two":
                Lines(lines: rune.staves).stroke(c.deep, style: st)
                Lines(lines: rune.branches).stroke(rune.staves.isEmpty ? c.deep : c.middle, style: st).blendMode(.screen)
            default:
                all.stroke(Color(white: 0.96), style: st)
            }
        }
        .frame(width: 48, height: 48).compositingGroup()
    }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
    let r = ImageRenderer(content: v.frame(width: 48, height: 48))
    r.scale = 6
    try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
        .write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
}

let picks: [(String, [String])] = [
    ("definitions", ["ansuz", "kenaz"]),
    ("examples", ["mannaz", "raido"]),
    ("synonyms", ["gebo", "ehwaz"]),
    ("antonyms", ["dagaz"]),
    ("origin", ["othala", "ingwaz"]),
]
let weights: [(String, CGFloat)] = [("icon", 3.6), ("bold", 5.4)]

MainActor.assumeIsolated {
    for (section, names) in picks {
        save(Today(section: section), "today-\(section)")
        for name in names {
            for style in ["colour", "two", "ink"] {
                for (wn, w) in weights {
                    save(RuneMotif(rune: runes[name]!, section: section, style: style, weight: w), "\(name)-\(style)-\(wn)")
                }
            }
        }
    }
}
print("ok")
