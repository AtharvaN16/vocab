import SwiftUI

struct IslandGeometry: Equatable {
    var rest: CGRect
    var open: CGRect
    var topRadius: CGFloat
    var hasIsland: Bool
    var contentTop: CGFloat
    var restHidden = true

    static let bottomRadius: CGFloat = 32
    static let headerHeight: CGFloat = 44
    static let headerBottom: CGFloat = 8
    static let edgeInset: CGFloat = 12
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
        CGRect(x: open.maxX - Self.edgeInset - Self.headerHeight, y: open.minY + contentTop,
               width: Self.headerHeight, height: Self.headerHeight)
    }

    static var current: IslandGeometry {
        let window = KeyWindow.metrics
        return make(size: window.size, insets: window.insets)
    }
    var parkTravel: CGFloat { max(1, open.height - parkedHeight) }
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
        if insets.top >= 51 || IslandGeometry.fakeIsland {
            let rest = CGRect(x: (size.width - pill.width) / 2, y: 11, width: pill.width, height: pill.height)
            let open = CGRect(x: inset, y: inset, width: size.width - inset * 2, height: height)
            return IslandGeometry(rest: rest, open: open, topRadius: 46, hasIsland: true,
                                  contentTop: rest.maxY - open.minY + 8)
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
                              restHidden: hasNotch)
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

extension EnvironmentValues {
    @Entry var islandGeometry: IslandGeometry?
    @Entry var islandPark: CGFloat = 0
    @Entry var islandClosing = false
}

extension View {
    func islandSearch<Panel: View, Under: View>(isPresented: Binding<Bool>, parked: Binding<Bool>,
                                                closesInstantly: Bool = false,
                                                @ViewBuilder content: @escaping () -> Panel,
                                                @ViewBuilder under: @escaping (SheetPark) -> Under) -> some View {
        modifier(IslandSearchHost(isPresented: isPresented, parked: parked, panel: content,
                                  closesInstantly: closesInstantly, under: under))
    }
}

extension Animation {
    static var islandOpen: Animation { .spring(duration: 0.5, bounce: 0.18) }
    static var islandOpenFlat: Animation { .spring(duration: 0.4, bounce: 0) }
    static var islandClose: Animation { .spring(duration: 0.3, bounce: 0) }
    static var islandPark: Animation { .interpolatingSpring(duration: 0.45, bounce: 0) }
}

private struct IslandSearchHost<Panel: View, Under: View>: ViewModifier {
    @Binding var isPresented: Bool
    @Binding var parked: Bool
    let panel: () -> Panel
    let closesInstantly: Bool
    let under: (SheetPark) -> Under

    @State private var mounted = false
    @State private var progress: CGFloat = 0
    @State private var park: CGFloat = 0
    @State private var geometry: IslandGeometry?
    @State private var bottomInset: CGFloat = 0
    @State private var keyboard: CGFloat = 0
    @State private var generation = 0
    @State private var closing = false
    @State private var askMounted = false
    @AppStorage("islandSurface") private var surfaceRaw = IslandSurface.grain.rawValue
    @AppStorage("islandDim") private var dim = 0.97
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content
            .modifier(Fogged(p: PerfProbe.on("-perfNoFog") ? 0 : min(1, max(0, progress)), obscured: mounted,
                             steppedBlur: nil))
            .statusBarHidden(mounted && (geometry?.hasIsland ?? false))
            .overlay {
                Color.black
                    .opacity((scheme == .dark ? dim : 0) * Double(min(1, max(0, progress))))
                    .ignoresSafeArea()
                    .allowsHitTesting(false)
            }
            .overlay {
                if mounted, let geometry { layer(geometry) }
            }
            .onChange(of: isPresented) { _, show in show ? present() : dismiss() }
            .onChange(of: parked) { _, isParked in
                guard mounted else { return }
                if isParked { askMounted = true }
                withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .islandPark,
                              completionCriteria: .logicallyComplete) {
                    park = isParked ? 1 : 0
                } completion: {
                    if !parked { askMounted = false }
                }
            }
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
                guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                keyboard = max(0, KeyWindow.metrics.size.height - end.minY)
            }
    }

    private func layer(_ g: IslandGeometry) -> some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { isPresented = false }
                .accessibilityHidden(true)

            Theme.page
                .opacity(Double(park))
                .allowsHitTesting(false)
                .ignoresSafeArea()

            if askMounted && !PerfProbe.on("-perfNoAsk") { askLayer(g) }

            Group { if PerfProbe.on("-perfNoPanel") { Color.clear } else { panel() } }
                .environment(\.islandGeometry, g)
                .environment(\.islandPark, park)
                .environment(\.islandClosing, closing)
                .environment(\.sheetDismiss) { isPresented = false }
                .environment(\.colorScheme, .dark)
                .modifier(IslandMorph(progress: reduceMotion ? 1 : progress, park: park, geometry: g, closing: closing,
                                      surface: IslandSurface(rawValue: surfaceRaw) ?? .grainHairline))
                .opacity(reduceMotion ? Double(progress) : 1)
                .ignoresSafeArea(.keyboard)

            IslandKey(progress: progress, park: park, geometry: g, reduceMotion: reduceMotion) {
                isPresented = false
            }
            .allowsHitTesting(!parked && !closing)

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

    private func askLayer(_ g: IslandGeometry) -> some View {
        under(SheetPark(revealed: parked, pull: pull, release: release, close: { parked = false }))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.top, g.open.minY + g.parkedHeight + 12)
            .padding(.bottom, keyboard > 0 ? 0 : bottomInset)
            .modifier(ParkReveal(park: park, travel: reduceMotion ? 0 : g.parkTravel))
            .allowsHitTesting(parked)
            .accessibilityHidden(!parked)
    }

    private var parkTravel: CGFloat { geometry?.parkTravel ?? 1 }

    private func pull(_ dy: CGFloat) {
        var tx = Transaction()
        tx.disablesAnimations = true
        withTransaction(tx) {
            park = dy >= 0 ? max(0, 1 - dy / parkTravel) : 1 + rubberBand(-dy) / parkTravel
        }
    }

    private func release(_ dy: CGFloat, _ vy: CGFloat) {
        if vy > 700 || (dy > 110 && vy > -300) {
            parked = false
        } else {
            withAnimation(.islandPark) { park = 1 }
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
            if !reopening { progress = 0 }
            park = parked ? 1 : 0
            askMounted = parked
            closing = false
            mounted = true
        }
        let open: Animation = geometry?.hasIsland == true ? .islandOpen : .islandOpenFlat
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : open) { progress = 1 }
    }

    private func dismiss() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
        generation += 1
        let run = generation
        if closesInstantly {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                progress = 0
                park = 0
                mounted = false
                askMounted = false
            }
            return
        }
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

