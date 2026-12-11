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
            root
        }
        .modelContainer(VocabStore.container)
    }

    @ViewBuilder private var root: some View {
        #if DEBUG
        if BreakUI.enabled {
            BreakUIRoot { DeckView() }
        } else {
            DeckView()
        }
        #else
        DeckView()
        #endif
    }
}
