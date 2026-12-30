import SwiftUI

extension EnvironmentValues { @Entry var markTime: CGFloat? = nil }

@MainActor @Observable final class Lab {
    static let it = Lab()
    struct Sway: Equatable { var x: CGFloat = 0, y: CGFloat = 0, lean: Double = 0 }
    var mode = ""
    var top = 0
    var sway: [Int: Sway] = [:]
    var tilt = CGSize.zero
    var pick: CGFloat = 0
    var picked: CGFloat = 0
    var typed = ""
    var lit: CGFloat = 0
    var caret = false
    var close: CGFloat = 0
    var doneDown = false
    var marks: [Int: CGFloat] = [:]
    var rects: [Int: CGRect] = [:]
    static let closedTall: CGFloat = 170
    static let meanings: [String: String] = [
        "hopeful": "Feeling hope.", "buoyant": "Lighthearted and lively.", "optimistic": "Expecting the best in all possible ways.",
        "assured": "Self-confident; self-assured; sure.", "ruddy": "Reddish in color, especially of the face, fire, or sky.",
        "florid": "Having a rosy or pale red colour; ruddy.", "rosy": "Rose-coloured.", "confident": "Very sure of something; positive."]
    func reset() { mode = ""; top = 0; sway = [:]; tilt = .zero; pick = 0; picked = 0; typed = ""; lit = 0; caret = false; close = 0; doneDown = false; marks = [:] }
}

struct LabSway: ViewModifier {
    let index: Int, rest: PilePlan.Rest, box: CGSize
    func body(content: Content) -> some View {
        let s = Lab.it.sway[index] ?? .init()
        content.rotationEffect(.degrees(s.lean), anchor: UnitPoint(x: rest.middle.x / box.width, y: rest.middle.y / box.height)).offset(x: s.x, y: s.y)
    }
}

struct LabTileLabel: View {
    let text: String, plus: Bool
    var body: some View {
        HStack(spacing: 0) {
            Color.clear.frame(width: plus ? WordTile.plusRoom : WordTile.pad)
                .overlay(alignment: .leading) { if plus { TilePlus().offset(x: TilePlus.lead) } }
            Text(text).font(.system(size: WordTile.textSize, weight: .semibold)).lineLimit(1).fixedSize()
            Color.clear.frame(width: WordTile.pad + 1)
        }
        .frame(height: WordTile.height)
    }
}

struct LabKeyTile: View {
    let words: [String], saved: (String) -> Bool
    static func rect(_ at: CGFloat) -> CGRect {
        let r = Lab.it.rects, a = Int(at.rounded(.down)), f = at - CGFloat(a)
        guard let p = r[a] else { return .zero }
        guard f > 0, let q = r[a + 1] else { return p }
        func m(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * f }
        return CGRect(x: m(p.minX, q.minX), y: m(p.minY, q.minY), width: m(p.width, q.width), height: m(p.height, q.height))
    }
    let from: Int, to: Int, share: CGFloat
    var body: some View {
        let r = Lab.it.rects, p = r[from] ?? .zero, q = r[to] ?? .zero
        func m(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * share }
        let box = CGRect(x: m(p.minX, q.minX), y: m(p.minY, q.minY), width: m(p.width, q.width), height: m(p.height, q.height))
        return ZStack(alignment: .topLeading) {
            Color.ink
            FlowLayout(spacing: CardPose.tileGap, lineSpacing: CardPose.tileGap) {
                ForEach(words, id: \.self) { LabTileLabel(text: $0.capitalizedFirst, plus: !saved($0)) }
            }
            .foregroundStyle(Theme.page)
        }
        .mask(alignment: .topLeading) { WordTile.shape.frame(width: box.width, height: box.height).offset(x: box.minX, y: box.minY) }
        .opacity(Lab.it.picked)
        .allowsHitTesting(false)
    }
}

struct LabFoot: View {
    let words: [String], from: Int, to: Int, share: CGFloat
    var body: some View {
        ZStack(alignment: .bottomLeading) {
            line(from, away: from == to ? 0 : -share * (to > from ? 1 : -1), shown: from == to ? 1 : 1 - OpeningCurve.smooth(share, 0, 0.7))
            if from != to { line(to, away: (1 - share) * (to > from ? 1 : -1), shown: OpeningCurve.smooth(share, 0.18, 0.9)) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .opacity(Lab.it.picked)
    }
    private func line(_ i: Int, away: CGFloat, shown: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(words[i].capitalizedFirst).font(.system(size: 18, weight: .semibold)).foregroundStyle(Theme.grey(PileInk.lead))
            Text(Lab.meanings[words[i]] ?? "").font(Theme.sheetSmallFont).foregroundStyle(Theme.grey(PileInk.quiet))
        }
        .tracking(Theme.definitionTracking)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: WordCards.readingWidth, minHeight: 72, alignment: .topLeading)
        .blur(radius: shown > 0.99 ? 0 : 6 * (1 - shown)).opacity(shown).offset(y: away * 30)
    }
}

