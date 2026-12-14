import SwiftUI

struct AISparkle: View {
    var size: CGFloat
    var pulsing = false
    var muted = false
    var tint: Color? = nil

    var body: some View {
        SparkleShape()
            .fill(tint.map { AnyShapeStyle($0) } ?? (muted ? AnyShapeStyle(Color.ink3) : AnyShapeStyle(Self.sweep)))
            .frame(width: size, height: size)
            .workingPulse(pulsing)
            .accessibilityHidden(true)
    }

    private static let sweep = LinearGradient(colors: [Theme.aiGlow.hi, Theme.aiGlow.low],
                                              startPoint: .topLeading, endPoint: .bottomTrailing)
}

struct WorkingPulse: ViewModifier {
    var active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    static let low = 0.4

    func body(content: Content) -> some View {
        content
            .opacity(dim ? Self.low : 1)
            .task(id: active) {
                guard active, !reduceMotion else {
                    if dim { withAnimation(.strongEaseOut(0.2)) { dim = false } }
                    return
                }
                while !Task.isCancelled {
                    withAnimation(.easeInOut(duration: 0.7)) { dim.toggle() }
                    try? await Task.sleep(for: .seconds(0.7))
                }
            }
    }
}

extension View {
    func workingPulse(_ active: Bool = true) -> some View {
        modifier(WorkingPulse(active: active))
    }
}
nonisolated struct SparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: 24, y: 24), reach: CGFloat = 21, radius = reach * 1.2
        let points = [CGPoint(x: c.x, y: c.y - reach), CGPoint(x: c.x + reach, y: c.y),
                      CGPoint(x: c.x, y: c.y + reach), CGPoint(x: c.x - reach, y: c.y)]
        var p = Path()
        p.move(to: points[0])
        for k in 0..<4 {
            let a = points[k], b = points[(k + 1) % 4]
            let mid = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            let half = hypot(b.x - a.x, b.y - a.y) / 2
            let out = CGPoint(x: mid.x - c.x, y: mid.y - c.y), len = hypot(out.x, out.y)
            let h = (radius * radius - half * half).squareRoot()
            let centre = CGPoint(x: mid.x + out.x / len * h, y: mid.y + out.y / len * h)
            let a0 = atan2(a.y - centre.y, a.x - centre.x)
            var delta = atan2(b.y - centre.y, b.x - centre.x) - a0
            if delta > .pi { delta -= 2 * .pi } else if delta < -.pi { delta += 2 * .pi }
            for i in 1...20 {
                let t = a0 + delta * CGFloat(i) / 20
                p.addLine(to: CGPoint(x: centre.x + cos(t) * radius, y: centre.y + sin(t) * radius))
            }
        }
        p.closeSubpath()
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width / 48, y: rect.height / 48))
    }
}

struct CollectMotif: View {
    let progress: Double
    let armed: Bool
    var size: CGFloat = 60

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            BookmarkShape().fill(Color.ink3).opacity(1 - progress)
            BookmarkShape().fill(Accent.graphite.motifGradient).opacity(progress)
            PlusShape()
                .fill(.black)
                .scaleEffect(armed || reduceMotion ? 1 : 0.6, anchor: UnitPoint(x: 0.5, y: PlusShape.centre.y / 48))
                .blur(radius: armed || reduceMotion ? 0 : 2 * size / 48)
                .opacity(armed ? 1 : 0)
                .animation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.32, bounce: 0.35), value: armed)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

