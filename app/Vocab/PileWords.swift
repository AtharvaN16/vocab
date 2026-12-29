import SwiftUI

struct PileSwap<Words: View, Tiles: View>: View {
    let track: PileTrack?
    let index: Int
    @ViewBuilder let words: Words
    @ViewBuilder let tiles: Tiles
    @Environment(\.pileCopy) private var copy

    var body: some View {
        if let track, copy {
            line(track)
        } else if let track {
            tiles
                .modifier(PileSwapPose(track: track, index: index, share: PilePose.tiles))
                .overlay(alignment: .topLeading) {
                    line(track)
                        .fixedSize(horizontal: false, vertical: true)
                        .modifier(PileSwapPose(track: track, index: index, share: PilePose.words))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
        } else {
            tiles
        }
    }

    private func line(_ track: PileTrack) -> some View { words.frame(width: WordCards.readingWidth, alignment: .leading) }
}

private struct PileSwapPose: ViewModifier {
    let track: PileTrack
    let index: Int
    let share: (CGFloat) -> CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let shown = share(reduceMotion ? 1 : track.lift.value), blurs = track.cards.section == index && shown < 0.99 && shown > 0.01
        content
            .blur(radius: blurs ? 6 * (1 - shown) : 0)
            .opacity(shown)
    }
}

struct PileWords: View {
    struct Entry: Equatable {
        let text: String
        let saved: Bool
    }

    let entries: [Entry]

    private static let longest = 18

    var body: some View {
        entries.enumerated().reduce(Text(verbatim: "")) { line, next in
            let text = next.offset == 0 ? next.element.text.capitalizedFirst : next.element.text
            let word = Text(verbatim: text.count > Self.longest ? text.softHyphenated : text)
                .foregroundStyle(Theme.grey(next.element.saved ? PileInk.lead : PileInk.quiet))
            let comma = Text(verbatim: next.offset == entries.count - 1 ? "" : ", ").foregroundStyle(Theme.grey(PileInk.quiet))
            return Text("\(line)\(word)\(comma)")
        }
        .font(Theme.sheetOriginFont)
        .tracking(Theme.definitionTracking)
        .lineSpacing(Theme.sheetOriginSpacing)
        .fixedSize(horizontal: false, vertical: true)
    }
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
    @ViewBuilder let content: (Bool) -> Content
    @Environment(\.cardRoom) private var room

    var body: some View { content(room > 0 && !MeaningFit.fits(text, with: examples, in: room)) }
}

@MainActor enum MeaningFit {
    private static let leastFoot: CGFloat = 65
    private static let meaning = UIFont.systemFont(ofSize: Theme.sheetMeaningSize, weight: .semibold)
    private static let example = UIFont.italicSystemFont(ofSize: 18)
    private static let plain = UIFont.systemFont(ofSize: 18, weight: .medium)
    private static let latin = UIFont.systemFont(ofSize: 17)

    static func fits(_ text: String, with examples: [WordDetailView.Example], in room: CGFloat) -> Bool {
        let foot = examples.map(height).max() ?? 0
        let top = WordCards.notePad + CardPose.label + CardPose.titleGap + tall(text.capitalizedFirst, meaning, spacing: Theme.sheetMeaningSpacing)
        return top + RollLayout.gap + max(leastFoot, foot) + WordCards.notePad <= room
    }

    private static func height(_ example: WordDetailView.Example) -> CGFloat {
        tall(example.text, Self.example)
            + (example.lines?.latin.map { 8 + tall($0, latin) } ?? 0)
            + (example.lines?.english.map { 10 + tall($0, plain) } ?? 0)
    }

    private static func tall(_ text: String, _ font: UIFont, spacing: CGFloat = 0) -> CGFloat {
        let style = NSMutableParagraphStyle()
        style.lineSpacing = spacing
        return ceil((text as NSString).boundingRect(with: CGSize(width: WordCards.readingWidth, height: .greatestFiniteMagnitude),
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
