import SwiftUI

struct PronunciationLine: View {
    let respelling: Respelling
    let shown: Bool
    let playing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var sweepStart = Date.now

    static let fontSize: CGFloat = 20

    var body: some View {
        line(lit: false)
            .overlay {
                if playing && !reduceMotion {
                    line(lit: true)
                        .mask {
                            TimelineView(.animation) { ctx in
                                Rectangle().fill(AIPacing.shimmer(since: ctx.date.timeIntervalSince(sweepStart),
                                                                  base: .clear, peak: .black, pace: .voice))
                            }
                        }
                        .transition(.opacity.animation(.strongEaseOut(0.3)))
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
            if i > 0 { Text(verbatim: "-").foregroundStyle(lit ? Theme.aiShimmerPeak : Color.ink3) }
            Text(verbatim: stressed ? s.uppercased() : s)
                .fontWeight(stressed ? .semibold : .medium)
                .foregroundStyle(lit ? Theme.aiShimmerPeak : stressed ? Color.ink2 : Color.ink3)
        }
    }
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
