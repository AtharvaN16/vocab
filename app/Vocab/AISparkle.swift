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

    private static let sweep: LinearGradient = {
        let l = Theme.aiGlowHex(light: true), d = Theme.aiGlowHex(light: false)
        return LinearGradient(colors: [dynamic(light: l.hi, dark: d.hi), dynamic(light: Theme.aiSparkleDeepHex, dark: d.low)],
                              startPoint: .topLeading, endPoint: .bottomTrailing)
    }()

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        func ui(_ v: UInt32) -> UIColor {
            UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
                    blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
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

extension AISparkle {
    static let glyph: UIImage = {
        let size = CGSize(width: 20, height: 20)
        let path = SparkleShape().path(in: CGRect(origin: .zero, size: size))
        return UIGraphicsImageRenderer(size: size).image { _ in
            UIColor.black.setFill()
            UIBezierPath(cgPath: path.cgPath).fill()
        }
        .withRenderingMode(.alwaysTemplate)
    }()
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
