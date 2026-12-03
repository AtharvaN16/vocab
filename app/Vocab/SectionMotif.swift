import SwiftUI

/// The small mark before each section's label on the word page, and on the menu's two
/// built-in tiles. Each one is drawn from what it means, in its own colour family, filled
/// with a gradient:
/// - Definitions: a starburst, a light shone on the word.
/// - Examples: a pair of quote marks.
/// - Synonyms: twin diamonds, one sliding out from behind the other.
/// - Antonyms: two half discs turned back to back.
/// - Origin: one disc above two, nothing joining them: one word gave rise to two (lineage).
/// - All words: a three-by-three grid of squares, tones running in diagonals: everything.
/// - Favorites: a heart drawn in squares, tones running in diagonals like All words' grid, in
///   rose. (The same heart sits on a favorited card in ink: `CardHeart`, `inkHeart`.)
///
/// The first time it comes into view it builds in (each shape slides, spins or pops into place
/// out of a blur, 0.6 s), then a slow loop runs (the starburst turns, the others drift a point
/// or two) while it stays on screen. On the word page that build-in plays once per section per
/// visit: coming back to a section, its motif just fades from the grey silhouette into colour
/// (0.2 s). With Reduce Motion it only fades, and doesn't loop. Shapes are on a 48-unit grid, scaled to `size`.
extension EnvironmentValues {
    /// The word page sets this on each section: true for the current one. Its motifs are in
    /// colour only while it's true. Elsewhere (nil) a motif colours in once, when it first
    /// scrolls into view.
    @Entry var motifActive: Bool? = nil
    /// The word page sets this on the first section as it lands there from its copy after the
    /// last: the copy's motif has just played its entrance, so this one comes in already
    /// settled and the jump between the two stays invisible.
    @Entry var motifSkipEntrance = false
    /// True where a motif stands in for one already seen (the word page's copy of its first
    /// section after the last): it never builds in, only fades into colour, and holds still,
    /// so the jump to the real one lands on a motif at rest, as the real one is.
    @Entry var motifStandIn = false
}

struct SectionMotif: View {
    enum Kind { case definitions, examples, synonyms, antonyms, origin, allWords, favorites, collections }

    let kind: Kind
    var size: CGFloat = 34
    /// Edit mode: the motif steps back to a flat silhouette in the faintest ink.
    var grey = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// In colour: on while its section is in view (on the word page: current).
    @State private var shown = false
    /// Set the first time it comes into colour. Before that its pieces wait in their build-in
    /// pose (moved, turned, shrunk, blurred); after, they stay at rest and only fade.
    @State private var played = false
    /// The change under way is the full build-in rather than the fade.
    @State private var building = false
    /// The slow loop: on while the motif is on screen and in colour.
    @State private var idle = false
    /// When the loop would have started had it never paused. The loop is worked out from the
    /// time since, frame by frame, rather than run as a repeating animation: SwiftUI never
    /// takes a repeating animation off a view, so every start stacked one more turn on top and
    /// the starburst spun faster each time its section came back.
    @State private var idleSince = Date.now
    /// How far the loop had got when it last stopped. It holds there (the starburst doesn't
    /// snap back as its colour fades out) and carries on from there when uncovered; it goes back
    /// to the start only while the motif is grey, out of sight.
    @State private var pausedAt: Double = 0
    /// Inside the scroll view's visible area (60% of it showing).
    @State private var visible = false
    /// The wait between the entrance settling and the loop starting; cancelled by anything
    /// that stops the loop, so a late start can't switch it back on off screen.
    @State private var idleStart: Task<Void, Never>?
    /// Fogged under an overlay or sheet, or under a full-screen page.
    @Environment(\.pageObscured) private var obscured
    /// On the word page, whether this motif's section is the current one (`motifActive`).
    @Environment(\.motifActive) private var active
    @Environment(\.motifSkipEntrance) private var skipEntrance
    @Environment(\.motifStandIn) private var standIn

