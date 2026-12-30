import SwiftUI

struct StudyLift: Identifiable, Equatable {
    enum Phase { case open, closing, loading, leaving, landed }

    let id = UUID()
    let scope: DeckScope
    let tile: StackTile
    let row: CGRect
    let card: CGRect
    let last: StudyMode
    var phase = Phase.open
}

enum StudyLiftMotion {
    static let open = Animation.spring(duration: 0.38, bounce: 0)
    static let close = Animation.spring(duration: 0.34, bounce: 0)
    static let fog = 0.35
    static let calm = 0.2
    static let clear = 0.14
    static let clearFor = 0.16
    static let reveal = 0.24
    static let revealFor = 0.3
    static let closeFor = 0.45

    static let markOut: ClosedRange<CGFloat> = 0...0.5
    static let rowPartsOut: ClosedRange<CGFloat> = 0...0.4
    static let titleIn: ClosedRange<CGFloat> = 0.84...1
    static let keysIn: ClosedRange<CGFloat> = 0.45...1

    static func mix(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
}

struct StudyLiftLayout: Equatable {
    static let titleTop: CGFloat = 32
    static let titleSize: CGFloat = 34
    static let nameDrop: CGFloat = 57
    static let side: CGFloat = 24
    static let keyGap: CGFloat = 10
    static let keyHeight: CGFloat = 56
    static let headRoom: CGFloat = 112
    static let footRoom: CGFloat = 78
    static let largest: CGFloat = 1.6
    static let spread: CGFloat = 1.2
    private static let tiltRoom: CGFloat = 24

    let height: CGFloat

    private var free: CGFloat { max(0, height - Self.headRoom - Self.footRoom) }
    var fanMiddle: CGFloat { Self.headRoom + free / 2 }
    var fanScale: CGFloat { min(Self.largest, max(1, (free - Self.tiltRoom) / MiniFan.height)) }
}

struct StudyLiftOverlay: View {
    let lift: StudyLift
    let zoom: StackZoom
    let close: () -> Void
    let pick: (StudyMode) -> Void
    @State private var raised = false
    @State private var cleared = false
    @State private var gone = false
    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var e: CGFloat { raised || reduceMotion ? 1 : 0 }
    private var choosing: Bool { raised && lift.phase == .open }
    private var covered: Bool { lift.phase == .leaving || lift.phase == .landed }

    var body: some View {
        GeometryReader { geo in
            let page = geo.frame(in: .global)
            ZStack {
                StandInFog()
                    .contentShape(Rectangle())
                    .onTapGesture { if choosing { close() } }
                    .accessibilityHidden(true)
                    .opacity(raised ? 1 : 0)
                Theme.page
                    .opacity(covered ? 1 : 0)
                    .animation(.easeOut(duration: StudyLiftMotion.clear), value: covered)
                    .allowsHitTesting(false)
                card
                    .modifier(StudyLiftFrame(e: e, row: lift.row, card: lift.card, page: page))
                    .opacity(gone || (reduceMotion && !raised) ? 0 : 1)
            }
        }
        .ignoresSafeArea()
        .opacity(lift.phase == .landed ? 0 : 1)
        .animation(.easeOut(duration: StudyLiftMotion.reveal), value: lift.phase == .landed)
        .allowsHitTesting(lift.phase != .closing && lift.phase != .landed)
        .environment(\.miniCardWidth, lift.card.width)
        .onAppear {
            if !reduceMotion { zoom.lifted = lift.tile.lead }
            withAnimation(reduceMotion ? .easeOut(duration: StudyLiftMotion.calm) : StudyLiftMotion.open) { raised = true }
            withAnimation(.strongEaseOut(StudyLiftMotion.fog)) { pageCover?(.standard) }
        }
        .onChange(of: lift.phase) { _, phase in enter(phase) }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
    }

    private func enter(_ phase: StudyLift.Phase) {
        switch phase {
        case .open: break
        case .closing:
            withAnimation(reduceMotion ? .easeOut(duration: StudyLiftMotion.calm) : StudyLiftMotion.close) { raised = false }
            withAnimation(.strongEaseOut(StudyLiftMotion.fog)) { pageCover?(nil) }
        case .loading:
            withAnimation(.easeOut(duration: StudyLiftMotion.clear)) { gone = true }
        case .leaving:
            withAnimation(.easeOut(duration: StudyLiftMotion.clear)) { cleared = true }
        case .landed:
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { pageCover?(nil) }
        }
    }

    private var card: some View {
        let layout = StudyLiftLayout(height: lift.card.height)
        return ZStack(alignment: .top) {
            StudyLiftPaper(e: e)
            ZStack(alignment: .top) {
                StudyLiftFan(minis: lift.tile.minis, top: lift.tile.top, fan: lift.tile.fan, layout: layout, e: e)
                Text("Study")
                    .font(.system(size: StudyLiftLayout.titleSize, weight: Theme.titleWeight))
                    .tracking(Theme.wordTracking * StudyLiftLayout.titleSize / Theme.cardWordSize)
                    .foregroundStyle(Color.ink)
                    .modifier(StudyLiftSeen(e: e, range: StudyLiftMotion.titleIn, small: 0.96))
                    .padding(.top, StudyLiftLayout.titleTop)
                    .accessibilityLabel("Study \(lift.tile.name)")
                    .accessibilityAddTraits(.isHeader)
                StudyLiftName(tile: lift.tile, e: e)
                StudyMark()
                    .modifier(StudyLiftSeen(e: e, range: StudyLiftMotion.markOut, leaves: true))
                    .padding(StudyMark.inset)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .accessibilityHidden(true)
                keys
                    .allowsHitTesting(choosing)
                    .modifier(StudyLiftSeen(e: e, range: StudyLiftMotion.keysIn))
                    .frame(maxHeight: .infinity, alignment: .bottom)
            }
            .opacity(cleared ? 0 : 1)
        }
    }

