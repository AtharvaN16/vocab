import SwiftUI
import AVFoundation

enum Theme {
    nonisolated static let pageGrey: CGFloat = 0.06
    nonisolated static let cardGrey: CGFloat = 0.13
    nonisolated static let controlGrey: CGFloat = 0.18
    nonisolated static let inkGrey: CGFloat = 0.88
    nonisolated static let ink3Grey: CGFloat = 0.56
    nonisolated static let sheetCardGrey: CGFloat = 0.22
    static let page = grey(pageGrey)
    nonisolated static let wordPageGrey: CGFloat = 0.08
    nonisolated static let tabPageGrey: CGFloat = 0.098
    nonisolated static let tabCardGrey: CGFloat = 0.149
    nonisolated static let tileGrey: CGFloat = 0.20
    nonisolated static let tileLiftedGrey: CGFloat = 0.267
    static let tabCard = grey(tabCardGrey)
    nonisolated static let tile = grey(tileGrey)
    static let card = grey(cardGrey)
    static let control = grey(controlGrey)
    static let keyWell = grey(0.80)
    static let keyInk2 = grey(0.305)
    static let toastInk2 = grey(0.36)
    static let outline = grey(0.18)
    static let quietControl = grey(0.15)
    static let sheet = grey(0.13)
    static let row = grey(0.18)
    static let highlight = grey(0.23)
    static let stackNear = grey(0.13)
    static let stackFar = grey(0.11)
    nonisolated static let stackTrayGrey: CGFloat = 0.105
    static let stackTray = grey(stackTrayGrey)
    static let cardControl = grey(0.24)
    static let cardOutline = grey(0.271)
    static let smallMeaning = grey(0.60)
    static let islandInk = grey(0.9)
    static let islandShimmer = grey(0.54)
    static let islandShimmerPeak = grey(0.94)
    static let aiShimmer = grey(0.54)
    static let aiShimmerPeak = grey(0.94)

    nonisolated static func solidTint(_ tint: UIColor, opacity: CGFloat) -> Color {
        Color(uiColor: UIColor { traits in
            let base = pageGrey
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            tint.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            func over(_ c: CGFloat) -> CGFloat { base + (c - base) * opacity * a }
            return UIColor(red: over(r), green: over(g), blue: over(b), alpha: 1)
        })
    }

    static let deleteFill = solidTint(.systemRed, opacity: 0.27)
    static let deleteSolid = Color(uiColor: .systemRed)
    static let deleteInk = Color(uiColor: UIColor(red: 1, green: 0.482, blue: 0.447, alpha: 1))
    static let raisedTop = grey(0.25)
    static let raisedBottom = grey(0.19)
    static let deleteRaisedTop = Color(uiColor: UIColor(red: 1, green: 0.34, blue: 0.3, alpha: 1))
    static let deleteRaisedBottom = Color(uiColor: UIColor(red: 0.86, green: 0.21, blue: 0.18, alpha: 1))
    static let holdRing = Color(uiColor: .systemOrange)
    static let addKey = Color(uiColor: hex(0x1B4429))
    static let addTick = Color(uiColor: hex(0x5EE08A))
    static let quizRight = Color(uiColor: hex(0x1F3524))
    static let quizRightInk = Color(uiColor: .systemGreen)
    static let quizWrong = Color(uiColor: hex(0x3C2220))
    static let quizWrongInk = Color(uiColor: .systemRed)
    static let quizMeaning = Color(uiColor: hex(0xC4EBCF))
    static let quizAnswer = grey(0.96)

    nonisolated static let aiGlowHex: (hi: UInt32, mid: UInt32, low: UInt32) = (0xE0DBF0, 0xA89ACC, 0x8677B4)
    nonisolated static let aiDeepHex: UInt32 = 0x5E5390

    nonisolated static let aiGlow: (hi: Color, mid: Color, low: Color) =
        (Color(uiColor: hex(aiGlowHex.hi)), Color(uiColor: hex(aiGlowHex.mid)), Color(uiColor: hex(aiGlowHex.low)))

    static let aiKey = Color(uiColor: hex(aiGlowHex.mid))
    static let aiKeyInk = grey(0)

    nonisolated static func grey(_ white: CGFloat) -> Color {
        Color(uiColor: UIColor(white: white, alpha: 1))
    }

