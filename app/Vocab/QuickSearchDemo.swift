#if DEBUG
import Foundation

enum QuickSearchDemo {
    static func runFromArguments() async {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-quickCard") else { return }
        let word = args[safe: i + 1] ?? "caprice"
        try? await Task.sleep(for: .seconds(2))
        let search = QuickSearch.shared
        print("QUICK begin", word)
        await search.begin(word)
        print("QUICK phase", search.phase)
        search.present()
        QuickCardIntent.reload()
        try? await Task.sleep(for: .seconds(4))
        guard search.phase == .missing else { return print("QUICK end") }
        await search.lookUp()
        print("QUICK phase", search.phase, search.pick.text)
        search.present()
    }
}
#endif
