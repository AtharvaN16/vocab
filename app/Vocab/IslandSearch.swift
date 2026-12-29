import SwiftUI

struct IslandGeometry: Equatable {
    var rest: CGRect
    var open: CGRect
    var topRadius: CGFloat
    var hasIsland: Bool
    var contentTop: CGFloat
    var restHidden = true
    var splitDrop: CGFloat = 0

    static let bottomRadius: CGFloat = 32
    static let headerHeight: CGFloat = 44
    static let headerBottom: CGFloat = 8
    static let edgeInset: CGFloat = 12
    static let boxInset: CGFloat = 8
    static let revealScale: (start: CGFloat, end: CGFloat) = (0.6, 0.9)

    static var fakeIsland: Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-fakeIsland")
        #else
        false
        #endif
    }

    var parkedHeight: CGFloat { contentTop + Self.headerHeight + Self.headerBottom }
    var closeFrame: CGRect {
        CGRect(x: open.maxX - Self.edgeInset - Theme.headerKey,
               y: open.minY + contentTop - (Theme.headerKey - Self.headerHeight) / 2,
               width: Theme.headerKey, height: Theme.headerKey)
    }

    static var current: IslandGeometry {
        let window = KeyWindow.metrics
        return make(size: window.size, insets: window.insets)
    }
    var boxTop: CGFloat { contentTop + Self.headerHeight + 12 }
    var parkTravel: CGFloat { max(1, open.height - parkedHeight) }
    var parkInset: CGFloat { max(0, Self.cardInset - open.minX) }
    var parkedSpan: ClosedRange<CGFloat> { (open.minX + parkInset)...(open.maxX - parkInset) }
    static let cardInset: CGFloat = 24
    var restRadius: CGFloat { rest.height / 2 }
    var keyCover: (start: CGFloat, end: CGFloat) {
        let travel = max(1, open.maxX - rest.maxX)
        let start = (closeFrame.minX - rest.maxX) / travel
        let end = (closeFrame.maxX - rest.maxX) / travel
        return (min(1, max(0, start)), min(1, max(start + 0.05, end)))
    }

    func width(at p: CGFloat) -> CGFloat { rest.width + (open.width - rest.width) * p }
    func height(at p: CGFloat) -> CGFloat { rest.height + (open.height - rest.height) * p }
    func contentScale(at p: CGFloat) -> CGFloat {
        max(0, min(1, width(at: p) / open.width, height(at: p) / open.height))
    }
    func reveal(at p: CGFloat) -> Double {
        let r = Self.revealScale
        return Double(min(1, max(0, (contentScale(at: p) - r.start) / (r.end - r.start))))
    }
    var openShape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: topRadius, bottomLeadingRadius: Self.bottomRadius,
                               bottomTrailingRadius: Self.bottomRadius, topTrailingRadius: topRadius,
                               style: .continuous)
    }

    static func make(size: CGSize, insets: EdgeInsets) -> IslandGeometry {
        let inset: CGFloat = 8
        let pill = CGSize(width: 126, height: 37)
        let height = min(440, size.height * 0.53)
        let keyboardTop = size.height - (insets.bottom > 0 ? 336 : 260)
        let drop = max(0, inset + height + 67 - keyboardTop)
        if insets.top >= 51 || IslandGeometry.fakeIsland {
            let rest = CGRect(x: (size.width - pill.width) / 2, y: 11, width: pill.width, height: pill.height)
            let open = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: height)
            return IslandGeometry(rest: rest, open: open, topRadius: 46, hasIsland: true,
                                  contentTop: rest.maxY - open.minY + 8, splitDrop: drop)
        }
        let notchBottom: CGFloat = insets.top > 24 ? 32 : insets.top
        let top = notchBottom + 10
        let open = CGRect(x: inset, y: top, width: size.width - inset * 2, height: height - (top - inset))
        let hasNotch = insets.top > 24
        let tuck = CGSize(width: 120, height: 24)
        let rest = hasNotch
            ? CGRect(x: (size.width - tuck.width) / 2, y: 3, width: tuck.width, height: tuck.height)
            : CGRect(x: (size.width - pill.width) / 2, y: 11, width: pill.width, height: pill.height)
        return IslandGeometry(rest: rest, open: open, topRadius: bottomRadius, hasIsland: false, contentTop: 12,
                              restHidden: hasNotch, splitDrop: drop)
    }
}

