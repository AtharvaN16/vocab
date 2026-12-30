import AppIntents
import SwiftUI

struct QuickFace: Equatable {
    var word = ""
    var text = ""
    var renamed = false
    var bars = false
    var faint = false
    var shown = false
}

struct QuickCard: View {
    let face: QuickFace
    var still = UIAccessibility.isReduceMotionEnabled

    private static let pitch: CGFloat = 33
    private static let bars: [CGFloat] = [280, 253, 192]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            header
            ZStack(alignment: .topLeading) {
                waiting
                LinesInTurn(text: face.text, shown: face.shown, lead: face.renamed ? 0.08 : 0, still: still)
            }
            .frame(minHeight: face.bars ? Self.pitch * CGFloat(Self.bars.count) : nil, alignment: .topLeading)
        }
        .padding(.horizontal, 14)
        .padding(.top, 5)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var header: some View {
        HStack(spacing: 9) {
            if let icon = UIImage(named: "AppIcon60x60") {
                Image(uiImage: icon)
                    .resizable()
                    .frame(width: 28, height: 28)
                    .clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                    .accessibilityHidden(true)
            }
            Text(face.word)
                .font(.system(size: 20, weight: Theme.titleWeight))
                .tracking(-0.5)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.opacity)
                .animation(.strongEaseOut(0.25), value: face.word)
            Spacer(minLength: 9)
            Button(intent: OpenInRuneIntent()) {
                Image(systemName: "arrow.up.forward")
                    .font(.system(size: 14, weight: Theme.glyphWeight))
                    .foregroundStyle(.primary)
                    .frame(width: 36, height: 36)
                    .background(.primary.opacity(0.12), in: Circle())
                    .contentShape(Circle().inset(by: -4))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open in Rune")
        }
        .frame(height: 28)
    }

    private var waiting: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Self.bars.indices, id: \.self) { i in
                Capsule()
                    .fill(.primary.opacity(0.13))
                    .frame(width: Self.bars[i], height: 17)
                    .frame(height: Self.pitch)
                    .opacity(face.bars ? (face.faint && !still ? 0.58 : 1) : 0)
                    .animation(barMotion(i), value: face.bars)
                    .animation(.easeInOut(duration: 1.1), value: face.faint)
            }
        }
        .frame(height: face.bars ? nil : 0, alignment: .top)
        .accessibilityHidden(true)
    }

    private func barMotion(_ i: Int) -> Animation {
        face.bars ? .smoothStep(0.3) : .strongEaseOut(0.26).delay(still ? 0 : LinesInTurn.steps[i])
    }
}

struct LinesInTurn: View {
    let text: String
    let shown: Bool
    let lead: Double
    let still: Bool

    static let steps = [0, 0.06, 0.11, 0.15, 0.18, 0.2, 0.22, 0.24, 0.26, 0.28]

    private var size: CGFloat { text.count > 150 ? 20 : text.count > 100 ? 24 : 28 }

    var body: some View {
        let pitch = UIFont.systemFont(ofSize: size, weight: .semibold).lineHeight
        ZStack(alignment: .topLeading) {
            ForEach(Self.steps.indices, id: \.self) { i in
                line
                    .mask(alignment: .topLeading) {
                        Rectangle().frame(height: pitch).offset(y: pitch * CGFloat(i))
                    }
                    .blur(radius: shown || still ? 0 : 6)
                    .offset(y: shown || still ? 0 : 8)
                    .opacity(shown ? 1 : 0)
                    .animation(motion(i), value: shown)
                    .accessibilityHidden(i > 0)
            }
        }
    }

    private var line: some View {
        Text(text)
            .font(.system(size: size, weight: .semibold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.primary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func motion(_ i: Int) -> Animation {
        guard shown else { return .strongEaseOut(0.16) }
        return still ? .strongEaseOut(0.2) : .strongEaseOut(0.45).delay(lead + Self.steps[i])
    }
}
