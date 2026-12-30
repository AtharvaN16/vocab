import SwiftUI

struct DescribePage: View {
    let session: DescribeSession
    let focus: FocusState<Bool>.Binding
    let save: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let layout = session.grid.layout
        ZStack(alignment: .topLeading) {
            DescribeGround(session: session)
            if session.tile != nil { DescribeTileName(session: session) }
            DescribeCards(grid: session.grid) {
                DescribeFades(layout: layout)
                    .opacity(min(session.ground, session.foot))
            }
            DescribeTouch(grid: session.grid)
                .allowsHitTesting(session.step == .cards)
            header(layout)
            status(layout)
            DescribeFogPane(amount: session.fog, depth: .dim)
            if session.step == .writing || session.step == .finding {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: session.tapAway)
                    .accessibilityHidden(true)
            }
            DescribeSentence(session: session, focus: focus)
            DescribeBottom(session: session, save: save)
            DescribeFogPane(amount: session.menu ? 1 : 0, depth: .standard)
            close(layout)
            if session.menu { choices(layout) }
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .contentShape(Rectangle())
        .sensoryFeedback(.impact(weight: .light), trigger: session.grid.arms)
        .opacity(session.gone)
        .allowsHitTesting(session.step != .leaving)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, session.close)
    }

    private func close(_ layout: DescribeLayout) -> some View {
        Button(action: session.close) {
            CircleKey { PlusCloseGlyph(morph: 1) }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Close")
        .opacity(session.menu ? 0 : 1)
        .animation(.strongEaseOut(0.2), value: session.menu)
        .offset(x: 24, y: layout.insets.top + 8)
    }

    private func header(_ layout: DescribeLayout) -> some View {
        Text(session.grid.run?.description.capitalizedFirst ?? "")
            .font(Theme.pileTitleFont)
            .tracking(-0.3)
            .foregroundStyle(Color.ink)
            .lineLimit(1)
            .accessibilityAddTraits(.isHeader)
            .accessibilityHidden(session.step != .cards)
            .padding(.horizontal, 24 + Theme.headerKey + 12)
            .frame(width: layout.size.width, height: IslandGeometry.headerHeight)
            .opacity(session.title)
            .offset(y: layout.insets.top + 8)
    }

    private func status(_ layout: DescribeLayout) -> some View {
        ZStack {
            Text("No words left")
                .font(.system(size: 22, weight: .bold))
                .tracking(-0.3)
                .foregroundStyle(Color.ink4)
                .opacity(session.step == .cards && session.grid.isEmpty ? 1 : 0)
                .animation(.strongEaseOut(0.25), value: session.grid.isEmpty)
                .accessibilityHidden(!session.grid.isEmpty)
                .position(x: layout.size.width / 2, y: layout.size.height / 2 - 14)
            DescribeHint(asking: session.asking, more: session.more, reduceMotion: reduceMotion)
                .opacity(session.hint)
            .position(x: layout.size.width / 2, y: layout.textY)
        }
        .allowsHitTesting(false)
    }

    private func choices(_ layout: DescribeLayout) -> some View {
        DescribeMenu(layout: layout, more: session.grid.canFindMore && !session.more, reduceMotion: reduceMotion,
                     choose: { choice in
                         setMenu(false)
                         switch choice {
                         case .edit: session.edit()
                         case .more: session.findMore()
                         }
                     },
                     dismiss: { setMenu(false) })
    }

    private func setMenu(_ on: Bool) {
        withAnimation(on ? .spring(duration: 0.34, bounce: 0) : .strongEaseOut(0.2)) { session.menu = on }
    }
}

private struct DescribeHint: View, Animatable {
    var asking: Double
    let more: Bool
    let reduceMotion: Bool

    nonisolated var animatableData: Double {
        get { asking }
        set { asking = newValue }
    }

    var body: some View {
        ZStack {
            Text("Swipe to remove from collection")
                .foregroundStyle(Color.ink3)
                .opacity(1 - StackZoom.window(0, 0.5, asking))
            DescribeMore(on: more, reduceMotion: reduceMotion)
                .opacity(StackZoom.window(0.5, 1, asking))
        }
        .font(.system(size: 16, weight: .semibold))
        .tracking(-0.2)
    }
}