    /// The loop only runs where it can be seen: in view, not fogged, in colour, and on the word
    /// page only in the current section.
    private var mayLoop: Bool { visible && !obscured && !grey && !reduceMotion && !standIn && active != false }

    var body: some View {
        ZStack(alignment: .topLeading) {
            // A grey silhouette holds the motif's place until it comes into view, so the
            // label never sits beside an empty gap; it fades as the colour arrives.
            Ghost(kind: kind)
                .fill(Color.ink)
                .opacity(shown ? 0 : Self.ghostOpacity)
                .animation(colourIn(), value: shown)
            TimelineView(.animation(paused: !idle)) { context in
                ZStack(alignment: .topLeading) {
                    shapes(idle ? max(0, context.date.timeIntervalSince(idleSince)) : pausedAt)
                }
            }
                .frame(width: 48, height: 48, alignment: .topLeading)
                .compositingGroup()
                .blur(radius: played ? 0 : 3)
                .animation(poseIn(), value: played)
                .opacity(grey ? 0 : 1)
            // Crossfades with the colour as edit mode comes and goes.
            Ghost(kind: kind)
                .fill(Color.ink5)
                .opacity(grey ? 1 : 0)
        }
        .frame(width: 48, height: 48, alignment: .topLeading)
        .scaleEffect(size / 48, anchor: .topLeading)
        .frame(width: size, height: size, alignment: .topLeading)
        // Where the motif sits is its label's business. Without this, an entrance that starts
        // while its card is moving (the motif scrolls into view mid-move) carried the motif's
        // position on its own 0.6 s spring, and it trailed behind the card.
        .geometryGroup()
            .onScrollVisibilityChange(threshold: 0.6) { isVisible in
                visible = isVisible
                if isVisible { if active != false { appear() } } else if shown { stopIdle() }
            }
            // On the word page the colour follows the current section: it comes in each time its
            // section becomes current (built in the first time, faded in after), and fades back
            // to the grey silhouette when the page moves on.
            .onChange(of: active) { _, now in
                guard let now else { return }
                if now {
                    if visible { appear() }
                } else {
                    building = false
                    stopIdle()
                    shown = false
                }
            }
            // Fogged or greyed out (edit mode), the loop stops; uncovered, it picks up again.
            .onChange(of: mayLoop) { _, may in
                if may { startIdle() } else { stopIdle() }
            }
            .onDisappear {
                visible = false
                stopIdle()
            }
            .accessibilityHidden(true)
    }

    // MARK: Motion

    /// The first entrance, in full.
    private static let buildIn = Animation.spring(duration: 0.6, bounce: 0)
    /// Grey to colour (and back) every later time: a fade only, on the same spring, shortened.
    private static let fade = Animation.spring(duration: 0.2, bounce: 0)
    /// The silhouette's strength: about the ink of a faint placeholder, never read as content.
    private static let ghostOpacity = 0.1
    /// One leg of a drift (out, or back), in seconds.
    private static let driftLeg = 3.2
    /// The starburst's turn: once round every 30 s, in degrees a second.
    private static let spinSpeed = 360.0 / 30

    /// How far along a drift is `t` seconds into the loop: 0 at rest, easing out to 1 and back
    /// again every leg, starting `delay` seconds late.
    private static func sway(_ t: Double, delay: Double = 0) -> Double {
        let legs = max(0, t - delay) / driftLeg
        let along = legs.truncatingRemainder(dividingBy: 2)
        return (1 - cos(.pi * min(along, 2 - along))) / 2
    }

    /// The colour's curve for this change, held back by `delay` in the build-in.
    private func colourIn(_ delay: Double = 0) -> Animation {
        building ? Self.buildIn.delay(delay) : Self.fade
    }

    /// The pose's curve: the build-in moves the pieces into place; otherwise they're already
    /// there, or (the first time, without the build-in) jump there while still invisible.
    private func poseIn(_ delay: Double = 0) -> Animation? {
        building ? Self.buildIn.delay(delay) : nil
    }

