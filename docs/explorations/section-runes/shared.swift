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