private struct DescribeMore: View {
    let on: Bool
    let reduceMotion: Bool
    @State private var began = Date.now

    var body: some View {
        TimelineView(.animation(paused: !on || reduceMotion)) { ctx in
            Text("Finding \(DescribeRequest.more) more")
                .foregroundStyle(reduceMotion ? AnyShapeStyle(Color.ink)
                    : AnyShapeStyle(AIPacing.shimmer(since: ctx.date.timeIntervalSince(began), base: Theme.aiShimmer, peak: Theme.aiShimmerPeak)))
        }
        .onChange(of: on) { _, now in if now { began = .now } }
        .accessibilityHidden(!on)
    }
}

private struct DescribeGround: View {
    let session: DescribeSession

    var body: some View {
        let size = session.grid.layout.size
        DescribeSheetShape(share: session.shrunk, tile: session.tile)
            .fill(Theme.page)
            .overlay {
                DescribeSheetShape(share: session.shrunk, tile: session.tile)
                    .fill(StackMetrics.tray)
                    .opacity(session.tray)
            }
            .frame(width: size.width, height: size.height)
            .opacity(session.ground)
            .allowsHitTesting(session.ground > 0)
    }
}

nonisolated struct DescribeSheetShape: Shape {
    var share: CGFloat
    let tile: CGRect?

    static let corner: CGFloat = 46

    var animatableData: CGFloat {
        get { share }
        set { share = newValue }
    }

    static func box(_ share: CGFloat, in rect: CGRect, tile: CGRect) -> CGRect {
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * share }
        return CGRect(x: mix(rect.minX, tile.minX), y: mix(rect.minY, tile.minY), width: mix(rect.width, tile.width),
                      height: mix(rect.height, tile.height))
    }

    func path(in rect: CGRect) -> Path {
        guard let tile, share > 0 else { return Path(rect) }
        return Path(roundedRect: Self.box(share, in: rect, tile: tile), cornerRadius: Self.corner + (28 - Self.corner) * min(1, share),
                    style: .continuous)
    }
}

private struct DescribeTileName: View {
    let session: DescribeSession

    var body: some View {
        if let tile = session.tile, let made = session.made {
            StackTileTitle(tile: made)
                .frame(width: tile.width, height: tile.height, alignment: .top)
                .opacity(session.named)
                .modifier(DescribeHung(share: session.shrunk, tile: tile, screen: session.grid.layout.size))
        }
    }
}

private struct DescribeHung: ViewModifier, Animatable {
    var share: CGFloat
    let tile: CGRect
    let screen: CGSize

    nonisolated var animatableData: CGFloat {
        get { share }
        set { share = newValue }
    }

    func body(content: Content) -> some View {
        content.offset(x: tile.minX, y: DescribeSheetShape.box(share, in: CGRect(origin: .zero, size: screen), tile: tile).minY)
    }
}

struct DescribeFogPane: View, Animatable {
    var amount: CGFloat
    var depth = Backdrop.Depth.standard
    @Environment(\.accessibilityReduceTransparency) private var noSystemBlur

    init(amount: CGFloat, depth: Backdrop.Depth) {
        self.amount = amount
        self.depth = depth
    }

    nonisolated var animatableData: CGFloat {
        get { amount }
        set { amount = newValue }
    }

    var body: some View {
        ZStack {
            PageBlur(radius: noSystemBlur ? 0 : depth.radius(amount))
            Theme.page.opacity(depth.fog * amount)
        }
        .allowsHitTesting(false)
    }
}

private struct DescribeFades: View {
    let layout: DescribeLayout

    var body: some View {
        let width = layout.size.width, top = layout.insets.top + 55.5
        ZStack(alignment: .topLeading) {
            Theme.page.frame(width: width, height: top)
            fade(EasedFade.fadeOut).frame(width: width, height: 24.5).offset(y: top)
            fade(EasedFade.fadeIn).frame(width: width, height: layout.solid - layout.clear).offset(y: layout.clear)
            Theme.page.frame(width: width, height: layout.size.height - layout.solid).offset(y: layout.solid)
        }
        .allowsHitTesting(false)
    }

    private func fade(_ stops: [Gradient.Stop]) -> some View {
        Theme.page.mask(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
    }
}
