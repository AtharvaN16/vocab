import SwiftUI

nonisolated enum Flag: String, CaseIterable, Sendable {
    case england
    case france = "fr"
    case germany = "de"
    case greece = "gr"
    case india = "in"
    case italy = "it"
    case korea = "kr"
    case netherlands = "nl"
    case norse = "non"
    case spain = "es"
    case unitedStates = "us"
    case vatican = "va"

    var asset: String { "flag-\(rawValue)" }

    static func ring(_ size: CGFloat) -> CGFloat { max(1, size * 0.065) }
}

extension Language {
    nonisolated var flag: Flag {
        switch self {
        case .english: .unitedStates
        case .french: .france
        case .german: .germany
        case .korean: .korea
        case .spanish: .spain
        }
    }
}

struct FlagMark: View {
    let language: Language
    var size: CGFloat = 26

    var body: some View {
        let ring = Flag.ring(size)
        Image(language.flag.asset)
            .resizable()
            .clipShape(Circle())
            .padding(ring / 2)
            .overlay { Circle().strokeBorder(Color.ink, lineWidth: ring) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
