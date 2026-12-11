import Foundation

enum SupportLinks {
    static let privacyPolicy = URL(string: "https://antar.dev/rune/privacy")!
    static let terms = URL(string: "https://antar.dev/rune/tos")!
    static let support = URL(string: "https://antar.dev/rune/support")!
    static let all = [privacyPolicy, terms, support]

    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "Version \(short) (\(build))"
    }
}
