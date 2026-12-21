import SwiftUI

struct StackMini: Hashable {
    let word: String
    let meaning: String?

    init(_ word: Word) {
        self.word = word.text
        meaning = word.primaryDefinition
    }

    init(word: String, meaning: String?) {
        self.word = word
        self.meaning = meaning
    }

    static let empty = [StackMini(word: "No words yet", meaning: "Collection empty."),
                        StackMini(word: DeckGesture.collect.title, meaning: DeckGesture.collect.line)]

    static func first(of scope: DeckScope, in words: [Word]) -> [StackMini] {
        scope.sort.apply(to: words, custom: scope.customOrder).prefix(MiniFan.most).map(StackMini.init)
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
    static let tilts: [[Double]] = [[], [-3], [-5, 4], [-6, 2, -3], [-7, 3, -2, 6]]
    static let drops: [[CGFloat]] = [[], [0], [2, 0], [3, -1, 2], [4, -1, 1, 3]]
}

struct StackTileFace: View {
    let tile: StackTile

    var body: some View {
        ZStack(alignment: .top) {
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
            MiniFanView(minis: tile.minis)
                .padding(.top, StackMetrics.cardsTop)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(tile.name), \(tile.count == 1 ? "1 word" : "\(tile.count.formatted()) words")")
    }
}

struct StackTileIcon: View {
    let icon: StackTile.Icon
    let size: CGFloat

    var body: some View {
        Group {
            switch icon {
            case .motif(let kind): SectionMotif(kind: kind, size: size, still: true, drawn: true)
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

    var body: some View {
        let slots = minis.isEmpty ? StackMini.empty : minis
        let n = slots.count
        let step = MiniFan.width * MiniFan.step
        ZStack(alignment: .topLeading) {
            ForEach(0..<n, id: \.self) { i in
                MiniCard(mini: slots[i])
                    .rotationEffect(.degrees(MiniFan.tilts[n][i]))
                    .offset(x: CGFloat(i) * step, y: MiniFan.drops[n][i])
                    .zIndex(minis.isEmpty ? Double(n - i) : Double(i))
            }
        }
        .frame(width: CGFloat(n - 1) * step + MiniFan.width, height: MiniFan.height, alignment: .topLeading)
        .compositingGroup()
        .accessibilityHidden(true)
    }
}

struct MiniCard: View {
    let mini: StackMini?

    var body: some View {
        let s = MiniFan.scale
        ZStack(alignment: .topLeading) {
            CardSurface()
            Color.white.opacity(MiniFan.lift)
            if let mini {
                VStack(alignment: .leading, spacing: 14) {
                    Text(mini.word.capitalizedFirst)
                        .font(.system(size: Theme.cardWordSize, weight: Theme.titleWeight))
                        .tracking(Theme.wordTracking)
                        .foregroundStyle(Color.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(Theme.cardWordMinScale)
                        .padding(.bottom, 6)
                    if let meaning = mini.meaning {
                        Text(meaning.capitalizedFirst)
                            .font(.system(size: Theme.cardDefinitionSize, weight: .semibold))
                            .tracking(Theme.definitionTracking)
                            .foregroundStyle(Color.ink3)
                    }
                }
                .padding(32)
            }
        }
        .frame(width: MiniFan.fullCard.width, height: MiniFan.fullCard.height, alignment: .topLeading)
        .scaleEffect(s, anchor: .topLeading)
        .frame(width: MiniFan.width, height: MiniFan.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 28 * s, style: .continuous))
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 1, y: 0.5)
        .shadow(color: .black.opacity(0.5), radius: 7, y: 4)
    }
}
