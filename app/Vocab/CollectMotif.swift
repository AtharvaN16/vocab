import SwiftUI

nonisolated enum Cushion {
    static let filling = Animation.spring(duration: 0.5, bounce: 0.3)
    static let emptying = Animation.spring(duration: 0.28, bounce: 0)
    static let opening = Animation.spring(duration: 0.32, bounce: 0.35)
    static let drawn: CGFloat = 1.2
    private static let growth = 0.07

    static func isFlat(_ fill: Double) -> Bool { fill < 0.001 }
    static func size(_ size: CGFloat, fill: Double) -> CGFloat { size * (1 + growth * max(0, fill)) }
}

struct CollectMotif: View {
    let progress: Double
    let armed: Bool
    var size: CGFloat = 60

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let full = armed && !reduceMotion
        CushionFill(fill: full ? 1 : 0, progress: progress, armed: armed, size: size)
            .animation(full ? Cushion.filling : Cushion.emptying, value: full)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .task {
                _ = try? await CushionBookmark.shader(size: 1, fill: 0, hole: 0, grey: 0, pixel: 1).compile(as: .colorEffect)
            }
    }
}

private struct CushionFill: View, Animatable {
    var fill: Double
    let progress: Double
    let armed: Bool
    let size: CGFloat

    nonisolated var animatableData: Double {
        get { fill }
        set { fill = newValue }
    }

    var body: some View {
        let flat = Cushion.isFlat(fill)
        ZStack {
            FlatBookmark(progress: progress, armed: armed, size: size)
                .opacity(flat ? 1 : 0)
            CushionBookmark(hole: armed ? 1 : 0, fill: fill, progress: progress, size: size)
                .animation(Cushion.opening, value: armed)
                .opacity(flat ? 0 : 1)
        }
    }
}

struct CushionBookmark: View, Animatable {
    var hole: Double
    let fill: Double
    let progress: Double
    let size: CGFloat
    @Environment(\.displayScale) private var displayScale

    nonisolated var animatableData: Double {
        get { hole }
        set { hole = newValue }
    }

    var body: some View {
        let canvas = size * Cushion.drawn
        Rectangle()
            .fill(.white)
            .frame(width: canvas, height: canvas)
            .colorEffect(Self.shader(size: canvas, fill: fill, hole: hole, grey: 1 - progress, pixel: 1 / displayScale))
            .scaleEffect(1 / Cushion.drawn)
            .frame(width: size, height: size)
    }

    static func shader(size: CGFloat, fill: Double, hole: Double, grey: Double, pixel: CGFloat) -> Shader {
        let tones = Accent.graphite.motifTones
        return ShaderLibrary.collectCushion(.float2(size / 2, size / 2), .float(Cushion.size(size, fill: fill)), .float(fill),
                                            .float(hole), .float(min(1, max(0, grey))), .float(pixel),
                                            .color(tones.top), .color(tones.bottom), .color(.ink3))
    }
}

private struct FlatBookmark: View {
    let progress: Double
    let armed: Bool
    let size: CGFloat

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
                .animation(reduceMotion ? .easeOut(duration: 0.2) : Cushion.opening, value: armed)
                .blendMode(.destinationOut)
        }
        .compositingGroup()
        .frame(width: size, height: size)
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
