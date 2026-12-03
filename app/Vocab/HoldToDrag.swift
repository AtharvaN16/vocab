import SwiftUI

enum HoldToDrag {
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
                guard case .second(true, _) = value else { return }
                onEnded()
            }
    }
}
