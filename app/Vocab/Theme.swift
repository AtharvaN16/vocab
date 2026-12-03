import SwiftUI
import AVFoundation

/// Surface greys. Light mode is matched to dark by lightness: each step between page,
/// card and control is about as far apart (in L*) as its dark counterpart, so the
/// card reads off the page and a control reads off the card in both modes.
/// Light ramp, palest first: sheet 1.0 · page 0.965 · row 0.933 · card 0.894 · control 0.835.
enum Theme {
    nonisolated private static let pageLight: CGFloat = 0.965, pageDark: CGFloat = 0.0
    /// The card's grey as a number, for code that works in luminance (the forming card's
    /// haze) and for CardGrain, whose light tile is centred on it (Tools/import_portfolio_grain.py).
    nonisolated static let cardLight: CGFloat = 0.894, cardDark: CGFloat = 0.11
    static let page = dynamic(light: pageLight, dark: pageDark)
    static let card = dynamic(light: cardLight, dark: cardDark)
    /// Small controls: circle buttons, capsules, a sheet's Cancel.
    static let control = dynamic(light: 0.835, dark: 0.16)
    /// Outlined pills' edge (a word not yet in Vocab, an AI suggestion). A thin line needs a
    /// bigger step than a fill to read, so in light mode it sits darker than `control`;
    /// dark keeps the control grey, where the step already reads.
    static let outline = dynamic(light: 0.76, dark: 0.16)
    /// A word not yet in Vocab on the word page: an opaque grey half a step under `control`,
    /// so it reads as a pill without the card showing through, and duller than a saved word's.
    static let quietControl = dynamic(light: 0.874, dark: 0.13)
    /// Sheets sit above the page: white in light mode, raised grey in dark.
    static let sheet = dynamic(light: 1.0, dark: 0.11)
    /// Large filled surfaces on a sheet: list rows, tiles, a picker's track. Paler
    /// than `control` in light mode so a stack of them doesn't darken the sheet;
    /// the same as `control` in dark, where the step already reads.
    static let row = dynamic(light: 0.933, dark: 0.16)
    /// The marker behind the word in its example sentences: a step darker than `control`,
    /// so it reads on the card in both modes.
    static let highlight = dynamic(light: 0.796, dark: 0.21)
    /// The word page's sections in edit mode, each on a card: a soft white in light mode, a
    /// step over the card grey in dark.
    static let editCard = dynamic(light: 0.941, dark: 0.165)
    /// Pills, buttons and plates on an edit card. In dark mode `control` would match the card,
    /// so these step up again; light keeps `control` and `outline`.
    static let cardControl = dynamic(light: 0.835, dark: 0.22)
    static let cardOutline = dynamic(light: 0.76, dark: 0.251)

    /// `tint` at `opacity` over the page, flattened to one opaque colour: the look of a
    /// translucent tint without anything behind showing through. Resolved per appearance,
    /// so the tint's own light and dark shades each sit over the matching page.
    /// `darkOpacity`, when given, replaces `opacity` in dark mode.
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

    /// Nonisolated: UIKit resolves the provider on whatever thread renders, including
    /// SwiftUI's async renderer during animations. A main-actor closure traps there.
    /// The deck's Delete key: red stepped about as far off the page as Favorite's grey
    /// (ink at 16%), so the two read as keys of one weight (docs/explorations/delete-tint-picker.html, c).
    static let deleteFill = solidTint(.systemRed, opacity: 0.34, darkOpacity: 0.27)
    /// Delete's label on `deleteFill`: a deeper red, which keeps its contrast on the stronger fill.
    static let deleteInk = Color(uiColor: UIColor { traits in
        traits.userInterfaceStyle == .dark
            ? UIColor(red: 1, green: 0.482, blue: 0.447, alpha: 1)      // #FF7B72
            : UIColor(red: 0.769, green: 0.157, blue: 0.122, alpha: 1)  // #C4281F
    })

