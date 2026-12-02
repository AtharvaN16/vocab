import SwiftUI

/// The small mark before each section's label on the word page. Each one is drawn from what
/// its section means, in its own colour family, filled with a gradient:
/// - Definitions: a starburst, a light shone on the word.
/// - Examples: a pair of quote marks.
/// - Synonyms: twin diamonds, one sliding out from behind the other.
/// - Antonyms: two half discs turned back to back.
///
/// It plays a short entrance the first time its section scrolls into view, then a slow loop
/// (the starburst turns, the others drift a point or two) while it stays on screen. With
/// Reduce Motion it is still. Shapes are on a 48-unit grid, scaled to `size`.
struct SectionMotif: View {
    enum Kind { case definitions, examples, synonyms, antonyms }

    let kind: Kind
    var size: CGFloat = 34
    /// Edit mode: the motif steps back to a flat silhouette in the faintest ink.
    var grey = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Set once, when the section first comes into view.
    @State private var shown = false
    /// The slow loop: on while the motif is on screen, off (without animating) when it leaves.
    @State private var idle = false

    var body: some View {
        ZStack(alignment: .topLeading) {
            // A grey silhouette holds the motif's place until it comes into view, so the
            // label never sits beside an empty gap; it fades as the colour arrives.
            Ghost(kind: kind)
                .fill(Color.ink)
                .opacity(shown ? 0 : Self.ghostOpacity)
                .animation(Self.entrance, value: shown)
            ZStack(alignment: .topLeading) { shapes }
                .frame(width: 48, height: 48, alignment: .topLeading)
                .compositingGroup()
                .blur(radius: shown ? 0 : 3)
                .animation(Self.entrance, value: shown)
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
            .onScrollVisibilityChange(threshold: 0.6) { visible in
                if visible { appear() } else if shown { stopIdle() }
            }
            .onDisappear { stopIdle() }
            .accessibilityHidden(true)
    }

    // MARK: Motion

    private static let entrance = Animation.spring(duration: 0.6, bounce: 0)
    /// The silhouette's strength: about the ink of a faint placeholder, never read as content.
    private static let ghostOpacity = 0.1
    private static let drift = Animation.easeInOut(duration: 3.2).repeatForever(autoreverses: true)
    private static let spin = Animation.linear(duration: 30).repeatForever(autoreverses: false)

    private func appear() {
        guard !reduceMotion else {
            shown = true
            return
        }
        shown = true
        // The loop starts once the entrance has settled.
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.9))
            idle = true
        }
    }

    /// Off screen nothing needs to move; drop the loop without animating back.
    private func stopIdle() {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { idle = false }
    }

    /// Entrance for one piece: from `from` (offset), transparent, to rest; staggered by `delay`.
    private func enter(_ v: some View, from: CGSize, delay: Double = 0, drift: CGSize = .zero, driftDelay: Double = 0) -> some View {
        v.offset(x: (shown ? 0 : from.width), y: (shown ? 0 : from.height))
            .opacity(shown ? 1 : 0)
            .animation(Self.entrance.delay(delay), value: shown)
            .offset(x: idle ? drift.width : 0, y: idle ? drift.height : 0)
            .animation(Self.drift.delay(driftDelay), value: idle)
    }

    // MARK: Shapes

    @ViewBuilder private var shapes: some View {
        let c = palette
        switch kind {
        case .definitions:
            Starburst().fill(c.deep)
                .rotationEffect(.degrees(idle ? 360 : 0))
                .animation(Self.spin, value: idle)
                .rotationEffect(.degrees(shown ? 0 : -120))
                .scaleEffect(shown ? 1 : 0.4)
                .opacity(shown ? 1 : 0)
                .animation(Self.entrance.speed(0.75), value: shown)
        case .examples:
            ForEach(0..<2, id: \.self) { k in
                enter(QuoteMark(x: k == 0 ? 7 : 26).fill(k == 0 ? c.deep : c.middle),
                      from: CGSize(width: -10, height: 0), delay: Double(k) * 0.09,
                      drift: CGSize(width: 0, height: -1.6), driftDelay: Double(k) * 0.3)
            }
        case .synonyms:
            enter(Diamond(x: 4).fill(c.deep), from: .zero, drift: CGSize(width: -1.6, height: 0))
            enter(Diamond(x: 20).fill(c.middle).blendMode(scheme == .dark ? .screen : .multiply),
                  from: CGSize(width: -12, height: 0), delay: 0.12, drift: CGSize(width: 1.6, height: 0))
        case .antonyms:
            enter(HalfDisc(left: true).fill(c.deep), from: CGSize(width: 4, height: 0), drift: CGSize(width: -1.6, height: 0))
            enter(HalfDisc(left: false).fill(c.light), from: CGSize(width: -4, height: 0), drift: CGSize(width: 1.6, height: 0))
        }
    }

    // MARK: Colour

    /// Three sweeps per family, each from its light tone to a deeper one, top-left to bottom-right.
    private struct Fills { let deep, middle, light: LinearGradient }

    /// (light, middle, deep) as 0xRRGGBB, light-mode values. Dark mode lifts each toward white.
    private var tones: (UInt32, UInt32, UInt32) {
        switch kind {
        case .definitions: (0xA9C6FF, 0x6F8DF5, 0x3A4ED2) // ultramarine
        case .examples: (0xFFDDA0, 0xF2B04F, 0xD9801A)    // amber
        case .synonyms: (0xBDEED2, 0x6CC99D, 0x2A9068)    // mint
        case .antonyms: (0xFFC2C6, 0xEE5A66, 0xB71C33)    // crimson
        }
    }

    private var palette: Fills {
        let dark = scheme == .dark
        let (a, m, b) = tones
        let light = Self.color(a, lift: dark ? 0.15 : 0)
        let middle = Self.color(m, lift: dark ? 0.12 : 0)
        let deep = Self.color(b, lift: dark ? 0.25 : 0)
        func sweep(_ from: Color, _ to: Color) -> LinearGradient {
            LinearGradient(colors: [from, to], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return Fills(deep: sweep(light, deep), middle: sweep(light, middle), light: sweep(.white, light))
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