enum PerfProbe {
    static func on(_ flag: String) -> Bool {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains(flag)
        #else
        false
        #endif
    }
}

enum IslandSurface: String, CaseIterable {
    case plain, hairline, outline, grain, grainHairline
}

@Observable @MainActor
final class SearchPresence {
    var shown = false
}

@MainActor
enum KeyboardWarmth {
    static var warm = false
}

struct SearchKeyHidden: ViewModifier {
    let search: SearchPresence

    func body(content: Content) -> some View {
        content.opacity(search.shown ? 0 : 1)
    }
}

extension EnvironmentValues {
    @Entry var islandGeometry: IslandGeometry?
    @Entry var islandPark: CGFloat = 0
    @Entry var islandClosing = false
}

extension View {
    func islandSearch<Panel: View, Card: View>(presence: SearchPresence, parked: Binding<Bool>, home: Language? = nil,
                                               closesInstantly: Bool = false,
                                               deckCard: CGRect = .zero,
                                               deckCardHidden: Binding<Bool> = .constant(false),
                                               @ViewBuilder content: @escaping () -> Panel,
                                               ask: @escaping (SheetPark) -> AskSource,
                                               @ViewBuilder parkedCard: @escaping () -> Card) -> some View {
        modifier(IslandSearchHost(presence: presence, parked: parked, home: home, panel: content,
                                  closesInstantly: closesInstantly, ask: ask, deckCardHidden: deckCardHidden,
                                  deckCard: deckCard, parkedCard: parkedCard))
    }
}

nonisolated enum IslandToss {
    static let duration = 0.5
    static let speed = 6.0
}

extension Animation {
    static var islandOpen: Animation { .spring(duration: 0.5, bounce: 0.18) }
    static var islandOpenFlat: Animation { .spring(duration: 0.4, bounce: 0) }
    static var islandClose: Animation { .spring(duration: 0.3, bounce: 0) }
    static var islandPark: Animation { .interpolatingSpring(duration: 0.45, bounce: 0) }
    static var islandToss: Animation {
        .interpolatingSpring(duration: IslandToss.duration, bounce: 0, initialVelocity: IslandToss.speed)
    }
    static var islandFollow: Animation { .interpolatingSpring(duration: 0.45, bounce: 0).delay(0.06) }
}

private struct IslandSearchHost<Panel: View, Card: View>: ViewModifier {
    let presence: SearchPresence
    @Binding var parked: Bool
    let home: Language?
    let panel: () -> Panel
    let closesInstantly: Bool
    let ask: (SheetPark) -> AskSource
    @Binding var deckCardHidden: Bool
    let deckCard: CGRect
    let parkedCard: () -> Card

    @State private var mounted = false
    @State private var progress: CGFloat = 0
    @State private var park: CGFloat = 0
    @State private var geometry: IslandGeometry?
    @State private var bottomInset: CGFloat = 0
    @State private var keyboard: CGFloat = 0
    @State private var generation = 0
    @State private var closing = false
    @State private var askMounted = false
    @State private var homing = false
    @State private var homeY: CGFloat = 0
    @State private var homeRun = 0
    @State private var caught: CGFloat = 0
    @State private var dragStart: CGFloat?
    @State private var veil: CGFloat = 1
    @State private var probe = OffsetProbe()
    @State private var entering = false
    @State private var panelIn: CGFloat = 1
    @State private var entryRun = 0
    @State private var awaitingKeyboard = false
    @State private var halves = Halves()
    @AppStorage("islandSurface") private var surfaceRaw = IslandSurface.grain.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isPresented: Bool {
        get { presence.shown }
        nonmutating set { presence.shown = newValue }
    }

