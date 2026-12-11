typealias Line = [CGPoint]
func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
func dnT(_ cx: CGFloat, _ cy: CGFloat, _ w: CGFloat, _ h: CGFloat) -> Line {
    [P(cx, cy + h / 2), P(cx + w / 2, cy - h / 2), P(cx - w / 2, cy - h / 2), P(cx, cy + h / 2)]
}

func wave(_ y: CGFloat) -> Line { [P(8, y), P(16, y - 8), P(24, y), P(32, y - 8), P(40, y)] }
let dropW: CGFloat = 19, dropH: CGFloat = 15.75
struct BigThree: View {
    var body: some View {
        let c = fills("origin")
        ZStack {
            Lines(lines: [dnT(24, 15.125, dropW, dropH)]).fill(c.deep)
            Lines(lines: [dnT(13.5, 32.875, dropW, dropH), dnT(34.5, 32.875, dropW, dropH)]).fill(c.middle).blendMode(.screen)
        }
        .frame(width: 48, height: 48).compositingGroup()
    }
}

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

struct Approx: View {
    let weight: CGFloat
    var body: some View {
        let c = fills("synonyms")
        let st = StrokeStyle(lineWidth: weight, lineCap: .round, lineJoin: .round)
        ZStack {
            Lines(lines: [wave(20.5)]).stroke(c.deep, style: st)
            Lines(lines: [wave(35.5)]).stroke(c.middle, style: st).blendMode(.screen)
        }
        .frame(width: 48, height: 48).compositingGroup()
    }
}

struct FallingThree: View {
    var body: some View {
        let c = fills("origin")
        ZStack {
            Lines(lines: [dnT(24, 16, 16, 14)]).fill(c.deep)
            Lines(lines: [dnT(14.75, 32, 16, 14), dnT(33.25, 32, 16, 14)]).fill(c.middle).blendMode(.screen)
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

MainActor.assumeIsolated {
    for s in ["definitions", "examples", "synonyms", "antonyms", "origin"] { save(Today(section: s), "today-\(s)") }
    for (n, w) in [("icon", 3.6), ("bold", 5.4), ("heavy", 7.2)] as [(String, CGFloat)] { save(Approx(weight: w), "approx-\(n)") }
    save(FallingThree(), "falling-three-old")
    save(BigThree(), "falling-three")
    save(Approx(weight: 6.6), "approx-tuned")
}
print("ok")