private struct IslandMorph: ViewModifier, Animatable {
    var progress: CGFloat
    var park: CGFloat
    let geometry: IslandGeometry
    let closing: Bool
    let surface: IslandSurface

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(progress, park) }
        set { progress = newValue.first; park = newValue.second }
    }

    func body(content: Content) -> some View {
        let g = geometry, p = progress
        let w = g.width(at: p)
        let h = g.height(at: p)
        let midX = lerp(g.rest.midX, g.open.midX, p)
        let top = lerp(g.rest.minY, g.open.minY, p) - g.parkTravel * park * p
        let topRadius = min(lerp(g.restRadius, g.topRadius, p), h / 2)
        let bottomRadius = min(lerp(g.restRadius, IslandGeometry.bottomRadius, p), h / 2)
        let shape = UnevenRoundedRectangle(topLeadingRadius: topRadius, bottomLeadingRadius: bottomRadius,
                                           bottomTrailingRadius: bottomRadius, topTrailingRadius: topRadius,
                                           style: .continuous)
        let reveal = g.reveal(at: p)
        ZStack(alignment: .top) {
            shape.fill(.black)
            ZStack(alignment: .top) {
                IslandFinish(surface: surface, shape: g.openShape, contentTop: g.contentTop)
                    .allowsHitTesting(false)
                content
            }
                .frame(width: g.open.width, height: g.open.height, alignment: .top)
                .opacity(reveal)
                .blur(radius: (1 - reveal) * 6)
                .scaleEffect(g.contentScale(at: p), anchor: .top)
                .frame(width: w, height: h, alignment: .top)
                .allowsHitTesting(reveal > 0.5)
        }
        .frame(width: w, height: h)
        .clipShape(shape)
        .contentShape(shape)
        .background {
            shape.fill(.black)
                .shadow(color: .black.opacity(0.18 * min(1, max(0, p))), radius: 24, y: 8)
        }
        .compositingGroup()
        .opacity(Double(exitOpacity(g, p)))
        .position(x: midX, y: top + h / 2)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

    private func exitOpacity(_ g: IslandGeometry, _ p: CGFloat) -> CGFloat {
        if g.hasIsland { return 1 }
        if g.restHidden { return closing ? min(1, max(0, (p - 0.275) / 0.4)) : 1 }
        return min(1, max(0, closing ? (p - 0.25) / 0.35 : p / 0.25))
    }
}

private struct IslandFinish: View {
    let surface: IslandSurface
    let shape: UnevenRoundedRectangle
    let contentTop: CGFloat
    @AppStorage("paperSplit") private var split = "tabs"
    @AppStorage("paperSplitStyle") private var splitStyle = "inset"
    @AppStorage("paperFade") private var fadeEnd = 1.0
    @AppStorage("paperStrength") private var strength = 0.35
    @AppStorage("paperStrengthDark") private var strengthDark = 0.5
    @Environment(\.colorScheme) private var scheme
    @AppStorage("hairlineOpacity") private var hairline = 0.07