    nonisolated private static func dynamic(light: CGFloat, dark: CGFloat) -> Color {
        Color(uiColor: UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(white: dark, alpha: 1) : UIColor(white: light, alpha: 1) })
    }

    /// One face and weight throughout; definitions are set apart by size and the ink scale (.ink … .ink4).
    static let wordFont = Font.system(size: 44, weight: .bold)
    /// The simplified card's word (deck, study, Ask's forming card), bold. Use `CardTitle`,
    /// which shrinks a long word down to `cardWordMinScale`, then wraps it.
    static let cardWordSize: CGFloat = 44
    /// The word, on the card and the detail page, set slightly tighter than SF Pro's default.
    static let wordTracking: CGFloat = -0.6
    /// 32 pt: the smallest a card's word gets. Longer words wrap at this size instead.
    static let cardWordMinScale: CGFloat = 32.0 / 44.0
    /// The simplified card's single definition, semibold, beside a word at full size. It
    /// shrinks by the same factor as a long word (see `CardFace`).
    static let cardDefinitionSize: CGFloat = 30
    /// Definitions and page text, on the card and the detail page: a touch tighter than default.
    static let definitionTracking: CGFloat = -0.3
    /// 22 pt: the smallest a card's definition gets, in step with the word's 32 pt floor
    /// (30 × 32/44). A long definition shrinks to fit the card down to here.
    static let cardDefinitionMinScale: CGFloat = 22.0 / 30.0
    /// The word detail page's word, the label naming each page, and its page text
    /// (definitions, examples). The word is bold, the label semibold, the text medium; each a step
    /// down in size (38, 26, 22 pt). Smaller than the card's 44 pt word.
    static let detailWordSize: CGFloat = 38
    static let detailWordFont = Font.system(size: detailWordSize, weight: .bold)
    static let detailLabelFont = Font.system(size: 26, weight: .semibold)
    /// 22 pt medium. Edit mode's lists use their own smaller 20 pt medium.
    static let detailDefinitionFont = Font.system(size: 22, weight: .medium)
    /// Labels in the detail view ("1 · adjective", "synonyms"): same face and ink as the
    /// text they head, set apart only by being smaller and lighter.
    static let labelFont = Font.system(size: 13, weight: .medium)
    /// Text on big pill buttons: the word detail pills and buttons, and the deck's Study button.
    static let pillFont = Font.system(size: 18, weight: .semibold)

    static let cardShape = RoundedRectangle(cornerRadius: 28, style: .continuous)
    /// Full-width buttons (Delete all, sheet actions): pills, like every
    /// button in the app. Rows and cards keep rounded corners.
    static let actionShape = Capsule()
    /// The deck card's Favorite and Delete rows: the card's continuous corner,
    /// scaled down so a 56 pt row reads as a small card, not a pill.
    static let cardActionShape = RoundedRectangle(cornerRadius: 16, style: .continuous)

    /// Opaque greys so a step reads the same on page, card and sheet.
    fileprivate static func ink(light: CGFloat, dark: CGFloat) -> Color { dynamic(light: light, dark: dark) }
}

/// A card's paper: Theme.card with the portfolio site's grain baked in, at 0.8x the
/// site's strength (Assets: CardGrain, made by Tools/import_portfolio_grain.py). The
/// tile is opaque and centred on the card grey, so it costs the same as the flat
/// colour: no blending, and a moving card just carries it.
struct CardSurface: View {
    var body: some View {
        Image("CardGrain")
            .resizable(resizingMode: .tile)
            .accessibilityHidden(true)
    }
}

/// The ink scale, strongest to faintest. Hierarchy comes from these steps, not from weight.
/// Light tones are set so each tier has about the contrast on the card that it has in dark
/// mode (ink 15:1, ink2 10:1, ink3 5.5:1, ink4 3:1, ink5 1.8:1).
extension ShapeStyle where Self == Color {
    /// Words, titles, the thing the screen is about.
    static var ink: Color { Theme.ink(light: 0.07, dark: 0.96) }
    /// Text you read: definitions and prose in the detail view, AI answers.
    /// Brighter than the card's definition ink.
    static var ink2: Color { Theme.ink(light: 0.20, dark: 0.80) }
    /// Supporting text: examples, labels, captions, counts, and the card's definition.
    static var ink3: Color { Theme.ink(light: 0.35, dark: 0.60) }
    /// Hints, placeholders, attribution, disabled controls.
    static var ink4: Color { Theme.ink(light: 0.50, dark: 0.42) }
    /// Fainter still: empty-state messages ("No examples added yet."), present but quiet.
    static var ink5: Color { Theme.ink(light: 0.68, dark: 0.26) }
    /// Halfway between ink2 and ink3: an action set inside a sentence (an empty section's
    /// Generate and add), half a step under the section heading's ink2.
    static var inkAction: Color { Theme.ink(light: 0.275, dark: 0.70) }
}

