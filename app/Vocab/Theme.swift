import SwiftUI
import AVFoundation

enum Theme {
    nonisolated private static let pageLight: CGFloat = 0.965, pageDark: CGFloat = 0.0
    nonisolated static let cardLight: CGFloat = 0.894, cardDark: CGFloat = 0.11
    static let page = dynamic(light: pageLight, dark: pageDark)
    static let card = dynamic(light: cardLight, dark: cardDark)
    static let control = dynamic(light: 0.835, dark: 0.16)
    static let outline = dynamic(light: 0.76, dark: 0.16)
    static let quietControl = dynamic(light: 0.874, dark: 0.13)
    static let sheet = dynamic(light: 1.0, dark: 0.11)
    static let row = dynamic(light: 0.933, dark: 0.16)
    static let highlight = dynamic(light: 0.796, dark: 0.21)
    static let editCard = dynamic(light: 0.941, dark: 0.165)
    static let cardControl = dynamic(light: 0.835, dark: 0.22)
    static let cardOutline = dynamic(light: 0.76, dark: 0.251)
    static let islandInk = dynamic(light: 0.9, dark: 0.9)
    static let islandShimmer = dynamic(light: 0.54, dark: 0.54)
    static let islandShimmerPeak = dynamic(light: 0.94, dark: 0.94)

    nonisolated static func solidTint(_ tint: UIColor, opacity: CGFloat, darkOpacity: CGFloat? = nil) -> Color {
        Color(uiColor: UIColor { traits in
            let dark = traits.userInterfaceStyle == .dark
            let opacity = dark ? (darkOpacity ?? opacity) : opacity
            let base = dark ? pageDark : pageLight
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            tint.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            func over(_ c: CGFloat) -> CGFloat { base + (c - base) * opacity * a }
            return UIColor(red: over(r), green: over(g), blue: over(b), alpha: 1)
        })
    }

    static let deleteFill = solidTint(.systemRed, opacity: 0.34, darkOpacity: 0.27)
    static let deleteInk = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.482, blue: 0.447, alpha: 1)
            : UIColor(red: 0.769, green: 0.157, blue: 0.122, alpha: 1)
    })

    nonisolated private static func dynamic(light: CGFloat, dark: CGFloat) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(white: dark, alpha: 1) : UIColor(white: light, alpha: 1) })
    }

    static let wordFont = Font.system(size: 44, weight: .bold)
    static let cardWordSize: CGFloat = 44
    static let wordTracking: CGFloat = -0.6
    static let cardWordMinScale: CGFloat = 32.0 / 44.0
    static let cardDefinitionSize: CGFloat = 30
    static let definitionTracking: CGFloat = -0.3
    static let cardDefinitionMinScale: CGFloat = 22.0 / 30.0
    static let detailWordSize: CGFloat = 40
    static let detailWordFont = Font.system(size: detailWordSize, weight: .bold)
    static let detailLabelFont = Font.system(size: 26, weight: .semibold)
    static let detailDefinitionFont = Font.system(size: 22, weight: .medium)
    static let labelFont = Font.system(size: 13, weight: .medium)
    static let pillFont = Font.system(size: 18, weight: .semibold)

    static let cardShape = RoundedRectangle(cornerRadius: 28, style: .continuous)
    static let actionShape = Capsule()
    static let cardActionShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

    fileprivate static func ink(light: CGFloat, dark: CGFloat) -> Color { dynamic(light: light, dark: dark) }
}

struct CardSurface: View {
    var body: some View {
        Image("CardGrain")
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }
}

extension ShapeStyle where Self == Color {
    static var ink: Color { Theme.ink(light: 0.07, dark: 0.96) }
    static var ink2: Color { Theme.ink(light: 0.20, dark: 0.80) }
    static var ink3: Color { Theme.ink(light: 0.35, dark: 0.60) }
    static var ink4: Color { Theme.ink(light: 0.50, dark: 0.42) }
    static var ink5: Color { Theme.ink(light: 0.68, dark: 0.26) }
    static var inkAction: Color { Theme.ink(light: 0.275, dark: 0.70) }
}

enum Appearance: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum Accent: String, CaseIterable, Identifiable {
    case ink, graphite, grey, ultramarine, forest, plum, teal, saffron, orange, chartreuse
    var id: String { rawValue }