nonisolated struct LabWord: TextAttribute {}

struct LabInk: TextRenderer {
    var lit: CGFloat, caret: Bool, small: Bool
    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        var end = CGRect(x: 0, y: 0, width: 0, height: small ? 24 : 32)
        for line in layout {
            for run in line {
                if run[LabWord.self] != nil {
                    var base = ctx; base.opacity = 1 - lit; base.draw(run)
                    var top = ctx; top.opacity = lit; top.addFilter(.brightness(0)); top.addFilter(.colorMatrix(Self.bright)); top.draw(run)
                } else { ctx.draw(run) }
            }
            let b = line.typographicBounds
            end = CGRect(x: b.origin.x + b.width, y: b.origin.y - b.ascent, width: 0, height: b.ascent + b.descent)
        }
        if caret { ctx.fill(Path(roundedRect: CGRect(x: end.maxX + 2, y: end.minY + 1, width: 2.5, height: end.height - 2), cornerRadius: 1.25), with: .color(Color(white: 0.88))) }
    }
    static let bright: ColorMatrix = { var m = ColorMatrix(); m.r1 = 1.57; m.g2 = 1.57; m.b3 = 1.57; return m }()
}

struct LabSentence: View {
    @Environment(\.pileCopy) private var copy
    let word: String
    var body: some View {
        let typed = Lab.it.typed
        Group {
            if typed.isEmpty {
                Text("Use it in a sentence")
                    .foregroundStyle(Theme.grey(0.36))
                    .overlay(alignment: .leading) {
                        if Lab.it.caret && !copy { RoundedRectangle(cornerRadius: 1.25).fill(Color(white: 0.88)).frame(width: 2.5, height: 32).offset(x: -5) }
                    }
            } else {
                text(typed).foregroundStyle(Theme.grey(PileInk.quiet)).textRenderer(LabInk(lit: Lab.it.lit, caret: Lab.it.caret && !copy, small: false))
            }
        }
        .font(Theme.sheetMeaningFont).tracking(Theme.definitionTracking).lineSpacing(Theme.sheetMeaningSpacing)
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: WordCards.readingWidth, alignment: .leading)
    }
    private func text(_ s: String) -> Text {
        guard let r = s.range(of: word) else { return Text(verbatim: s) }
        return Text("\(Text(verbatim: String(s[..<r.lowerBound])))\(Text(verbatim: word).customAttribute(LabWord()))\(Text(verbatim: String(s[r.upperBound...])))")
    }
}

struct LabKeys: View {
    var body: some View {
        HStack(spacing: 8) {
            face("Done", ink: Lab.it.typed.isEmpty ? .ink4 : Theme.page, fill: Lab.it.typed.isEmpty ? Theme.tile : .ink).frame(width: 112).scaleEffect(Lab.it.doneDown ? 0.97 : 1)
            face("Cancel", ink: .ink, fill: Theme.tile)
        }
    }
    private func face(_ t: String, ink: Color, fill: Color) -> some View {
        Text(t).font(.system(size: 17, weight: .semibold)).tracking(-0.2).foregroundStyle(ink).frame(maxWidth: .infinity).frame(height: 52)
            .background(fill, in: Theme.cardActionShape)
    }
}

extension Lab {
    static var from = 0, to = 0
    static let room: CGFloat = 96
    static func rise(_ t: PileTrack) -> CGFloat { it.mode == "rise" ? min(1, max(0, max(min(1, t.lift.value), t.scroll.value / room))) : 0 }
    static func up(_ t: PileTrack) -> CGFloat { it.mode == "rise" ? room * min(1, max(0, t.lift.value)) : 0 }
}
struct LabTitle: ViewModifier {
    let track: PileTrack
    func body(content: Content) -> some View {
        let r = Lab.rise(track)
        content.scaleEffect(1 - 0.47 * r, anchor: .leading).offset(x: 43 * OpeningCurve.smooth(r, 0, 0.72), y: -72 * r)
    }
}
struct LabVeilUp: ViewModifier { let track: PileTrack; func body(content: Content) -> some View { content.offset(y: -Lab.room * Lab.rise(track)) } }
struct LabTall<C: View>: View { let track: PileTrack; @ViewBuilder let content: (CGFloat) -> C; var body: some View { content(Lab.up(track)) } }
struct LabFootNow: View { let words: [String]; var body: some View { LabFoot(words: words, from: Lab.from, to: Lab.to, share: Lab.it.pick) } }
struct LabKeyNow: View { let words: [String], saved: (String) -> Bool; var body: some View { LabKeyTile(words: words, saved: saved, from: Lab.from, to: Lab.to, share: Lab.it.pick) } }