/// User-chosen appearance. `.system` follows the device's light/dark setting.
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

/// User-chosen accent for the deck's main action (the Search button, or Study inside a collection). A solid fill
/// with its own tone per mode: dark tones are lifted so they read on black without glaring.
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

    /// Fill (light, dark) as 0xRRGGBB. Dark tones are muted a step (not pastel) so they
    /// don't glow on black; Saffron and Chartreuse's light tones are deepened to show on the page.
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

    /// Glyph (light, dark): whichever of white or ink contrasts more with the fill.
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

    /// A progress gradient: warm cream at the start, deepening into the accent at the
    /// leading edge. The cream carries a little of the accent so the two blend cleanly.
    var gradient: LinearGradient {
        let (light, dark) = tones
        let start = (blend(light, 0xF4E9D4, 0.8), blend(dark, 0xF4E9D4, 0.8))
        return LinearGradient(colors: [dynamicHex(start), dynamicHex(start), fill],
                              startPoint: .leading, endPoint: .trailing)
    }

    /// The pull-down bookmark's fill (`CollectMotif`): a pale tint at the top deepening into
    /// the accent at the bottom, like the word page's motifs. Both ends start from the light
    /// fill and are lifted toward white in dark mode, as the motifs are (Ink's dark fill is
    /// near white, so the gradient would go flat). Grey's fill is a pale button colour that
    /// vanishes on the page, so it takes a mid grey.
    var motifGradient: LinearGradient {
        let deep: UInt32 = self == .grey ? 0x8A8A8A : tones.0
        let tint = blend(deep, 0xFFFFFF, 0.82)
        let top = (tint, blend(tint, 0xFFFFFF, 0.15)), bottom = (deep, blend(deep, 0xFFFFFF, 0.25))
        return LinearGradient(colors: [dynamicHex(top), dynamicHex(bottom)], startPoint: .top, endPoint: .bottom)
    }
}

/// Mixes `a` toward `b` by `t` (0 is all `a`), per channel.
nonisolated private func blend(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    func ch(_ v: UInt32, _ s: UInt32) -> Double { Double(v >> s & 0xFF) }
    func mix(_ s: UInt32) -> UInt32 { UInt32((ch(a, s) * (1 - t) + ch(b, s) * t).rounded()) << s }
    return mix(16) | mix(8) | mix(0)
}

/// A (light, dark) pair of 0xRRGGBB values as one colour that follows the appearance.
/// Nonisolated, like `Theme.dynamic`: the provider can run on the async renderer.
nonisolated private func dynamicHex(_ pair: (UInt32, UInt32)) -> Color {
    let (light, dark) = pair
    return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? hex(dark) : hex(light) })
}

nonisolated private func hex(_ v: UInt32) -> UIColor {
    UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
            blue: CGFloat(v & 0xFF) / 255, alpha: 1)
}

/// A user collection's colour: bright, saturated hues, shown as a `CollectionMark`.
/// No strong reds, so a collection never reads as destructive.
/// Stored by raw value, so reordering the cases never changes saved colours.
enum CollectionColor: String, CaseIterable, Identifiable {
    case peach, butter, lime, mint, aqua, sky, periwinkle, lavender
    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    /// (light, dark) as 0xRRGGBB. Dark mode is a touch lighter to hold up on grey.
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

/// A collection's mark: a diamond cut into four facets in its colour, lit from the top left
/// like a gem (the pale facet top left, the deep one bottom right), each facet swept light to
/// deep as the word page's motifs are (`SectionMotif`). Dark mode lifts the tones toward white.
/// Shapes are on a 48-unit grid; the diamond is 28 wide and 40 tall within it.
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

    /// One quarter of the diamond, from its centre to two neighbouring points: 0 top left,
    /// 1 top right, 2 bottom right, 3 bottom left.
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

/// Forwards the synthesizer's start and finish to the latest callbacks. Cancelling counts as finishing.
@MainActor final class SpeakerDelegate: NSObject, AVSpeechSynthesizerDelegate {
    var onStart: (() -> Void)?
    var onFinish: (() -> Void)?
    /// Only the latest utterance reports, so a cancelled one can't fire the new one's callbacks.
    var current: AVSpeechUtterance?

    // AVFoundation doesn't say which thread these come on: on the main thread they run in
    // place (a cancel inside `stopSpeaking` must report before `say` takes the new callbacks);
    // anywhere else they hop to it rather than trap on the main-actor check.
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
            // Reported once: a later `say` won't finish it again.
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

