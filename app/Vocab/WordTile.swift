import SwiftUI

struct WordTile: View {
    enum Standing { case new, adding, saved }

    let text: String
    let tone: WordTone
    let standing: Standing
    let pile: PileTrack?
    let onAdd: () -> Void
    let onFolded: () -> Void
    let onTap: () -> Void

    @State private var fresh: CGFloat
    @State private var roomy: Bool
    @State private var fill: CGFloat = 0
    @State private var kept: CGFloat
    @State private var tick: CGFloat = 0
    @State private var lit: CGFloat = 0
    @State private var keyDown = false
    @State private var keyUp = Date.distantPast
    @State private var pressing = false
    @State private var completed = false
    @State private var holdStart: Task<Void, Never>?
    @State private var pressStart = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated static let height: CGFloat = 40
    nonisolated static let corner: CGFloat = 13
    static let shape = RoundedRectangle(cornerRadius: corner, style: .continuous)
    static let textSize: CGFloat = 15
    private static let reach: CGFloat = 4
    private static let hold = 1.0
    private static let tapGrace = 0.15
    private static let tapLimit = 0.3
    static let pad: CGFloat = 12
    static let plusRoom: CGFloat = TileKey.inset + TileKey.side + 9

    init(text: String, tone: WordTone, standing: Standing, fresh: Bool = false, pile: PileTrack? = nil, onAdd: @escaping () -> Void,
         onFolded: @escaping () -> Void, onTap: @escaping () -> Void) {
        self.text = text
        self.tone = tone
        self.standing = standing
        self.pile = pile
        self.onAdd = onAdd
        self.onFolded = onFolded
        self.onTap = onTap
        _fresh = State(initialValue: fresh ? 1 : 0)
        _roomy = State(initialValue: standing == .new)
        _kept = State(initialValue: standing == .new ? 0 : 1)
    }

    private var open: Bool { standing == .new && !completed }
    private var onKey: Bool { keyDown || Date.now.timeIntervalSince(keyUp) < 0.1 }

    var body: some View {
        let lead = roomy ? Self.plusRoom : Self.pad
        let label = min(Self.measure(text), WordCards.tileRoom - lead - Self.pad)
        let small = pile == nil ? nil : PilePill.label(text)
        PileGrow(track: pile) { grown in
            Face(text: text, tone: tone, label: label, lead: lead, width: lead + label + Self.pad, roomy: roomy, calm: reduceMotion,
                 small: small ?? label, grown: grown, pairs: small != nil, keyDown: keyDown, fill: fill, kept: kept, fresh: fresh, tick: tick, lit: lit)
                .overlay(alignment: .leading) {
                    if open, grown > 0.99 {
                        Button(action: tapAdd) {
                            Color.clear
                                .frame(width: lead, height: Self.height)
                                .contentShape(Rectangle().inset(by: -Self.reach))
                        }
                        .buttonStyle(KeyPress { down in
                            keyDown = down
                            if !down { keyUp = .now }
                        })
                        .accessibilityHidden(true)
                    }
                }
        }
        .layoutValue(key: TileFit.self, value: pile == nil ? nil : PilePill.fit(text))
        .contentShape(Rectangle().inset(by: -Self.reach))
        .scaleEffect(pressing && !keyDown ? 0.97 : 1)
        .animation(.spring(duration: pressing ? 0.12 : 0.2, bounce: 0), value: pressing)
        .onTapGesture {
            guard !onKey, standing != .adding, Date.now.timeIntervalSince(pressStart) < Self.tapLimit else { return }
            onTap()
        }
        .onLongPressGesture(minimumDuration: Self.hold, maximumDistance: 12) {
            if open, !onKey { complete() }
        } onPressingChanged: { press($0) }
        .onChange(of: standing) { was, now in changed(was, now) }
        .onAppear { withAnimation(.strongEaseOut(0.2)) { fresh = 0 } }
        .onDisappear {
            holdStart?.cancel()
            if pressing { FillHaptics.shared.stop() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(standing == .new ? "\(text), not added" : text)
        .accessibilityHint(standing == .new ? "Hold to add to your words" : "Opens \(text)")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { if standing != .adding { onTap() } }
        .accessibilityActions { if open { Button("Add to your words") { tapAdd() } } }
    }

    private func press(_ down: Bool) {
        if down { pressStart = .now }
        guard open else {
            pressing = down && standing == .saved
            return
        }
        pressing = down
        holdStart?.cancel()
        guard !down else {
            holdStart = Task {
                try? await Task.sleep(for: .seconds(Self.tapGrace))
                guard !Task.isCancelled, pressing, open, !keyDown else { return }
                withAnimation(.linear(duration: Self.hold - Self.tapGrace)) { fill = 1 }
                FillHaptics.shared.start(duration: Self.hold - Self.tapGrace)
            }
            return
        }
        FillHaptics.shared.stop()
        if !onKey, Date.now.timeIntervalSince(pressStart) >= Self.hold - 0.05 {
            complete()
        } else {
            withAnimation(.spring(duration: 0.2, bounce: 0)) { fill = 0 }
        }
    }

    private func complete() {
        guard open else { return }
        completed = true
        pressing = false
        holdStart?.cancel()
        withAnimation(.linear(duration: 0.05)) { fill = 1 }
        onAdd()
        settle(after: 0.15, over: 0.35)
    }

    private func tapAdd() {
        guard open else { return }
        completed = true
        pressing = false
        holdStart?.cancel()
        FillHaptics.shared.stop()
        withAnimation(reduceMotion ? .strongEaseOut(0.2) : .spring(duration: 0.35, bounce: 0.2)) {
            fill = 0
            tick = 1
            lit = 1
        }
        onAdd()
        settle(after: 0.4, over: 0.3)
    }

    private func settle(after wait: Double, over duration: Double) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            guard completed || standing != .new else { return }
            withAnimation(.spring(duration: duration, bounce: 0)) {
                kept = 1
                if pile != nil { roomy = false }
            } completion: { onFolded() }
        }
    }

