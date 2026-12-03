import SwiftUI

/// The AI's mark: a four-point sparkle whose sides are arcs cut in from the corners of its
/// square ("Classic" in docs/explorations/ai-sparkle-picker.html). It is filled the word page
/// motifs' way (`SectionMotif`): violet, light at the top left to deep at the bottom right,
/// lifted toward white in dark mode.
///
/// `size` is the square it's drawn in; the points reach 87.5% of it, so a size about a fifth
/// larger than the text beside it matches a glyph's ink. `pulsing` dims and restores it while
/// the AI works (still under Reduce Motion). `muted` draws it flat in faint ink, for marks that
/// only say "the AI wrote this".
struct AISparkle: View {
    var size: CGFloat
    var pulsing = false
    var muted = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    var body: some View {
        SparkleShape()
            .fill(muted ? AnyShapeStyle(Color.ink3) : AnyShapeStyle(Self.sweep))
            .frame(width: size, height: size)
            .opacity(dim ? 0.4 : 1)
            .task(id: pulsing) {
                guard pulsing, !reduceMotion else {
                    if dim { withAnimation(.easeOut(duration: 0.2)) { dim = false } }
                    return
                }
                while !Task.isCancelled {
                    withAnimation(.easeInOut(duration: 0.7)) { dim.toggle() }
                    try? await Task.sleep(for: .seconds(0.7))
                }
            }
            .accessibilityHidden(true)
    }

    /// Violet: (light, dark) for each end. Light mode runs B488F2 to 62259F; dark mode is the
    /// pale and deep ends of the same family, lifted 15% and 25% toward white.
    private static let sweep = LinearGradient(
        colors: [dynamic(light: 0xB488F2, dark: 0xE8D5FF), dynamic(light: 0x62259F, dark: 0x9D6EDD)],
        startPoint: .topLeading, endPoint: .bottomTrailing)

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        func ui(_ v: UInt32) -> UIColor {
            UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
                    blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }
}

extension AISparkle {
    /// The sparkle as a template image, for setting inside a line of text (`Text(Image)`),
    /// where it takes the text's foreground style. 20 pt, about a fifth over 22 pt text's
    /// letters, as `size` suggests.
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

/// Points 21 units from the centre on a 48-unit grid, each side an arc of radius 25.2 (1.2 × the
/// point's reach) bowed in toward the middle. Drawn as short segments along each arc.
nonisolated struct SparkleShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: 24, y: 24), reach: CGFloat = 21, radius = reach * 1.2
        let points = [CGPoint(x: c.x, y: c.y - reach), CGPoint(x: c.x + reach, y: c.y),
                      CGPoint(x: c.x, y: c.y + reach), CGPoint(x: c.x - reach, y: c.y)]
        var p = Path()
        p.move(to: points[0])
        for k in 0..<4 {
            let a = points[k], b = points[(k + 1) % 4]
            // The arc's centre sits outside the sparkle, beyond the chord's midpoint.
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
