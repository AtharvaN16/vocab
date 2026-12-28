import SwiftUI

@MainActor
final class PilePick {
    var id = WordDetailView.Chunk.meaningID
}

struct PagePull: ViewModifier {
    let pile: PileTrack?
    let opening: PageOpening?
    let enabled: Bool
    let landed: () -> Void

    func body(content: Content) -> some View {
        content.modifier(OpeningPull(opening: opening, enabled: enabled && pile?.isOpen != true, landed: landed))
    }
}

struct CloseLabel: ViewModifier {
    let pile: PileTrack?

    func body(content: Content) -> some View {
        content.accessibilityLabel(pile?.isOpen == true ? "Put the card back" : "Close")
    }
}
