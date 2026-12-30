import SwiftUI

@Observable @MainActor
final class WallEye {
    var band: Int
    @ObservationIgnored var scroll: CGFloat

    init(scroll: CGFloat, band: Int) {
        self.scroll = scroll
        self.band = band
    }
}

struct WordWallView: View {
    let wall: WordWall
    let order: [String]
    let current: Int?
    let layers: Int
    let shelf: WordShelf
    let zoom: WordZoom
    let stack: StackZoom
    let eye: WallEye
    let usable: Bool
    let pick: (Int) -> Void
    let hold: (String) -> Void
    @Binding var position: ScrollPosition
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let still = reduceMotion || current == nil
        ZStack(alignment: .topLeading) {
            ZStack(alignment: .topLeading) {
                ScrollView {
                    WallCells(wall: wall, order: order, current: current, shelf: shelf, zoom: zoom, stack: stack, eye: eye,
                              still: still, pick: pick, hold: hold)
                }
                .scrollIndicators(.hidden)
                .scrollPosition($position)
                .scrollClipDisabled()
                .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { [eye, wall] _, y in
                    eye.scroll = y
                    let band = wall.band(y)
                    if band != eye.band { eye.band = band }
                }
                .modifier(WallScrollLock(zoom: zoom, stack: stack))
                .modifier(WallCamera(wall: wall, current: current, zoom: zoom, stack: stack, eye: eye, still: still))
                if !still, let current, order.indices.contains(current) {
                    ObservedLeaf {
                        if zoom.driving, zoom.cards, zoom.progress != 1 {
                            WallLead(wall: wall, slot: current, token: order[current], layers: layers, shelf: shelf,
                                     zoom: zoom, eye: eye)
                                .transition(.identity)
                        }
                    }
                }
            }
            .frame(width: wall.page.width, height: wall.page.height, alignment: .topLeading)
            .mask { WallMask(wall: wall, zoom: zoom, stack: nil).animation(.strongEaseOut(0.3), value: wall.bar) }
            if !still {
                ObservedLeaf {
                    if stack.active, stack.origin == .cards,
                       let hand = WordHand(tile: stack.slots.tile, slot: stack.leadSlot, current: current) {
                        WallHand(wall: wall, hand: hand, current: current, stack: stack, eye: eye)
                            .mask { WallMask(wall: wall, zoom: zoom, stack: stack) }
                            .transition(.identity)
                    }
                }
            }
        }
        .modifier(WallSide(cards: zoom.cards))
        .allowsHitTesting(usable && zoom.cards)
        .accessibilityHidden(!zoom.cards)
    }
}

private struct WallCells: View {
    let wall: WordWall
    let order: [String]
    let current: Int?
    let shelf: WordShelf
    let zoom: WordZoom
    let stack: StackZoom
    let eye: WallEye
    let still: Bool
    let pick: (Int) -> Void
    let hold: (String) -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityHidden(true)
            if order.isEmpty {
                Text("No words")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(.ink5)
                    .frame(maxWidth: .infinity)
                    .padding(.top, wall.top)
            }
            ForEach(cells) { cell in
                WallCell(cell: cell, wall: wall, mini: shelf.mini(cell.token), seat: current,
                         zoom: zoom, stack: stack, eye: eye, still: still, pick: pick, hold: hold)
            }
        }
        .frame(width: wall.page.width, height: wall.height, alignment: .topLeading)
    }

    private var cells: [WallCell.Place] {
        wall.slots(near: eye.band).compactMap { order.indices.contains($0) ? .init(slot: $0, token: order[$0]) : nil }
    }
}

private struct WallCell: View {
    struct Place: Identifiable, Equatable {
        let slot: Int
        let token: String
        var id: String { token }
    }

    let cell: Place
    let wall: WordWall
    let mini: StackMini
    let seat: Int?
    let zoom: WordZoom
    let stack: StackZoom
    let eye: WallEye
    let still: Bool
    let pick: (Int) -> Void
    let hold: (String) -> Void
    @State private var heldAt = Date.distantPast

