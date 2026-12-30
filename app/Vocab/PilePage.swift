import SwiftUI

@MainActor
final class PilePick {
    var id = WordDetailView.Chunk.meaningID
}

struct CloseLabel: ViewModifier {
    let pile: PileTrack?

    func body(content: Content) -> some View {
        content.accessibilityLabel(pile?.isOpen == true ? "Put the card back" : "Close")
    }
}