    private func appear() {
        if !shown {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { pausedAt = 0 }
        }
        building = !played && !standIn && !skipEntrance && !reduceMotion
        if skipEntrance {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                shown = true
                played = true
            }
        } else {
            shown = true
            played = true
        }
        startIdle()
    }

    /// The loop starts once the entrance has settled (or a moment after being uncovered).
    private func startIdle() {
        guard shown, mayLoop, !idle else { return }
        idleStart?.cancel()
        let settle = building ? 0.9 : 0.25
        idleStart = Task { @MainActor in
            try? await Task.sleep(for: .seconds(settle))
            guard !Task.isCancelled, mayLoop else { return }
            idleSince = .now.addingTimeInterval(-pausedAt)
            idle = true
        }
    }

    /// Off screen, fogged or greying out, nothing needs to move: the loop holds where it is.
    private func stopIdle() {
        idleStart?.cancel()
        idleStart = nil
        guard idle else { return }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            pausedAt = max(0, Date.now.timeIntervalSince(idleSince))
            idle = false
        }
    }

    /// One piece: built in from `from` (offset), staggered by `delay`, or faded in; then it
    /// drifts by `drift` while the motif idles (`t` seconds into the loop).
    private func enter(_ v: some View, from: CGSize, delay: Double = 0, drift: CGSize = .zero, driftDelay: Double = 0, at t: Double) -> some View {
        let sway = Self.sway(t, delay: driftDelay)
        return v.offset(x: played ? 0 : from.width, y: played ? 0 : from.height)
            .animation(poseIn(delay), value: played)
            .opacity(shown ? 1 : 0)
            .animation(colourIn(delay), value: shown)
            .offset(x: drift.width * sway, y: drift.height * sway)
    }

    // MARK: Shapes

    /// The pieces, `t` seconds into the loop (0 at rest).
    @ViewBuilder private func shapes(_ t: Double) -> some View {
        let c = palette
        switch kind {
        case .definitions:
            Starburst().fill(c.deep)
                .rotationEffect(.degrees((t * Self.spinSpeed).truncatingRemainder(dividingBy: 360)))
                .rotationEffect(.degrees(played ? 0 : -120))
                .scaleEffect(played ? 1 : 0.4)
                .animation(building ? Self.buildIn.speed(0.75) : nil, value: played)
                .opacity(shown ? 1 : 0)
                .animation(building ? Self.buildIn.speed(0.75) : Self.fade, value: shown)
        case .examples:
            ForEach(0..<2, id: \.self) { k in
                enter(QuoteMark(x: k == 0 ? 7 : 26).fill(k == 0 ? c.deep : c.middle),
                      from: CGSize(width: -10, height: 0), delay: Double(k) * 0.09,
                      drift: CGSize(width: 0, height: -1.6), driftDelay: Double(k) * 0.3, at: t)
            }
        case .synonyms:
            enter(Diamond(x: 4).fill(c.deep), from: .zero, drift: CGSize(width: -1.6, height: 0), at: t)
            enter(Diamond(x: 20).fill(c.middle).blendMode(scheme == .dark ? .screen : .multiply),
                  from: CGSize(width: -12, height: 0), delay: 0.12, drift: CGSize(width: 1.6, height: 0), at: t)
        case .antonyms:
            enter(HalfDisc(left: true).fill(c.deep), from: CGSize(width: 4, height: 0), drift: CGSize(width: -1.6, height: 0), at: t)
            enter(HalfDisc(left: false).fill(c.light), from: CGSize(width: -4, height: 0), drift: CGSize(width: 1.6, height: 0), at: t)
        case .origin:
            // The parent drops in; its two descendants pop up from their centres after it,
            // and one of them bobs a point while the motif idles.
            enter(Dot.parent.fill(c.deep), from: CGSize(width: 0, height: -8), at: t)
            ForEach(0..<2, id: \.self) { k in
                let dot = Dot.children[k]
                let delay = 0.1 + Double(k) * 0.04
                dot.fill(c.middle)
                    .scaleEffect(played ? 1 : 0.2, anchor: dot.anchor)
                    .animation(poseIn(delay), value: played)
                    .opacity(shown ? 1 : 0)
                    .animation(colourIn(delay), value: shown)
                    .offset(y: k == 1 ? -Self.sway(t) : 0)
            }
        case .allWords:
            // Each square pops up from its own centre, from the top-left corner outward; the
            // last one breathes while the rest hold still.
            ForEach(0..<9, id: \.self) { k in
                let row = k / 3, column = k % 3
                let centre = UnitPoint(x: GridSquare.centre(column) / 48, y: GridSquare.centre(row) / 48)
                let delay = Double(row + column) * 0.05
                GridSquare(row: row, column: column).fill([c.deep, c.middle, c.light][(row + column) % 3])
                    .scaleEffect(played ? 1 : 0.5, anchor: centre)
                    .animation(poseIn(delay), value: played)
                    .opacity(shown ? 1 : 0)
                    .animation(colourIn(delay), value: shown)
                    .scaleEffect(k == 8 ? 1 - 0.2 * Self.sway(t) : 1, anchor: centre)
            }
        case .favorites:
            // As All words: each square pops from its own centre, top-left corner outward, and
            // the point at the bottom breathes.
            ForEach(HeartCell.cells, id: \.self) { cell in
                let (row, column) = (cell / 5, cell % 5)
                let centre = UnitPoint(x: HeartCell.centre(column) / 48, y: HeartCell.centre(row) / 48)
                let delay = Double(row + column) * 0.04
                HeartCell(row: row, column: column).fill([c.deep, c.middle, c.light][(row + column) % 3])
                    .scaleEffect(played ? 1 : 0.5, anchor: centre)
                    .animation(poseIn(delay), value: played)
                    .opacity(shown ? 1 : 0)
                    .animation(colourIn(delay), value: shown)
                    .scaleEffect(row == 4 ? 1 - 0.2 * Self.sway(t) : 1, anchor: centre)
            }
        case .collections:
            // The back square is there first; the front one slides out from under it, down
            // and right, and drifts a point along that diagonal while the motif idles.
            enter(MotifSquare(origin: 9).fill(c.light), from: .zero, at: t)
            enter(MotifSquare(origin: 19).fill(c.deep).blendMode(scheme == .dark ? .screen : .multiply),
                  from: CGSize(width: -10, height: -10), delay: 0.08, drift: CGSize(width: 1.2, height: 1.2), at: t)
        }
    }

    // MARK: Colour

    /// Three sweeps per family, each from its light tone to a deeper one, top-left to bottom-right.
    private struct Fills { let deep, middle, light: LinearGradient }

    /// (light, middle, deep) as 0xRRGGBB for dark mode, where each is lifted toward white.
    /// These pale tones glow on black but vanish on the light card grey (amber and mint's
    /// light ends were about 1:1 against it), so light mode has its own set below.
    private var darkTones: (UInt32, UInt32, UInt32) {
        switch kind {
        case .definitions: (0xA9C6FF, 0x6F8DF5, 0x3A4ED2) // ultramarine
        case .examples: (0xFFDDA0, 0xF2B04F, 0xD9801A)    // amber
        case .synonyms: (0xBDEED2, 0x6CC99D, 0x2A9068)    // mint
        case .antonyms: (0xFFC2C6, 0xEE5A66, 0xB71C33)    // crimson
        case .origin: (0xFFD6C2, 0xE2906A, 0xB0582F)      // clay
        case .allWords: (0xFFE6A3, 0xF1C449, 0xC99312)    // gold
        case .favorites: (0xFFC8D8, 0xF47E9E, 0xC83E69)   // rose
        case .collections: (0x7A7A7A, 0xB9B9B9, 0xF5F5F5) // ink: drawn from `inkHeart`, see `palette`
        }
    }

    /// Light mode, each a step or two deeper so the whole mark reads on the card grey: the
    /// light ends sit near 2:1 against it, the deep ends 4:1 or more.
    private var lightTones: (UInt32, UInt32, UInt32) {
        switch kind {
        case .definitions: (0x7D98F6, 0x4466E6, 0x2C3BC0) // ultramarine
        case .examples: (0xF0A23A, 0xD9801A, 0xA85A0C)    // amber
        case .synonyms: (0x4FB888, 0x2A9068, 0x16674A)    // mint
        case .antonyms: (0xF07580, 0xD3313F, 0x99142A)    // crimson
        case .origin: (0xE49A76, 0xBC643A, 0x86401C)      // clay
        case .allWords: (0xEDC046, 0xC99512, 0x8F6500)    // gold
        case .favorites: (0xF28AA8, 0xDA4F78, 0xA62653)   // rose
        case .collections: (0x858585, 0x4A4A4A, 0x121212) // ink: drawn from `inkHeart`, see `palette`
        }
    }

    private var palette: Fills {
        let dark = scheme == .dark
        // Collections (the menu's row) is in ink, the card heart's greys, among the menu's grey symbols.
        if kind == .collections {
            let ink = Self.inkHeart(dark: dark)
            return Fills(deep: ink.deep, middle: ink.middle, light: ink.light)
        }
        func sweep(_ from: Color, _ to: Color) -> LinearGradient {
            LinearGradient(colors: [from, to], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        if dark {
            let (a, m, b) = darkTones
            let light = Self.color(a, lift: 0.15)
            let middle = Self.color(m, lift: 0.12)
            let deep = Self.color(b, lift: 0.25)
            return Fills(deep: sweep(light, deep), middle: sweep(light, middle), light: sweep(.white, light))
        }
        let (a, m, b) = lightTones
        let light = Self.color(a, lift: 0), middle = Self.color(m, lift: 0), deep = Self.color(b, lift: 0)
        // The paler half (antonyms) starts from a tint, not white: white is barely off the card.
        let pale = Self.color(a, lift: 0.45)
        return Fills(deep: sweep(light, deep), middle: sweep(light, middle), light: sweep(pale, light))
    }

    /// The squares heart's ink: greys running to the text colour. Light mode's palest grey sits
    /// well below the card (#e4e4e4) so every square holds; dark mode runs up to near white.
    static func inkHeart(dark: Bool) -> (deep: LinearGradient, middle: LinearGradient, light: LinearGradient) {
        func sweep(_ from: UInt32, _ to: UInt32) -> LinearGradient {
            LinearGradient(colors: [color(from, lift: 0), color(to, lift: 0)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return dark
            ? (sweep(0x7A7A7A, 0xF5F5F5), sweep(0x7A7A7A, 0xB9B9B9), sweep(0x5C5C5C, 0x7A7A7A))
            : (sweep(0x858585, 0x121212), sweep(0x858585, 0x4A4A4A), sweep(0xA3A3A3, 0x858585))
    }

    private static func color(_ v: UInt32, lift: Double) -> Color {
        func ch(_ s: UInt32) -> Double {
            let x = Double(v >> s & 0xFF) / 255
            return x + (1 - x) * lift
        }
        return Color(red: ch(16), green: ch(8), blue: ch(0))
    }
}

// MARK: - Shapes on the 48-unit grid

/// Every piece of a motif at rest, as one shape: the placeholder silhouette.
nonisolated private struct Ghost: Shape {
    let kind: SectionMotif.Kind
    func path(in r: CGRect) -> Path {
        var p = Path()
        switch kind {
        case .definitions: p.addPath(Starburst().path(in: r))
        case .examples: [7, 26].forEach { p.addPath(QuoteMark(x: $0).path(in: r)) }
        case .synonyms: [4, 20].forEach { p.addPath(Diamond(x: $0).path(in: r)) }
        case .antonyms: [true, false].forEach { p.addPath(HalfDisc(left: $0).path(in: r)) }
        case .origin: ([Dot.parent] + Dot.children).forEach { p.addPath($0.path(in: r)) }
        case .allWords: (0..<9).forEach { p.addPath(GridSquare(row: $0 / 3, column: $0 % 3).path(in: r)) }
        case .favorites: HeartCell.cells.forEach { p.addPath(HeartCell(row: $0 / 5, column: $0 % 5).path(in: r)) }
        case .collections: [9, 19].forEach { p.addPath(MotifSquare(origin: $0).path(in: r)) }
        }
        return p
    }
}

/// Eight points, outer radius 21, inner 13.5, centred.
nonisolated private struct Starburst: Shape {
    func path(in _: CGRect) -> Path {
        Path { p in
            for k in 0..<16 {
                let a = Double.pi * Double(k) / 8 - .pi / 2
                let r: Double = k.isMultiple(of: 2) ? 21 : 13.5
                let pt = CGPoint(x: 24 + cos(a) * r, y: 24 + sin(a) * r)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
    }
}

/// A tall block with its top-left corner rounded into a quarter circle: one quote mark.
nonisolated private struct QuoteMark: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 23))
            p.addArc(center: CGPoint(x: x + 15, y: 23), radius: 15,
                     startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: x + 15, y: 40))
            p.addLine(to: CGPoint(x: x, y: 40))
            p.closeSubpath()
        }
    }
}

