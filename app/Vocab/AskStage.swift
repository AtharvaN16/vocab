import SwiftUI

enum AskOpening: Equatable {
    case pull(commit: Double, crossed: Bool)
    case tap
}

struct AskCard: Equatable {
    var span: ClosedRange<CGFloat>
    var restBottom: CGFloat
    var parkDistance: CGFloat
    var peek: CGFloat
    var corner: CGFloat = Theme.cardShape.cornerSize.width

    var parkedBottom: CGFloat { restBottom - parkDistance }
}

struct AskSource {
    var word: Word?
    var subject: String? = nil
    var opening: String?
    var warm = false
    var onPull: (CGFloat) -> Void
    var onPullEnd: (CGFloat, CGFloat) -> Void
    var onClose: () -> Void
    var onPick: ((SearchPick) -> Void)? = nil
    var onAddKey: (() -> Void)? = nil
    var lesson = false
    var reused = false

    var islandWord: String { word?.title ?? subject.map(WordKey.title(ofToken:)) ?? "" }
}

extension EnvironmentValues {
    @Entry var askShade = 0.0
    @Entry var askCovered = false
    @Entry var askInkLight = false
    @Entry var askDark = false
}

struct AskCardShade: ViewModifier {
    @Environment(\.askShade) private var shade
    @Environment(\.askCovered) private var covered
    @Environment(\.askInkLight) private var inkLight

    func body(content: Content) -> some View {
        content
            .environment(\.cardShade, shade)
            .environment(\.cardShaded, covered)
            .environment(\.cardInkLight, inkLight)
    }
}

struct AskMotion {
    let progress: () -> Double
    let lift: () -> CGFloat
}

private struct AskShadeEnv: ViewModifier {
    let motion: AskMotion
    let shade: Double
    let armed: Double
    let inkLight: Bool
    let dark: Bool

    func body(content: Content) -> some View {
        let back = Double(min(1, max(0, motion.lift() / AskStageSpan.shade)))
        content
            .environment(\.askShade, max(armed, shade * (1 - back)))
            .environment(\.askCovered, shade * (1 - back) > 0)
            .environment(\.askInkLight, inkLight && back < 1)
            .environment(\.askDark, dark)
    }
}

private struct AskPanelPlacement: ViewModifier {
    let motion: AskMotion
    let panelLift: CGFloat?
    let panelProgress: Double?

    func body(content: Content) -> some View {
        content
            .offset(y: panelLift ?? motion.lift())
            .opacity(min(1, max(0, ((panelProgress ?? motion.progress()) - 0.1) / 0.6)))
    }
}

private enum AskStageSpan {
    static let shade: CGFloat = 100
    static let word: CGFloat = 40
    static let gap: CGFloat = 12
    static let minimumWait = 2.4
    static let armed = 0.18
    static let parked = 0.35
    static let rise = 0.45
}

struct AskStage<Card: View>: View {
    let motion: AskMotion
    let open: Bool
    let opening: AskOpening
    let card: AskCard
    let source: () -> AskSource?
    let landed: Int
    let inSheet: Bool
    let bottomInset: CGFloat
    let panelLift: CGFloat?
    let panelProgress: Double?
    let content: () -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = AskGlowPhase.idle
    @State private var shade = 0.0
    @State private var armed = 0.0
    @State private var inkLight = false
    @State private var leaving = false
    @State private var dark = false
    @State private var typing = false
    @State private var voice: Dictation?

    init(progress: Double, lift: CGFloat, open: Bool, opening: AskOpening, card: AskCard, source: AskSource?,
         landed: Int = 0, inSheet: Bool = false, bottomInset: CGFloat = 0,
         panelLift: CGFloat? = nil, panelProgress: Double? = nil,
         @ViewBuilder content: @escaping () -> Card) {
        self.init(motion: AskMotion(progress: { progress }, lift: { lift }), open: open, opening: opening,
                  card: card, source: { source }, landed: landed, inSheet: inSheet, bottomInset: bottomInset,
                  panelLift: panelLift, panelProgress: panelProgress, content: content)
    }

    init(motion: AskMotion, open: Bool, opening: AskOpening, card: AskCard, source: @escaping () -> AskSource?,
         landed: Int = 0, inSheet: Bool = false, bottomInset: CGFloat = 0,
         panelLift: CGFloat? = nil, panelProgress: Double? = nil,
         @ViewBuilder content: @escaping () -> Card) {
        self.motion = motion
        self.open = open
        self.opening = opening
        self.card = card
        self.source = source
        self.landed = landed
        self.inSheet = inSheet
        self.bottomInset = bottomInset
        self.panelLift = panelLift
        self.panelProgress = panelProgress
        self.content = content
    }