    nonisolated static func keyFilm(_ key: CGFloat = controlGrey, on page: CGFloat = pageGrey) -> CGFloat {
        (key - page) / (1 - page)
    }

    nonisolated static func film(_ strength: CGFloat) -> Color {
        Color(uiColor: UIColor(white: 1, alpha: strength))
    }

    static let titleWeight = Font.Weight.heavy
    static let titleUIWeight = UIFont.Weight.heavy
    static let glyphWeight = Font.Weight.heavy
    static let headerButton: CGFloat = 44
    static let headerKey: CGFloat = 48
    static let wordFont = Font.system(size: 44, weight: titleWeight)
    nonisolated static let cardWordSize: CGFloat = 40
    nonisolated static let wordTracking: CGFloat = -1.1
    static let cardWordMinScale: CGFloat = 32.0 / 40.0
    static let cardDefinitionSize: CGFloat = 30
    nonisolated static let definitionTracking: CGFloat = -0.3
    static let cardDefinitionMinScale: CGFloat = 22.0 / 30.0
    static let detailWordSize: CGFloat = 40
    static let detailWordLeast: CGFloat = 30
    static let detailLabelFont = Font.system(size: 26, weight: .semibold)
    static let detailDefinitionFont = Font.system(size: 22, weight: .medium)
    static let sheetSmallFont = Font.system(size: 18, weight: .medium)
    static let pileTitleFont = Font.system(size: 20, weight: .bold)
    static let sheetLabelFont = Font.system(size: 18, weight: .bold)
    static let exampleLatinFont = Font.system(size: 17)
    static let sheetMeaningFont = Font.system(size: 28, weight: .semibold)
    static let sheetMeaningSize: CGFloat = 28
    static let sheetMeaningSpacing: CGFloat = 2.6
    static let sheetOriginFont = Font.system(size: 22, weight: .semibold)
    static let sheetOriginSpacing: CGFloat = 5.75
    static let labelFont = Font.system(size: 13, weight: .medium)
    static let pillFont = Font.system(size: 18, weight: .semibold)

    nonisolated static let cardShape = RoundedRectangle(cornerRadius: 28, style: .continuous)
    static let actionShape = Capsule()
    static let cardActionShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

}

struct CardSurface: View {
    enum Paper: String { case deck = "CardGrain", pile = "PileGrain" }

    var paper = Paper.deck

    var body: some View {
        Image(paper.rawValue)
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }
}

extension ShapeStyle where Self == Color {
    static var ink: Color { Theme.grey(Theme.inkGrey) }
    static var ink2: Color { Theme.grey(0.74) }
    static var ink3: Color { Theme.grey(Theme.ink3Grey) }
    static var ink4: Color { Theme.grey(0.40) }
    static var ink5: Color { Theme.grey(0.26) }
    static var inkAction: Color { Theme.grey(0.65) }
    static var inkBody: Color { Theme.grey(0.65) }
}

enum Accent {
    case ink, graphite

    private var tone: UInt32 {
        switch self {
        case .ink: 0xF5F5F5
        case .graphite: 0xB8B8BE
        }
    }

    private var motifDeep: UInt32 {
        switch self {
        case .ink: 0x121212
        case .graphite: 0x3A3A3C
        }
    }

    var fill: Color { Color(uiColor: hex(tone)) }
    var glyph: Color { Color(uiColor: hex(0x000000)) }

    var gradient: LinearGradient {
        let start = Color(uiColor: hex(blend(tone, 0xF4E9D4, 0.8)))
        return LinearGradient(colors: [start, start, fill], startPoint: .leading, endPoint: .trailing)
    }

    var motifTones: (top: Color, bottom: Color) {
        let tint = blend(motifDeep, 0xFFFFFF, 0.82)
        return (Color(uiColor: hex(blend(tint, 0xFFFFFF, 0.15))), Color(uiColor: hex(blend(motifDeep, 0xFFFFFF, 0.25))))
    }

    var motifGradient: LinearGradient {
        LinearGradient(colors: [motifTones.top, motifTones.bottom], startPoint: .top, endPoint: .bottom)
    }
}

nonisolated private func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ s: UInt32) -> Double { Double(v >> s & 0xFF) }
    func mix(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) << s }
    return mix(16) | mix(8) | mix(0)
}

