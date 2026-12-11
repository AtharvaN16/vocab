let spring = Spring(duration: 0.6, bounce: 0)
func prog(_ t: Double, _ delay: Double) -> Double { t <= delay ? 0 : spring.value(target: 1.0, time: t - delay) }

struct WaveShape: Shape {
    let trough: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: 8, y: trough))
            for k in 1...4 { p.addLine(to: CGPoint(x: 8 + CGFloat(k) * 8, y: k.isMultiple(of: 2) ? trough : trough - 8)) }
        }
    }
}
struct DropShape: Shape {
    let x: CGFloat, y: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: y + 7.875)); p.addLine(to: CGPoint(x: x + 9.5, y: y - 7.875))
            p.addLine(to: CGPoint(x: x - 9.5, y: y - 7.875)); p.closeSubpath()
        }
    }
}
let style = StrokeStyle(lineWidth: 6.6, lineCap: .round, lineJoin: .round)

struct SynFrame: View {
    let t: Double
    var body: some View {
        let c = fills("synonyms")
        ZStack(alignment: .topLeading) {
            ForEach(0..<2, id: \.self) { k in
                let p = prog(t, Double(k) * 0.08)
                WaveShape(trough: k == 0 ? 20.5 : 35.5).trim(from: 0, to: p)
                    .stroke(k == 0 ? c.deep : c.middle, style: style)
                    .blendMode(k == 0 ? .normal : .screen).opacity(min(1, p))
            }
        }
        .frame(width: 48, height: 48, alignment: .topLeading).compositingGroup().blur(radius: 3 * (1 - prog(t, 0)))
    }
}
struct OriginFrame: View {
    let t: Double
    var body: some View {
        let c = fills("origin")
        let kids: [(CGFloat, CGFloat)] = [(13.5, 32.875), (34.5, 32.875)]
        ZStack(alignment: .topLeading) {
            ForEach(0..<2, id: \.self) { k in
                let p = prog(t, 0.1 + Double(k) * 0.04)
                let (x, y) = kids[k]
                DropShape(x: x, y: y).fill(c.middle)
                    .scaleEffect(0.5 + 0.5 * p, anchor: UnitPoint(x: x / 48, y: y / 48))
                    .offset(x: (24 - x) * (1 - p), y: (15.125 - y) * (1 - p)).opacity(min(1, p))
            }
            let p0 = prog(t, 0)
            DropShape(x: 24, y: 15.125).fill(c.deep).offset(y: -8 * (1 - p0)).opacity(min(1, p0))
        }
        .frame(width: 48, height: 48, alignment: .topLeading).compositingGroup().blur(radius: 3 * (1 - prog(t, 0)))
    }
}

struct Sheet: View {
    let times = stride(from: 0.0, through: 0.7, by: 0.05).map { $0 }
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(0..<2, id: \.self) { row in
                HStack(spacing: 8) {
                    ForEach(times, id: \.self) { t in
                        VStack(spacing: 2) {
                            Group { if row == 0 { SynFrame(t: t) } else { OriginFrame(t: t) } }.scaleEffect(2).frame(width: 96, height: 96)
                            Text(String(format: "%.2f", t)).font(.system(size: 11)).foregroundStyle(.gray)
                        }
                    }
                }
            }
        }
        .padding(12).background(Color.black)
    }
}
MainActor.assumeIsolated {
    let r = ImageRenderer(content: Sheet()); r.scale = 2
    try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/entrance-frames.png"))
}
print("ok")
