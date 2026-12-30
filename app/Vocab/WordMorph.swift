import SwiftUI

struct WordMorph: View {
    let mini: StackMini
    let word: Word?
    let deck: CGSize
    let small: CGSize
    let zoom: WordZoom

    private static let lights: ClosedRange<CGFloat> = 0.5...1
    private static let marksOut: ClosedRange<CGFloat> = 0...0.3

    var body: some View {
        let p = zoom.clamped
        let out = 1 - StackZoom.window(Self.marksOut, p)
        ZStack(alignment: .topLeading) {
            ZStack {
                CardSurface()
                CardLightPool(live: false).environment(\.cardLightShown, Double(1 - p))
                Color.white.opacity(MiniFan.lift / 2 * StackZoom.window(Self.lights, p))
            }
            .clipShape(Theme.cardShape)
            if let word {
                CardFace(word: word, lit: false, surface: false)
                    .equatable()
                    .environment(\.cardFacePart, .marks)
                    .opacity(out)
            }
            MorphText(mini: mini, word: word, deck: deck, small: small, zoom: zoom).equatable()
        }
        .frame(width: deck.width, height: deck.height)
        .background { MorphShadow(deck: deck, out: out) }
    }
}

struct MorphShadow: View {
    let deck: CGSize
    let out: CGFloat

    var body: some View {
        CardCast()
            .opacity(out)
            .frame(width: deck.width, height: deck.height)
            .background { DescribeShadow(size: deck, corner: Theme.cardShape.cornerSize.width).opacity(1 - out) }
    }
}

private struct MorphText: View, Equatable {
    let mini: StackMini
    let word: Word?
    let deck: CGSize
    let small: CGSize
    let zoom: WordZoom

    static func == (a: MorphText, b: MorphText) -> Bool {
        a.mini == b.mini && a.word === b.word && a.deck == b.deck && a.small == b.small && a.zoom === b.zoom
    }

    var body: some View {
        let texts = [mini.word.capitalizedFirst, (mini.meaning ?? "").capitalizedFirst]
        face
            .environment(\.cardTitleHint, max(0, deck.width - CardTitle.sides))
            .frame(width: deck.width, height: deck.height)
            .opacity(0)
            .overlayPreferenceValue(Text.LayoutKey.self) { big in
                WallFace(mini: mini, size: small)
                    .opacity(0)
                    .frame(width: deck.width, height: deck.height, alignment: .topLeading)
                    .overlayPreferenceValue(Text.LayoutKey.self) { tiny in
                        GeometryReader { g in
                            MorphCanvas(big: MorphBlock.blocks(big, texts: texts, in: g),
                                        small: MorphBlock.blocks(tiny, texts: texts, in: g),
                                        grown: deck.width / small.width, zoom: zoom)
                        }
                    }
            }
    }

    @ViewBuilder private var face: some View {
        if let word {
            CardFace(word: word, lit: false, surface: false).equatable()
        } else {
            CardFace(title: mini.word, definition: mini.meaning, surface: false).equatable()
        }
    }
}

private struct MorphWord {
    var slices: [Text.Layout.RunSlice]
    var rect: CGRect
}

private struct MorphBlock {
    let words: [MorphWord]
    let origin: CGPoint
    let box: CGRect

    static func blocks(_ layouts: [Text.LayoutKey.AnchoredLayout], texts: [String], in g: GeometryProxy) -> [MorphBlock] {
        zip(layouts, texts).map { MorphBlock($0, text: $1, in: g) }
    }

