import SwiftUI

nonisolated struct EditIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        path.move(to: p(3.78181, 16.3092))
        path.addLine(to: p(3, 21))
        path.addLine(to: p(7.69086, 20.2182))
        path.addCurve(to: p(9.84119, 19.1116), control1: p(8.50544, 20.0825), control2: p(9.25725, 19.6956))
        path.addLine(to: p(20.4198, 8.53288))
        path.addCurve(to: p(20.4197, 5.73126), control1: p(21.1934, 7.75922), control2: p(21.1934, 6.5049))
        path.addLine(to: p(18.2687, 3.58024))
        path.addCurve(to: p(15.4669, 3.58027), control1: p(17.495, 2.80658), control2: p(16.2406, 2.80659))
        path.addLine(to: p(4.88841, 14.159))
        path.addCurve(to: p(3.78181, 16.3092), control1: p(4.30447, 14.7429), control2: p(3.91757, 15.4947))
        path.closeSubpath()
        path.move(to: p(14, 6))
        path.addLine(to: p(18, 10))
        return path
    }

    static func style(_ lineWidth: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
    }
}

nonisolated struct BookmarkIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        path.move(to: p(8.5, 3))
        path.addLine(to: p(15.5, 3))
        path.addQuadCurve(to: p(18.5, 6), control: p(18.5, 3))
        path.addLine(to: p(18.5, 21))
        path.addLine(to: p(12, 16.5))
        path.addLine(to: p(5.5, 21))
        path.addLine(to: p(5.5, 6))
        path.addQuadCurve(to: p(8.5, 3), control: p(5.5, 3))
        path.closeSubpath()
        return path
    }
}

nonisolated struct EditIconCut: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        var path = Path()
        path.move(to: CGPoint(x: ox + 14 * s, y: oy + 6 * s))
        path.addLine(to: CGPoint(x: ox + 18 * s, y: oy + 10 * s))
        return path
    }
}

struct FilledIcon<Glyph: Shape>: View {
    let glyph: Glyph
    var lineWidth: CGFloat = 1.8

    var body: some View {
        ZStack {
            glyph.fill()
            glyph.stroke(style: EditIcon.style(lineWidth))
        }
        .overlay {
            if glyph is EditIcon {
                EditIconCut()
                    .stroke(style: EditIcon.style(lineWidth * 0.9))
                    .blendMode(.destinationOut)
            }
        }
        .compositingGroup()
    }
}