/// A diamond 24 wide and 30 tall, its left point at `x`.
nonisolated private struct Diamond: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 24))
            p.addLine(to: CGPoint(x: x + 12, y: 9))
            p.addLine(to: CGPoint(x: x + 24, y: 24))
            p.addLine(to: CGPoint(x: x + 12, y: 39))
            p.closeSubpath()
        }
    }
}

/// Half of a 15-radius disc, its flat side facing the middle, 3 units from its twin.
nonisolated private struct HalfDisc: Shape {
    let left: Bool
    func path(in _: CGRect) -> Path {
        Path { p in
            let cx: CGFloat = left ? 22.5 : 25.5
            p.move(to: CGPoint(x: cx, y: 9))
            p.addArc(center: CGPoint(x: cx, y: 24), radius: 15,
                     startAngle: .degrees(270), endAngle: .degrees(90), clockwise: left)
            p.closeSubpath()
        }
    }
}

/// One of nine 11-unit squares in a three-by-three grid, 2 units apart, centred.
nonisolated private struct GridSquare: Shape {
    let row: Int, column: Int
    static func centre(_ i: Int) -> CGFloat { 11 + CGFloat(i) * 13 }
    func path(in _: CGRect) -> Path {
        Path(CGRect(x: Self.centre(column) - 5.5, y: Self.centre(row) - 5.5, width: 11, height: 11))
    }
}

