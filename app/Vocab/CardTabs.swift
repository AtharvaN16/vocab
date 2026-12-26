import SwiftUI

nonisolated struct TabRow {
    let names: [CGFloat]
    let room: CGFloat

    static let between: CGFloat = 20
    static let small: CGFloat = 16.0 / 19
    static let smallPad: CGFloat = 4
    static let pad: CGFloat = 18

    static let over: CGFloat = 130

    func share(of i: Int, at z: CGFloat) -> CGFloat { max(0, 1 - abs(CGFloat(i) - inside(z))) }

    func width(of i: Int, at z: CGFloat) -> CGFloat {
        OpeningCurve.mix(names[i] * Self.small + 2 * Self.smallPad, names[i] + 2 * Self.pad, share(of: i, at: z))
    }

    func tile(at z: CGFloat) -> CGFloat { blend(z) { names[$0] + 2 * Self.pad } }

    func x(of i: Int, at z: CGFloat) -> CGFloat {
        let left = (room - tile(at: z)) / 2 - blend(z) { start(of: $0, at: z) }
        return left + start(of: i, at: z) - (z - inside(z)) * Self.over
    }

    private func inside(_ z: CGFloat) -> CGFloat { min(max(z, 0), CGFloat(names.count - 1)) }

    private func start(of i: Int, at z: CGFloat) -> CGFloat {
        (0..<i).reduce(0) { $0 + width(of: $1, at: z) + Self.between }
    }

    private func blend(_ z: CGFloat, _ value: (Int) -> CGFloat) -> CGFloat {
        names.indices.reduce(0) { $0 + share(of: $1, at: z) * value($1) }
    }

    func side(of x: CGFloat, at z: CGFloat) -> Int {
        let away = x - room / 2
        return abs(away) <= tile(at: z) / 2 ? 0 : away > 0 ? 1 : -1
    }
}

final class TabHand {
    private enum Phase { case away, waiting, sliding, idle }

    private var phase = Phase.away
    private var wait: Task<Void, Never>?
    private var from: CGFloat = 0
    private var x: CGFloat = 0
    private var moved = false
    private var movedAt: Double = 0

    static let hold = 0.16
    static let slop: CGFloat = 8

    func move(_ d: CGSize, on track: CardTrack, onTouch: @escaping () -> Void) {
        x = d.width
        movedAt = CACurrentMediaTime()
        if phase == .away {
            phase = .waiting
            moved = false
            wait = Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(Self.hold))
                if !Task.isCancelled { self?.pickUp(track, onTouch) }
            }
        }
        if !moved, hypot(d.width, d.height) >= Self.slop {
            moved = true
            if abs(d.width) > abs(d.height) { pickUp(track, onTouch) } else if phase == .waiting { phase = .idle }
        }
        if phase == .sliding { track.slide(x - from) }
    }

    func leave(_ side: Int, speed: CGFloat, on track: CardTrack, onPick: (Int) -> Void) {
        let side = moved ? 0 : side
        switch phase {
        case .waiting: if side != 0 { onPick(track.section + side) }
        case .sliding: track.drop(CACurrentMediaTime() - movedAt < 0.09 ? speed : 0, beside: side)
        case .away, .idle: break
        }
        end()
    }

    func lose(_ track: CardTrack) {
        if phase == .sliding { track.drop() }
        end()
    }

    private func pickUp(_ track: CardTrack, _ onTouch: () -> Void) {
        guard phase == .waiting else { return }
        onTouch()
        phase = .sliding
        from = x
        track.pickUp()
    }

    private func end() {
        wait?.cancel()
        phase = .away
    }
}

struct CardTabs: View {
    let titles: [String]
    let marks: [SectionMotif.Kind]
    let track: CardTrack
    let room: CGFloat
    let onTouch: () -> Void
    let onPick: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hand = TabHand()
    @GestureState private var touching = false

    private static let size: CGFloat = 19
    private static let markGap: CGFloat = 9
    private static let tracking: CGFloat = -0.1
    private static let dim: CGFloat = 0.56
    private static let bright: CGFloat = 0.88