    var body: some View {
        ZStack(alignment: .top) {
            if split != "off" {
                splitSurface
            } else if surface == .grain || surface == .grainHairline {
                let strength = Float(scheme == .dark ? strengthDark : strength), end = Float(max(0.13, min(1, fadeEnd)))
                Rectangle()
                    .visualEffect { content, proxy in
                        content.colorEffect(ShaderLibrary.islandPaper(
                            .float2(proxy.size), .float(strength), .float(0.08), .float(end),
                            .float(128), .image(Image("CardGrain"))))
                    }
                    .environment(\.colorScheme, .dark)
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
        Color(white: Theme.cardDark)
    }

    @ViewBuilder private var splitSurface: some View {
        if splitStyle == "inset" {
            cardPaper
                .clipShape(RoundedRectangle(cornerRadius: IslandGeometry.bottomRadius - 8, style: .continuous))
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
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

enum KeyWindow {
    static var metrics: (insets: EdgeInsets, size: CGSize) {
        let windows = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows)
        guard let w = windows.first(where: \.isKeyWindow) ?? windows.first else { return (EdgeInsets(), .zero) }
        let i = w.safeAreaInsets
        return (EdgeInsets(top: i.top, leading: i.left, bottom: i.bottom, trailing: i.right), w.bounds.size)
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

private struct ParkReveal: ViewModifier, Animatable {
    var park: CGFloat
    let travel: CGFloat

    var animatableData: CGFloat {
        get { park }
        set { park = newValue }
    }

    func body(content: Content) -> some View {
        content
            .offset(y: (1 - park) * travel)
            .opacity(Double(min(1, max(0, (park - 0.1) / 0.6))))
    }
}

struct CircleKey<Glyph: View>: View {
    var dark: CGFloat = 0
    @ViewBuilder var glyph: () -> Glyph

    var body: some View {
        ZStack {
            Circle().fill(Theme.control)
            Circle().fill(Theme.control).environment(\.colorScheme, .dark).opacity(dark)
            glyph().foregroundStyle(Color.ink)
            glyph().foregroundStyle(Color.ink).environment(\.colorScheme, .dark).opacity(dark)
        }
        .frame(width: IslandGeometry.headerHeight, height: IslandGeometry.headerHeight)
        .contentShape(Circle())
    }
}

struct SearchCloseGlyph: View {
    var morph: CGFloat
    var reduceMotion = false

    var body: some View {
        Group {
            if reduceMotion {
                ZStack {
                    LensCrossShape(progress: 0).stroke(style: Self.stroke).opacity(1 - morph)
                    LensCrossShape(progress: 1).stroke(style: Self.stroke).opacity(morph)
                }
            } else {
                LensCrossShape(progress: morph).stroke(style: Self.stroke)
            }
        }
        .frame(width: Self.size, height: Self.size)
    }

    static let size: CGFloat = 18
    private static let stroke = StrokeStyle(lineWidth: 2.3, lineCap: .round, lineJoin: .round)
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
            CircleKey(dark: morph) { SearchCloseGlyph(morph: morph, reduceMotion: reduceMotion) }
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Close")
        .position(x: frame.midX, y: frame.midY - geometry.parkTravel * park * p)
    }
}

nonisolated private struct LensCrossShape: Shape {
    var progress: CGFloat
    static let grid: CGFloat = 24

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    private static let center = CGPoint(x: 10, y: 10)
    private static let radius: CGFloat = 6.2

    func path(in rect: CGRect) -> Path {
        let t = progress
        let k = rect.width / Self.grid
        func mix(_ a: CGPoint, _ b: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + (a.x + (b.x - a.x) * t) * k, y: rect.minY + (a.y + (b.y - a.y) * t) * k)
        }
        func on(_ a: CGPoint, _ b: CGPoint, _ f: CGFloat) -> CGPoint {
            CGPoint(x: a.x + (b.x - a.x) * f, y: a.y + (b.y - a.y) * f)
        }
        let c = Self.center, r = Self.radius
        let handle = 0.5523 * r
        func point(_ degrees: CGFloat) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
        }
        func tangent(_ degrees: CGFloat) -> CGPoint {
            let a = degrees * .pi / 180
            return CGPoint(x: -sin(a) * handle, y: cos(a) * handle)
        }

        let up = CGPoint(x: 19, y: 5), mid = CGPoint(x: 12, y: 12), down = CGPoint(x: 5, y: 19)
        let anchors: [(CGFloat, CGPoint)] = [(-45, up), (45, mid), (135, down), (225, mid)]
        var path = Path()
        path.move(to: mix(point(-45), up))
        for i in 0..<4 {
            let (a0, l0) = anchors[i]
            let (a1, l1) = anchors[(i + 1) % 4]
            let p0 = point(a0), p1 = point(a1 == -45 ? 315 : a1)
            let t0 = tangent(a0), t1 = tangent(a1)
            let c1 = CGPoint(x: p0.x + t0.x, y: p0.y + t0.y)
            let c2 = CGPoint(x: p1.x - t1.x, y: p1.y - t1.y)
            path.addCurve(to: mix(p1, l1), control1: mix(c1, on(l0, l1, 1.0 / 3)),
                          control2: mix(c2, on(l0, l1, 2.0 / 3)))
        }

        let edge = point(45)
        let tip = CGPoint(x: 19.5, y: 19.5)
        path.move(to: mix(edge, CGPoint(x: 5, y: 5)))
        path.addLine(to: mix(tip, CGPoint(x: 19, y: 19)))
        return path
    }
}