/// One of Collections' two 20-unit squares, its top-left corner at (`origin`, `origin`): the
/// pair overlap by a quarter, 9–39 like the other motifs.
nonisolated private struct MotifSquare: Shape {
    let origin: CGFloat
    func path(in _: CGRect) -> Path {
        Path(CGRect(x: origin, y: origin, width: 20, height: 20))
    }
}

/// One square of the favorites heart: a 5 × 5 grid (8.4-unit steps, 7.2-unit squares, centred)
/// with the heart's 16 cells filled.
nonisolated struct HeartCell: Shape {
    let row: Int, column: Int
    /// The filled cells, as row × 5 + column: .X.X. / XXXXX / XXXXX / .XXX. / ..X..
    static let cells = [1, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 18, 22]
    static func centre(_ i: Int) -> CGFloat { 7.8 + CGFloat(i) * 8.4 }
    func path(in _: CGRect) -> Path {
        Path(CGRect(x: Self.centre(column) - 3.6, y: Self.centre(row) - 3.6, width: 7.2, height: 7.2))
    }
}

/// One of Origin's three discs, radius 8.5, a unit and a half apart: one centred above, two below.
nonisolated private struct Dot: Shape {
    let x: CGFloat, y: CGFloat
    static let parent = Dot(x: 24, y: 15.75)
    static let children = [Dot(x: 14.75, y: 32.25), Dot(x: 33.25, y: 32.25)]
    var anchor: UnitPoint { UnitPoint(x: x / 48, y: y / 48) }
    func path(in _: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: x - 8.5, y: y - 8.5, width: 17, height: 17))
    }
}
