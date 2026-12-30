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