    func body(content: Content) -> some View {
        content
            .modifier(Fogged(p: PerfProbe.on("-perfNoFog") ? 0 : min(1, max(0, progress)) * veil, depth: .deep,
                             obscured: mounted))
            .statusBarHidden(mounted && (geometry?.hasIsland ?? false))
            .overlay {
                if mounted, let geometry { layer(geometry) }
            }
            .onChange(of: isPresented) { _, show in show ? present() : dismiss() }
            .onChange(of: parked) { _, isParked in
                guard mounted, !homing else { return }
                if isParked {
                    let resuming = askMounted
                    askMounted = true
                    if !resuming {
                        entryRun += 1
                        let run = entryRun
                        var still = Transaction()
                        still.disablesAnimations = true
                        withTransaction(still) {
                            entering = true
                            panelIn = 0
                        }
                        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : Animation.islandFollow,
                                      completionCriteria: .logicallyComplete) {
                            panelIn = 1
                        } completion: {
                            if run == entryRun { entering = false }
                        }
                    }
                }
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : isParked ? Animation.islandToss : .islandPark,
                              completionCriteria: .logicallyComplete) {
                    park = isParked ? 1 : 0
                } completion: {
                    if !parked { askMounted = false }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
                guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                keyboard = max(0, KeyWindow.metrics.size.height - end.minY)
                if keyboard > 0 {
                    KeyboardWarmth.warm = true
                    let run = generation
                    DispatchQueue.main.async { startOpen(run) }
                }
            }
    }

    private func layer(_ g: IslandGeometry) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: tapAway)
                .accessibilityHidden(true)

            Theme.page
                .opacity(Double(park * veil))
                .allowsHitTesting(false)
                .ignoresSafeArea()

            AskStage(progress: Double(min(1, max(0, park))),
                     lift: homing ? deckCard.maxY + homeY - (g.open.minY + g.parkedHeight) : liftFor(g),
                     open: parked, opening: .tap,
                     card: AskCard(span: g.parkedSpan, restBottom: g.open.maxY, parkDistance: g.parkTravel,
                                   peek: g.open.minY + g.parkedHeight),
                     source: askMounted && !PerfProbe.on("-perfNoAsk") ? askSource : nil,
                     inSheet: true, bottomInset: keyboard > 0 ? 0 : bottomInset,
                     panelLift: entering && !homing ? (reduceMotion ? 0 : followTravel * (1 - panelIn)) : nil,
                     panelProgress: entering && !homing ? Double(panelIn) : nil) {
                ZStack(alignment: .topLeading) {
                    StripSwap(hasCard: deckCard != .zero, held: homing, onSwap: { if !homing { deckCardHidden = $0 } }) {
                    PanelSlot(panel: panel, geometry: g, park: panelPark, closing: closing || homing) {
                        isPresented = false
                    }
                        .equatable()
                        .modifier(IslandBody(halves: halves, progress: reduceMotion ? 1 : progress, park: park,
                                             geometry: g, closing: closing,
                                             surface: IslandSurface(rawValue: surfaceRaw) ?? .grainHairline))
                        .environment(halves)
                        .opacity(reduceMotion ? Double(progress) : 1)
                        .ignoresSafeArea(.keyboard)

                    IslandKey(progress: progress, park: park, geometry: g, reduceMotion: reduceMotion, close: tapAway)
                        .modifier(Hushed(halves: halves))
                        .allowsHitTesting(!parked && !closing)
                    } card: {
                        parkedCard()
                            .frame(width: deckCard.width, height: deckCard.height)
                            .contentShape(Theme.cardShape)
                            .onTapGesture { if !homing { returnToDeck(0) } }
                            .gesture(DragGesture(minimumDistance: 4, coordinateSpace: .global)
                                .onChanged { cardDragged($0, g) }
                                .onEnded { cardReleased($0) })
                            .accessibilityLabel("Close Ask AI")
                            .accessibilityAddTraits(.isButton)
                            .modifier(ProbedOffset(offset: CGSize(width: 0, height: homing ? homeY : strip(g) - deckCard.maxY),
                                                   probe: probe))
                            .position(x: deckCard.midX, y: deckCard.midY)
                    }
                }
            }

            if IslandGeometry.fakeIsland {
                Capsule()
                    .fill(.black)
                    .frame(width: g.rest.width, height: g.rest.height)
                    .position(x: g.rest.midX, y: g.rest.midY)
                    .allowsHitTesting(false)
            }
        }
        .allowsHitTesting(!closing)
        .ignoresSafeArea(.container)
    }

    private func tapAway() {
        if halves.listing { return halves.list(false, reduceMotion: reduceMotion) }
        isPresented = false
    }

    private var askSource: AskSource {
        ask(SheetPark(revealed: parked, pull: pull, release: release, close: { parked = false }))
    }

    private var parkTravel: CGFloat { geometry?.parkTravel ?? 1 }

    private var panelPark: CGFloat {
        guard parked else { return park }
        return park < 0.5 ? 0 : park > 0.5 ? 1 : 0.5
    }

    private func liftFor(_ g: IslandGeometry) -> CGFloat {
        reduceMotion ? 0 : g.parkTravel * (1 - park)
    }


    private var followTravel: CGFloat { 140 }

    private func pull(_ dy: CGFloat) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            entering = false
            panelIn = 1
            park = dy >= 0 ? max(0, 1 - dy / parkTravel) : 1 + rubberBand(-dy) / parkTravel
        }
    }

    private func release(_ dy: CGFloat, _ vy: CGFloat) {
        if vy > 700 || (dy > 110 && vy > -300) {
            returnToDeck(vy)
        } else {
            let remaining = 1 - park
            let v = remaining > 0.001 ? Double(-vy / parkTravel / remaining) : 0
            withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: v)) {
                park = 1
            }
        }
    }

    private func strip(_ g: IslandGeometry) -> CGFloat {
        g.open.minY + g.parkedHeight + liftFor(g)
    }

    private func cardDragged(_ value: DragGesture.Value, _ g: IslandGeometry) {
        if dragStart == nil {
            dragStart = value.translation.height
            if homing {
                homeRun += 1
                caught = probe.value.height
            }
        }
        let dy = value.translation.height - (dragStart ?? 0)
        guard homing else { return pull(dy) }
        let top = g.open.minY + g.parkedHeight - deckCard.maxY
        let y = caught + dy
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            homeY = y > 0 ? rubberBand(y) : y < top ? top - rubberBand(top - y) : y
        }
    }

    private func cardReleased(_ value: DragGesture.Value) {
        let dy = value.translation.height - (dragStart ?? 0)
        dragStart = nil
        if homing { fly(value.velocity.height) } else { release(dy, value.velocity.height) }
    }

    private func returnToDeck(_ vy: CGFloat) {
        guard let g = geometry, deckCard != .zero else {
            parked = false
            return
        }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) {
            homeY = min(0, strip(g) - deckCard.maxY)
            homing = true
            deckCardHidden = true
        }
        parked = false
        withAnimation(flight(vy)) { veil = 0 }
        fly(vy)
    }

    private func flight(_ vy: CGFloat) -> Animation {
        let v = homeY < -1 ? Double(vy / -homeY) : 0
        return reduceMotion ? .easeOut(duration: 0.2) : .interpolatingSpring(duration: 0.45, bounce: 0, initialVelocity: v)
    }

    private func fly(_ vy: CGFloat) {
        homeRun += 1
        let run = homeRun
        withAnimation(flight(vy), completionCriteria: .removed) {
            homeY = 0
        } completion: {
            guard run == homeRun, homing else { return }
            deckCardHidden = false
            isPresented = false
        }
    }

    private func rubberBand(_ d: CGFloat) -> CGFloat {
        let limit: CGFloat = 40
        return limit * (1 - 1 / (d / limit + 1))
    }

    private func present() {
        let window = KeyWindow.metrics
        geometry = IslandGeometry.make(size: window.size, insets: window.insets)
        bottomInset = window.insets.bottom
        generation += 1
        var still = Transaction()
        still.disablesAnimations = true
        let reopening = mounted
        withTransaction(still) {
            if !reopening {
                progress = 0
                halves.open(in: home)
            }
            park = parked ? 1 : 0
            askMounted = parked
            homing = false
            homeY = 0
            veil = 1
            dragStart = nil
            closing = false
            mounted = true
            halves.asking = parked
            awaitingKeyboard = true
        }
        let run = generation
        if reopening || parked || !KeyboardWarmth.warm {
            startOpen(run)
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(300))
            startOpen(run)
        }
    }

    private func startOpen(_ run: Int) {
        guard awaitingKeyboard, run == generation, mounted, !closing else { return }
        awaitingKeyboard = false
        let open: Animation = geometry?.hasIsland == true ? .islandOpen : .islandOpenFlat
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : open) { progress = 1 }
    }

    private func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        awaitingKeyboard = false
        halves.list(false, reduceMotion: reduceMotion)
        generation += 1
        let run = generation
        if closesInstantly || homing {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                progress = 0
                park = 0
                mounted = false
                askMounted = false
                deckCardHidden = false
                homing = false
                homeY = 0
                veil = 1
            }
            return
        }
        if deckCardHidden { deckCardHidden = false }
        closing = true
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .islandClose,
                      completionCriteria: .logicallyComplete) {
            progress = 0
            park = 0
        } completion: {
            guard run == generation else { return }
            mounted = false
            askMounted = false
        }
    }
}