    /// The best installed voice for the chosen accent: premium over enhanced, never a novelty
    /// voice. With neither installed, the system's own pick for the language rather than
    /// whichever default-quality voice happens to be listed first.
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
        // Stopping first fires the old utterance's finish; only then take the new callbacks.
        synth.stopSpeaking(at: .immediate)
        // A cancel not reported by now (it may come later, off the main thread) is reported
        // here, so the old caller's finish still runs once its callbacks are replaced.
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

/// The word card used on the deck and on the back of study cards: the word and
/// its first (most common) definition only. Everything else lives in WordDetailView.
struct CardFace: View {
    private let word: Word?
    private let title: String
    private let definition: String?
    /// 0…1: how far the definition has come in (Ask's forming card brings it in after
    /// the word). It rises a few points while coming into focus; the deck always shows 1.
    private let definitionIn: Double
    /// Keeps a favorited word's heart off the card while the floating heart is still
    /// in flight; it settles in once that animation is over.
    private let heartHeld: Bool
    /// The word was just favorited: its heart arrives instead of simply being there.
    private let heartArriving: Bool
    /// The light wash on the card (`CardLightPool`): following the phone, at rest, or none.
    private let light: CardLight
    enum CardLight { case live, resting, none }
    /// false: the face alone (word, definition, heart), no paper or light under it, for a
    /// stand-in that draws its own surface at another size (the word page closing onto its card).
    private let surface: Bool
    /// 0…1: placeholder lines in the definition's place while it is still loading.
    private let loading: Double
    /// Search's forming card: the next definition after `definition`, lettered with it.
    private let alsoMeans: [String]
    /// Search's forming card: how many more definitions the entry has, said small at the foot.
    private let moreCount: Int
    /// Search's forming card: the word as typed when the card is the word it points at.
    private let searched: String?
    /// The word's line width, which sets how far a long word (and so the definition) shrinks.
    @State private var titleWidth: CGFloat = 0
    /// Where the corner heart's top edge falls, measured from the top of the definition's slot.
    /// It depends only on the card and the word above, never on the definition, so reserving
    /// room for the heart can't feed back into it.
    @State private var heartTop: CGFloat = .infinity
    /// Lettered definitions' size, from the hidden fitting pass; nil until it has run.
    @State private var letteredFit: CGFloat?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let space = "cardFace"
    private static let heartSize: CGFloat = 44
    private static let heartInset: CGFloat = 28
    /// The heart's top edge, up from the card's bottom edge.
    private static var heartFromFoot: CGFloat { heartInset + heartSize }

    /// `lit: false` for a card that sits apart from the deck's light (a study card).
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

