import SwiftUI
import SwiftData

@main
struct VocabApp: App {
    init() {
        #if DEBUG
        SlowNetwork.installFromArguments()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            root.pageOverlayHost()
        }
        .modelContainer(VocabStore.container)
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        Group {
            if BreakUI.enabled {
                BreakUIRoot { DeckView() }
            } else {
                DeckView()
            }
        }
        .background { if TouchSpots.enabled { TouchSpotsHost().allowsHitTesting(false) } }
        #else
        DeckView()
        #endif
    }
}