nonisolated private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

nonisolated struct WordTone: Equatable {
    let on: UInt32
    let onInk: UInt32
    let off: UInt32
    let offInk: UInt32
    var full: UInt32? = nil

    static let similar = WordTone(on: 0x2E405D, onInk: 0xF5C6A4, off: 0x2A313C, offInk: 0xC29C80)
    static let opposite = WordTone(on: 0x6D4030, onInk: 0xF4E1CC, off: 0x3D2C25, offInk: 0xB5A18A)
    static let root = WordTone(on: 0x5B4B28, onInk: 0xEFDDA9, off: 0x363023, offInk: 0xB2A47A)
    static let plain = WordTone(on: 0x333333, onInk: 0xE0E0E0, off: 0x333333, offInk: 0x8F8F8F, full: 0x5C5C5C)

    private static let typed: UInt32 = 0xE0E0E0

    var deep: Color { Color(uiColor: hex(on)) }
    var dim: Color { Color(uiColor: hex(off)) }
    var quietInk: UIColor { hex(offInk) }
    var key: Color { Color(uiColor: hex(blend(off, 0xFFFFFF, 1.0 / 12))) }

    func filling(_ kept: CGFloat) -> Color { Color(uiColor: hex(blend(full ?? on, on, kept))) }

    func ink(_ kept: CGFloat, fresh: CGFloat = 0) -> Color {
        Color(uiColor: hex(blend(blend(offInk, onInk, kept), Self.typed, fresh)))
    }
}

enum CollectionColor: String, CaseIterable, Identifiable {
    case orange = "peach", yellow = "butter", green = "lime", teal = "mint"
    case sky = "aqua", blue = "sky", violet = "periwinkle", stone = "lavender"
    var id: String { rawValue }

    var title: String {
        switch self {
        case .orange: "Orange"
        case .yellow: "Yellow"
        case .green: "Green"
        case .teal: "Teal"
        case .sky: "Sky"
        case .blue: "Blue"
        case .violet: "Violet"
        case .stone: "Stone"
        }
    }

    private var tone: UInt32 {
        switch self {
        case .orange: 0xFF7A1A
        case .yellow: 0xFFD21A
        case .green: 0x34C759
        case .teal: 0x00A99D
        case .sky: 0x6CCFFF
        case .blue: 0x2E5BFF
        case .violet: 0xB455F0
        case .stone: 0xA39E93
        }
    }

    var fill: Color { Color(uiColor: hex(tone)) }
}

struct CollectionMark: View {
    let color: CollectionColor
    var size: CGFloat = 24