    init(_ anchored: Text.LayoutKey.AnchoredLayout, text: String, in g: GeometryProxy) {
        let origin = g[anchored.origin], units = Array(text.utf16)
        var words: [MorphWord] = [], open: MorphWord?
        var first: Text.Layout.CharacterIndex?
        func close() {
            if let word = open { words.append(word) }
            open = nil
        }
        for line in anchored.layout {
            for run in line {
                for i in run.indices {
                    let slice = run[i]
                    guard let at = slice.characterIndices.first else { continue }
                    let start = first ?? at
                    first = start
                    let unit = start.distance(to: at)
                    if units.indices.contains(unit), Self.isSpace(units[unit]) { close(); continue }
                    let rect = slice.typographicBounds.rect
                    if var word = open {
                        word.slices.append(slice)
                        word.rect = word.rect.union(rect)
                        open = word
                    } else {
                        open = MorphWord(slices: [slice], rect: rect)
                    }
                }
            }
            close()
        }
        self.words = words
        self.origin = origin
        box = words.reduce(CGRect.null) { $0.union($1.rect) }.offsetBy(dx: origin.x, dy: origin.y)
    }

    private static func isSpace(_ unit: UInt16) -> Bool {
        Unicode.Scalar(unit).map(CharacterSet.whitespacesAndNewlines.contains) ?? false
    }
}

private struct MorphCanvas: View {
    let big: [MorphBlock]
    let small: [MorphBlock]
    let grown: CGFloat
    let zoom: WordZoom

    private static let wraps: (from: CGFloat, over: CGFloat) = (0.28, 0.34)
    private static let goes: ClosedRange<CGFloat> = 0...0.45
    private static let comes: ClosedRange<CGFloat> = 0.55...1
    private static let sameLine: CGFloat = 0.3

    var body: some View {
        let p = zoom.clamped
        Canvas { context, _ in
            for (a, b) in zip(big, small) where !a.words.isEmpty && !b.words.isEmpty { draw(a, b, at: p, in: context) }
        }
    }

    private func draw(_ a: MorphBlock, _ b: MorphBlock, at p: CGFloat, in context: GraphicsContext) {
        let type = p * p, wrap = min(1, max(0, (p - Self.wraps.from) / Self.wraps.over))
        let grow = b.words[0].rect.height * grown / max(1, a.words[0].rect.height)
        let own = 1 + (grow - 1) * type, other = own * grown / grow
        let corner = CGPoint(x: a.box.minX + (b.box.minX * grown - a.box.minX) * type,
                             y: a.box.minY + (b.box.minY * grown - a.box.minY) * type)
        let shared = a.words.count == b.words.count ? a.words.count : min(a.words.count, b.words.count) - 1
        let e = WordWall.window(0, 1, wrap), early = wrap < 0.5
        var stays = true
        for j in 0..<max(a.words.count, b.words.count) {
            let here = a.words.indices.contains(j) ? place(a.words[j], of: a, scale: own, from: corner) : nil
            let there = b.words.indices.contains(j) ? place(b.words[j], of: b, scale: other, from: corner) : nil
            if stays, j < shared, let here, let there, abs(here.y - there.y) < a.words[j].rect.height * own * Self.sameLine {
                put(early ? a.words[j] : b.words[j], of: early ? a : b,
                    at: CGPoint(x: here.x + (there.x - here.x) * e, y: here.y + (there.y - here.y) * e),
                    scale: early ? own : other, alpha: 1, in: context)
                continue
            }
            stays = false
            if early, let here {
                put(a.words[j], of: a, at: here, scale: own, alpha: 1 - StackZoom.window(Self.goes, wrap), in: context)
            } else if !early, let there {
                put(b.words[j], of: b, at: there, scale: other, alpha: StackZoom.window(Self.comes, wrap), in: context)
            }
        }
    }

    private func place(_ word: MorphWord, of block: MorphBlock, scale: CGFloat, from corner: CGPoint) -> CGPoint {
        CGPoint(x: corner.x + (word.rect.minX + block.origin.x - block.box.minX) * scale,
                y: corner.y + (word.rect.minY + block.origin.y - block.box.minY) * scale)
    }

    private func put(_ word: MorphWord, of block: MorphBlock, at point: CGPoint, scale: CGFloat, alpha: CGFloat,
                     in context: GraphicsContext) {
        var pen = context
        pen.opacity = alpha
        pen.translateBy(x: point.x, y: point.y)
        pen.scaleBy(x: scale, y: scale)
        pen.translateBy(x: -word.rect.minX, y: -word.rect.minY)
        for slice in word.slices { pen.draw(slice) }
    }
}