private struct PanelSlot<Panel: View>: View, Equatable {
    let panel: () -> Panel
    let geometry: IslandGeometry
    let park: CGFloat
    let closing: Bool
    let dismiss: () -> Void

    static func == (a: Self, b: Self) -> Bool {
        a.geometry == b.geometry && a.park == b.park && a.closing == b.closing
    }

    var body: some View {
        Group { if PerfProbe.on("-perfNoPanel") { Color.clear } else { panel() } }
            .environment(\.islandGeometry, geometry)
            .environment(\.islandPark, park)
            .environment(\.islandClosing, closing)
            .environment(\.sheetDismiss) { dismiss() }
    }
}

struct Hushed: ViewModifier {
    let halves: Halves
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(halves.listing ? 0.3 : 1)
            .blur(radius: halves.listing && !reduceMotion ? 8 : 0)
    }
}

private struct IslandBody: ViewModifier {
    let halves: Halves
    let progress: CGFloat
    let park: CGFloat
    let geometry: IslandGeometry
    let closing: Bool
    let surface: IslandSurface
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .modifier(HealedModifier(halves: halves) { heal in
                IslandMorph(progress: progress, park: park, split: halves.apart ? 1 : 0,
                            list: halves.listing ? 1 : 0, heal: heal, halves: halves, stepped: reduceMotion,
                            geometry: geometry, closing: closing, surface: surface)
            })
            .onChange(of: halves.joining) { halves.fillSeams() }
    }
}

