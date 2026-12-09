import SwiftUI

enum AskOpening: Equatable {
    case pull(commit: Double, crossed: Bool)
    case tap
}

struct AskCard: Equatable {
    var span: ClosedRange<CGFloat>
    var restBottom: CGFloat
    var parkDistance: CGFloat
    var corner: CGFloat = Theme.cardShape.cornerSize.width

    var parkedBottom: CGFloat { restBottom - parkDistance }
}

struct AskHooks {
    let thinking: (Bool) -> Void
    let settled: (Bool) -> Void
}

extension EnvironmentValues {
    @Entry var askShade = 0.0
    @Entry var askInkLight = false
}

struct AskCardShade: ViewModifier {
    @Environment(\.askShade) private var shade
    @Environment(\.askInkLight) private var inkLight

    func body(content: Content) -> some View {
        content
            .environment(\.cardShade, shade)
            .environment(\.cardInkLight, inkLight)
    }
}

private enum AskStageSpan {
    static let shade: CGFloat = 100
    static let word: CGFloat = 40
}

struct AskStage<Panel: View, Card: View>: View {
    let progress: Double
    let lift: CGFloat
    let open: Bool
    let opening: AskOpening
    let card: AskCard
    let word: String
    let landed: Int
    let inSheet: Bool
    let panel: (AskHooks) -> Panel
    let content: () -> Card

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = AskGlowPhase.idle
    @State private var shade = 0.0
    @State private var inkLight = false
    @State private var leaving = false

    init(progress: Double, lift: CGFloat, open: Bool, opening: AskOpening, card: AskCard, word: String,
         landed: Int = 0, inSheet: Bool = false,
         @ViewBuilder panel: @escaping (AskHooks) -> Panel, @ViewBuilder content: @escaping () -> Card) {
        self.progress = progress
        self.lift = lift
        self.open = open
        self.opening = opening
        self.card = card
        self.word = word
        self.landed = landed
        self.inSheet = inSheet
        self.panel = panel
        self.content = content
    }

    var body: some View {
        let island = IslandGeometry.current
        ZStack(alignment: .top) {
            AskGlow(pull: progress, commit: commit, open: open, crossed: crossed, phase: phase,
                    restBottom: card.restBottom, parkDistance: card.parkDistance, island: island,
                    cardSpan: card.span, corner: card.corner, settled: opening == .tap)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            panel(hooks)
                .offset(y: lift)
                .opacity(min(1, max(0, (progress - 0.1) / 0.6)))
                .animation(.strongEaseOut(0.2)) {
                    $0.opacity(leaving ? 0 : 1)
                        .blur(radius: leaving && !reduceMotion ? 6 : 0)
                }
                .allowsHitTesting(open)
                .accessibilityHidden(!open)
            content()
                .environment(\.askShade, shade * (1 - back(over: AskStageSpan.shade)))
                .environment(\.askInkLight, inkLight && back(over: AskStageSpan.shade) < 1)
            AskIsland(geometry: island, inviting: crossed && !open, open: open, word: word,
                      peekBottom: card.parkedBottom + lift, landed: landed,
                      away: back(over: AskStageSpan.word), thinking: open && phase == .thinking,
                      inSheet: inSheet)
        }
        .onAppear {
            guard open else { return }
            shade = 1
            inkLight = true
        }
        .onChange(of: open) { was, now in
            if was && !now { leaving = true }
            if now { leaving = false }
            let duration = reduceMotion ? 0.3 : now ? 0.65 : 0.45
            withAnimation(now ? .timingCurve(0.42, 0, 0.58, 1, duration: duration)
                              : .timingCurve(0.23, 1, 0.32, 1, duration: duration)) {
                shade = now ? 1 : 0
            }
        }
        .onChange(of: progress > 0) { _, moving in
            guard !open else { return }
            if moving { leaving = false } else { phase = .idle }
        }
        .task(id: open) {
            try? await Task.sleep(for: .seconds((reduceMotion ? 0.3 : open ? 0.65 : 0.45) / 2))
            inkLight = open
        }
    }

    private var commit: Double {
        if case .pull(let commit, _) = opening { return commit }
        return 0
    }

    private var crossed: Bool {
        if case .pull(_, let crossed) = opening { return crossed }
        return false
    }

    private func back(over span: CGFloat) -> Double {
        Double(min(1, max(0, lift / span)))
    }

    private var hooks: AskHooks {
        AskHooks(thinking: { thinking in
            if thinking {
                phase = .thinking
            } else if phase == .thinking {
                phase = .writing
            }
        }, settled: { answered in
            if phase == .thinking || phase == .writing { phase = answered ? .answered : .failed }
        })
    }
}
