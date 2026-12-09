import SwiftUI

struct PronunciationLine: View {
    let respelling: Respelling
    let shown: Bool
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepStart = Date.now

    static let fontSize: CGFloat = 20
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

    private func line(lit: Bool) -> some View {
        FlowLayout(spacing: 0, lineSpacing: 2) {
            ForEach(Array(respelling.syllables.enumerated()), id: \.offset) { i, s in
                syllable(s, i, lit: lit)
                    .modifier(WriteIn(shown: shown, index: i, reduceMotion: reduceMotion))
            }
        }
        .font(.system(size: Self.fontSize, weight: .medium))
        .lineLimit(1)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func syllable(_ s: String, _ i: Int, lit: Bool) -> some View {
        let stressed = i == respelling.stressed
        return HStack(spacing: 0) {
            if i > 0 { Text(verbatim: "-").foregroundStyle(lit ? Color.ink : Color.ink3) }
            Text(verbatim: stressed ? s.uppercased() : s)
                .fontWeight(stressed ? .semibold : .medium)
                .foregroundStyle(lit ? Color.ink : stressed ? Color.ink2 : Color.ink3)
        }
    }

    private var shimmerBand: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let band = max(w * 0.5, 60)
            TimelineView(.animation) { ctx in
                let t = ctx.date.timeIntervalSince(sweepStart)
                    .truncatingRemainder(dividingBy: Self.sweep) / Self.sweep
                let e = t * t * (3 - 2 * t)
                LinearGradient(stops: Self.bandStops, startPoint: .leading, endPoint: .trailing)
                    .frame(width: band)
                    .offset(x: -band + (w + band) * e)
            }
            .frame(width: w, height: geo.size.height, alignment: .leading)
        }
    }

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
        return .easeInOut(duration: 0.35).delay(Double(index) * 0.05)
    }
}
