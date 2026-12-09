import SwiftUI
import SwiftData

@main
struct VocabApp: App {
    @AppStorage("appearance") private var appearanceRaw = Appearance.system.rawValue

    init() {
        #if DEBUG
        SlowNetwork.installFromArguments()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            root
                .preferredColorScheme(Appearance(rawValue: appearanceRaw)?.colorScheme)
        }
        .modelContainer(for: [Word.self, WordCollection.self], inMemory: Self.testStore)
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

    private static var testStore: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-uiTestStore")
        #else
        false
        #endif
    }
}