    /// The same card for a word that isn't saved yet (Ask's and Search's forming card).
    /// `restingLight`: a stand-in for a deck card (the fade-delete copy) carries its light at
    /// rest, so swapping it in changes nothing on screen.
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
        // A saved word is read here, not in init, so only this view observes it.
        let text = word?.text ?? title
        let meaning = word.map { $0.primaryDefinition } ?? definition
        let favorite = word?.collections.contains { $0.isFavorites } ?? false
        // A long word shrinks to fit (then wraps at its floor), and the definition shrinks by
        // the same factor so it never reads larger than the word.
        let wordScale = CardTitle.scale(for: text, width: titleWidth)
        let definitionSize = max(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale, Theme.cardDefinitionSize * wordScale)
        // Two definitions, lettered (Search's card), at the largest size where the word and both
        // fit. The word keeps the deck card's proportion to them (44 : 30): beside 24 pt
        // definitions it is 35 pt, not 44. `fit` is that size, found by a hidden pass over the
        // same layout (`fitter`); 0 means even 22 pt is too big and the card keeps just the first.
        let letteredMode = meaning != nil && !alsoMeans.isEmpty
        let fit = letteredMode ? letteredFit : nil
        let fitScale = fit.map { $0 > 0 ? min(wordScale, $0 / Theme.cardDefinitionSize) : wordScale } ?? wordScale
        VStack(alignment: .leading, spacing: 14) {
            // One word view in every mode, so when the definitions arrive it eases down to its
            // new size rather than being swapped for a smaller copy.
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
                    // Hidden until the fitting pass has picked the size, so it never shows at a
                    // size it won't keep.
                    .opacity(fit == nil ? 0 : 1)
                    .modifier(Arriving(on: definitionIn))
                    .transition(.opacity)
                } else if meaning != nil || loading > 0 {
                    // The placeholder and the definition share the slot, so one crossfades into the other.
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
                    // A favorite's definition that would run under the corner heart ends above it
                    // instead, shrinking further to fit (heart-overlap-picker.html, "Make room").
                    .modifier(HeartRoom(heartTop: favorite ? heartTop : nil))
                    .onGeometryChange(for: CGFloat.self) { g in
                        (g.bounds(of: .named(Self.space))?.maxY ?? 0) - Self.heartFromFoot
                    } action: { y in
                        if abs(y - heartTop) > 0.5 { heartTop = y }
                    }
                }
            }
            // Lettered definitions take the room above the foot, and the fitting pass measures it.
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
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .coordinateSpace(.named(Self.space))
        .background {
            // A deck card catches a wash of light that follows the phone's tilt (Search's and
            // Ask's forming cards, not yet saved, and study cards stay plain).
            if surface {
                ZStack(alignment: .bottomTrailing) {
                    CardSurface()
                    switch light {
                    case .live: CardLightPool()
                    case .resting: CardLightPool(live: false)
                    case .none: EmptyView()
                    }
                }
                .clipShape(Theme.cardShape)
            }
        }
        // And carries the squares heart, small and whole, in its bottom-right corner.
        .overlay(alignment: .bottomTrailing) {
            if favorite && !heartHeld {
                // It brings its own arrival in; leaving (unfavorite) it fades.
                CardHeart(size: Self.heartSize, arriving: heartArriving)
                    .padding(Self.heartInset)
                    .transition(.asymmetric(insertion: .identity, removal: .opacity))
                    .accessibilityLabel("Favorited")
            }
        }
    }

    /// The card's word. It measures the width it has, which sets how far a long word shrinks.
    /// `factor` shrinks it further beside lettered definitions, and eases when it changes (0.6s,
    /// no bounce), so the word settles to its size gently as they come in. Only `factor`
    /// animates: a long word fitting itself to the card (`scale`) is never seen to shrink.
    private func wordTitle(_ text: String, scale: CGFloat, factor: CGFloat) -> some View {
        EasedCardTitle(text: text, scale: scale, factor: factor)
            .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0), value: factor)
            // No content crossfade: the eased size is a new font every frame, and crossfading
            // each one into the next smeared the word soft and grey until it settled.
            .contentTransition(.identity)
            // Search's card can become the word its entry points at ("brambles" →
            // bramble) as the definition arrives: a different word crossfades in whole.
            .id(text)
            .transition(.opacity)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                if abs(w - titleWidth) > 0.5 { titleWidth = w }
            }
            .padding(.bottom, 6)
    }

    /// The same word and definitions at each lettered size, largest first, never drawn: the
    /// first that fits the slot's height reports its size into `letteredFit` (0 for the
    /// single-definition fallback).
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

    /// One definition, as the card has always shown it: 30 pt, shrinking to fit down to 22.
    private func single(_ meaning: String, size: CGFloat) -> some View {
        Text(meaning.capitalizedFirst)
            .font(.system(size: size, weight: .semibold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink3)
            .minimumScaleFactor(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale / size)
    }

    /// Two definitions start a step smaller (28 pt, scaled with a long word) and give up a
    /// point at a time, down to the card's 22 pt floor.
    private static func listSizes(wordScale: CGFloat) -> [CGFloat] {
        let floor = Theme.cardDefinitionSize * Theme.cardDefinitionMinScale
        let top = max(floor, (28 * wordScale).rounded(.down))
        return Array(stride(from: top, through: floor, by: -1))
    }

    /// Definitions lettered as on the word's page: a faint "(a)", "(b)" in a column of its own,
    /// on the first line's baseline, so wrapped lines start under the first word. The gap
    /// between them keeps 24 : 28 to the text.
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

/// Keeps a favorite's definition clear of the card's corner heart: if, given all the room, it
/// would reach down past the heart's top edge, it is offered only the room above the heart (less
/// a small gap) and shrinks to fit there, down to its usual 22 pt floor. Text that ends above the
/// heart anyway is left exactly as it was. `heartTop` is measured from the top of this slot;
/// nil (not a favorite) changes nothing. It checks height only: a long definition whose last
/// line happens to end short of the heart still makes room.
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

/// Three rounded bars where a definition is about to be, set to the definition's line
/// pitch (32 pt bold: ~38 pt lines) so the text lands where the bars were. A soft band of
/// light sweeps across them left to right (one sweep every 1.4 s, on the wall clock, so the
/// forming card's two copies of it stay in step); with Reduce Motion they hold still. The
/// sweep keeps its own timeline, so only the band redraws each frame, not the card around it.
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
        // Three lines' worth; 7 pt down so the bars sit on the text's x-height.
        .frame(height: CGFloat(widths.count) * barHeight + CGFloat(widths.count - 1) * gap)
        .padding(.top, 7)
        .accessibilityHidden(true)
    }
}

