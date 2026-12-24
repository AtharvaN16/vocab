import SwiftUI

struct FlagMark: View {
    let language: Language
    var size: CGFloat = 26

    private static let grid: CGFloat = 26

    var body: some View {
        Canvas { context, box in
            context.scaleBy(x: box.width / Self.grid, y: box.height / Self.grid)
            Self.draw(language, in: context)
        }
        .frame(width: size, height: size)
        .clipShape(Circle())
        .accessibilityHidden(true)
    }

    private static func draw(_ language: Language, in context: GraphicsContext) {
        func box(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ color: Color, _ c: GraphicsContext? = nil) {
            (c ?? context).fill(Path(CGRect(x: x, y: y, width: w, height: h)), with: .color(color))
        }
        switch language {
        case .spanish:
            box(0, 0, 26, 7, Theme.flagRed)
            box(0, 7, 26, 12, Theme.flagYellow)
            box(0, 19, 26, 7, Theme.flagRed)
        case .french:
            box(0, 0, 9, 26, Theme.flagBlue)
            box(9, 0, 8, 26, .ink)
            box(17, 0, 9, 26, Theme.flagRed)
        case .english:
            box(0, 0, 26, 26, .ink)
            for i in [0, 2, 4, 6] { box(0, CGFloat(i) * 3.72, 26, 3.72, Theme.flagRed) }
            box(0, 0, 13, 14.86, Theme.flagBlue)
            for (x, y) in [(4.6, 5.0), (9.2, 5.0), (4.6, 10.4), (9.2, 10.4)] {
                context.fill(star(CGPoint(x: x, y: y), 1.9), with: .color(.ink))
            }
        case .korean:
            box(0, 0, 26, 26, .ink)
            let centre = turned(context, 33.7)
            centre.fill(halfDisc(top: true), with: .color(Theme.flagRed))
            centre.fill(halfDisc(top: false), with: .color(Theme.flagBlue))
            centre.fill(Path(ellipseIn: CGRect(x: 7, y: 10, width: 6, height: 6)), with: .color(Theme.flagRed))
            centre.fill(Path(ellipseIn: CGRect(x: 13, y: 10, width: 6, height: 6)), with: .color(Theme.flagBlue))
            let bars: [(Double, [Bool])] = [(33.7, [true, true, true]), (146.3, [false, true, false]),
                                            (-33.7, [true, false, true]), (213.7, [false, false, false])]
            for (angle, whole) in bars {
                let c = turned(context, angle)
                for (i, full) in whole.enumerated() {
                    let x = 1.9 + CGFloat(i) * 1.75
                    if full {
                        box(x, 10.2, 1.15, 5.6, Theme.flagBar, c)
                    } else {
                        box(x, 10.2, 1.15, 2.4, Theme.flagBar, c)
                        box(x, 13.4, 1.15, 2.4, Theme.flagBar, c)
                    }
                }
            }
        }
    }

    private static func turned(_ context: GraphicsContext, _ degrees: Double) -> GraphicsContext {
        var c = context
        c.translateBy(x: 13, y: 13)
        c.rotate(by: .degrees(degrees))
        c.translateBy(x: -13, y: -13)
        return c
    }

    private static func halfDisc(top: Bool) -> Path {
        var p = Path()
        p.addArc(center: CGPoint(x: 13, y: 13), radius: 6, startAngle: .degrees(180), endAngle: .degrees(0),
                 clockwise: !top)
        p.closeSubpath()
        return p
    }

    private static func star(_ c: CGPoint, _ r: CGFloat) -> Path {
        var p = Path()
        p.addLines((0..<10).map { i in
            let t = -CGFloat.pi / 2 + CGFloat(i) * .pi / 5, z = i % 2 == 0 ? r : r * 0.4
            return CGPoint(x: c.x + z * cos(t), y: c.y + z * sin(t))
        })
        p.closeSubpath()
        return p
    }
}
