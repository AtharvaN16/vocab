import SwiftUI

struct PileGrow<Content: View>: View {
    let track: PileTrack?
    @ViewBuilder let content: (CGFloat) -> Content
    @Environment(\.pileCopy) private var copy
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var grown: CGFloat {
        guard let track, !copy else { return copy ? 0 : 1 }
        return reduceMotion ? 1 : PilePose.grown(track.lift.value)
    }

    var body: some View { content(grown) }
}

struct PileTiles<Tiles: View>: View {
    let track: PileTrack?
    let words: [String]
    @ViewBuilder let tiles: Tiles
    @Environment(\.pileCopy) private var copy

    var body: some View {
        if track != nil, copy {
            TileFlow(grown: 0, copy: true) { ForEach(words, id: \.self) { PilePill(text: $0.capitalizedFirst) } }
        } else {
            PileGrow(track: track) { grown in TileFlow(grown: grown) { tiles } }
        }
    }
}

nonisolated struct TileFit: Equatable, LayoutValueKey {
    let small: CGFloat
    let new: CGFloat

    static let defaultValue: TileFit? = nil

    static func places(_ widths: [CGFloat], on lines: [Int], tall: CGFloat, gap: CGFloat) -> [CGPoint] {
        var x: CGFloat = 0
        return widths.indices.map { i in
            if i > 0, lines[i] != lines[i - 1] { x = 0 }
            defer { x += widths[i] + gap }
            return CGPoint(x: x, y: CGFloat(lines[i]) * (tall + gap))
        }
    }

    static func small(_ widths: [CGFloat], on lines: [Int]) -> [CGPoint] { places(widths, on: lines, tall: PilePill.height, gap: PilePill.gap) }

    static func open(_ widths: [CGFloat], on lines: [Int]) -> [CGPoint] { places(widths, on: lines, tall: WordTile.height, gap: CardPose.tileGap) }
}

struct TileFlow: Layout {
    let grown: CGFloat
    var copy = false

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let widths = Self.widths(subviews), room = proposal.width ?? .infinity, lines = Self.lines(subviews, widths, in: room)
        let places = copy ? TileFit.small(widths, on: lines) : TileFit.open(widths, on: lines)
        let fills = room.isFinite && subviews.contains { $0[TileFit.self] != nil }
        return CGSize(width: fills ? room : zip(places, widths).map { $0.x + $1 }.max() ?? 0,
                      height: places.last.map { $0.y + (copy ? PilePill.height : WordTile.height) } ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let widths = Self.widths(subviews), lines = Self.lines(subviews, widths, in: bounds.width)
        let open = TileFit.open(widths, on: lines)
        let small = grown < 1 ? TileFit.small(zip(subviews, widths).map { $0[TileFit.self]?.small ?? $1 }, on: lines) : open
        for (i, tile) in subviews.enumerated() {
            tile.place(at: CGPoint(x: bounds.minX + OpeningCurve.mix(small[i].x, open[i].x, grown),
                                   y: bounds.minY + OpeningCurve.mix(small[i].y, open[i].y, grown)), proposal: .unspecified)
        }
    }

    private static func widths(_ subviews: Subviews) -> [CGFloat] { subviews.map { $0.sizeThatFits(.unspecified).width } }

    private static func lines(_ subviews: Subviews, _ widths: [CGFloat], in room: CGFloat) -> [Int] {
        CardPose.lines(zip(subviews, widths).map { $0[TileFit.self]?.new ?? $1 }, in: room)
    }
}

struct PilePill: View {
    let text: String

    nonisolated static let height: CGFloat = 32
    nonisolated static let corner: CGFloat = 10.5
    nonisolated static let pad: CGFloat = 11
    nonisolated static let gap: CGFloat = 7
    nonisolated static let room: CGFloat = 281
    private static let textSize: CGFloat = 19
    private static let font = UIFont.systemFont(ofSize: textSize, weight: .semibold)

    var body: some View {
        let label = Self.label(text)
        Word(text: text, label: label)
            .foregroundStyle(WordTone.plain.ink(0))
            .offset(x: Self.pad)
            .frame(width: label + 2 * Self.pad, height: Self.height, alignment: .leading)
            .background(WordTone.plain.dim)
            .clipShape(RoundedRectangle(cornerRadius: Self.corner, style: .continuous))
            .layoutValue(key: TileFit.self, value: Self.fit(text))
    }

    struct Word: View {
        let text: String
        let label: CGFloat

        var body: some View {
            Text(verbatim: text)
                .font(.system(size: PilePill.textSize, weight: .semibold))
                .tracking(Theme.definitionTracking)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: label, alignment: .leading)
        }
    }

    static func label(_ text: String) -> CGFloat {
        min(ceil((text as NSString).size(withAttributes: [.font: font, .kern: Theme.definitionTracking]).width) + 1, room - 2 * pad)
    }

    static func fit(_ text: String) -> TileFit { TileFit(small: label(text) + 2 * pad, new: WordTile.newWidth(text)) }
}