nonisolated private struct IslandClip: Shape {
    let box: UnevenRoundedRectangle
    let below: CGFloat

    func path(in rect: CGRect) -> Path {
        var path = box.path(in: rect)
        if below > 0 {
            path = path.union(Path(CGRect(x: rect.minX - 8, y: rect.maxY - 32, width: rect.width + 16, height: 32 + below)))
        }
        return path
    }
}

private struct IslandMorph: ViewModifier, Animatable {
    var progress: CGFloat
    var park: CGFloat
    var split: CGFloat
    var list: CGFloat
    let heal: CGFloat
    let halves: Halves
    let stepped: Bool
    let geometry: IslandGeometry
    let closing: Bool
    let surface: IslandSurface
    @Environment(\.askShade) private var shade

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(progress, park), AnimatablePair(split, list)) }
        set {
            progress = newValue.first.first
            park = newValue.first.second
            split = newValue.second.first
            list = newValue.second.second
        }
    }

    func body(content: Content) -> some View {
        let g = geometry, p = progress
        let layout = HalfLayout(geometry: g, split: stepped ? split.rounded() : split, list: stepped ? list.rounded() : list, heal: heal)
        let k = min(1, max(0, park)) * min(1, max(0, p))
        let w = g.width(at: p) - 2 * g.parkInset * k
        let drop = g.splitDrop * layout.split
        let h = g.height(at: p) - drop * p
        let scale = max(0, min(1, g.width(at: p) / g.open.width, h / (g.open.height - drop)))
        let midX = lerp(g.rest.midX, g.open.midX, p)
        let top = lerp(g.rest.minY, g.open.minY, p) - g.parkTravel * park * p
        let topRadius = min(lerp(g.restRadius, g.topRadius, p), h / 2)
        let bottomRadius = min(lerp(lerp(g.restRadius, IslandGeometry.bottomRadius, p),
                                    Theme.cardShape.cornerSize.width, k), h / 2)
        let shape = UnevenRoundedRectangle(topLeadingRadius: topRadius, bottomLeadingRadius: bottomRadius,
                                           bottomTrailingRadius: bottomRadius, topTrailingRadius: topRadius,
                                           style: .continuous)
        let reveal = g.reveal(at: p)
        let clip = IslandClip(box: shape, below: split > HalfLayout.whole ? Self.keyRoom * scale : 0)
        ZStack(alignment: .top) {
            shape.fill(.black)
                .frame(height: h * layout.panel / (g.open.height - drop))
            if layout.apart {
                keyBack(layout, edge: bottomRadius)
                    .frame(width: g.open.width, height: g.open.height, alignment: .top)
                    .opacity(reveal)
                    .scaleEffect(scale, anchor: .top)
                    .frame(width: w, height: h, alignment: .top)
            }
            ZStack(alignment: .top) {
                IslandFinish(surface: surface, shape: g.openShape, contentTop: g.contentTop,
                             shade: shade, fill: k, halves: layout)
                    .allowsHitTesting(false)
                content
            }
                .frame(width: g.open.width, height: g.open.height, alignment: .top)
                .opacity(reveal)
                .blur(radius: (1 - reveal) * 6)
                .scaleEffect(scale, anchor: .top)
                .frame(width: w, height: h, alignment: .top)
                .allowsHitTesting(reveal > 0.5)
        }
        .frame(width: w, height: h)
        .clipShape(clip)
        .contentShape(clip)
        .modifier(Flattened(on: !g.hasIsland))
        .opacity(Double(exitOpacity(g, p)))
        .position(x: midX, y: top + h / 2)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private static let keyRoom: CGFloat = 80

    private func keyBack(_ layout: HalfLayout, edge: CGFloat) -> some View {
        let even = stepped ? abs(2 * min(1, max(0, split)) - 1) : 1
        let paper = Theme.grey(Theme.cardGrey * (1 - shade))
        let rim = IslandGeometry.boxInset * (1 - layout.gather)
        let held = ramp(0, 0.4, layout.split) * (1 - layout.rowHeal)
        let rimTop = lerp(layout.panel - 40, layout.rowTop, held)
        let rimCut = 30 * ramp(0.18, 0.5, layout.split) * (1 - layout.rowHeal)
        let rimEdge = lerp(edge, HalfLayout.key / 2, layout.gather)
        let fillTop = layout.bottom - 40
        return ZStack(alignment: .top) {
            Color.clear
                .frame(height: HalfLayout.key + 2 * HalfLayout.keyGap)
                .contentShape(Rectangle())
                .onTapGesture { if halves.listing { halves.list(false, reduceMotion: stepped) } }
                .offset(y: layout.keyTop - HalfLayout.keyGap)
                .accessibilityHidden(true)
            UnevenRoundedRectangle(topLeadingRadius: rimCut, bottomLeadingRadius: rimEdge,
                                   bottomTrailingRadius: rimEdge, topTrailingRadius: rimCut, style: .continuous)
                .fill(.black)
                .frame(width: layout.rowWidth + 2 * rim, height: max(0, layout.rowTop + layout.rowHeight + rim - rimTop))
                .offset(y: rimTop)
                .opacity(Double(1 - ramp(0.85, 1, layout.gather)))
                .allowsHitTesting(false)
            paper
                .frame(width: layout.rowWidth, height: max(0, layout.keyTop + HalfLayout.key / 2 - fillTop))
                .offset(y: fillTop)
                .opacity(Double(layout.rowHeal))
                .allowsHitTesting(false)
            AddPill(halves: halves, layout: layout, paper: paper)
                .modifier(Hushed(halves: halves))
                .opacity(Double(even))
                .allowsHitTesting(!halves.listing)
                .offset(y: layout.keyTop)
        }
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    private func exitOpacity(_ g: IslandGeometry, _ p: CGFloat) -> CGFloat {
        if g.hasIsland { return 1 }
        if g.restHidden { return closing ? min(1, max(0, (p - 0.275) / 0.4)) : 1 }
        return min(1, max(0, closing ? (p - 0.25) / 0.35 : p / 0.25))
    }
}

private struct Flattened: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        if on { content.compositingGroup() } else { content }
    }
}

