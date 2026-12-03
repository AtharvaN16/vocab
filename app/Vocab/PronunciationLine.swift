import SwiftUI

/// The word's respelling under it on the word page ("loh-KWAY-shuhs"), shown while the word
/// plays and for a few seconds after. Syllables are joined by hyphens at 20 pt medium in
/// `.ink3`; the stressed one is in capitals, semibold, in `.ink2`.
///
/// It's written in: syllable by syllable, in the order they're spoken, each comes into focus
/// from a 5 pt blur and 6 pt below on a soft spring, 70 ms apart, so the line arrives about as
/// fast as the voice says the word. It leaves the way it came, left to right, back down into
/// the blur. While the voice speaks, a soft band of full ink sweeps across it. With Reduce
/// Motion it fades in and out whole, with no sweep.
struct PronunciationLine: View {
    let respelling: Respelling
    let shown: Bool
    /// The voice is speaking: the shimmer runs.
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// When the current sweep began, so each play starts its sweep from the left.
    @State private var sweepStart = Date.now

    static let fontSize: CGFloat = 20
    /// One pass of the shimmer across the line.
    private static let sweep = 0.9

    var body: some View {
        line(lit: false)
            .overlay {
                if playing && !reduceMotion {
                    line(lit: true)
                        .mask { shimmerBand }
                        .transition(.opacity.animation(.easeOut(duration: 0.3)))
                }
            }
            .onChange(of: playing) { _, now in if now { sweepStart = .now } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Pronunciation")
            .accessibilityValue(respelling.text)
            .accessibilityHidden(!shown)
    }

    /// The respelling, at rest in its greys or (`lit`) all in full ink for the shimmer. Both
    /// copies write in and out together.
    private func line(lit: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(respelling.syllables.enumerated()), id: \.offset) { i, s in
                syllable(s, i, lit: lit)
                    .modifier(WriteIn(shown: shown, index: i, reduceMotion: reduceMotion))
            }
        }
        .font(.system(size: Self.fontSize, weight: .medium))
        .lineLimit(1)
        .fixedSize()
    }

    /// The syllable with the hyphen before it, so each arrives as one piece.
    private func syllable(_ s: String, _ i: Int, lit: Bool) -> some View {
        let stressed = i == respelling.stressed
        return HStack(spacing: 0) {
            if i > 0 { Text(verbatim: "-").foregroundStyle(lit ? Color.ink : Color.ink3) }
            Text(verbatim: stressed ? s.uppercased() : s)
                .fontWeight(stressed ? .semibold : .medium)
                .foregroundStyle(lit ? Color.ink : stressed ? Color.ink2 : Color.ink3)
        }
    }

    /// A band half the line wide, eased in and out at its edges (never quite opaque in the
    /// middle), travelling from wholly off the left to wholly off the right, then again.
    private var shimmerBand: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let band = max(w * 0.5, 60)
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSince(sweepStart)
                    .truncatingRemainder(dividingBy: Self.sweep) / Self.sweep
                // Eased, so it gathers pace across the line and slows as it leaves.
                let e = t * t * (3 - 2 * t)
                LinearGradient(stops: Self.bandStops, startPoint: .leading, endPoint: .trailing)
                    .frame(width: band)
                    .offset(x: -band + (w + band) * e)
            }
            .frame(width: w, height: geo.size.height, alignment: .leading)
        }
    }

    /// Smoothstep from clear to 85% and back.
    private static let bandStops: [Gradient.Stop] = {
        let n = 8
        return (0...(2 * n)).map { k in
            let x = Double(k) / Double(2 * n)
            let u = 1 - abs(x * 2 - 1)
            let a = u * u * (3 - 2 * u) * 0.85
            return .init(color: .black.opacity(a), location: x)
        }
    }()
}

/// One syllable's arrival and leaving: up out of a blur, and back down into it, staggered
/// left to right by its place in the word.
private struct WriteIn: ViewModifier {
    let shown: Bool
    let index: Int
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 5)
            .offset(y: shown || reduceMotion ? 0 : 6)
            .animation(animation, value: shown)
    }

    private var animation: Animation {
        if reduceMotion { return .easeOut(duration: shown ? 0.2 : 0.3) }
        if shown { return .spring(duration: 0.45, bounce: 0).delay(Double(index) * 0.07) }
        // Leaving is unhurried and unasked-for, so it eases both ways rather than springing.
        return .easeInOut(duration: 0.35).delay(Double(index) * 0.05)
    }
}