nonisolated private struct BookmarkShape: Shape {
    func path(in rect: CGRect) -> Path {
        let (x0, x1, y0, y1): (CGFloat, CGFloat, CGFloat, CGFloat) = (11, 37, 5, 43)
        let r: CGFloat = 5, corner: CGFloat = 3, tip: CGFloat = 2.6
        let apex = CGPoint(x: (x0 + x1) / 2, y: y1 - 9)
        func along(_ a: CGPoint, _ b: CGPoint, _ d: CGFloat) -> CGPoint {
            let dx = b.x - a.x, dy = b.y - a.y, l = max(hypot(dx, dy), 0.001)
            return CGPoint(x: a.x + dx / l * d, y: a.y + dy / l * d)
        }
        let br = CGPoint(x: x1, y: y1), bl = CGPoint(x: x0, y: y1)
        var p = Path()
        p.move(to: CGPoint(x: x0 + r, y: y0))
        p.addLine(to: CGPoint(x: x1 - r, y: y0))
        p.addQuadCurve(to: CGPoint(x: x1, y: y0 + r), control: CGPoint(x: x1, y: y0))
        p.addLine(to: CGPoint(x: x1, y: y1 - corner))
        p.addQuadCurve(to: along(br, apex, corner), control: br)
        p.addLine(to: along(apex, br, tip))
        p.addQuadCurve(to: along(apex, bl, tip), control: apex)
        p.addLine(to: along(bl, apex, corner))
        p.addQuadCurve(to: CGPoint(x: x0, y: y1 - corner), control: bl)
        p.addLine(to: CGPoint(x: x0, y: y0 + r))
        p.addQuadCurve(to: CGPoint(x: x0 + r, y: y0), control: CGPoint(x: x0, y: y0))
        p.closeSubpath()
        return p.applying(CGAffineTransform(scaleX: rect.width / 48, y: rect.height / 48))
    }
}

nonisolated private struct PlusShape: Shape {
    static let centre = CGPoint(x: 24, y: 20)

    func path(in rect: CGRect) -> Path {
        let length: CGFloat = 16, thickness: CGFloat = 4.5, c = Self.centre
        var p = Path()
        p.addRoundedRect(in: CGRect(x: c.x - thickness / 2, y: c.y - length / 2, width: thickness, height: length),
                         cornerSize: CGSize(width: thickness / 2, height: thickness / 2))
        p.addRoundedRect(in: CGRect(x: c.x - length / 2, y: c.y - thickness / 2, width: length, height: thickness),
                         cornerSize: CGSize(width: thickness / 2, height: thickness / 2))
        return p.applying(CGAffineTransform(scaleX: rect.width / 48, y: rect.height / 48))
    }
}
enum Accent {
    case ink, graphite

    private var tone: UInt32 {
        switch self {
        case .ink: 0xF5F5F5
        case .graphite: 0xB8B8BE
        }
    }

    private var motifDeep: UInt32 {
        switch self {
        case .ink: 0x121212
        case .graphite: 0x3A3A3C
        }
    }

    var fill: Color { Color(uiColor: hex(tone)) }
    var glyph: Color { Color(uiColor: hex(0x000000)) }

    var gradient: LinearGradient {
        let start = Color(uiColor: hex(blend(tone, 0xF4E9D4, 0.8)))
        return LinearGradient(colors: [start, start, fill], startPoint: .leading, endPoint: .trailing)
    }

    var motifGradient: LinearGradient {
        let tint = blend(motifDeep, 0xFFFFFF, 0.82)
        let top = blend(tint, 0xFFFFFF, 0.15), bottom = blend(motifDeep, 0xFFFFFF, 0.25)
        return LinearGradient(colors: [Color(uiColor: hex(top)), Color(uiColor: hex(bottom))],
                              startPoint: .top, endPoint: .bottom)
    }
}

nonisolated func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ s: UInt32) -> Double { Double(v >> s & 0xFF) }
    func mix(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) << s }
    return mix(16) | mix(8) | mix(0)
}

nonisolated func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

struct ToastView: View {
    private static let undoInk = Theme.page.mix(with: .ink, by: 0.3, in: .device)

    var glyph = "checkmark"
    let text: String
    var undo: (() -> Void)?
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: glyph)
                .font(.system(size: 14, weight: .bold))
            Text(text)
                .lineLimit(2)
                .contentTransition(.opacity)
            if let undo {
                Button {
                    undo()
                    onDismiss()
                } label: {
                    Text("Undo")
                        .foregroundStyle(Self.undoInk)
                        .padding(.horizontal, 6)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .padding(.trailing, -12)
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.page)
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .background(Color.ink, in: Theme.cardActionShape)
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .contentShape(Theme.cardActionShape)
        .onTapGesture(perform: onDismiss)
        .gesture(DragGesture(minimumDistance: 8).onEnded { v in
            if v.translation.height < 0 { onDismiss() }
        })
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityActions {
            if let undo {
                Button("Undo") {
                    undo()
                    onDismiss()
                }
            }
        }
    }
}