    var title: String {
        switch self {
        case .ink: "Ink"
        case .graphite: "Graphite"
        case .grey: "Grey"
        case .ultramarine: "Ultramarine"
        case .forest: "Forest"
        case .plum: "Plum"
        case .teal: "Teal"
        case .saffron: "Saffron"
        case .orange: "Orange"
        case .chartreuse: "Chartreuse"
        }
    }

    private var tones: (UInt32, UInt32) {
        switch self {
        case .ink: (0x121212, 0xF5F5F5)
        case .graphite: (0x3A3A3C, 0xB8B8BE)
        case .grey: (0xE6E6E6, 0x292929)
        case .ultramarine: (0x2B44D6, 0x6C82F2)
        case .forest: (0x1E6B47, 0x5DBB8A)
        case .plum: (0x5E2B96, 0xA47BDE)
        case .teal: (0x0B6E73, 0x39B0B2)
        case .saffron: (0xC98A12, 0xD9A42E)
        case .orange: (0xC44C23, 0xE66D37)
        case .chartreuse: (0x9EBC2D, 0xD4F55A)
        }
    }

    private var glyphs: (UInt32, UInt32) {
        switch self {
        case .ink, .graphite: (0xFFFFFF, 0x000000)
        case .grey: (0x121212, 0xF5F5F5)
        case .ultramarine, .forest, .plum, .teal, .orange: (0xFFFFFF, 0x121212)
        case .saffron, .chartreuse: (0x121212, 0x121212)
        }
    }

    var fill: Color { dynamicHex(tones) }
    var glyph: Color { dynamicHex(glyphs) }

    var gradient: LinearGradient {
        let (light, dark) = tones
        let start = (blend(light, 0xF4E9D4, 0.8), blend(dark, 0xF4E9D4, 0.8))
        return LinearGradient(colors: [dynamicHex(start), dynamicHex(start), fill],
                              startPoint: .leading, endPoint: .trailing)
    }

    var motifGradient: LinearGradient {
        let deep: UInt32 = self == .grey ? 0x8A8A8A : tones.0
        let tint = blend(deep, 0xFFFFFF, 0.82)
        let top = (tint, blend(tint, 0xFFFFFF, 0.15)), bottom = (deep, blend(deep, 0xFFFFFF, 0.25))
        return LinearGradient(colors: [dynamicHex(top), dynamicHex(bottom)], startPoint: .top, endPoint: .bottom)
    }
}

nonisolated private func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ s: UInt32) -> Double { Double(v >> s & 0xFF) }
    func mix(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) << s }
    return mix(16) | mix(8) | mix(0)
}

nonisolated private func dynamicHex(_ pair: (UInt32, UInt32)) -> Color {
    let (light, dark) = pair
    return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}

nonisolated private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

enum CollectionColor: String, CaseIterable, Identifiable {
    case peach, butter, lime, mint, aqua, sky, periwinkle, lavender
    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    private var tones: (UInt32, UInt32) {
        switch self {
        case .peach: (0xFF7A33, 0xFF8A4A)
        case .butter: (0xFFBB00, 0xFFC61A)
        case .lime: (0x7FCC00, 0x93DB1A)
        case .mint: (0x00C27A, 0x1FD18E)
        case .aqua: (0x00B8C2, 0x1AC8D1)
        case .sky: (0x1F8FFF, 0x3DA0FF)
        case .periwinkle: (0x5B6BFF, 0x7381FF)
        case .lavender: (0x9F55F2, 0xB06FF5)
        }
    }

    var fill: Color { dynamicHex(tones) }
}

struct CollectionMark: View {
    let color: CollectionColor
    var size: CGFloat = 24

    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let dark = scheme == .dark, base = color.fill
        let light = base.mix(with: .white, by: dark ? 0.66 : 0.35)
        let middle = dark ? base.mix(with: .white, by: 0.12) : base
        let deep = base.mix(with: dark ? .white : .black, by: dark ? 0.1 : 0.22)
        let pale = light.mix(with: .white, by: dark ? 0.4 : 0.45)
        func sweep(_ from: Color, _ to: Color) -> LinearGradient {
            LinearGradient(colors: [from, to], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return ZStack {
            Facet(corner: 0).fill(sweep(pale, light))
            Facet(corner: 1).fill(sweep(light, middle))
            Facet(corner: 2).fill(sweep(light, deep))
            Facet(corner: 3).fill(sweep(light, middle))
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    nonisolated private struct Facet: Shape {
        let corner: Int
        func path(in rect: CGRect) -> Path {
            let c = CGPoint(x: 24, y: 24)
            let tips = [CGPoint(x: 10, y: 24), CGPoint(x: 24, y: 4), CGPoint(x: 38, y: 24), CGPoint(x: 24, y: 44)]
            var p = Path()
            p.move(to: c)
            p.addLine(to: tips[corner])
            p.addLine(to: tips[(corner + 1) % 4])
            p.closeSubpath()
            return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
                .scaledBy(x: rect.width / 48, y: rect.height / 48))
        }
    }
}

@MainActor final class SpeakerDelegate: NSObject, AVSpeechSynthesizerDelegate {
    var onStart: (() -> Void)?
    var onFinish: (() -> Void)?
    var current: AVSpeechUtterance?

    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didStart u: AVSpeechUtterance) {
        deliver(ObjectIdentifier(u), finished: false)
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) {
        deliver(ObjectIdentifier(u), finished: true)
    }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) {
        deliver(ObjectIdentifier(u), finished: true)
    }

