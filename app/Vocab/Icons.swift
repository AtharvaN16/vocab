import SwiftUI

nonisolated struct TrashIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        path.move(to: p(18.8516, 16.3743))
        path.addLine(to: p(19.5, 6))
        path.addLine(to: p(4.5, 6))
        path.addLine(to: p(5.14839, 16.3743))
        path.addCurve(to: p(6.26426, 21.1865), control1: p(5.315, 19.0401), control2: p(5.39831, 20.373))
        path.addCurve(to: p(11.1367, 22), control1: p(7.13021, 22), control2: p(8.46571, 22))
        path.addLine(to: p(12.8633, 22))
        path.addCurve(to: p(17.7357, 21.1865), control1: p(15.5343, 22), control2: p(16.8698, 22))
        path.addCurve(to: p(18.8516, 16.3743), control1: p(18.6017, 20.373), control2: p(18.685, 19.0401))
        path.closeSubpath()
        path.move(to: p(16, 6))
        path.addLine(to: p(21, 6))
        path.move(to: p(16, 6))
        path.addLine(to: p(15.3778, 4.34082))
        path.addCurve(to: p(14.4402, 2.50292), control1: p(15.0007, 3.33524), control2: p(14.8122, 2.83245))
        path.addCurve(to: p(14.0501, 2.2326), control1: p(14.3213, 2.39765), control2: p(14.1904, 2.3069))
        path.addCurve(to: p(12, 2), control1: p(13.6109, 2), control2: p(13.074, 2))
        path.addCurve(to: p(9.9499, 2.2326), control1: p(10.926, 2), control2: p(10.3891, 2))
        path.addCurve(to: p(9.55982, 2.50292), control1: p(9.8096, 2.3069), control2: p(9.67865, 2.39765))
        path.addCurve(to: p(8.62219, 4.34082), control1: p(9.18783, 2.83245), control2: p(8.99928, 3.33524))
        path.addLine(to: p(8, 6))
        path.move(to: p(16, 6))
        path.addLine(to: p(8, 6))
        path.move(to: p(3, 6))
        path.addLine(to: p(8, 6))
        return path
    }

    static func style(_ lineWidth: CGFloat) -> StrokeStyle {
        StrokeStyle(lineWidth: lineWidth, lineCap: .round, lineJoin: .round)
    }
}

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
            glyph.stroke(style: TrashIcon.style(lineWidth))
        }
        .overlay {
            if glyph is EditIcon {
                EditIconCut()
                    .stroke(style: TrashIcon.style(lineWidth * 0.9))
                    .blendMode(.destinationOut)
            }
        }
        .compositingGroup()
    }
}