    var body: some View {
        let row = TabRow(names: titles.map(Self.measure), room: room)
        ZStack(alignment: .topLeading) {
            names(row, Self.dim)
            names(row, Self.bright)
                .modifier(TabLamp(track: track, row: row, calm: reduceMotion))
                .accessibilityHidden(true)
        }
        .frame(width: room, height: WordCards.tabHeight, alignment: .topLeading)
        .padding(.bottom, WordCards.foot)
        .contentShape(Rectangle())
        .gesture(slide(row))
        .modifier(TabClick(track: track))
        .onChange(of: touching) { _, now in
            guard !now else { return }
            Task { @MainActor in
                if !touching { hand.lose(track) }
            }
        }
    }

    private func names(_ row: TabRow, _ grey: CGFloat) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(titles.indices, id: \.self) { i in
                HStack(spacing: Self.markGap) {
                    SectionMark(kind: marks[i])
                        .frame(width: Self.size, height: Self.size)
                    Text(titles[i])
                        .font(.system(size: Self.size, weight: .semibold))
                        .tracking(Self.tracking)
                        .lineLimit(1)
                        .fixedSize()
                }
                .foregroundStyle(Theme.grey(grey))
                .frame(height: WordCards.tabHeight)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(titles[i])
                .accessibilityAddTraits(track.section == i ? [.isButton, .isSelected] : .isButton)
                .accessibilityAction { onPick(i) }
                .modifier(TabPlace(track: track, row: row, index: i, calm: reduceMotion))
            }
        }
        .frame(width: room, height: WordCards.tabHeight, alignment: .topLeading)
    }

    private static func measure(_ title: String) -> CGFloat {
        let kern: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: .semibold), .kern: tracking]
        return size + markGap + ceil((title as NSString).size(withAttributes: kern).width)
    }

    private func slide(_ row: TabRow) -> some Gesture {
        DragGesture(minimumDistance: 0)
            .updating($touching) { _, on, _ in on = true }
            .onChanged { hand.move($0.translation, on: track, onTouch: onTouch) }
            .onEnded { v in
                hand.leave(row.side(of: v.startLocation.x, at: track.at), speed: v.velocity.width, on: track, onPick: onPick)
            }
    }
}

private struct TabPlace: ViewModifier {
    let track: CardTrack
    let row: TabRow
    let index: Int
    let calm: Bool

    func body(content: Content) -> some View {
        let z = track.at, on = row.share(of: index, at: z), x = row.x(of: index, at: z)
        let grow = calm ? 0 : TabTile.grow * track.raise.value * on
        content
            .scaleEffect(OpeningCurve.mix(TabRow.small, 1, on) * (1 + grow), anchor: .leading)
            .offset(x: x + OpeningCurve.mix(TabRow.smallPad, TabRow.pad, on) - grow * row.names[index] / 2)
            .opacity(x < row.room && x + row.width(of: index, at: z) > 0 ? 1 : 0)
    }
}

private struct TabLamp: ViewModifier {
    let track: CardTrack
    let row: TabRow
    let calm: Bool

    private static let room: CGFloat = 4

    func body(content: Content) -> some View {
        let up = track.raise.value
        content
            .padding(.vertical, Self.room)
            .background(Theme.grey(OpeningCurve.mix(Theme.tileGrey, Theme.tileLiftedGrey, up)))
            .clipShape(TabTile(width: row.tile(at: track.at), scale: 1 + (calm ? 0 : TabTile.grow * up)))
            .padding(.vertical, -Self.room)
    }
}

nonisolated private struct TabTile: Shape {
    let width: CGFloat
    let scale: CGFloat

    static let grow: CGFloat = 0.06
    static let corner: CGFloat = 16

    func path(in r: CGRect) -> Path {
        let size = CGSize(width: width * scale, height: WordCards.tabHeight * scale)
        return RoundedRectangle(cornerRadius: Self.corner * scale, style: .continuous)
            .path(in: CGRect(x: r.midX - size.width / 2, y: r.midY - size.height / 2, width: size.width, height: size.height))
    }
}

private struct TabClick: ViewModifier {
    let track: CardTrack

    func body(content: Content) -> some View { content.sensoryFeedback(.selection, trigger: track.clicks) }
}