    private nonisolated func deliver(_ id: ObjectIdentifier, finished: Bool) {
        if Thread.isMainThread {
            MainActor.assumeIsolated { fire(id, finished: finished) }
        } else {
            Task { @MainActor in self.fire(id, finished: finished) }
        }
    }

    private func fire(_ id: ObjectIdentifier, finished: Bool) {
        guard let current, ObjectIdentifier(current) == id else { return }
        if finished {
            self.current = nil
            onFinish?()
        } else {
            onStart?()
        }
    }
}

enum Speaker {
    static let synth = AVSpeechSynthesizer()
    private static let delegate: SpeakerDelegate = {
        let d = SpeakerDelegate()
        synth.delegate = d
        return d
    }()

    private static func voice(for accent: SpeechAccent) -> AVSpeechSynthesisVoice? {
        let better = AVSpeechSynthesisVoice.speechVoices()
            .filter {
                $0.language == accent.language && !$0.voiceTraits.contains(.isNoveltyVoice)
                    && $0.quality.rawValue > AVSpeechSynthesisVoiceQuality.default.rawValue
            }
            .max { $0.quality.rawValue < $1.quality.rawValue }
        return better ?? AVSpeechSynthesisVoice(language: accent.language)
    }

    static func say(_ text: String, onStart: (() -> Void)? = nil, onFinish: (() -> Void)? = nil) {
        let u = AVSpeechUtterance(string: text)
        u.voice = voice(for: SpeechAccent.current)
        synth.stopSpeaking(at: .immediate)
        if delegate.current != nil {
            delegate.current = nil
            delegate.onFinish?()
        }
        delegate.onStart = onStart
        delegate.onFinish = onFinish
        delegate.current = u
        synth.speak(u)
    }
}

private struct InkOnDark: ViewModifier {
    let on: Bool
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.environment(\.colorScheme, on ? .dark : scheme)
    }
}

extension EnvironmentValues {
    @Entry var cardShade = 0.0
    @Entry var cardInkLight = false
}