    var body: some View {
        let base = color.fill
        let light = base.mix(with: .white, by: 0.15)
        let deep = base.mix(with: .black, by: 0.25)
        let pale = light.mix(with: .white, by: 0.3)
        func disc(_ from: Color, _ to: Color, _ diameter: CGFloat) -> some View {
            let reach = (48 - diameter) / 2 / diameter
            return Circle()
                .fill(LinearGradient(colors: [from, to],
                                     startPoint: UnitPoint(x: -reach, y: -reach),
                                     endPoint: UnitPoint(x: 1 + reach, y: 1 + reach)))
                .frame(width: size * diameter / 48, height: size * diameter / 48)
        }
        return ZStack {
            disc(pale, light, Self.outer)
            disc(light, deep, Self.core)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private static let outer: CGFloat = 38
    private static let core: CGFloat = 28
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

    private static func voice(for region: String) -> AVSpeechSynthesisVoice? {
        let better = AVSpeechSynthesisVoice.speechVoices()
            .filter {
                $0.language == region && !$0.voiceTraits.contains(.isNoveltyVoice)
                    && $0.quality.rawValue > AVSpeechSynthesisVoiceQuality.default.rawValue
            }
            .max { $0.quality.rawValue < $1.quality.rawValue }
        return better ?? AVSpeechSynthesisVoice(language: region)
    }

    static func say(_ text: String, in language: Language = .english, onStart: (() -> Void)? = nil, onFinish: (() -> Void)? = nil) {
        let u = AVSpeechUtterance(string: text)
        u.voice = voice(for: language.isForeign ? language.region : SpeechAccent.current.language)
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

extension EnvironmentValues {
    @Entry var cardShade = 0.0
    @Entry var cardShaded = false
    @Entry var cardInkLight = false
}

private struct CardShadeVeil: View {
    @Environment(\.cardShade) private var shade

    var body: some View {
        Color.black.opacity(shade)
            .transaction {
                guard $0.animation == nil else { return }
                $0.disablesAnimations = false
                $0.animation = .spring(duration: 0.2, bounce: 0)
            }
    }
}

private struct CardShadeRim: View {
    @Environment(\.cardShade) private var shade

    var body: some View { Theme.cardShape.strokeBorder(.white.opacity(0.07 * shade), lineWidth: 1) }
}

struct CardFace: View, Equatable {
    private let word: Word?
    private let title: String
    private let nameIn: Double
    private let definition: String?
    private let definitionIn: Double
    private let heartHeld: Bool
    private let heartArriving: Bool
    private let favorited: Bool
    private let light: CardLight
    enum CardLight { case live, resting, none }
    private let surface: Bool
    private let loading: Double
    private let alsoMeans: [String]
    private let moreCount: Int
    private let searched: String?
    private let definitions: [String]
    private let definitionInk: Color
    private let page: Double
    private let track: PageTrack?
    private let linksRoot: Bool
    private let language: Language
    private let linesIn: Double?
    @State private var titleWidth: CGFloat = 0
    @State private var heartTop: CGFloat = .infinity
    @State private var letteredFit: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.cardShaded) private var shaded
    @Environment(\.cardInkLight) private var inkLight
    @Environment(\.cardFacePart) private var part
    @Environment(\.cardTitleHint) private var titleHint

    private var titleSpan: CGFloat { titleWidth > 0 ? titleWidth : titleHint }

    static func == (a: Self, b: Self) -> Bool {
        a.word === b.word && a.title == b.title && a.nameIn == b.nameIn && a.definition == b.definition && a.definitionIn == b.definitionIn
            && a.heartHeld == b.heartHeld && a.heartArriving == b.heartArriving && a.favorited == b.favorited
            && a.light == b.light && a.surface == b.surface && a.loading == b.loading && a.alsoMeans == b.alsoMeans
            && a.moreCount == b.moreCount && a.searched == b.searched && a.definitions == b.definitions
            && a.definitionInk == b.definitionInk && a.page == b.page && a.track === b.track
            && a.linksRoot == b.linksRoot && a.language == b.language && a.linesIn == b.linesIn
    }

    private static let space = "cardFace"
    private static let heartSize: CGFloat = 44
    private static let heartInset: CGFloat = 28
    private static var heartFromFoot: CGFloat { heartInset + heartSize }
    static let flagSize: CGFloat = 37.4
    static let flagInset: CGFloat = 30.7

    init(word: Word, heartHeld: Bool = false, heartArriving: Bool = false, lit: Bool = true, surface: Bool = true) {
        self.word = word
        self.surface = surface
        title = ""
        nameIn = 1
        definition = nil
        definitionIn = 1
        self.heartHeld = heartHeld
        self.heartArriving = heartArriving
        favorited = false
        light = lit ? .live : .none
        loading = 0
        alsoMeans = []
        moreCount = 0
        searched = nil
        definitions = []
        definitionInk = .ink3
        page = 0
        track = nil
        linksRoot = false
        language = word.language
        linesIn = nil
    }

    init(title: String, nameIn: Double = 1, definition: String?, definitionIn: Double = 1,
         loading: Double = 0, alsoMeans: [String] = [], moreCount: Int = 0, searched: String? = nil,
         restingLight: Bool = false, surface: Bool = true, linksRoot: Bool = false,
         favorited: Bool = false, heartHeld: Bool = false, heartArriving: Bool = false,
         definitions: [String] = [], definitionInk: Color = .ink3, page: Double = 0, track: PageTrack? = nil,
         language: Language = .english, linesIn: Double? = nil) {
        word = nil
        self.linesIn = linesIn
        self.linksRoot = linksRoot
        self.language = language
        self.surface = surface
        self.title = title
        self.nameIn = nameIn
        self.definition = definition
        self.definitionIn = definitionIn
        self.heartHeld = heartHeld
        self.heartArriving = heartArriving
        self.favorited = favorited
        light = restingLight ? .resting : .none
        self.loading = loading
        self.alsoMeans = alsoMeans
        self.moreCount = moreCount
        self.searched = searched
        self.definitions = definitions
        self.definitionInk = definitionInk
        self.page = page
        self.track = track
    }

    var body: some View {
        let text = word?.title ?? title
        let meaning = word.map { $0.primaryDefinition } ?? definition
        let favorite = word?.collections.contains { $0.isFavorites } ?? favorited
        let wordScale = CardTitle.scale(for: text, width: titleSpan)
        let definitionSize = CardTitle.definitionSize(beside: wordScale)
        let letteredMode = meaning != nil && !alsoMeans.isEmpty
        let fit = letteredMode ? letteredFit : nil
        let fitScale = fit.map { $0 > 0 ? CardTitle.scale(wordScale, beside: $0) : wordScale } ?? wordScale
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 14) {
                wordTitle(text, scale: wordScale, factor: fitScale / wordScale)
                    .opacity(part.title * nameIn)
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
                        if definitions.count > 1 {
                            ZStack(alignment: .topLeading) {
                                ForEach(definitions.indices, id: \.self) { i in
                                    single(definitions[i], size: definitionSize)
                                        .modifier(SlidingPage(page: page, index: i, count: definitions.count, track: track))
                                }
                            }
                            .modifier(Arriving(on: definitionIn))
                        } else if let meaning {
                            single(meaning, size: definitionSize)
                                .modifier(Arriving(on: definitionIn))
                                .transition(.opacity)
                        }
                    }
                    .modifier(HeartRoom(heartTop: word != nil || favorite || language.isForeign ? heartTop : nil))
                    .opacity(part.meaning)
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
                        .opacity(part.meaning)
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
        .animation(shaded || inkLight ? .easeInOut(duration: 0.3) : .strongEaseOut(0.2)) {
            $0.opacity(shaded || inkLight ? 0 : 1)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(.named(Self.space))
        .background {
            if surface {
                ZStack(alignment: .bottomTrailing) {
                    CardSurface()
                    switch light {
                    case .live: CardLightPool()
                    case .resting: CardLightPool(live: false)
                    case .none: EmptyView()
                    }
                    CardShadeVeil()
                }
                .clipShape(Theme.cardShape)
                .overlay { CardShadeRim() }
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if favorite && !heartHeld {
                CardHeart(size: Self.heartSize, arriving: heartArriving)
                    .animation(shaded || inkLight ? .easeInOut(duration: 0.3) : .strongEaseOut(0.2)) {
                        $0.opacity(shaded || inkLight ? 0 : 1)
                    }
                    .padding(Self.heartInset)
                    .opacity(part.marks)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    .accessibilityLabel("Favorited")
            }
        }
        .overlay(alignment: .bottomLeading) {
            if language.isForeign {
                FlagMark(language: language, size: Self.flagSize)
                    .animation(shaded || inkLight ? .easeInOut(duration: 0.3) : .strongEaseOut(0.2)) {
                        $0.opacity(shaded || inkLight ? 0 : 1)
                    }
                    .padding(Self.flagInset)
                    .opacity(part.marks * nameIn)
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
                if abs(w - titleSpan) > 0.5 { titleWidth = w }
            }
            .padding(.bottom, 6)
    }

    private func fitter(_ text: String, definitions: [String], wordScale: CGFloat, single size: CGFloat) -> some View {
        ViewThatFits(in: .vertical) {
            ForEach(Self.listSizes(wordScale: wordScale), id: \.self) { d in
                VStack(alignment: .leading, spacing: 14) {
                    CardTitle(text: text, scale: CardTitle.scale(wordScale, beside: d), fitted: wordScale).padding(.bottom, 6)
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
        Text(linked(meaning.capitalizedFirst))
            .tint(.ink)
            .font(.system(size: size, weight: .semibold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(definitionInk)
            .minimumScaleFactor(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale / size)
            .modifier(LineByLine(elapsed: linesIn))
            .modifier(LinesApart())
    }

    private func linked(_ meaning: String) -> AttributedString {
        var text = AttributedString(meaning)
        guard linksRoot, let found = RootWord.find(in: meaning, headword: title),
              let range = Range(found, in: text), let url = RootWord.url(for: String(meaning[found]).lowercased())
        else { return text }
        text[range].link = url
        text[range].underlineStyle = Text.LineStyle(pattern: .solid, color: .ink4)
        return text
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    func body(content: Content) -> some View {
        content
            .opacity(on)
            .blur(radius: reduceMotion ? 0 : 6 * (1 - on))
            .offset(y: reduceMotion ? 0 : 8 * (1 - on))
    }
}

final class PageTrack {
    var page = 0.0
}

private struct SlidingPage: ViewModifier, Animatable {
    var page: Double
    let index: Int
    let count: Int
    let track: PageTrack?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var animatableData: Double {
        get { page }
        set { page = newValue }
    }

    func body(content: Content) -> some View {
        track?.page = page
        let half = Double(count) / 2
        let away = (Double(index) - page + half).wrapped(in: Double(count)) - half
        let u = min(1, max(0, (abs(away) - 0.05) / 0.73))
        let shown = 1 - u * u * (3 - 2 * u)
        return content
            .opacity(shown)
            .blur(radius: reduceMotion || shown == 0 ? 0 : 6 * (1 - shown))
            .offset(x: reduceMotion ? 0 : 60 * away)
            .allowsHitTesting(abs(away) < 0.5)
    }
}

extension Double {
    func wrapped(in n: Double) -> Double {
        let r = truncatingRemainder(dividingBy: n)
        return r < 0 ? r + n : r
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
    var body: some View { CardTitle(text: text, scale: scale * factor, fitted: scale) }
}

struct CardTitle: View {
    let text: String
    var scale: CGFloat? = nil
    var fitted: CGFloat? = nil
    @State private var width: CGFloat = 0
    @Environment(\.multilineTextAlignment) private var alignment

    var body: some View {
        let s = scale ?? Self.scale(for: text, width: width)
        let oneLine = !text.contains(" ") && (fitted ?? s) > Theme.cardWordMinScale + 0.001
        Text(oneLine || text.contains(" ") ? text.capitalizedFirst : text.capitalizedFirst.softHyphenated)
            .font(.system(size: Theme.cardWordSize * s, weight: Theme.titleWeight))
            .tracking(Theme.wordTracking * s)
            .lineLimit(oneLine ? 1 : nil)
            .minimumScaleFactor(oneLine ? 0.94 : 1)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: alignment == .center ? .center : .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                if scale == nil, abs(w - width) > 0.5 { width = w }
            }
    }

    static let sides: CGFloat = 64
    static let definitionTop = definitionTop(under: Theme.cardWordSize)

    static func definitionTop(under title: CGFloat) -> CGFloat {
        32 + UIFont.systemFont(ofSize: title, weight: Theme.titleUIWeight).lineHeight + 20
    }

    static func definitionSize(beside scale: CGFloat) -> CGFloat {
        max(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale, Theme.cardDefinitionSize * scale)
    }

    static func scale(_ wordScale: CGFloat, beside definition: CGFloat) -> CGFloat {
        max(Theme.cardWordMinScale, min(wordScale, definition / Theme.cardDefinitionSize))
    }

    static func oneLineSize(for text: String, width: CGFloat) -> CGFloat? {
        guard width > 0 else { return nil }
        let s = scale(for: text, width: width)
        let font = UIFont.systemFont(ofSize: Theme.cardWordSize, weight: Theme.titleUIWeight)
        let attrs: [NSAttributedString.Key: Any] = [.font: font, .kern: Theme.wordTracking]
        let whole = (text.capitalizedFirst as NSString).size(withAttributes: attrs).width
        return whole * s <= width - 2 ? Theme.cardWordSize * s : nil
    }

    static func scale(for text: String, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 1 }
        let font = UIFont.systemFont(ofSize: Theme.cardWordSize, weight: Theme.titleUIWeight)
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
                .font(.system(size: 22, weight: .bold))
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
    var anchor: UnitPoint = .center
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.ink)
            .scaleEffect(configuration.isPressed || held ? pressedScale : 1, anchor: anchor)
            .animation(configuration.isPressed ? .spring(duration: 0.12, bounce: 0)
                                               : .spring(duration: 0.2, bounce: 0),
                       value: configuration.isPressed)
    }
}


nonisolated enum TextLimit {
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
