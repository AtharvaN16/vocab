import SwiftUI

struct WordTile: View {
    enum Standing { case new, adding, saved }

    let text: String
    let tone: WordTone
    let standing: Standing
    let onAdd: () -> Void
    let onFolded: () -> Void
    let onTap: () -> Void

    @State private var fresh: CGFloat
    @State private var roomy: Bool
    @State private var fill: CGFloat = 0
    @State private var kept: CGFloat
    @State private var pressing = false
    @State private var completed = false
    @State private var holdStart: Task<Void, Never>?
    @State private var pressStart = Date.distantPast
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let height: CGFloat = 50
    static let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
    static let textSize: CGFloat = 20
    private static let reach: CGFloat = 4
    private static let hold = 1.0
    private static let tapGrace = 0.15
    private static let tapLimit = 0.3
    static let pad: CGFloat = 15
    static let plusRoom: CGFloat = 35

    init(text: String, tone: WordTone, standing: Standing, fresh: Bool = false, onAdd: @escaping () -> Void,
         onFolded: @escaping () -> Void, onTap: @escaping () -> Void) {
        self.text = text
        self.tone = tone
        self.standing = standing
        self.onAdd = onAdd
        self.onFolded = onFolded
        self.onTap = onTap
        _fresh = State(initialValue: fresh ? 1 : 0)
        _roomy = State(initialValue: standing == .new)
        _kept = State(initialValue: standing == .new ? 0 : 1)
    }

    private var open: Bool { standing == .new && !completed }

    var body: some View {
        let lead = roomy ? Self.plusRoom : Self.pad
        let label = min(Self.measure(text), WordCards.tileRoom - lead - Self.pad)
        Face(text: text, tone: tone, label: label, lead: lead, width: lead + label + Self.pad, roomy: roomy, calm: reduceMotion,
             fill: fill, kept: kept, fresh: fresh)
            .contentShape(Rectangle().inset(by: -Self.reach))
            .scaleEffect(pressing ? 0.97 : 1)
            .animation(.spring(duration: pressing ? 0.12 : 0.2, bounce: 0), value: pressing)
            .onTapGesture {
                guard standing != .adding, Date.now.timeIntervalSince(pressStart) < Self.tapLimit else { return }
                onTap()
            }
            .onLongPressGesture(minimumDuration: Self.hold, maximumDistance: 12) {
                if open { complete() }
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
            .accessibilityActions { if open { Button("Add to your words") { complete() } } }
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
                guard !Task.isCancelled, pressing, open else { return }
                withAnimation(.linear(duration: Self.hold - Self.tapGrace)) { fill = 1 }
                FillHaptics.shared.start(duration: Self.hold - Self.tapGrace)
            }
            return
        }
        FillHaptics.shared.stop()
        if Date.now.timeIntervalSince(pressStart) >= Self.hold - 0.05 {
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

    private func settle(after wait: Double, over duration: Double) {
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(wait))
            guard completed || standing != .new else { return }
            withAnimation(.spring(duration: duration, bounce: 0)) { kept = 1 } completion: { onFolded() }
        }
    }

    private func changed(_ was: Standing, _ now: Standing) {
        if now == .new {
            completed = false
            roomy = true
            withAnimation(.strongEaseOut(0.2)) {
                kept = 0
                fill = 0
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
        var fill: CGFloat
        var kept: CGFloat
        var fresh: CGFloat

        nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
            get { AnimatablePair(AnimatablePair(fill, kept), fresh) }
            set { fill = newValue.first.first; kept = newValue.first.second; fresh = newValue.second }
        }

        private static let soft: CGFloat = 3

        var body: some View {
            let full = fill > 0.999, running = fill > 0.001 && !full
            let edge = OpeningCurve.mix(-Self.soft, width + Self.soft, fill)
            ZStack(alignment: .leading) {
                tone.dim
                tone.deep.opacity(kept)
                if roomy { tone.filling(kept).frame(width: max(0, width * fill)) }
                content(tone.ink(full ? 1 : kept, fresh: fresh))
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
            .frame(width: width, height: WordTile.height, alignment: .leading)
            .clipShape(WordTile.shape)
        }

        private func content(_ ink: Color) -> some View {
            ZStack(alignment: .leading) {
                if roomy {
                    TilePlus()
                        .scaleEffect(calm ? 1 : OpeningCurve.mix(1, 0.4, kept))
                        .blur(radius: calm || kept < 0.01 ? 0 : 2 * kept)
                        .opacity(1 - kept)
                        .offset(x: TilePlus.lead)
                }
                Text(text)
                    .font(.system(size: WordTile.textSize, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: label, alignment: .leading)
                    .offset(x: roomy ? lead - (lead - WordTile.pad) / 2 * kept : lead)
            }
            .foregroundStyle(ink)
        }
    }
}

struct TilePlus: View {
    static let lead: CGFloat = 13.3

    var body: some View {
        MorphGlyph(lines: .plus)
            .stroke(style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: 9.6, height: 9.6)
    }
}

struct TileSkeleton: View {
    var height = WordTile.height
    private let widths: [CGFloat] = [96, 114, 65]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(widths.indices, id: \.self) { i in
                WordTile.shape.fill(Theme.tile).frame(width: widths[i], height: height)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Loading")
    }
}
