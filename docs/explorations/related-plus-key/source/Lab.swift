import SwiftUI

@MainActor @Observable final class Lab {
    static let it = Lab()
    static var pile = PileTrack(cards: CardTrack())
    static let target = "Buoyant"
    static let found = [Sense(partOfSpeech: "Adjective", definition: "Cheerful and optimistic, even after a setback.", examples: []),
                        Sense(partOfSpeech: "Adjective", definition: "Able to float on water or in the air.", examples: [])]
    var hide: String?
    var fill: CGFloat?
    var kept: CGFloat?
    var added = false
    var press: CGFloat = 0
    var morph: Double = 0
    var lit: CGFloat = 0
    func bright(_ text: String) -> CGFloat { text == Self.target ? lit : 0 }
    func glyph(_ text: String) -> some View {
        let m = text == Self.target ? morph : 0
        var d = GlyphLines.tick - GlyphLines.plus
        d.scale(by: m)
        let side = 9.6 + 1.8 * m
        return MorphGlyph(lines: GlyphLines.plus + d)
            .stroke(Color(white: 0.88), style: StrokeStyle(lineWidth: 2 + 0.4 * m, lineCap: .round, lineJoin: .round))
            .frame(width: side, height: side)
    }
    func tile(_ text: String) -> (CGFloat, CGFloat)? {
        guard text == Self.target, let fill, let kept else { return nil }
        return (fill, kept)
    }
}

struct LabToast: View {
    var body: some View { ToastView(toast: .done("Added to", "All words"), undo: {}, onDismiss: {}) }
}

struct LabPill: View {
    var body: some View {
        ToastPill(toast: .pill("Added to", "All words")) {}
            .padding(.horizontal, Theme.headerKey + 32)
            .padding(.top, 8)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