private struct IslandFinish: View {
    let surface: IslandSurface
    let shape: UnevenRoundedRectangle
    let contentTop: CGFloat
    var shade = 0.0
    var fill: CGFloat = 0
    let halves: HalfLayout
    @AppStorage("paperSplit") private var split = "tabs"
    @AppStorage("paperSplitStyle") private var splitStyle = "inset"
    @AppStorage("paperFade") private var fadeEnd = 1.0
    @AppStorage("paperStrengthDark") private var strengthDark = 0.5
    @AppStorage("hairlineOpacity") private var hairline = 0.07

    var body: some View {
        ZStack(alignment: .top) {
            if split != "off" {
                splitSurface
            } else if surface == .grain || surface == .grainHairline {
                let strength = Float(strengthDark), end = Float(max(0.13, min(1, fadeEnd)))
                Rectangle()
                    .visualEffect { content, proxy in
                        content.colorEffect(ShaderLibrary.islandPaper(
                            .float2(proxy.size), .float(strength), .float(0.08), .float(end),
                            .float(128), .image(Image("CardGrain"))))
                    }
                    .clipShape(shape)
            }
            switch surface {
            case .hairline, .grainHairline:
                shape.strokeBorder(Color.white.opacity(hairline), lineWidth: 1)
            case .outline:
                shape.strokeBorder(Theme.cardOutline, lineWidth: 1)
            case .plain, .grain:
                EmptyView()
            }
        }
    }