    private func changed(_ was: Standing, _ now: Standing) {
        if now == .new {
            completed = false
            withAnimation(.strongEaseOut(0.2)) {
                roomy = true
                kept = 0
                fill = 0
                tick = 0
                lit = 0
            }
        } else if was == .new, !completed {
            settle(after: 0.25, over: 0.3)
        }
    }

    static func newWidth(_ text: String) -> CGFloat {
        plusRoom + min(measure(text), WordCards.tileRoom - plusRoom - pad) + pad
    }

    private static func measure(_ text: String) -> CGFloat {
        ceil((text as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: textSize, weight: .semibold)]).width) + 1
    }

    private struct Face: View, Animatable {
        let text: String
        let tone: WordTone
        let label: CGFloat
        let lead: CGFloat
        let width: CGFloat
        let roomy: Bool
        let calm: Bool
        let small: CGFloat
        let grown: CGFloat
        let pairs: Bool
        let keyDown: Bool
        var fill: CGFloat
        var kept: CGFloat
        var fresh: CGFloat
        var tick: CGFloat
        var lit: CGFloat

        nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>>> {
            get { AnimatablePair(AnimatablePair(fill, kept), AnimatablePair(fresh, AnimatablePair(tick, lit))) }
            set {
                fill = newValue.first.first
                kept = newValue.first.second
                fresh = newValue.second.first
                tick = newValue.second.second.first
                lit = newValue.second.second.second
            }
        }

        private static let soft: CGFloat = 3

        var body: some View {
            let full = fill > 0.999, running = fill > 0.001 && !full
            let edge = OpeningCurve.mix(-Self.soft, width + Self.soft, fill)
            ZStack(alignment: .leading) {
                tone.dim
                tone.deep.opacity(kept)
                if fill > 0.001 { tone.filling(kept).frame(width: max(0, width * fill)) }
                content(tone.ink(full ? 1 : max(kept, min(lit, 1)) * grown, fresh: fresh))
                if running {
                    content(tone.ink(1))
                        .mask(alignment: .leading) {
                            HStack(spacing: 0) {
                                Color.black.frame(width: max(0, edge - Self.soft))
                                LinearGradient(colors: [.black, .clear], startPoint: .leading, endPoint: .trailing)
                                    .frame(width: 2 * Self.soft)
                            }
                        }
                }
            }
            .frame(width: OpeningCurve.mix(small + 2 * PilePill.pad, width, grown),
                   height: OpeningCurve.mix(PilePill.height, WordTile.height, grown), alignment: .leading)
            .clipShape(RoundedRectangle(cornerRadius: OpeningCurve.mix(PilePill.corner, WordTile.corner, grown), style: .continuous))
            .frame(width: width, height: WordTile.height, alignment: .topLeading)
        }

        private func content(_ ink: Color) -> some View {
            let plus = OpeningCurve.smooth(grown, 0.4, 0.9), wide = OpeningCurve.mix(small, label, grown)
            return ZStack(alignment: .leading) {
                if roomy || kept < 0.999 {
                    TileKey(tone: tone, tick: tick, calm: calm)
                        .scaleEffect(keyDown && !calm ? 0.88 : 1)
                        .animation(.spring(duration: keyDown ? 0.12 : 0.2, bounce: 0), value: keyDown)
                        .scaleEffect(calm ? 1 : OpeningCurve.mix(1, 0.4, max(kept, 1 - plus)))
                        .blur(radius: calm || kept < 0.01 ? 0 : 2 * kept)
                        .opacity((1 - kept) * plus)
                        .offset(x: TileKey.inset)
                }
                ZStack(alignment: .leading) {
                    Text(text)
                        .font(.system(size: WordTile.textSize, weight: .semibold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: label, alignment: .leading)
                        .scaleEffect(wide / label, anchor: .leading)
                        .opacity(grown < 0.5 ? 0 : 1)
                    if pairs {
                        PilePill.Word(text: text, label: small)
                            .scaleEffect(wide / small, anchor: .leading)
                            .opacity(grown < 0.5 ? 1 : 0)
                    }
                }
                .offset(x: OpeningCurve.mix(PilePill.pad, roomy ? lead - (lead - WordTile.pad) / 2 * kept : lead, grown))
            }
            .foregroundStyle(ink)
        }
    }
}