struct CardFace: View {
    private let word: Word?
    private let title: String
    private let definition: String?
    private let definitionIn: Double
    private let heartHeld: Bool
    private let heartArriving: Bool
    private let light: CardLight
    enum CardLight { case live, resting, none }
    private let surface: Bool
    private let loading: Double
    private let alsoMeans: [String]
    private let moreCount: Int
    private let searched: String?
    @State private var titleWidth: CGFloat = 0
    @State private var heartTop: CGFloat = .infinity
    @State private var letteredFit: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cardShade) private var shade
    @Environment(\.cardInkLight) private var inkLight

    private static let space = "cardFace"
    private static let heartSize: CGFloat = 44
    private static let heartInset: CGFloat = 28
    private static var heartFromFoot: CGFloat { heartInset + heartSize }

    init(word: Word, heartHeld: Bool = false, heartArriving: Bool = false, lit: Bool = true, surface: Bool = true) {
        self.word = word
        self.surface = surface
        title = ""
        definition = nil
        definitionIn = 1
        self.heartHeld = heartHeld
        self.heartArriving = heartArriving
        light = lit ? .live : .none
        loading = 0
        alsoMeans = []
        moreCount = 0
        searched = nil
    }

    init(title: String, definition: String?, definitionIn: Double = 1,
         loading: Double = 0, alsoMeans: [String] = [], moreCount: Int = 0, searched: String? = nil,
         restingLight: Bool = false) {
        word = nil
        surface = true
        self.title = title
        self.definition = definition
        self.definitionIn = definitionIn
        heartHeld = false
        heartArriving = false
        light = restingLight ? .resting : .none
        self.loading = loading
        self.alsoMeans = alsoMeans
        self.moreCount = moreCount
        self.searched = searched
    }

    var body: some View {
        let text = word?.text ?? title
        let meaning = word.map { $0.primaryDefinition } ?? definition
        let favorite = word?.collections.contains { $0.isFavorites } ?? false
        let wordScale = CardTitle.scale(for: text, width: titleWidth)
        let definitionSize = max(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale, Theme.cardDefinitionSize * wordScale)
        let letteredMode = meaning != nil && !alsoMeans.isEmpty
        let fit = letteredMode ? letteredFit : nil
        let fitScale = fit.map { $0 > 0 ? min(wordScale, $0 / Theme.cardDefinitionSize) : wordScale } ?? wordScale
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                wordTitle(text, scale: wordScale, factor: fitScale / wordScale)
                if let meaning, letteredMode {
                    Group {
                        if let fit, fit > 0 {
                            lettered([meaning] + alsoMeans, size: fit)
                        } else {
                            single(meaning, size: definitionSize)
                        }
                    }
                    .opacity(fit == nil ? 0 : 1)
                    .modifier(Arriving(on: definitionIn))
                    .transition(.opacity)
                } else if meaning != nil || loading > 0 {
                    ZStack(alignment: .topLeading) {
                        if loading > 0 {
                            DefinitionSkeleton()
                                .opacity(loading)
                                .transition(.opacity)
                        }
                        if let meaning {
                            single(meaning, size: definitionSize)
                                .modifier(Arriving(on: definitionIn))
                                .transition(.opacity)
                        }
                    }
                    .modifier(HeartRoom(heartTop: favorite ? heartTop : nil))
                    .onGeometryChange(for: CGFloat.self) { g in
                        (g.bounds(of: .named(Self.space))?.maxY ?? 0) - Self.heartFromFoot
                    } action: { y in
                        if abs(y - heartTop) > 0.5 { heartTop = y }
                    }
                } else if word != nil {
                    Text("No definition yet")
                        .font(.system(size: definitionSize, weight: .semibold))
                        .tracking(Theme.definitionTracking)
                        .foregroundStyle(.ink4)
                }
            }
            .frame(maxHeight: letteredMode ? .infinity : nil, alignment: .topLeading)
            .background(alignment: .topLeading) {
                if let meaning, letteredMode {
                    fitter(text, definitions: [meaning] + alsoMeans, wordScale: wordScale,
                           single: definitionSize)
                }
            }
            .layoutPriority(letteredMode ? 1 : 0)
            Spacer(minLength: 0)
            let foot = [searched.map { "from \($0)" }, moreCount > 0 ? "+\(moreCount) more" : nil]
                .compactMap { $0 }.joined(separator: " · ")
            if !foot.isEmpty, meaning != nil {
                Text(foot)
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(.ink4)
                    .frame(maxWidth: .infinity)
                    .opacity(definitionIn)
                    .padding(.bottom, -4)
                    .accessibilityHidden(true)
            }
        }
        .animation(shade > 0 || inkLight ? .easeInOut(duration: 0.3) : .strongEaseOut(0.2)) {
            $0.opacity(shade > 0 || inkLight ? 0 : 1)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(.named(Self.space))
        .modifier(InkOnDark(on: inkLight))
        .background {
            if surface {
                ZStack(alignment: .bottomTrailing) {
                    CardSurface()
                    switch light {
                    case .live: CardLightPool()
                    case .resting: CardLightPool(live: false)
                    case .none: EmptyView()
                    }
                    Color.black.opacity(shade)
                }
                .clipShape(Theme.cardShape)
                .overlay { Theme.cardShape.strokeBorder(.white.opacity(0.07 * shade), lineWidth: 1) }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if favorite && !heartHeld {
                CardHeart(size: Self.heartSize, arriving: heartArriving)
                    .padding(Self.heartInset)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    .accessibilityLabel("Favorited")
            }
        }
    }

    private func wordTitle(_ text: String, scale: CGFloat, factor: CGFloat) -> some View {
        EasedCardTitle(text: text, scale: scale, factor: factor)
            .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0), value: factor)
            .contentTransition(.identity)
            .id(text)
            .transition(.opacity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                if abs(w - titleWidth) > 0.5 { titleWidth = w }
            }
            .padding(.bottom, 6)
    }

    private func fitter(_ text: String, definitions: [String], wordScale: CGFloat, single size: CGFloat) -> some View {
        ViewThatFits(in: .vertical) {
            ForEach(Self.listSizes(wordScale: wordScale), id: \.self) { d in
                VStack(alignment: .leading, spacing: 14) {
                    CardTitle(text: text, scale: min(wordScale, d / Theme.cardDefinitionSize)).padding(.bottom, 6)
                    lettered(definitions, size: d)
                }
                .onAppear { letteredFit = d }
            }
            VStack(alignment: .leading, spacing: 14) {
                CardTitle(text: text, scale: wordScale).padding(.bottom, 6)
                single(definitions[0], size: size)
            }
            .onAppear { letteredFit = 0 }
        }
        .hidden()
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private func single(_ meaning: String, size: CGFloat) -> some View {
        Text(meaning.capitalizedFirst)
            .font(.system(size: size, weight: .semibold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink3)
            .minimumScaleFactor(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale / size)
    }

    private static func listSizes(wordScale: CGFloat) -> [CGFloat] {
        let floor = Theme.cardDefinitionSize * Theme.cardDefinitionMinScale
        let top = max(floor, (28 * wordScale).rounded(.down))
        return Array(stride(from: top, through: floor, by: -1))
    }

    private func lettered(_ defs: [String], size: CGFloat) -> some View {
        let mark = Font.system(size: (size * 17 / 28).rounded(), weight: .regular)
        return VStack(alignment: .leading, spacing: (size * 24 / 28).rounded()) {
            ForEach(Array(defs.enumerated()), id: \.offset) { i, d in
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("(m)").font(mark).hidden()
                        .overlay(alignment: .leading) {
                            Text("(\(String(Array("abcdefghijklmnopqrstuvwxyz")[i % 26])))")
                                .font(mark).foregroundStyle(.ink4).fixedSize()
                        }
                    Text(d.capitalizedFirst)
                        .font(.system(size: size, weight: .semibold))
                        .tracking(Theme.definitionTracking)
                        .foregroundStyle(.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct HeartRoom: ViewModifier {
    let heartTop: CGFloat?

    func body(content: Content) -> some View {
        Fit(heartTop: heartTop) { content }
    }

    private struct Fit: Layout {
        let heartTop: CGFloat?
        private static let gap: CGFloat = 10

        private func offer(_ proposal: ProposedViewSize, to view: LayoutSubview) -> ProposedViewSize {
            guard let top = heartTop, top.isFinite, top > Self.gap else { return proposal }
            guard view.sizeThatFits(proposal).height > top else { return proposal }
            return ProposedViewSize(width: proposal.width, height: top - Self.gap)
        }

        func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
            guard let view = subviews.first else { return .zero }
            return view.sizeThatFits(offer(proposal, to: view))
        }

        func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
            guard let view = subviews.first else { return }
            view.place(at: bounds.origin, anchor: .topLeading, proposal: offer(proposal, to: view))
        }
    }
}

private struct DefinitionSkeleton: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    private let widths: [CGFloat] = [1, 0.86, 0.58]

    private let barHeight: CGFloat = 24
    private let gap: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let bars = ZStack(alignment: .topLeading) {
                ForEach(widths.indices, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .frame(width: w * widths[i], height: barHeight)
                        .offset(y: CGFloat(i) * (barHeight + gap))
                }
            }
            .frame(width: w, height: geo.size.height, alignment: .topLeading)

            bars.foregroundStyle(Color.ink.opacity(0.08))
                .overlay {
                    if !reduceMotion {
                        let band = w * 0.5
                        TimelineView(.animation) { ctx in
                            let shimmer = ctx.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 1.4) / 1.4
                            LinearGradient(colors: [.clear, Color.ink.opacity(0.07), .clear],
                                           startPoint: .leading, endPoint: .trailing)
                                .frame(width: band, height: geo.size.height)
                                .offset(x: -band + (w + band) * shimmer)
                                .frame(width: w, height: geo.size.height, alignment: .leading)
                        }
                        .mask(bars)
                    }
                }
        }
        .frame(height: CGFloat(widths.count) * barHeight + CGFloat(widths.count - 1) * gap)
        .padding(.top, 7)
        .accessibilityHidden(true)
    }
}

