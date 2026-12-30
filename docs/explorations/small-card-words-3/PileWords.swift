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

@MainActor enum WordsLab { static var way = "" }

struct PileWords: View {
    let words: [String]
    private static let longest = 18
    private func whole(_ t: String) -> String { t.count > Self.longest ? t.softHyphenated : t }
    private func text(_ t: String, _ grey: CGFloat = PileInk.quiet, font: Font = Theme.sheetOriginFont) -> some View {
        Text(verbatim: t).font(font).tracking(Theme.definitionTracking).lineSpacing(Theme.sheetOriginSpacing).foregroundStyle(Theme.grey(grey))
            .fixedSize(horizontal: false, vertical: true)
    }
    private static let dim: CGFloat = 0.36

    var body: some View {
        switch WordsLab.way {
        case "round": pills(tall: RootTile.height, size: RootTile.nameSize, pad: 9, corner: RootTile.height / 2, gap: 5, line: 8, room: 283, ink: Theme.grey(PileInk.quiet))
        case "roundink": pills(tall: RootTile.height, size: RootTile.nameSize, pad: 9, corner: RootTile.height / 2, gap: 5, line: 8, room: 283, ink: .ink)
        case "rect": pills(tall: 40, size: 19, pad: 13, corner: 13, gap: 8, line: 8, ink: Theme.grey(PileInk.quiet))
        case "rectlow": pills(tall: 32, size: 19, pad: 11, corner: 10.5, gap: 7, line: 7, room: 281, ink: Theme.grey(PileInk.quiet))
        case "tile":
            FlowLayout(spacing: CardPose.tileGap, lineSpacing: CardPose.tileGap) {
                ForEach(words, id: \.self) { WordTile(text: $0.capitalizedFirst, tone: .plain, standing: .new, onAdd: {}, onFolded: {}, onTap: {}) }
            }
            .frame(width: WordCards.tileRoom, alignment: .leading)
        case "soft": near(comma: 0.34)
        case "air": near(gap: 7, line: 10)
        case "caps": near(caps: true)
        case "few": near(most: 4)
        case "mix": near(comma: 0.34, gap: 4, line: 8).frame(width: WordCards.readingWidth + 16, alignment: .leading)
        case "list":
            let shown = words.count > 5 ? Array(words.prefix(4)) : words
            VStack(alignment: .leading, spacing: 7) {
                ForEach(shown, id: \.self) { text(whole($0.capitalizedFirst)) }
                if shown.count < words.count { text("\(words.count - shown.count) more", Self.dim) }
            }
        case "columns":
            WordColumns { ForEach(words, id: \.self) { text(whole($0.capitalizedFirst)) } }.frame(width: WordCards.tileRoom, alignment: .leading)
        case "room":
            FlowLayout(spacing: 20, lineSpacing: 9) { ForEach(words, id: \.self) { text(whole($0.capitalizedFirst)) } }
        case "dots":
            words.enumerated().reduce(Text(verbatim: "")) { line, next in
                let w = Text(verbatim: whole(next.offset == 0 ? next.element.capitalizedFirst : next.element)).foregroundStyle(Theme.grey(PileInk.quiet))
                return next.offset == 0 ? w : Text("\(line)\(Text(verbatim: "\u{00A0}\u{00A0}\u{00B7} ").foregroundStyle(Theme.grey(Self.dim))) \(w)")
            }
            .font(Theme.sheetOriginFont).tracking(Theme.definitionTracking).lineSpacing(Theme.sheetOriginSpacing).fixedSize(horizontal: false, vertical: true)
        case "three":
            VStack(alignment: .leading, spacing: 4) {
                ForEach(words.prefix(words.count == 4 ? 4 : 3), id: \.self) { text(whole($0.capitalizedFirst), font: Theme.sheetMeaningFont) }
                if words.count > 4 { text("\(words.count - 3) more", Self.dim).padding(.top, 5) }
            }
        default:
            text(words.enumerated().map { whole($0.offset == 0 ? $0.element.capitalizedFirst : $0.element) }.joined(separator: ", "))
        }
    }

    private func pills(tall: CGFloat, size: CGFloat, pad: CGFloat, corner: CGFloat, gap: CGFloat, line: CGFloat, room: CGFloat = WordCards.tileRoom, ink: Color) -> some View {
        FlowLayout(spacing: gap, lineSpacing: line) {
            ForEach(words, id: \.self) { w in
                Text(verbatim: w.capitalizedFirst).font(.system(size: size, weight: .semibold)).tracking(Theme.definitionTracking).lineLimit(1).minimumScaleFactor(0.7)
                    .foregroundStyle(ink).padding(.horizontal, pad).frame(height: tall)
                    .background(Theme.tile, in: RoundedRectangle(cornerRadius: corner, style: corner * 2 >= tall ? .circular : .continuous))
            }
        }
        .frame(width: room, alignment: .leading)
    }
    private func kept(_ t: String) -> String {
        let font = UIFont.systemFont(ofSize: 22, weight: .semibold)
        let wide = ((t + ",") as NSString).size(withAttributes: [.font: font, .kern: Theme.definitionTracking]).width
        return wide < WordCards.readingWidth ? t.replacingOccurrences(of: " ", with: "\u{00A0}") : t.contains(" ") ? t : t.softHyphenated
    }
    private func near(comma: CGFloat = PileInk.quiet, gap: CGFloat = 0, line: CGFloat = Theme.sheetOriginSpacing, caps: Bool = false, most: Int = 99) -> some View {
        let shown = words.count > most + 1 ? Array(words.prefix(most)) : words, left = words.count - shown.count
        var t = Text(verbatim: "")
        for (i, w) in shown.enumerated() {
            let word = Text(verbatim: kept(caps || i == 0 ? w.capitalizedFirst : w)).foregroundStyle(Theme.grey(PileInk.quiet))
            t = Text("\(t)\(word)")
            if i < shown.count - 1 {
                t = Text("\(t)\(Text(verbatim: ",").foregroundStyle(Theme.grey(comma)))\(Text(verbatim: " ").tracking(Theme.definitionTracking + gap))")
            }
        }
        if left > 0 { t = Text("\(t)\(Text(verbatim: "  +\(left)").foregroundStyle(Theme.grey(Self.dim)))") }
        return t.font(Theme.sheetOriginFont).tracking(Theme.definitionTracking).lineSpacing(line).fixedSize(horizontal: false, vertical: true)
    }
}

struct WordColumns: Layout {
    private let gap: CGFloat = 16, line: CGFloat = 9
    private func places(_ width: CGFloat, _ subviews: Subviews) -> (at: [CGPoint], tall: CGFloat) {
        let half = (width - gap) / 2, sizes = subviews.map { $0.sizeThatFits(ProposedViewSize(width: width, height: nil)) }
        var at: [CGPoint] = [], y: CGFloat = 0, right = false, row: CGFloat = 0
        for s in sizes {
            let wide = s.width > half
            if right, !wide { at.append(CGPoint(x: half + gap, y: y)); y += max(row, s.height) + line; right = false; row = 0; continue }
            if right { y += row + line; right = false; row = 0 }
            at.append(CGPoint(x: 0, y: y)); row = s.height
            if wide { y += s.height + line; row = 0 } else { right = true }
        }
        return (at, right ? y + row : max(0, y - line))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let w = proposal.width ?? 280; return CGSize(width: w, height: places(w, subviews).tall)
    }
    func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (s, p) in zip(subviews, places(b.width, subviews).at) { s.place(at: CGPoint(x: b.minX + p.x, y: b.minY + p.y), proposal: ProposedViewSize(width: b.width, height: nil)) }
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