    var body: some View {
        let home = wall.home(cell.slot), size = wall.card, current = cell.slot == seat
        Button {
            guard Date.now.timeIntervalSince(heldAt) > StackMetrics.holdTapGuard else { return }
            pick(cell.slot)
        } label: {
            WallCard(mini: mini, size: size, corner: wall.corner, wide: wall.deck.width, lit: current)
                .equatable()
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .simultaneousGesture(LongPressGesture(minimumDuration: StackMetrics.holdToEdit).onEnded { _ in
            guard !zoom.pinching, !stack.pinching else { return }
            heldAt = .now
            hold(cell.token)
        })
        .accessibilityLabel([mini.word, mini.meaning].compactMap(\.self).joined(separator: ", "))
        .accessibilityAddTraits(current ? .isSelected : [])
        .accessibilityAction(named: "Edit words") { hold(cell.token) }
        .modifier(WallCellHidden(slot: cell.slot, seat: seat, zoom: zoom, stack: stack, still: still))
        .modifier(WallSpread(wall: wall, slot: cell.slot, seat: seat, zoom: zoom, eye: eye, still: still))
        .offset(x: home.x - size.width / 2, y: home.y - size.height / 2)
    }
}

private struct WallCellHidden: ViewModifier {
    let slot: Int
    let seat: Int?
    let zoom: WordZoom
    let stack: StackZoom
    let still: Bool

    func body(content: Content) -> some View {
        content.opacity(gone ? 0 : 1)
    }

    private var gone: Bool {
        guard !still else { return false }
        if slot == seat, zoom.driving, zoom.cards, zoom.progress != 1 { return true }
        guard stack.active, stack.origin == .cards else { return false }
        return WordHand(tile: stack.slots.tile, slot: stack.leadSlot, current: seat)?.holds(slot) ?? false
    }
}

private struct WallSpread: ViewModifier {
    let wall: WordWall
    let slot: Int
    let seat: Int?
    let zoom: WordZoom
    let eye: WallEye
    let still: Bool

    func body(content: Content) -> some View {
        content.offset(away)
    }

    private var away: CGSize {
        guard !still, let seat, zoom.driving, zoom.progress < 1 else { return .zero }
        return wall.fromDeck(seat, scroll: eye.scroll, progress: zoom.progress).wall
            .spread(wall.home(slot, scrolled: eye.scroll))
    }
}

struct WallCard: View, Equatable {
    let mini: StackMini
    let size: CGSize
    let corner: CGFloat
    let wide: CGFloat
    var lit = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            WallPaper(size: size, wide: wide)
            Color.white.opacity(lit ? MiniFan.lift / 2 : 0)
            WallFace(mini: mini, size: size)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .background { DescribeShadow(size: size, corner: corner) }
        .contentShape(Rectangle())
    }
}

struct WallPaper: View {
    let size: CGSize
    let wide: CGFloat

    var body: some View {
        CardSurface()
            .frame(width: wide, height: wide * size.height / size.width)
            .scaleEffect(size.width / wide)
            .frame(width: size.width, height: size.height)
    }
}

enum WallTitle {
    static let size: CGFloat = 15
    static let tracking: CGFloat = -0.3
    static let side: CGFloat = 11
    static let line: CGFloat = 18
    static let least: CGFloat = 0.7
    private static let leastPhrase: CGFloat = 0.92

    static func wraps(_ word: String, card width: CGFloat) -> Bool {
        let look: [NSAttributedString.Key: Any] = [.font: UIFont.systemFont(ofSize: size, weight: .bold), .kern: tracking]
        let whole = (word.capitalizedFirst as NSString).size(withAttributes: look).width
        return whole * (word.contains(" ") ? leastPhrase : least) > width - 2 * side
    }

    static func text(_ word: String, wraps: Bool) -> String {
        wraps && !word.contains(" ") ? word.capitalizedFirst.softHyphenated : word.capitalizedFirst
    }
}

struct WallFace: View {
    let mini: StackMini
    let size: CGSize

