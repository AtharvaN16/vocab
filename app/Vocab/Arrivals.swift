import SwiftData
import SwiftUI

@Observable
final class Arrivals {
    static let shared = Arrivals()
    var pick: SearchPick?
}

struct ArrivalHost: ViewModifier {
    let open: (SearchPick) -> Void
    @Environment(\.modelContext) private var context
    @Environment(\.scenePhase) private var scenePhase
    private let arrivals = Arrivals.shared

    func body(content: Content) -> some View {
        content
            .onChange(of: arrivals.pick, initial: true) { _, pick in
                guard let pick else { return }
                arrivals.pick = nil
                open(pick)
            }
            .onChange(of: scenePhase, initial: true) { _, phase in
                guard phase == .active else { return }
                Task { await LaterWords.collect(in: context) }
            }
    }
}