private struct Arriving: ViewModifier {
    let on: Double
    func body(content: Content) -> some View {
        content
            .opacity(on)
            .blur(radius: 6 * (1 - on))
            .offset(y: 8 * (1 - on))
    }
}

private struct EasedCardTitle: View, Animatable {
    let text: String
    let scale: CGFloat
    var factor: CGFloat
    var animatableData: CGFloat {
        get { factor }
        set { factor = newValue }
    }
    var body: some View { CardTitle(text: text, scale: scale * factor) }
}

struct CardTitle: View {
    let text: String
    var scale: CGFloat? = nil
    @State private var width: CGFloat = 0
    @Environment(\.multilineTextAlignment) private var alignment

    var body: some View {
        let s = scale ?? Self.scale(for: text, width: width)
        let oneLine = !text.contains(" ") && s > Theme.cardWordMinScale + 0.001
        Text(oneLine || text.contains(" ") ? text.capitalizedFirst : text.capitalizedFirst.softHyphenated)
            .font(.system(size: Theme.cardWordSize * s, weight: .bold))
            .tracking(Theme.wordTracking * s)
            .lineLimit(oneLine ? 1 : nil)
            .minimumScaleFactor(oneLine ? 0.94 : 1)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                if scale == nil, abs(w - width) > 0.5 { width = w }
            }
    }

    static func scale(for text: String, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 1 }
        let font = UIFont.systemFont(ofSize: Theme.cardWordSize, weight: .bold)
        func measure(_ s: String) -> CGFloat {
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .kern: Theme.wordTracking]
            return ceil((s as NSString).size(withAttributes: attrs).width)
        }
        let words = text.capitalizedFirst.split(separator: " ").map(String.init)
        let space = measure(" ")
        let widths = words.map(measure)
        func fits(_ s: CGFloat) -> Bool {
            let limit = max(0, width - 4) / s
            var lines = 1, line: CGFloat = 0
            for w in widths {
                if w > limit { return false }
                if line == 0 { line = w } else if line + space + w <= limit { line += space + w } else {
                    lines += 1; line = w
                }
            }
            return lines <= (words.count > 1 ? 2 : 1)
        }
        if fits(1) { return 1 }
        var lo = Theme.cardWordMinScale, hi: CGFloat = 1
        for _ in 0..<12 {
            let mid = (lo + hi) / 2
            if fits(mid) { lo = mid } else { hi = mid }
        }
        let stepped = (lo * 100).rounded(.down) / 100
        return stepped > Theme.cardWordMinScale + 0.001 ? stepped : lo
    }
}