    var body: some View {
        let island = IslandGeometry.current
        let motion = self.motion
        let card = self.card
        let commit = self.commit, open = self.open, crossed = self.crossed, glow = self.phase
        let settled = opening == .tap
        let fog = typingFog
        let source = self.source, landed = self.landed, inSheet = self.inSheet
        let thinking = open && glow == .thinking
        let voice = open ? self.voice : nil
        ZStack(alignment: .top) {
            ObservedLeaf {
                AskGlow(pull: motion.progress(), commit: commit, open: open, crossed: crossed, phase: glow,
                        restBottom: card.restBottom, parkDistance: card.parkDistance, island: island,
                        cardSpan: card.span, corner: card.corner, settled: settled)
            }
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            ObservedLeaf { panel }
                .modifier(AskPanelPlacement(motion: motion, panelLift: panelLift, panelProgress: panelProgress))
                .animation(.strongEaseOut(0.2)) {
                    $0.opacity(leaving ? 0 : 1)
                        .blur(radius: leaving && !reduceMotion ? 6 : 0)
                }
                .allowsHitTesting(open)
                .accessibilityHidden(!open)
            content()
                .modifier(AskShadeEnv(motion: motion, shade: shade, armed: armed, inkLight: inkLight, dark: open && dark))
                .blur(radius: Backdrop.blur * fog)
            ObservedLeaf { Self.cardVeil(card, lift: motion.lift()) }
                .opacity(fog)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            if typing && open {
                ObservedLeaf {
                    Color.clear
                        .contentShape(Rectangle())
                        .frame(height: max(0, card.parkedBottom + motion.lift()))
                }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                    .ignoresSafeArea()
                    .onTapGesture { dismissKeyboard() }
                    .accessibilityHidden(true)
            }
            ObservedLeaf {
                let lift = motion.lift()
                AskIsland(geometry: island, inviting: crossed && !open, open: open, word: source()?.islandWord ?? "",
                          peekBottom: card.parkedBottom + lift, landed: landed,
                          away: Self.back(lift, over: AskStageSpan.word), thinking: thinking, lit: crossed,
                          voice: voice, inSheet: inSheet)
            }
                .opacity(island.hasIsland ? 1 : 1 - Backdrop.fog * fog)
                .blur(radius: island.hasIsland ? 0 : Backdrop.blur * fog)
        }
        .onAppear {
            guard open else { return }
            shade = depth
            inkLight = true
            dark = true
        }
        .onChange(of: open) { was, now in
            if was && !now { leaving = true }
            if now { leaving = false }
            if !now { dark = false }
            let duration = reduceMotion ? 0.3 : now ? 0.65 : 0.45
            withAnimation(!now ? .strongEaseOut(duration)
                          : crossed && !reduceMotion ? .spring(duration: AskStageSpan.rise, bounce: 0)
                          : .timingCurve(0.42, 0, 0.58, 1, duration: duration)) {
                shade = now ? depth : 0
                armed = 0
            }
        }
        .onChange(of: crossed) { _, now in
            guard !open else { return }
            withAnimation(now ? .timingCurve(0.33, 1, 0.68, 1, duration: AskGlow.reachIn) : .easeOut(duration: 0.2)) {
                armed = now ? AskStageSpan.armed : 0
            }
        }
        .modifier(ObservedChange(value: { motion.progress() > 0 }) { _, moving in
            guard !open else { return }
            if moving { leaving = false } else { phase = .idle }
        })
        .task(id: open) {
            let half = (reduceMotion ? 0.3 : open ? 0.65 : 0.45) / 2
            guard (try? await Task.sleep(for: .seconds(half))) != nil else { return }
            inkLight = open
            guard open, (try? await Task.sleep(for: .seconds(half))) != nil else { return }
            dark = true
        }
    }

    @ViewBuilder
    private var panel: some View {
        if let source = source() {
            AskPanel(word: source.word, subject: source.subject, opening: source.opening, revealed: open,
                     onPull: source.onPull, onPullEnd: source.onPullEnd, onClose: source.onClose,
                     onPick: source.onPick, warm: source.warm || open, clearBackground: true,
                     onThinking: thinking, onDictation: { voice = $0 }, onSettled: settled, onAddKey: source.onAddKey, onFocus: focusChanged,
                     minimumWait: AskStageSpan.minimumWait,
                     underlap: card.peek + AskStageSpan.gap, underEdge: card.peek, lesson: source.lesson,
                     reused: source.reused)
                .equatable()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.top, card.peek + AskStageSpan.gap)
                .safeAreaPadding(.bottom, bottomInset)
        }
    }

    private var typingFog: Double { typing && open ? 1 : 0 }

    private static func cardVeil(_ card: AskCard, lift: CGFloat) -> some View {
        let bottom = card.parkedBottom + lift
        let overshoot: CGFloat = 80
        return UnevenRoundedRectangle(bottomLeadingRadius: card.corner, bottomTrailingRadius: card.corner, style: .continuous)
            .fill(Theme.page.opacity(Backdrop.fog))
            .frame(width: card.span.upperBound - card.span.lowerBound, height: max(0, bottom + overshoot))
            .position(x: (card.span.lowerBound + card.span.upperBound) / 2, y: (bottom - overshoot) / 2)
    }

    private func dismissKeyboard() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    private func focusChanged(_ on: Bool) {
        withAnimation(.spring(duration: 0.35, bounce: 0)) { typing = on }
    }

    private var commit: Double {
        if case .pull(let commit, _) = opening { return commit }
        return 0
    }

    private var crossed: Bool {
        if case .pull(_, let crossed) = opening { return crossed }
        return false
    }

    private var depth: Double { opening == .tap ? 1 : AskStageSpan.parked }

    private static func back(_ lift: CGFloat, over span: CGFloat) -> Double {
        Double(min(1, max(0, lift / span)))
    }

    private func thinking(_ on: Bool) {
        if on {
            phase = .thinking
        } else if phase == .thinking {
            phase = .writing
        }
    }

    private func settled(_ answered: Bool) {
        if phase == .thinking || phase == .writing { phase = answered ? .answered : .failed }
    }
}
