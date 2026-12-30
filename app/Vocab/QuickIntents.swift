import AppIntents
import SwiftUI

struct QuickSearchIntent: AppIntent {
    static let title: LocalizedStringResource = "Search in Rune"
    static let description = IntentDescription("Type a word, read its meaning and add it to your words.")
    static let supportedModes: IntentModes = .background

    @Parameter(title: "Word",
               inputOptions: String.IntentInputOptions(keyboardType: .default, capitalizationType: .none, autocorrect: false,
                                                       smartQuotes: false, smartDashes: false),
               requestValueDialog: "Search in Rune")
    var word: String

    @MainActor func perform() async throws -> some IntentResult & ShowsSnippetIntent {
        let search = QuickSearch.shared
        do {
            await search.begin(word)
            if search.phase == .missing {
                search.present()
                try await requestConfirmation(actionName: .lookUp, snippetIntent: QuickCardIntent())
                await search.lookUp()
            }
            search.present()
            guard search.canAdd else { return .result(snippetIntent: QuickCardIntent()) }
            try await requestConfirmation(actionName: .add, snippetIntent: QuickCardIntent())
            search.keep()
            return .result(snippetIntent: EmptySnippetIntent())
        } catch {
            search.end()
            throw error
        }
    }
}

struct QuickCardIntent: SnippetIntent {
    static let title: LocalizedStringResource = "Word card"
    static let isDiscoverable = false

    @MainActor func perform() async throws -> some IntentResult & ShowsSnippetView {
        .result(view: QuickCard(face: QuickSearch.shared.face))
    }
}

struct OpenInRuneIntent: AppIntent {
    static let title: LocalizedStringResource = "Open in Rune"
    static let isDiscoverable = false
    static let supportedModes: IntentModes = .foreground

    @MainActor func perform() async throws -> some IntentResult {
        Arrivals.shared.pick = QuickSearch.shared.pick
        QuickSearch.shared.end()
        return .result()
    }
}

struct RuneShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: QuickSearchIntent(), phrases: ["Search in \(.applicationName)"],
                    shortTitle: "Search in Rune", systemImageName: "magnifyingglass")
    }
}

extension ConfirmationActionName {
    static var lookUp: ConfirmationActionName {
        .custom(acceptLabel: "Look up", acceptAlternatives: [], denyLabel: "Cancel", denyAlternatives: [])
    }
}