struct RootsPlace: ViewModifier {
    let track: PileTrack?
    @Environment(\.pileCopy) private var copy
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .offset(y: copy || reduceMotion ? 0 : track.map { $0.rootsDrop * (1 - min(1, $0.lift.value)) } ?? 0)
            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(RollLayout.space)).minY } action: { track?.note(roots: $0, copy: copy) }
    }
}

struct MeaningRoom<Content: View>: View {
    let text: String
    let examples: [WordDetailView.Example]
    let translated: Bool
    @ViewBuilder let content: (Bool) -> Content
    @Environment(\.cardRoom) private var room
    @Environment(\.cardColumn) private var column

    var body: some View {
        let column = translated ? WordCards.readingWidth : column
        let small = room > 0 && !MeaningFit.fits(text, with: examples, in: room, column: column)
        content(small)
            .frame(maxWidth: small ? WordCards.readingWidth : column, alignment: .leading)
    }
}

@MainActor enum MeaningFit {
    private static let leastFoot: CGFloat = 65
    private static let meaning = UIFont.systemFont(ofSize: Theme.sheetMeaningSize, weight: .semibold)
    private static let example = UIFont.italicSystemFont(ofSize: 18)
    private static let plain = UIFont.systemFont(ofSize: 18, weight: .medium)
    private static let latin = UIFont.systemFont(ofSize: 17)

    static func column(of card: CGFloat) -> CGFloat {
        (card - CardTitle.sides) * Theme.sheetMeaningSize / Theme.cardDefinitionSize
    }

    static func gap(from size: CGFloat) -> CGFloat {
        let deck = UIFont.systemFont(ofSize: size, weight: .semibold).lineHeight
        return (meaning.lineHeight + Theme.sheetMeaningSpacing) * size / Theme.sheetMeaningSize - deck
    }

    static func sameLines(_ text: String, titled title: String, on card: CGFloat) -> Bool {
        let room = card - CardTitle.sides, text = text.capitalizedFirst
        let size = CardTitle.definitionSize(beside: CardTitle.scale(for: title, width: room))
        return breaks(text, size, in: room) == breaks(text, Theme.sheetMeaningSize, in: column(of: card))
    }

    private static func breaks(_ text: String, _ size: CGFloat, in width: CGFloat) -> [Int] {
        let typed = CTTypesetterCreateWithAttributedString(NSAttributedString(string: text, attributes: [
            .font: UIFont.systemFont(ofSize: size, weight: .semibold), .kern: Theme.definitionTracking
        ]))
        let end = (text as NSString).length
        var out: [Int] = [], from = 0
        while from < end {
            let count = CTTypesetterSuggestLineBreak(typed, from, Double(width))
            guard count > 0 else { break }
            from += count
            out.append(from)
        }
        return out
    }

    static func fits(_ text: String, with examples: [WordDetailView.Example], in room: CGFloat, column: CGFloat = WordCards.readingWidth) -> Bool {
        let foot = examples.map(height).max() ?? 0
        let top = WordCards.notePad + CardPose.label + CardPose.titleGap + tall(text.capitalizedFirst, meaning, in: column, spacing: Theme.sheetMeaningSpacing)
        return top + RollLayout.gap + max(leastFoot, foot) + WordCards.notePad <= room
    }

    private static func height(_ example: WordDetailView.Example) -> CGFloat {
        tall(example.text, Self.example)
            + (example.lines?.latin.map { 8 + tall($0, latin) } ?? 0)
            + (example.lines?.english.map { 10 + tall($0, plain) } ?? 0)
    }

    private static func tall(_ text: String, _ font: UIFont, in width: CGFloat = WordCards.readingWidth, spacing: CGFloat = 0) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = spacing
        return ceil((text as NSString).boundingRect(with: CGSize(width: width, height: .greatestFiniteMagnitude),
                                                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                                                    attributes: [.font: font, .kern: Theme.definitionTracking, .paragraphStyle: style],
                                                    context: nil).height)
    }
}

struct LiftHaptics: ViewModifier {
    let track: PileTrack

    func body(content: Content) -> some View {
        content
            .background { Watch(track: track) }
            .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.6), trigger: track.lifts)
            .sensoryFeedback(.impact(weight: .medium), trigger: track.lands)
    }

    private struct Watch: View {
        let track: PileTrack

        var body: some View {
            Color.clear
                .onChange(of: track.arrived) { _, now in if now { track.land() } }
                .accessibilityHidden(true)
        }
    }
}
