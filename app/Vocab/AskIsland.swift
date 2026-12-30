import SwiftUI
import UIKit

struct AskIsland: View {
    let geometry: IslandGeometry
    let inviting: Bool
    let open: Bool
    let word: String
    let peekBottom: CGFloat
    let landed: Int
    let away: Double
    let thinking: Bool
    var lit = false
    var voice: Dictation? = nil
    var inSheet = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage = Stage.rest
    @State private var content = false
    @State private var lamp = false
    @State private var bump = false
    @State private var wordShown = false
    @State private var thinkShown = false
    @State private var listenShown = false
    @State private var contentReady = false
    @State private var thinkAt = Date.distantPast
    @State private var screenWidth: CGFloat = 393
    @State private var swapTask: Task<Void, Never>?
    @State private var landing = false
    @State private var landTask: Task<Void, Never>?

    private enum Stage { case rest, invite, word, thinking, listening }

    private static let lead = "Ask about"
    private static let thinkingLabel = "Thinking"
    private static let sparkle: CGFloat = 14
    private static let notchBottom: CGFloat = 32
    private static let small = UIFont.systemFont(ofSize: 13, weight: .semibold)
    private static let large = UIFont.systemFont(ofSize: 15, weight: .semibold)

    var body: some View {
        let rest = geometry.rest
        let size = frameSize
        ZStack(alignment: .topLeading) {
            if geometry.hasIsland {
                lampGlow(width: size.width)
                    .position(x: rest.midX, y: rest.minY + size.height - 4)
                RoundedRectangle(cornerRadius: min(size.height / 2, 24), style: .continuous)
                    .fill(.black)
                    .frame(width: size.width, height: size.height)
                    .overlay { contentLayer(size) }
                    .position(x: rest.midX, y: rest.minY + size.height / 2)
            } else {
                lampGlow(width: rest.width * 1.4)
                    .position(x: rest.midX, y: Self.notchBottom - 2)
                Text(word)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(white: 0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.shrink)
                    .truncationMode(.middle)
                    .frame(maxWidth: max(0, screenWidth - 2 * Self.cardInset - 32))
                    .position(x: rest.midX, y: (Self.notchBottom + peekBottom) / 2)
                    .opacity(wordShown ? 1 - away : 0)
                    .blur(radius: reduceMotion ? 0 : wordShown ? 3 * away : 3)
                thinkingRow
                    .position(x: rest.midX, y: (Self.notchBottom + peekBottom) / 2)
                    .opacity(thinkShown ? 1 - away : 0)
                    .blur(radius: reduceMotion ? 0 : thinkShown ? 3 * away : 3)
                IslandRipple(voice: voice)
                    .position(x: rest.midX, y: (Self.notchBottom + peekBottom) / 2)
                    .opacity(listenShown ? 1 - away : 0)
                    .blur(radius: reduceMotion ? 0 : listenShown ? 3 * away : 3)
            }
        }
        .ignoresSafeArea()
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { screenWidth = $0 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .statusBarHidden(geometry.hasIsland && (inSheet || stage == .invite))
        .onChange(of: inviting) { _, now in
            guard !open else { return }
            invite(now)
        }
        .task(id: open) { await run(open) }
        .onChange(of: landed) {
            landTask?.cancel()
            landTask = Task { await land() }
        }
        .onChange(of: thinking) { _, now in
            if now { thinkAt = .now }
            swap()
        }
        .onChange(of: voice != nil) { swap() }
    }

    private var frameSize: CGSize {
        let r = geometry.rest.size
        var w = r.width, h = r.height
        switch stage {
        case .rest: break
        case .invite: w = min(w + 2 * wing, maxWidth)
        case .word, .thinking, .listening:
            let shown = 1 - away
            let target = stage == .thinking ? Self.thinkingWidth + 48 : Self.width(word, Self.large) + 56
            w = r.width + (min(max(156, target), maxWidth) - r.width) * shown
            h = r.height + 32 * shown
        }
        if bump { w += 14; h += 3 }
        return CGSize(width: w, height: h)
    }

    private static let cardInset: CGFloat = 24
    private static let widest: CGFloat = 345
    private static let shrink: CGFloat = 0.85

    private var maxWidth: CGFloat { min(screenWidth - 2 * Self.cardInset, Self.widest) }

    private var wing: CGFloat {
        max(Self.width(Self.lead, Self.small), Self.width(word, Self.small)) + 16
    }

    private static var thinkingWidth: CGFloat { sparkle + 6 + width(thinkingLabel, large) }

    private var contentStage: Stage { thinking ? .thinking : voice != nil ? .listening : word.isEmpty ? .rest : .word }

    private var thinkingRow: some View {
        HStack(spacing: 6) {
            AISparkle(size: Self.sparkle)
            TimelineView(.animation(paused: !thinkShown || reduceMotion)) { ctx in
                Text(Self.thinkingLabel)
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(reduceMotion ? AnyShapeStyle(Theme.islandInk) : AnyShapeStyle(AIPacing.shimmer(
                        since: ctx.date.timeIntervalSince(thinkAt), base: Theme.islandShimmer, peak: Theme.islandShimmerPeak)))
            }
        }
        .fixedSize()
    }

    private func showContent() {
        contentReady = true
        withAnimation(.strongEaseOut(0.2)) {
            switch contentStage {
            case .thinking: thinkShown = true
            case .listening: listenShown = true
            default: wordShown = true
            }
        }
    }

    private func swap() {
        swapTask?.cancel()
        guard open, contentReady else { return }
        swapTask = Task {
            withAnimation(.strongEaseOut(0.12)) {
                wordShown = false
                thinkShown = false
                listenShown = false
            }
            if geometry.hasIsland {
                withAnimation(.spring(duration: 0.5, bounce: reduceMotion ? 0 : 0.18)) { stage = contentStage }
            }
            guard await pause(0.08) else { return }
            showContent()
        }
    }

    private static var widths: [WidthKey: CGFloat] = [:]

    private struct WidthKey: Hashable {
        let text: String
        let font: UIFont
    }

    private static func width(_ text: String, _ font: UIFont) -> CGFloat {
        let key = WidthKey(text: text, font: font)
        if let known = widths[key] { return known }
        if widths.count > 64 { widths.removeAll() }
        let w = ceil((text as NSString).size(withAttributes: [.font: font]).width)
        widths[key] = w
        return w
    }

    private func contentLayer(_ size: CGSize) -> some View {
        let rest = geometry.rest
        let side = (size.width - rest.width) / 2
        let row = rest.height / 2
        return ZStack {
            ZStack {
                Text(Self.lead)
                    .foregroundStyle(Color(white: 0.6))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .frame(width: max(0, side - 12))
                    .position(x: side / 2 + 2, y: row)
                Text(word)
                    .foregroundStyle(Color(white: 0.9))
                    .lineLimit(1)
                    .minimumScaleFactor(Self.shrink)
                    .truncationMode(.middle)
                    .frame(width: max(0, side - 12))
                    .position(x: size.width - side / 2 - 2, y: row)
            }
            .font(.system(size: 13, weight: .semibold))
            .opacity(content ? 1 : 0)
            .blur(radius: content || reduceMotion ? 0 : 3)
            Text(word)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Color(white: 0.9))
                .lineLimit(1)
                .minimumScaleFactor(Self.shrink)
                .truncationMode(.middle)
                .frame(maxWidth: max(0, size.width - 32))
                .position(x: size.width / 2, y: rest.height + (size.height - rest.height) / 2)
                .opacity(wordShown ? 1 - away : 0)
                .blur(radius: reduceMotion ? 0 : wordShown ? 3 * away : 3)
            thinkingRow
                .position(x: size.width / 2, y: rest.height + (size.height - rest.height) / 2)
                .opacity(thinkShown ? 1 - away : 0)
                .blur(radius: reduceMotion ? 0 : thinkShown ? 3 * away : 3)
            IslandRipple(voice: voice)
                .position(x: size.width / 2, y: rest.height + (size.height - rest.height) / 2)
                .opacity(listenShown ? 1 - away : 0)
                .blur(radius: reduceMotion ? 0 : listenShown ? 3 * away : 3)
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: min(size.height / 2, 24), style: .continuous))
    }

    private func lampGlow(width: CGFloat) -> some View {
        let p = Theme.aiGlow
        return Ellipse()
            .fill(EllipticalGradient(stops: [
                .init(color: p.hi.opacity(0.9), location: 0),
                .init(color: p.mid.opacity(0.5), location: 0.35),
                .init(color: p.low.opacity(0.15), location: 0.7),
                .init(color: .clear, location: 1)
            ]))
            .frame(width: width * 1.5, height: 32)
            .opacity(lamp ? 0.75 : 0)
    }

    private func invite(_ on: Bool) {
        let shape: Animation = on ? .spring(duration: 0.4, bounce: reduceMotion ? 0 : 0.35) : .spring(duration: 0.3, bounce: 0)
        withAnimation(shape) { stage = on ? .invite : .rest }
        withAnimation(.easeOut(duration: on ? 0.35 : 0.2)) {
            content = on
            lamp = on
        }
    }

    private func run(_ open: Bool) async {
        guard open else {
            landTask?.cancel()
            swapTask?.cancel()
            contentReady = false
            landing = false
            withAnimation(.strongEaseOut(0.12)) {
                content = false
                wordShown = false
                thinkShown = false
                listenShown = false
            }
            withAnimation(.strongEaseOut(0.2)) { lamp = false }
            guard await pause(0.1) else { return }
            withAnimation(.spring(duration: 0.3, bounce: 0)) {
                stage = .rest
                bump = false
            }
            return
        }
        withAnimation(.strongEaseOut(0.2)) { lamp = false }
        if !geometry.hasIsland {
            guard await pause(lit ? SparkFlight.duration - 0.05 : 0.75) else { return }
            showContent()
            return
        }
        if stage == .word || stage == .thinking || stage == .listening {
            withAnimation(.spring(duration: 0.5, bounce: 0.18)) { stage = contentStage }
            showContent()
            return
        }
        if stage == .rest {
            withAnimation(.spring(duration: 0.5, bounce: 0.18)) { stage = contentStage }
            guard await pause(0.15) else { return }
            showContent()
            return
        }
        guard await pause(SparkFlight.duration - 0.14) else { return }
        withAnimation(.strongEaseOut(0.14)) { content = false }
        guard await pause(0.3) else { return }
        await land()
    }

    private func land() async {
        guard open, geometry.hasIsland, stage == .invite, !landing else { return }
        landing = true
        withAnimation(.strongEaseOut(0.12)) { content = false }
        withAnimation(.spring(duration: 0.4, bounce: reduceMotion ? 0 : 0.35)) { bump = true }
        guard await pause(0.1) else { return }
        withAnimation(.spring(duration: 0.5, bounce: 0.18)) {
            bump = false
            stage = contentStage
        }
        guard await pause(0.15) else { return }
        showContent()
    }

    private func pause(_ seconds: Double) async -> Bool {
        (try? await Task.sleep(for: .seconds(seconds))) != nil
    }
}
