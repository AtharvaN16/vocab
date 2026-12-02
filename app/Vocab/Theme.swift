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
    nonisolated static func solidTint(_ tint: UIColor, opacity: CGFloat) -> Color {
        Color(uiColor: UIColor { traits in
            let base = traits.userInterfaceStyle == .dark ? pageDark : pageLight
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
            tint.resolvedColor(with: traits).getRed(&r, green: &g, blue: &b, alpha: &a)
            func over(_ c: CGFloat) -> CGFloat { base + (c - base) * opacity * a }
            return UIColor(red: over(r), green: over(g), blue: over(b), alpha: 1)
        })
    }

    /// Nonisolated: UIKit resolves the provider on whatever thread renders, including
    /// SwiftUI's async renderer during animations. A main-actor closure traps there.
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

/// A user collection's colour: bright, saturated hues, shown as a `CollectionDot`.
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

/// Two circles, one inside the other: a pale tint of the colour around a large
/// solid dot. The tint is mixed with white, not faded: see-through goes muddy on grey.
struct CollectionDot: View {
    let color: CollectionColor
    var size: CGFloat = 20

    var body: some View {
        ZStack {
            Circle().fill(color.fill.mix(with: .white, by: 0.55))
            Circle().fill(color.fill).padding(size * 0.16)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

enum Speaker {
    static let synth = AVSpeechSynthesizer()
    static func say(_ text: String) {
        let u = AVSpeechUtterance(string: text)
        u.voice = AVSpeechSynthesisVoice(language: "en-GB")
        synth.stopSpeaking(at: .immediate)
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
    /// 0…1: placeholder lines in the definition's place while it is still loading.
    private let loading: Double
    /// 0…1 through the placeholder's shimmer sweep.
    private let shimmer: Double
    /// The word's line width, which sets how far a long word (and so the definition) shrinks.
    @State private var titleWidth: CGFloat = 0

    init(word: Word, heartHeld: Bool = false) {
        self.word = word
        title = ""
        definition = nil
        definitionIn = 1
        self.heartHeld = heartHeld
        loading = 0
        shimmer = 0
    }

    /// The same card for a word that isn't saved yet (Ask's forming card).
    init(title: String, definition: String?, definitionIn: Double = 1,
         loading: Double = 0, shimmer: Double = 0) {
        word = nil
        self.title = title
        self.definition = definition
        self.definitionIn = definitionIn
        heartHeld = false
        self.loading = loading
        self.shimmer = shimmer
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
        VStack(alignment: .leading, spacing: 14) {
            CardTitle(text: text, scale: wordScale)
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { w in
                    if abs(w - titleWidth) > 0.5 { titleWidth = w }
                }
                .padding(.bottom, 6)
            // The placeholder and the definition share the slot, so one crossfades into the other.
            if meaning != nil || loading > 0 {
                ZStack(alignment: .topLeading) {
                    if loading > 0 {
                        DefinitionSkeleton(shimmer: shimmer)
                            .opacity(loading)
                            .transition(.opacity)
                    }
                    if let meaning {
                        Text(meaning.capitalizedFirst)
                            .font(.system(size: definitionSize, weight: .semibold))
                            .tracking(Theme.definitionTracking)
                            .foregroundStyle(.ink3)
                            // Still shrinks to fit the card, never below 22 pt.
                            .minimumScaleFactor(Theme.cardDefinitionSize * Theme.cardDefinitionMinScale / definitionSize)
                            .opacity(definitionIn)
                            .blur(radius: 6 * (1 - definitionIn))
                            .offset(y: 8 * (1 - definitionIn))
                            .transition(.opacity)
                    }
                }
            }
            Spacer(minLength: 0)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            // A large, faint heart in the bottom-right corner, cut off by the card's edge.
            ZStack(alignment: .bottomTrailing) {
                CardSurface()
                if favorite && !heartHeld {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 120))
                        .foregroundStyle(Color.ink.opacity(0.06))
                        .offset(x: 10, y: 32)
                        .transition(.blurReplace)
                        .accessibilityLabel("Favorited")
                }
            }
            .clipShape(Theme.cardShape)
        }
    }
}

/// Three rounded bars where a definition is about to be, set to the definition's line
/// pitch (32 pt bold: ~38 pt lines) so the text lands where the bars were. A soft band of
/// light sweeps across them left to right; with Reduce Motion they hold still.
private struct DefinitionSkeleton: View {
    let shimmer: Double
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
                        LinearGradient(colors: [.clear, Color.ink.opacity(0.07), .clear],
                                       startPoint: .leading, endPoint: .trailing)
                            .frame(width: band, height: geo.size.height)
                            .offset(x: -band + (w + band) * shimmer)
                            .frame(width: w, height: geo.size.height, alignment: .leading)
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
        return lo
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