struct SenseView: View {
    let sense: Sense
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(sense.partOfSpeech.lowercased())
                .font(.subheadline.weight(.medium)).foregroundStyle(.ink3)
            Text(sense.definition.capitalizedFirst)
                .font(.title3)
                .lineLimit(4)
            if let ex = sense.examples.first {
                Text("“\(ex)”")
                    .font(.callout).italic()
                    .foregroundStyle(.ink3)
                    .lineLimit(3)
            }
        }
    }
}

struct CircleButton: View {
    let systemImage: String
    let label: String
    var accent: Accent? = nil
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(accent?.glyph ?? Color.ink)
                .frame(width: 64, height: 64)
                .background(accent?.fill ?? Theme.control, in: Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel(label)
    }
}

struct PressStyle: ButtonStyle {
    var held = false
    var pressedScale: CGFloat = 0.94
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.ink)
            .scaleEffect(configuration.isPressed || held ? pressedScale : 1)
            .animation(configuration.isPressed ? .spring(duration: 0.12, bounce: 0)
                                               : .spring(duration: 0.2, bounce: 0),
                       value: configuration.isPressed)
    }
}


enum TextLimit {
    static let collectionName = 60
    static let relatedWord = 40
    static let entry = 500
}

extension View {
    func capped(_ text: Binding<String>, at limit: Int) -> some View {
        onChange(of: text.wrappedValue) { _, t in
            if t.count > limit { text.wrappedValue = String(t.prefix(limit)) }
        }
    }
}

extension String {
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }

    var softHyphenated: String {
        let cf = self as CFString
        let length = CFStringGetLength(cf)
        let locale = Locale(identifier: "en_US") as CFLocale
        guard length > 6, CFStringIsHyphenationAvailableForLocale(locale) else { return self }
        var points: [Int] = []
        var index = length
        while index > 0 {
            let p = CFStringGetHyphenationLocationBeforeIndex(cf, index, CFRange(location: 0, length: length), 0, locale, nil)
            guard p != kCFNotFound, p > 1, p < index else { break }
            if p < length - 1 { points.append(p) }
            index = p
        }
        let out = NSMutableString(string: self)
        for p in points { out.insert("\u{00AD}", at: p) }
        return out as String
    }
}