/// The definition coming in after the word (Ask's and Search's forming card): rising a few
/// points as it focuses. The deck always shows it in full (`on` = 1).
private struct Arriving: ViewModifier {
    let on: Double
    func body(content: Content) -> some View {
        content
            .opacity(on)
            .blur(radius: 6 * (1 - on))
            .offset(y: 8 * (1 - on))
    }
}

/// `CardTitle` at `scale × factor`, where only `factor` animates: each frame of a change lays
/// the word out at the in-between size, so it shrinks smoothly instead of crossfading sizes,
/// and the text under it follows.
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

/// A card's word: 44 pt, shrinking to fit its line down to 32 pt (a phrase may take two
/// lines first). A word still too long at 32 pt wraps. It measures its own width; pass
/// `scale` (from `CardTitle.scale(for:width:)`) when other text on the card shrinks in step.
struct CardTitle: View {
    let text: String
    var scale: CGFloat? = nil
    @State private var width: CGFloat = 0
    @Environment(\.multilineTextAlignment) private var alignment

    var body: some View {
        let s = scale ?? Self.scale(for: text, width: width)
        // A single word that fits above the floor is held to one line, with a little room to
        // shrink further: if the measurement below is a point short of how it's drawn, it
        // shrinks that point instead of breaking mid-word. At the floor it may wrap.
        let oneLine = !text.contains(" ") && s > Theme.cardWordMinScale + 0.001
        Text(text.capitalizedFirst)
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

    /// How far the word must shrink to fit `width`: one line for a single word, two for a
    /// phrase (wrapped at spaces), never below `Theme.cardWordMinScale` (where it wraps).
    static func scale(for text: String, width: CGFloat) -> CGFloat {
        guard width > 0 else { return 1 }
        let font = UIFont.systemFont(ofSize: Theme.cardWordSize, weight: .bold)
        func measure(_ s: String) -> CGFloat {
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .kern: Theme.wordTracking]
            return ceil((s as NSString).size(withAttributes: attrs).width)
        }
        // Measured as shown: with its capital first letter.
        let words = text.capitalizedFirst.split(separator: " ").map(String.init)
        let space = measure(" ")
        let widths = words.map(measure)
        // Lines needed when every word is set at `s`, wrapping greedily like Text does.
        func fits(_ s: CGFloat) -> Bool {
            // 4 pt kept spare: SwiftUI can set a line a point or two wider than this measures.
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
        // Down to a hundredth, so nearby words share a font size: each new size makes
        // CoreText instantiate the variable font again, ~11 ms when a delete brings in cards.
        // Never rounded onto the floor, where a single word is allowed to wrap.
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
    /// nil: the plain grey control. Set: a solid accent fill with its glyph colour.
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

/// Press feedback: quick scale on touch-down, no bounce (no force was applied).
struct PressStyle: ButtonStyle {
    /// Keeps the pressed size after release, for a button that is leaving.
    var held = false
    /// 0.94 suits round controls; wide rows use 0.97 so they don't visibly narrow.
    var pressedScale: CGFloat = 0.94
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.ink)
            .scaleEffect(configuration.isPressed || held ? pressedScale : 1)
            // In fast (0.12s) so the touch lands at once; out on 0.2s, so letting go eases.
            .animation(configuration.isPressed ? .spring(duration: 0.12, bounce: 0)
                                               : .spring(duration: 0.2, bounce: 0),
                       value: configuration.isPressed)
    }
}


extension String {
    /// The first letter in capitals, the rest as it is ("lambent" → "Lambent"). For showing a
    /// word on cards and its page; the word is stored and spoken as saved.
    var capitalizedFirst: String { prefix(1).uppercased() + dropFirst() }
}