    private var splitY: CGFloat {
        let below = contentTop + IslandGeometry.headerHeight
        switch (split, splitStyle) {
        case ("field", "inset"): return below + 74
        case ("field", _): return below + 77
        case (_, "inset"): return below + 12
        default: return below + 15
        }
    }

    private var cardPaper: some View {
        ZStack {
            Color(white: Theme.cardGrey)
            Color.black.opacity(shade)
        }
    }

    @ViewBuilder private var splitSurface: some View {
        if halves.apart {
            let seam = halves.seamRadius, corner = HalfLayout.corner
            ZStack(alignment: .top) {
                cardPaper
                    .frame(height: 80)
                    .padding(.top, halves.lowerTop - 40)
                    .opacity(Double(halves.heal * (1 - halves.list)))
                cardPaper
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: corner, bottomLeadingRadius: seam,
                                                      bottomTrailingRadius: seam, topTrailingRadius: corner,
                                                      style: .continuous))
                    .frame(height: max(0, halves.half + HalfLayout.overlap(halves.seam)))
                    .padding(.top, halves.top)
                    .opacity(Double(1 - ramp(0, 0.7, halves.list)))
                cardPaper
                    .clipShape(UnevenRoundedRectangle(topLeadingRadius: halves.lowerRadius, bottomLeadingRadius: halves.rowRadius,
                                                      bottomTrailingRadius: halves.rowRadius, topTrailingRadius: halves.lowerRadius,
                                                      style: .continuous))
                    .frame(height: max(0, halves.lowerHeight + HalfLayout.overlap(halves.rowSeam)))
                    .padding(.top, halves.lowerTop)
            }
            .padding(.horizontal, IslandGeometry.boxInset * (1 - fill))
        } else if splitStyle == "inset" {
            let inner = RoundedRectangle(cornerRadius: IslandGeometry.bottomRadius - 8, style: .continuous)
            cardPaper
                .clipShape(inner)
                .padding(.horizontal, 8 * (1 - fill))
                .padding(.bottom, 8 * (1 - fill) + halves.geometry.splitDrop * halves.split)
                .padding(.top, splitY)
        } else {
            cardPaper
                .padding(.top, splitY)
            if splitStyle == "line" {
                Rectangle()
                    .fill(Color.white.opacity(hairline))
                    .frame(height: 1)
                    .padding(.top, splitY)
            }
        }
    }
}

@Observable @MainActor
final class WindowMetrics {
    static let shared = WindowMetrics()

    var insets = EdgeInsets()
    var size: CGSize = .zero

    fileprivate func update(_ m: WindowMeasure) {
        if insets != m.insets { insets = m.insets }
        if size != m.size { size = m.size }
    }

}

private nonisolated struct WindowMeasure: Equatable, Sendable {
    var insets: EdgeInsets
    var size: CGSize
}

enum KeyWindow {
    static var metrics: (insets: EdgeInsets, size: CGSize) {
        let m = WindowMetrics.shared
        return (m.insets, m.size)
    }
}

