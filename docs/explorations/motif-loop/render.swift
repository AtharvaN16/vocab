import SwiftUI
import AppKit

enum Kind: Int, CaseIterable { case definitions, examples, synonyms, antonyms, origin, allWords, favorites }

let darkTones: [Kind: (UInt32, UInt32, UInt32)] = [
    .definitions: (0xA9C6FF, 0x6F8DF5, 0x3A4ED2), .examples: (0xFFDDA0, 0xF2B04F, 0xD9801A),
    .synonyms: (0xBDEED2, 0x6CC99D, 0x2A9068), .antonyms: (0xFFC2C6, 0xEE5A66, 0xB71C33),
    .origin: (0xFFD6C2, 0xE2906A, 0xB0582F), .allWords: (0xFFE6A3, 0xF1C449, 0xC99312),
    .favorites: (0xFFC8D8, 0xF47E9E, 0xC83E69),
]

func tone(_ v: UInt32, lift: Double) -> Color {
    func ch(_ s: UInt32) -> Double { let x = Double(v >> s & 0xFF) / 255; return x + (1 - x) * lift }
    return Color(red: ch(16), green: ch(8), blue: ch(0))
}

struct Fills { let deep, middle, light: LinearGradient }
func fills(_ k: Kind) -> Fills {
    let (a, m, b) = darkTones[k]!
    let light = tone(a, lift: 0.15), middle = tone(m, lift: 0.12), deep = tone(b, lift: 0.25)
    func sweep(_ f: Color, _ t: Color) -> LinearGradient { LinearGradient(colors: [f, t], startPoint: .topLeading, endPoint: .bottomTrailing) }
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
struct GridSquare: Shape {
    let row: Int, column: Int
    static func centre(_ i: Int) -> CGFloat { 11 + CGFloat(i) * 13 }
    func path(in _: CGRect) -> Path { Path(CGRect(x: Self.centre(column) - 5.5, y: Self.centre(row) - 5.5, width: 11, height: 11)) }
}
struct HeartCell: Shape {
    let row: Int, column: Int
    static let cells = [1, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 18, 22]
    static func centre(_ i: Int) -> CGFloat { 7.8 + CGFloat(i) * 8.4 }
    func path(in _: CGRect) -> Path { Path(CGRect(x: Self.centre(column) - 3.6, y: Self.centre(row) - 3.6, width: 7.2, height: 7.2)) }
}
struct Dot: Shape {
    let x: CGFloat, y: CGFloat
    static let parent = Dot(x: 24, y: 15.75)
    static let children = [Dot(x: 14.75, y: 32.25), Dot(x: 33.25, y: 32.25)]
    var anchor: UnitPoint { UnitPoint(x: x / 48, y: y / 48) }
    func path(in _: CGRect) -> Path { Path(ellipseIn: CGRect(x: x - 8.5, y: y - 8.5, width: 17, height: 17)) }
}
struct Ghost: Shape {
    let kind: Kind
    func path(in r: CGRect) -> Path {
        var p = Path()
        switch kind {
        case .definitions: p.addPath(Starburst().path(in: r))
        case .examples: [7, 26].forEach { p.addPath(QuoteMark(x: $0).path(in: r)) }
        case .synonyms: [4, 20].forEach { p.addPath(Diamond(x: $0).path(in: r)) }
        case .antonyms: [true, false].forEach { p.addPath(HalfDisc(left: $0).path(in: r)) }
        case .origin: ([Dot.parent] + Dot.children).forEach { p.addPath($0.path(in: r)) }
        case .allWords: (0..<9).forEach { p.addPath(GridSquare(row: $0 / 3, column: $0 % 3).path(in: r)) }
        case .favorites: HeartCell.cells.forEach { p.addPath(HeartCell(row: $0 / 5, column: $0 % 5).path(in: r)) }
        }
        return p
    }
}

func spring(_ t: Double, _ d: Double = 0.6) -> Double {
    if t <= 0 { return 0 }
    let w = 2 * Double.pi / d
    return 1 - (1 + w * t) * exp(-w * t)
}
func sway(_ t: Double, delay: Double = 0) -> Double {
    let legs = max(0, t - delay) / 3.2
    let along = legs.truncatingRemainder(dividingBy: 2)
    return (1 - cos(.pi * min(along, 2 - along))) / 2
}

struct Motif: View {
    let kind: Kind
    let build: Double
    var exit: Double = 0
    var ghost: Double = 1
    var size: CGFloat
    var body: some View {
        let c = fills(kind)
        let idle = max(0, build - 0.9)
        let out = spring(exit, 0.35)
        func p(_ d: Double, _ dur: Double = 0.6) -> Double { spring(build - d, dur) }
        func piece(_ v: some View, from: CGSize, delay: Double = 0, drift: CGSize = .zero, driftDelay: Double = 0) -> some View {
            let k = p(delay), s = sway(idle, delay: driftDelay)
            return v.offset(x: from.width * (1 - k) + drift.width * s, y: from.height * (1 - k) + drift.height * s).opacity(k)
        }
        let shapes = ZStack(alignment: .topLeading) {
            switch kind {
            case .definitions:
                let k = p(0, 0.8)
                Starburst().fill(c.deep)
                    .rotationEffect(.degrees(idle * 12 - 120 * (1 - k)))
                    .scaleEffect(0.4 + 0.6 * k).opacity(k)
            case .examples:
                ForEach(0..<2, id: \.self) { i in
                    piece(QuoteMark(x: i == 0 ? 7 : 26).fill(i == 0 ? c.deep : c.middle), from: CGSize(width: -10, height: 0),
                          delay: Double(i) * 0.09, drift: CGSize(width: 0, height: -1.6), driftDelay: Double(i) * 0.3)
                }
            case .synonyms:
                piece(Diamond(x: 4).fill(c.deep), from: .zero, drift: CGSize(width: -1.6, height: 0))
                piece(Diamond(x: 20).fill(c.middle).blendMode(.screen), from: CGSize(width: -12, height: 0), delay: 0.12, drift: CGSize(width: 1.6, height: 0))
            case .antonyms:
                piece(HalfDisc(left: true).fill(c.deep), from: CGSize(width: 4, height: 0), drift: CGSize(width: -1.6, height: 0))
                piece(HalfDisc(left: false).fill(c.light), from: CGSize(width: -4, height: 0), drift: CGSize(width: 1.6, height: 0))
            case .origin:
                piece(Dot.parent.fill(c.deep), from: CGSize(width: 0, height: -8))
                ForEach(0..<2, id: \.self) { i in
                    let d = Dot.children[i], k = p(0.1 + Double(i) * 0.04)
                    d.fill(c.middle).scaleEffect(0.2 + 0.8 * k, anchor: d.anchor).opacity(k).offset(y: i == 1 ? -sway(idle) : 0)
                }
            case .allWords:
                ForEach(0..<9, id: \.self) { i in
                    let r = i / 3, col = i % 3, k = p(Double(r + col) * 0.05)
                    let centre = UnitPoint(x: GridSquare.centre(col) / 48, y: GridSquare.centre(r) / 48)
                    GridSquare(row: r, column: col).fill([c.deep, c.middle, c.light][(r + col) % 3])
                        .scaleEffect((0.5 + 0.5 * k) * (i == 8 ? 1 - 0.2 * sway(idle) : 1), anchor: centre).opacity(k)
                }
            case .favorites:
                ForEach(HeartCell.cells, id: \.self) { cell in
                    let r = cell / 5, col = cell % 5, k = p(Double(r + col) * 0.04)
                    let centre = UnitPoint(x: HeartCell.centre(col) / 48, y: HeartCell.centre(r) / 48)
                    HeartCell(row: r, column: col).fill([c.deep, c.middle, c.light][(r + col) % 3])
                        .scaleEffect((0.5 + 0.5 * k) * (r == 4 ? 1 - 0.2 * sway(idle) : 1), anchor: centre).opacity(k)
                }
            }
        }
        return ZStack(alignment: .topLeading) {
            Ghost(kind: kind).fill(Color(white: 0.96)).opacity(0.1 * ghost * (1 - p(0, 0.6)) + 0.1 * ghost * out)
            shapes.frame(width: 48, height: 48, alignment: .topLeading).compositingGroup()
                .blur(radius: 3 * (1 - p(0)) + 3 * out).opacity(1 - out)
        }
        .frame(width: 48, height: 48, alignment: .topLeading)
        .scaleEffect(size / 48, anchor: .topLeading)
        .frame(width: size, height: size, alignment: .topLeading)
    }
}

let W: CGFloat = 720, H: CGFloat = 900, L = 12.0
func wrap(_ x: Double) -> Double { (x.truncatingRemainder(dividingBy: L) + L).truncatingRemainder(dividingBy: L) }

struct Relay: View {
    let T: Double
    var body: some View {
        let slot = L / 7, size: CGFloat = 330
        ZStack(alignment: .topLeading) {
            Color.black
            ForEach(Kind.allCases, id: \.self) { k in
                let local = wrap(T - Double(k.rawValue) * slot)
                if local < slot + 0.8 {
                    Motif(kind: k, build: local, exit: local - (slot - 0.12), ghost: 0, size: size)
                        .offset(x: (W - size) / 2, y: (H - size) / 2)
                }
            }
        }
    }
}

struct Wave: View {
    let T: Double
    static let starts: [Double] = {
        var s = [0.5], g = 0.34
        for _ in 1..<7 { s.append(s.last! + g); g *= 0.86 }
        return s
    }()
    var body: some View {
        let size: CGFloat = 170, gap: CGFloat = 40
        let step = size + gap
        let rows: [[Kind]] = [[.definitions, .examples], [.synonyms, .antonyms, .origin], [.allWords, .favorites]]
        ZStack(alignment: .topLeading) {
            Color.black
            ForEach(0..<3, id: \.self) { r in
                ForEach(0..<rows[r].count, id: \.self) { i in
                    let k = rows[r][i], n = CGFloat(rows[r].count)
                    let x = W / 2 + (CGFloat(i) - (n - 1) / 2) * step - size / 2
                    let y = H / 2 + CGFloat(r - 1) * (size + 30) - size / 2
                    Motif(kind: k, build: T - Wave.starts[k.rawValue], exit: T - 9.0, size: size).offset(x: x, y: y)
                }
            }
        }
    }
}

struct Prism: View {
    let T: Double
    var body: some View {
        let ring: CGFloat = 196, r = ring * sin(.pi / 7) * 1.22
        ZStack(alignment: .topLeading) {
            Color.black
            ZStack(alignment: .topLeading) {
                ForEach(Kind.allCases, id: \.self) { k in
                    let i = Double(k.rawValue)
                    let out = spring(T - (1.0 + 0.36 * (1 - pow(0.86, i)) / 0.14), 1.1) * (1 - spring(T - 8.4, 2.0))
                    let a = -Double.pi / 2 + 2 * Double.pi * i / 7 + T * 12 * .pi / 180
                    let cx = W / 2 + CGFloat(cos(a)) * ring * out, cy = H / 2 + CGFloat(sin(a)) * ring * out
                    let sc = 0.3 + 0.7 * out
                    Circle().fill(fills(k).deep).frame(width: 2 * r, height: 2 * r)
                        .scaleEffect(sc).offset(x: cx - r, y: cy - r).blendMode(.screen)
                }
            }.compositingGroup()
        }
    }
}

struct Deck: View {
    let T: Double
    static let starts: [Double] = {
        var s = [0.5], g = 0.3
        for _ in 1..<7 { s.append(s.last! + g); g *= 0.86 }
        return s
    }()
    var body: some View {
        let s: CGFloat = 250, step: CGFloat = s / 4
        let ox = (W - (s + 6 * step)) / 2, oy = (H - (s + 6 * step)) / 2
        ZStack(alignment: .topLeading) {
            Color.black
            ZStack(alignment: .topLeading) {
                ForEach(Kind.allCases, id: \.self) { k in
                    let i = CGFloat(k.rawValue)
                    let b = T - Deck.starts[k.rawValue]
                    let pIn = spring(b), gather = spring(T - 8.4, 1.8)
                    let unit = s / 20
                    let sw = CGFloat(sway(max(0, b - 0.9), delay: Double(i) * 0.2)) * 1.2 * unit
                    let pos = i * step * (1 - gather)
                    Rectangle().fill(fills(k).deep).frame(width: s, height: s)
                        .offset(x: ox + pos - 10 * unit * (1 - pIn) + sw, y: oy + pos - 10 * unit * (1 - pIn) + sw)
                        .opacity(pIn * (1 - spring(T - 9.4, 1.4)))
                }
            }.compositingGroup()
        }
    }
}

@MainActor func frame(_ v: some View) -> Data {
    let r = ImageRenderer(content: v.frame(width: W, height: H))
    r.scale = 1
    let cg = r.cgImage!
    let w = Int(W), h = Int(H)
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
    return Data(bytes)
}

@MainActor func run() {
    let which = CommandLine.arguments[1]
    let times: [Double] = CommandLine.arguments.count > 2
        ? CommandLine.arguments[2].split(separator: ",").map { Double($0)! }
        : (0..<Int(L * 30)).map { Double($0) / 30 }
    let out = FileHandle.standardOutput
    for t in times {
        switch which {
        case "relay": out.write(frame(Relay(T: t)))
        case "wave": out.write(frame(Wave(T: t)))
        case "prism": out.write(frame(Prism(T: t)))
        default: out.write(frame(Deck(T: t)))
        }
    }
}
MainActor.assumeIsolated { run() }