    private var keys: some View {
        HStack(spacing: StudyLiftLayout.keyGap) {
            key("Flashcards", .cards)
            key("Quiz", .quiz)
        }
        .padding(.horizontal, StudyLiftLayout.side)
        .padding(.bottom, StudyLiftLayout.side)
    }

    private func key(_ title: String, _ mode: StudyMode) -> some View {
        let first = lift.last == mode
        return Button { pick(mode) } label: {
            Text(title)
                .font(.body.weight(.semibold))
                .foregroundStyle(first ? Theme.page : Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .frame(height: StudyLiftLayout.keyHeight)
                .background(first ? Color.ink : Theme.cardControl, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.96))
        .accessibilityAddTraits(first ? .isSelected : [])
    }
}

private struct StudyLiftFrame: ViewModifier, Animatable {
    var e: CGFloat
    let row: CGRect
    let card: CGRect
    let page: CGRect

    var animatableData: CGFloat {
        get { e }
        set { e = newValue }
    }

    func body(content: Content) -> some View {
        content
            .frame(width: StudyLiftMotion.mix(row.width, card.width, e),
                   height: max(0, StudyLiftMotion.mix(row.height, card.height, e)))
            .position(x: StudyLiftMotion.mix(row.midX, card.midX, e) - page.minX,
                      y: StudyLiftMotion.mix(row.midY, card.midY, e) - page.minY)
    }
}

private struct StudyLiftPaper: View, Animatable {
    var e: CGFloat

    var animatableData: CGFloat {
        get { e }
        set { e = newValue }
    }

    var body: some View {
        Theme.cardShape.fill(Theme.grey(StudyLiftMotion.mix(Theme.stackTrayGrey, Theme.cardGrey, e)))
    }
}

private struct StudyLiftSeen: ViewModifier, Animatable {
    var e: CGFloat
    let range: ClosedRange<CGFloat>
    var leaves = false
    var small: CGFloat = 1

    var animatableData: CGFloat {
        get { e }
        set { e = newValue }
    }

    func body(content: Content) -> some View {
        let t = StackZoom.window(range, e)
        let seen = leaves ? 1 - t : t
        content
            .scaleEffect(StudyLiftMotion.mix(small, 1, seen))
            .opacity(seen)
    }
}

private struct StudyLiftName: View, Animatable {
    let tile: StackTile
    var e: CGFloat

    var animatableData: CGFloat {
        get { e }
        set { e = newValue }
    }

    var body: some View {
        StackTileTitle(tile: tile, lift: e)
            .frame(maxWidth: .infinity)
            .coordinateSpace(.named(StackTileTitle.space))
            .offset(y: StudyLiftLayout.nameDrop * e)
            .accessibilityHidden(true)
    }
}

private struct StudyLiftFan: View, Animatable {
    let minis: [StackMini]
    let top: Int
    let fan: Int
    let layout: StudyLiftLayout
    var e: CGFloat

    var animatableData: CGFloat {
        get { e }
        set { e = newValue }
    }

    var body: some View {
        let n = minis.count
        let size = layout.fanScale
        let k = StudyLiftMotion.mix(1, size, e)
        let wide = StudyLiftMotion.mix(1, min(size, StudyLiftLayout.spread), e)
        let middle = StudyLiftMotion.mix(StackMetrics.cardsTop + MiniFan.height / 2, layout.fanMiddle, e)
        ZStack {
            ForEach(0..<n, id: \.self) { i in
                let own = MiniFan.center(of: i, count: n, fan: fan)
                MiniCard(mini: minis[i], width: MiniFan.width * size)
                    .scaleEffect(k / size)
                    .rotationEffect(.degrees(MiniFan.tilt(i, of: n, fan: fan)))
                    .offset(x: (own.x - MiniFan.fanWidth(n) / 2) * wide, y: (own.y - MiniFan.height / 2) * k)
                    .zIndex(i == top ? Double(n) : Double(n - 1 - i))
            }
        }
        .frame(height: MiniFan.height * size)
        .offset(y: middle - MiniFan.height * size / 2)
        .accessibilityHidden(true)
    }
}

struct StudyLiftHost: ViewModifier {
    let lift: StudyLift?
    let zoom: StackZoom
    let feed: QuizFeed
    let close: () -> Void
    let pick: (StudyMode) -> Void
    let dropFailed: () -> Void
    let problem: (String) -> Void

    func body(content: Content) -> some View {
        content
            .pageOverlay(item: lift) { lift in
                StudyLiftOverlay(lift: lift, zoom: zoom, close: close, pick: pick)
            }
            .onChange(of: feed.failed.count) { _, _ in dropFailed() }
            .onChange(of: feed.problem) { _, message in
                if let message { problem(message) }
            }
    }
}