struct TileKey: View {
    let tone: WordTone
    var tick: CGFloat = 0
    var calm = false

    static let side: CGFloat = 30
    static let inset: CGFloat = 5

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: WordTile.corner - Self.inset, style: .continuous)
                .fill(tone.key)
            if calm {
                glyph(.plus, 0).opacity(1 - min(tick, 1))
                glyph(.tick, 1).opacity(min(tick, 1))
            } else {
                glyph(Self.lines(tick), tick)
            }
        }
        .frame(width: Self.side, height: Self.side)
    }

    private func glyph(_ lines: GlyphLines, _ grow: CGFloat) -> some View {
        MorphGlyph(lines: lines)
            .stroke(tone.ink(1), style: StrokeStyle(lineWidth: 2 + 0.4 * grow, lineCap: .round, lineJoin: .round))
            .frame(width: 9.6 + 1.8 * grow, height: 9.6 + 1.8 * grow)
    }

    private static func lines(_ tick: CGFloat) -> GlyphLines {
        var change = GlyphLines.tick - GlyphLines.plus
        change.scale(by: Double(tick))
        return GlyphLines.plus + change
    }
}

private struct KeyPress: ButtonStyle {
    let pressed: (Bool) -> Void

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, down in pressed(down) }
    }
}

struct TileSkeleton: View {
    var grown: CGFloat = 1
    private let widths: [CGFloat] = [76, 90, 66]

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: OpeningCurve.mix(PilePill.corner, WordTile.corner, grown), style: .continuous)
        HStack(spacing: OpeningCurve.mix(PilePill.gap, CardPose.tileGap, grown)) {
            ForEach(widths.indices, id: \.self) { i in
                shape.fill(Theme.tile).frame(width: widths[i], height: OpeningCurve.mix(PilePill.height, WordTile.height, grown))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