private struct WindowMeasurer: ViewModifier {
    func body(content: Content) -> some View {
        ZStack {
            Color.clear
                .ignoresSafeArea(.keyboard)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .onGeometryChange(for: WindowMeasure.self) { proxy in
                    let i = proxy.safeAreaInsets
                    let f = proxy.frame(in: .global)
                    return WindowMeasure(insets: i, size: CGSize(width: f.maxX + i.trailing,
                                                                         height: f.maxY + i.bottom))
                } action: { WindowMetrics.shared.update($0) }
            content
        }
    }
}

extension View {
    func measuresWindow() -> some View {
        modifier(WindowMeasurer())
    }
}

struct LaunchWarmup: View {
    @State private var forming = false

    var body: some View {
        Color.clear
            .frame(width: 1, height: 1)
            .overlay(alignment: .topLeading) { if forming { FormingWarmup() } }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .task {
                try? await Task.sleep(for: .seconds(1))
                forming = true
            }
    }
}

private struct StripSwap<Sheet: View, Card: View>: View {
    let hasCard: Bool
    let held: Bool
    let onSwap: (Bool) -> Void
    @ViewBuilder let sheet: () -> Sheet
    @ViewBuilder let card: () -> Card
    @Environment(\.askDark) private var dark

    var body: some View {
        let swapped = hasCard && (dark || held)
        ZStack(alignment: .topLeading) {
            sheet().opacity(swapped ? 0 : 1)
            if swapped { card() }
        }
        .onChange(of: swapped, initial: true) { _, now in onSwap(now) }
    }
}

struct CircleKey<Glyph: View>: View {
    var inked: CGFloat = 0
    var film: CGFloat? = nil
    @ViewBuilder var glyph: () -> Glyph

    var body: some View {
        ZStack {
            Circle().fill(film.map(Theme.film) ?? Theme.control)
            if inked > 0 { Circle().fill(Color.ink).opacity(inked) }
            glyph().foregroundStyle(inked > 0.5 ? Theme.page : Color.ink)
        }
        .frame(width: Theme.headerKey, height: Theme.headerKey)
        .contentShape(Circle())
    }
}

struct PlusCloseGlyph: View {
    var morph: CGFloat
    var reduceMotion = false

    var body: some View {
        Group {
            if reduceMotion {
                ZStack {
                    PlusCrossShape(progress: 0).stroke(style: Self.stroke).opacity(1 - morph)
                    PlusCrossShape(progress: 1).stroke(style: Self.stroke).opacity(morph)
                }
            } else {
                PlusCrossShape(progress: morph).stroke(style: Self.stroke)
            }
        }
        .frame(width: Self.size, height: Self.size)
    }

    static let size: CGFloat = 20
    private static let stroke = StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round)
}

private struct IslandKey: View, Animatable {
    var progress: CGFloat
    var park: CGFloat
    let geometry: IslandGeometry
    let reduceMotion: Bool
    let close: () -> Void

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, park) }
        set { progress = newValue.first; park = newValue.second }
    }

    var body: some View {
        let p = min(1, max(0, progress))
        let cover = geometry.keyCover
        let window = min(1, max(0, (p - cover.start) / (cover.end - cover.start)))
        let morph = window * window * (3 - 2 * window)
        let frame = geometry.closeFrame
        Button(action: close) {
            CircleKey(inked: 1) { PlusCloseGlyph(morph: morph, reduceMotion: reduceMotion) }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Close")
        .position(x: frame.midX, y: frame.midY - geometry.parkTravel * park * p)
    }
}

nonisolated private struct PlusCrossShape: Shape {
    var progress: CGFloat
    static let grid: CGFloat = 24
    static let halfLine: CGFloat = 3.5 * (1 + 2.squareRoot())

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let t = progress
        let k = rect.width / Self.grid
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let angle = t * .pi / 4
        let half = Self.halfLine * k
        let dx = cos(angle) * half, dy = sin(angle) * half
        var path = Path()
        path.move(to: CGPoint(x: center.x - dx, y: center.y - dy))
        path.addLine(to: CGPoint(x: center.x + dx, y: center.y + dy))
        path.move(to: CGPoint(x: center.x + dy, y: center.y - dx))
        path.addLine(to: CGPoint(x: center.x - dy, y: center.y + dx))
        return path
    }
}
