import SwiftData
import SwiftUI

struct StackMini: Hashable {
    let word: String
    let meaning: String?
    var favorite = false

    init(_ word: Word, meaning: String?) {
        self.word = word.title
        self.meaning = meaning
        favorite = word.collections.contains { $0.isFavorites }
    }

    init(word: String, meaning: String?) {
        self.word = word
        self.meaning = meaning
    }

    static let empty = [StackMini(word: "No words yet", meaning: "Collection empty."),
                        StackMini(word: DeckGesture.collect.title, meaning: DeckGesture.collect.line)]

}

final class StackMiniMemory {
    private struct Entry {
        let senses: Data
        let details: Data?
        let curated: Data?
        let meaning: String?
    }

    private var kept: [PersistentIdentifier: Entry] = [:]

    func mini(_ word: Word) -> StackMini {
        let id = word.persistentModelID
        let senses = word.sensesData, details = word.detailsData, curated = word.curatedData
        if let old = kept[id], old.senses == senses, old.details == details, old.curated == curated {
            return StackMini(word, meaning: old.meaning)
        }
        let meaning = word.primaryDefinition
        kept[id] = Entry(senses: senses, details: details, curated: curated, meaning: meaning)
        return StackMini(word, meaning: meaning)
    }

    func first(of scope: DeckScope, in words: [Word]) -> [StackMini] {
        scope.sort.apply(to: words, custom: scope.customOrder).prefix(MiniFan.most).map(mini)
    }
}

enum MiniFan {
    static let most = 4
    static let width: CGFloat = 60
    static let fullCard = CGSize(width: 325, height: 457)
    static var height: CGFloat { width * fullCard.height / fullCard.width }
    static var scale: CGFloat { width / fullCard.width }
    static let step: CGFloat = 0.86
    static let lift = 0.09
    static let tilts: [[[Double]]] = [
        [[], [-3], [-5, 4], [-6, 2, -3], [-7, 3, -2, 6]],
        [[], [3], [4, -3], [4, -3, 5], [4, -5, 2, -3]],
        [[], [-2], [-3, 5], [-3, 5, -2], [-3, 6, -4, 2]],
        [[], [4], [5, -4], [5, -2, 4], [5, -2, 4, -6]],
    ]
    static let drops: [[[CGFloat]]] = [
        [[], [0], [2, 0], [3, -1, 2], [4, -1, 1, 3]],
        [[], [0], [0, 2], [1, 2, -1], [1, 3, -1, 2]],
        [[], [0], [1, 0], [2, 0, 3], [2, 0, 3, -1]],
        [[], [0], [0, 1], [0, 3, 1], [0, 2, -1, 4]],
    ]

    static func fan(for created: Date) -> Int {
        let seed = Int(created.timeIntervalSinceReferenceDate)
        return (seed % tilts.count + tilts.count) % tilts.count
    }

    static func tilt(_ i: Int, of n: Int, fan: Int) -> Double { tilts[fan % tilts.count][n][i] }

    static func drop(_ i: Int, of n: Int, fan: Int) -> CGFloat { drops[fan % drops.count][n][i] }

    static func fanWidth(_ n: Int) -> CGFloat {
        CGFloat(max(n, 1) - 1) * width * step + width
    }

    static func center(of i: Int, count n: Int, fan: Int) -> CGPoint {
        CGPoint(x: CGFloat(i) * width * step + width / 2, y: drop(i, of: n, fan: fan) + height / 2)
    }
}

struct StackTileFace: View {
    let tile: StackTile

    var body: some View {
        ZStack(alignment: .top) {
            StackTileTitle(tile: tile)
            MiniFanView(minis: tile.minis, top: tile.top, fan: tile.fan)
                .padding(.top, StackMetrics.cardsTop)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.name), \(tile.count == 1 ? "1 word" : "\(tile.count.formatted()) words")")
    }
}

struct StackTileTitle: View {
    let tile: StackTile

    var body: some View {
        HStack(spacing: 8) {
            StackTileIcon(icon: tile.icon, size: StackMetrics.titleIconSize)
            HStack(spacing: 6) {
                Text(tile.name)
                    .foregroundStyle(Color.ink)
                    .lineLimit(1)
                Text(tile.count.formatted())
                    .monospacedDigit()
                    .foregroundStyle(Color.ink4)
                    .fixedSize()
            }
            .font(StackMetrics.titleFont)
        }
        .padding(.horizontal, 24)
        .padding(.top, StackMetrics.titleTop)
    }
}

struct StackTileIcon: View {
    let icon: StackTile.Icon
    let size: CGFloat

    var body: some View {
        Group {
            switch icon {
            case .motif(let kind): SectionMotif(kind: kind, size: size, still: true, drawn: true)
            case .flag(let language): FlagMark(language: language, size: size)
            case .mark(let color): CollectionMark(color: color, size: size)
            case .guide:
                Image(systemName: "questionmark.circle.fill")
                    .font(.system(size: StackMetrics.guideGlyphSize, weight: Theme.glyphWeight))
                    .symbolRenderingMode(.palette)
                    .foregroundStyle(Theme.page, Color.ink2)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct MiniFanView: View {
    let minis: [StackMini]
    var top = 0
    var fan = 0
    var hidesTop = false
    var gather: CGFloat = 1

    var body: some View {
        let slots = minis.isEmpty ? StackMini.empty : minis
        let n = slots.count
        let step = MiniFan.width * MiniFan.step
        let lead = min(max(top, 0), n - 1)
        let home = MiniFan.center(of: lead, count: n, fan: fan)
        let back = 1 - gather
        ZStack(alignment: .topLeading) {
            ForEach(0..<n, id: \.self) { i in
                let own = MiniFan.center(of: i, count: n, fan: fan)
                let tilt = MiniFan.tilt(i, of: n, fan: fan)
                MiniCard(mini: slots[i])
                    .rotationEffect(.degrees(tilt + (MiniFan.tilt(lead, of: n, fan: fan) - tilt) * Double(back)))
                    .offset(x: CGFloat(i) * step + (home.x - own.x) * back,
                            y: MiniFan.drop(i, of: n, fan: fan) + (home.y - own.y) * back)
                    .opacity(hidesTop && i == top ? 0 : i == lead || gather >= 1 ? 1 : StackZoom.window(0, 0.25, gather))
                    .zIndex(i == top ? Double(n) : Double(n - 1 - i))
            }
        }
        .frame(width: MiniFan.fanWidth(n), height: MiniFan.height, alignment: .topLeading)
        .compositingGroup()
        .accessibilityHidden(true)
    }
}

struct MiniCard: View {
    let mini: StackMini?

    @Environment(\.miniCardWidth) private var cardWidth

    var body: some View {
        let s = MiniFan.width / cardWidth
        ZStack(alignment: .topLeading) {
            CardSurface()
            Color.white.opacity(MiniFan.lift)
            if let mini {
                CardFace(title: mini.word, definition: mini.meaning, surface: false, favorited: mini.favorite)
            }
        }
        .frame(width: cardWidth, height: MiniFan.height / s, alignment: .topLeading)
        .scaleEffect(s, anchor: .topLeading)
        .frame(width: MiniFan.width, height: MiniFan.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 28 * s, style: .continuous))
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 1, y: 0.5)
        .shadow(color: .black.opacity(0.5), radius: 7, y: 4)
    }
}

extension EnvironmentValues {
    @Entry var miniCardWidth: CGFloat = MiniFan.fullCard.width
}
