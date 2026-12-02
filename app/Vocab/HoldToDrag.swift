import SwiftUI

/// Picking up a row by its grip: hold first, then drag. A brush of the grip, or a scroll
/// that happens to start on it, lifts nothing; the row lifts the moment the hold completes
/// (`onLift`, before the finger moves), then follows the finger (`onChanged`).
/// Used by the words editor and Edit collections; `ReorderList` holds the same way through
/// a UIKit long press (`RowHold`), so a whole row can be held without catching the scroll.
enum HoldToDrag {
    /// How long the grip must be held before the row lifts.
    static let hold: Double = 0.3

    static func gesture(onLift: @escaping () -> Void,
                        onChanged: @escaping (DragGesture.Value) -> Void,
                        onEnded: @escaping () -> Void) -> some Gesture {
        LongPressGesture(minimumDuration: hold)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .onChanged { value in
                guard case .second(true, let drag) = value else { return }
                if let drag { onChanged(drag) } else { onLift() }
            }
            .onEnded { value in
                // A hold that never completed lifted nothing, so there's nothing to drop.
                guard case .second(true, _) = value else { return }
                onEnded()
            }
    }
}