    var body: some View {
        let wraps = WallTitle.wraps(mini.word, card: size.width)
        VStack(alignment: .leading, spacing: 5) {
            Text(WallTitle.text(mini.word, wraps: wraps))
                .font(.system(size: WallTitle.size, weight: .bold))
                .tracking(WallTitle.tracking)
                .foregroundStyle(.ink)
                .lineLimit(wraps ? 2 : 1)
                .minimumScaleFactor(WallTitle.least)
                .frame(height: WallTitle.line * (wraps ? 2 : 1), alignment: .topLeading)
            Text((mini.meaning ?? "No definition yet").capitalizedFirst)
                .font(.system(size: 11, weight: .medium))
                .lineSpacing(1)
                .foregroundStyle(mini.meaning == nil ? Color.ink4 : Theme.smallMeaning)
                .lineLimit(wraps ? 3 : 4)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, WallTitle.side)
        .padding(.top, 10)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

private struct WallScrollLock: ViewModifier {
    let zoom: WordZoom
    let stack: StackZoom

    func body(content: Content) -> some View {
        content.scrollDisabled(zoom.pinching || stack.pinching || zoom.driving && zoom.progress < 0.9 || stack.active)
    }
}

private struct WallCamera: ViewModifier {
    let wall: WordWall
    let current: Int?
    let zoom: WordZoom
    let stack: StackZoom
    let eye: WallEye
    let still: Bool

    func body(content: Content) -> some View {
        let look = look
        let gone = stack.origin == .deck ? 0 : StackZoom.window(StackZoom.chromeOut, stack.clamped)
        content
            .scaleEffect(look.scale, anchor: .topLeading)
            .offset(look.slide)
            .opacity((still ? zoom.driving ? zoom.clamped : 1 : 1) * (1 - gone))
    }

    private var look: WordWall.Look {
        let none = WordWall.Look(scale: 1, at: .zero, from: .zero)
        guard !still, let current else { return none }
        if stack.active, stack.origin == .cards,
           let hand = WordHand(tile: stack.slots.tile, slot: stack.leadSlot, current: current) {
            return wall.toFan(current, scroll: eye.scroll, target: hand.seat(hand.tile.top), progress: stack.progress)
        }
        guard zoom.driving, zoom.progress != 1 else { return none }
        return wall.fromDeck(current, scroll: eye.scroll, progress: zoom.progress, nudge: zoom.nudge).wall
    }
}

private struct WallSide: ViewModifier, Animatable {
    var side: CGFloat

    init(cards: Bool) {
        side = cards ? 1 : 0
    }

    nonisolated var animatableData: CGFloat {
        get { side }
        set { side = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(WordWall.window(0.6, 1, side))
    }
}

private struct WallMask: View {
    let wall: WordWall
    let zoom: WordZoom
    let stack: StackZoom?

    private static let clear: CGFloat = 25.5
    private static let fade: CGFloat = 24.5
    private static let stronger: CGFloat = 1.43

    var body: some View {
        let open = stack.map { StackZoom.window(WordZoom.fogOut, $0.clamped) } ?? 0
        let low = zoom.driving ? Self.stronger + (1 - Self.stronger) * StackZoom.window(0.4, 0.9, zoom.clamped) : 1
        let foot = wall.bar + DeckKeys.side / 2 + FanListMask.below
        VStack(spacing: 0) {
            Color.clear.frame(height: max(0, wall.head + Self.clear))
            LinearGradient(stops: EasedFade.fadeIn, startPoint: .top, endPoint: .bottom).frame(height: Self.fade)
            Color.black
            LinearGradient(stops: FanListMask.light(low), startPoint: .top, endPoint: .bottom)
                .frame(height: FanListMask.fadeBottom)
            Color.clear.frame(height: max(0, wall.page.height - foot))
        }
        .overlay { Color.black.opacity(open) }
    }
}

private struct WallHand: View {
    let wall: WordWall
    let hand: WordHand
    let current: Int?
    let stack: StackZoom
    let eye: WallEye

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(hand.tile.minis.indices, id: \.self) { i in
                WallHandCard(mini: hand.tile.minis[i], size: wall.card, corner: wall.corner, wide: wall.deck.width,
                             lit: i == hand.tile.top, stack: stack)
                    .modifier(WallHandFlight(wall: wall, hand: hand, i: i, stack: stack, eye: eye))
                    .zIndex(hand.depth(i))
            }
        }
        .frame(width: wall.page.width, height: wall.page.height, alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct WallHandFlight: ViewModifier {
    let wall: WordWall
    let hand: WordHand
    let i: Int
    let stack: StackZoom
    let eye: WallEye

    func body(content: Content) -> some View {
        let pose = hand.pose(i, in: wall, scroll: eye.scroll, progress: stack.progress)
        content
            .scaleEffect(pose.scale)
            .rotationEffect(.degrees(pose.lean))
            .offset(x: pose.at.x - wall.card.width / 2, y: pose.at.y - wall.card.height / 2)
    }
}

private struct WallHandCard: View {
    let mini: StackMini
    let size: CGSize
    let corner: CGFloat
    let wide: CGFloat
    let lit: Bool
    let stack: StackZoom

    private static let lifts: ClosedRange<CGFloat> = 0.2...0.9
    private static let turns: ClosedRange<CGFloat> = 0.8...0.95

    var body: some View {
        let lift = StackZoom.window(Self.lifts, stack.clamped), deck = StackZoom.window(Self.turns, stack.clamped)
        let up = size.width / MiniFan.width
        ZStack(alignment: .topLeading) {
            WallPaper(size: size, wide: wide)
            Color.white.opacity(max(MiniFan.lift * lift, lit ? MiniFan.lift / 2 : 0))
            WallFace(mini: mini, size: size).opacity(1 - deck)
            CardFace(title: mini.word, definition: mini.meaning, surface: false, favorited: mini.favorite)
                .equatable()
                .frame(width: wide, height: wide * size.height / size.width, alignment: .topLeading)
                .scaleEffect(size.width / wide, anchor: .topLeading)
                .frame(width: size.width, height: size.height, alignment: .topLeading)
                .opacity(deck)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .compositingGroup()
        .shadow(color: .black.opacity(0.35 * lift), radius: up, y: 0.5 * up)
        .shadow(color: .black.opacity(0.5 * lift), radius: 7 * up, y: 4 * up)
        .background { DescribeShadow(size: size, corner: corner).opacity(1 - lift) }
    }
}

private struct WallLead: View {
    let wall: WordWall
    let slot: Int
    let token: String
    let layers: Int
    let shelf: WordShelf
    let zoom: WordZoom
    let eye: WallEye

    var body: some View {
        let p = zoom.progress, deck = wall.deck.size
        let place = wall.fromDeck(slot, scroll: eye.scroll, progress: p, nudge: zoom.nudge)
        let scale = place.wall.scale / wall.grown
        ZStack {
            WallPlates(layers: layers, width: deck.width, zoom: zoom)
            WordMorph(mini: shelf.mini(token), word: shelf.word(token), deck: deck, small: wall.card, zoom: zoom)
        }
        .frame(width: deck.width, height: deck.height)
        .modifier(StackTilt(amount: 1 - zoom.clamped))
        .scaleEffect(scale)
        .offset(x: place.card.x - deck.width / 2, y: place.card.y - deck.height / 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct WallPlates: View {
    let layers: Int
    let width: CGFloat
    let zoom: WordZoom

    var body: some View {
        let tuck = StackZoom.window(StackZoom.faceOut, zoom.clamped)
        ZStack {
            if layers >= 2 { plate(DeckStack.far, near: 0, tuck: tuck) }
            if layers >= 1 { plate(DeckStack.near, near: 1, tuck: tuck) }
        }
    }

    private func plate(_ g: (inset: CGFloat, drop: CGFloat), near: Double, tuck: CGFloat) -> some View {
        PilePlate(place: (g.inset, g.drop * (1 - tuck)), width: width, near: near, tilts: false).opacity(tuck < 1 ? 1 : 0)
    }
}

struct WordTravel: View, Animatable {
    let title: String
    var side: CGFloat
    let card: CGPoint
    let row: () -> CGPoint?

    private static let small: CGFloat = 15.0 / 22

    init(title: String, cards: Bool, card: CGPoint, row: @escaping () -> CGPoint?) {
        self.title = title
        side = cards ? 0 : 1
        self.card = card
        self.row = row
    }

    nonisolated var animatableData: CGFloat {
        get { side }
        set { side = newValue }
    }

    var body: some View {
        if side > 0, side < 1, let row = row() {
            let e = WordWall.window(0.15, 0.8, side)
            Text(title)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(.ink)
                .lineLimit(1)
                .fixedSize()
                .scaleEffect(Self.small + (1 - Self.small) * e, anchor: .leading)
                .frame(height: 0)
                .offset(x: card.x + (row.x - card.x) * e, y: card.y + (row.y - card.y) * e)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }
}
