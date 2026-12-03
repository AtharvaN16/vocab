import SwiftUI

/// The bookmark shown above the deck while a card is pulled down to add it to a collection,
/// drawn in the same family as the word page's section motifs (`SectionMotif`).
///
/// A whole bookmark with soft corners, filled top to bottom with a gradient in the accent chosen
/// in the menu (`Accent.motifGradient`; Ink by default). Its colour
/// comes in with the pull: grey at the start, the gradient by the time the pull is far enough.
/// At the click (the pull is armed) a plus is punched out of it with a small spring, so the
/// bookmark says "this will add" at the moment letting go would add. With Reduce Motion the
/// plus only fades.
struct CollectMotif: View {
    /// 0…1: how far the pull has come.
    let progress: Double
    /// Past the commit distance: the plus is in.
    let armed: Bool
    var size: CGFloat = 60

    @AppStorage("accent") private var accentRaw = Accent.ink.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            BookmarkShape().fill(Color.ink3).opacity(1 - progress)
            BookmarkShape().fill((Accent(rawValue: accentRaw) ?? .ink).motifGradient).opacity(progress)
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

// MARK: - Shapes on a 48-unit grid, scaled to the rect

/// A bookmark 26 wide and 38 tall with softened corners and a rounded notch 9 deep.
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

/// A plus with rounded arms, 16 across and 4.5 thick, in the bookmark's upper body.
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
