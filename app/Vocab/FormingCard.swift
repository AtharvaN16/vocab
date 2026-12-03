import SwiftUI

struct GenerateJob: Identifiable, Equatable {
    let id = UUID()
    let tag: PillTag
    var title: String
    var body: String?
    var alsoMeans: [String] = []
    var moreCount = 0
    var searched: String?

    init(tag: PillTag, hostWord: String) {
        self.tag = tag
        switch tag.kind {
        case .word:
            title = tag.payload
        case .example:
            title = hostWord
            body = tag.payload
        }
    }
}

enum StageExit: Equatable {
    case toDeck
    case fade
    case drop
}

struct GenerateStage: View {
    let job: GenerateJob
    var pace: Double = 1.1
    var ripple: Double = 0.5
    var hold: Double = 0.35
    var actions: AnyView? = nil
    var actionsHeight: CGFloat = 52
    var back: AnyView? = nil
    var exit: StageExit? = nil
    var onDismiss: (() -> Void)? = nil
    let onLanded: () -> Void
    let onDone: () -> Void

    enum Phase { case hidden, forming, landed, leaving }
    @State private var phase = Phase.hidden
    @State private var clock = FrameClock()
    @State private var runner: Task<Void, Never>?
    @State private var leaveStyle = StageExit.toDeck
    @State private var tilt = Double.random(in: 3...5) * (Bool.random() ? 1 : -1)
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageCover) private var pageCover

    private let scale: CGFloat = 0.8
    private let rise: CGFloat = 120
    private var duration: Double { reduceMotion ? 0.4 : pace }
    private var paper: Double { scheme == .dark ? Theme.cardDark : Theme.cardLight }
    private var shown: Bool { phase == .forming || phase == .landed }
    private var stays: Bool { actions != nil }
    private let actionsGap: CGFloat = 20
    private var groupLift: CGFloat { stays ? (actionsGap + actionsHeight) / 2 : 0 }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width - 48
            let height = min(width * 1.4, geo.size.height / scale)
            ZStack {
                scrim
                    .opacity(shown ? 1 : 0)
                    .animation(.strongEaseOut(phase == .leaving ? 0.25 : 0.3), value: phase)
                    .contentShape(Rectangle())
                    .onTapGesture { scrimTap() }
                    .accessibilityHidden(true)

                card
                    .frame(width: width, height: height)
                    .blur(radius: phase == .leaving && !reduceMotion ? 8 : 0)
                    .opacity(shown ? 1 : 0)
                    .animation(fade, value: phase)
                    .scaleEffect(scale * scaleFactor)
                    .rotationEffect(.degrees(phase == .hidden && !reduceMotion ? tilt : 0))
                    .offset(y: (reduceMotion ? 0 : travel(phase, screen: geo.size.height, card: height)) - groupLift)
                    .animation(move, value: phase)
                    .allowsHitTesting(false)
                    .accessibilityHidden(stays)

                if let actions {
                    let landed = phase == .landed
                    actions
                        .frame(width: width * scale, height: actionsHeight)
                        .opacity(landed ? 1 : 0)
                        .blur(radius: landed || reduceMotion ? 0 : 4)
                        .offset(y: landed || reduceMotion || phase == .leaving ? 0 : 8)
                        .animation(landed ? .strongEaseOut(0.25) : .strongEaseOut(0.15), value: landed)
                        .offset(y: height * scale / 2 - groupLift + actionsGap + actionsHeight / 2)
                        .allowsHitTesting(landed)
                }

            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .overlay(alignment: .bottom) {
            if let back {
                let landed = phase == .landed
                back
                    .opacity(landed ? 1 : 0)
                    .blur(radius: landed || reduceMotion ? 0 : 4)
                    .animation(landed ? .strongEaseOut(0.25) : .strongEaseOut(0.15), value: landed)
                    .padding(.bottom, 16)
                    .allowsHitTesting(landed)
            }
        }
        .onAppear { runner = Task { await run() } }
        .onDisappear { runner?.cancel() }
        .onChange(of: exit) { _, new in if let new { leave(new) } }
        .onChange(of: shown, initial: true) { _, on in
            withAnimation(.strongEaseOut(on ? 0.3 : 0.25)) { pageCover?(on ? (stays ? .deep : .standard) : nil) }
        }
        .modifier(StageAccessibility(stays: stays, title: job.title,
                                     detail: job.body.map { ([$0] + job.alsoMeans).joined(separator: ". ") },
                                     onActivate: skip, onEscape: { onDismiss?() }))
    }

    private var scrim: some View {
        pageCover == nil ? Theme.page.opacity(Backdrop.fog) : Color.clear
    }

    private var scaleFactor: CGFloat {
        guard !reduceMotion else { return 1 }
        if phase == .hidden { return 0.95 }
        if phase == .leaving && leaveStyle == .fade { return 0.97 }
        return 1
    }

    static func prewarm() async {
        guard !prewarmed else { return }
        prewarmed = true
        try? await ShaderLibrary.generateRipple(.float(0), .float(0)).compile(as: .distortionEffect)
        try? await ShaderLibrary.paperContrast(.float(1), .float(0.5)).compile(as: .colorEffect)
    }
    private static var prewarmed = false

    private func travel(_ phase: Phase, screen: CGFloat, card: CGFloat) -> CGFloat {
        switch phase {
        case .hidden: rise
        case .forming, .landed: 0
        case .leaving:
            switch leaveStyle {
            case .toDeck: -(screen / 2 + card * scale / 2 + 24)
            case .fade: 0
            case .drop: rise
            }
        }
    }

    private var move: Animation {
        guard phase == .leaving else { return .spring(duration: 0.4, bounce: 0.12) }
        return leaveStyle == .toDeck ? .spring(duration: 0.35, bounce: 0) : .spring(duration: 0.3, bounce: 0)
    }

    private var fade: Animation {
        guard phase == .leaving else { return .strongEaseOut(0.2) }
        return leaveStyle == .toDeck ? .strongEaseOut(0.22).delay(0.1) : .strongEaseOut(0.2)
    }

    private func run() async {
        try? await Task.sleep(for: .milliseconds(16))
        guard !Task.isCancelled else { return }
        phase = .forming
    }

    private func land() {
        guard phase == .forming else { return }
        phase = .landed
        onLanded()
        guard !stays else { return }
        runner = Task {
            try? await Task.sleep(for: .seconds(hold))
            guard !Task.isCancelled else { return }
            await leave()
        }
    }

    private func leave() async {
        phase = .leaving
        try? await Task.sleep(for: .seconds(leaveStyle == .toDeck ? 0.38 : 0.3))
        onDone()
    }

    private func leave(_ style: StageExit) {
        guard phase == .forming || phase == .landed else { return }
        runner?.cancel()
        leaveStyle = style
        if phase == .forming { phase = .landed; onLanded() }
        runner = Task { await leave() }
    }

    private func skip() {
        guard phase == .forming || phase == .landed else { return }
        runner?.cancel()
        if phase == .forming { phase = .landed; onLanded() }
        runner = Task { await leave() }
    }

    private func scrimTap() {
        guard stays else { return skip() }
        if phase == .forming {
            runner?.cancel()
            phase = .landed
            onLanded()
        } else if phase == .landed {
            onDismiss?()
        }
    }

    private var card: some View {
        TimelineView(.animation(paused: phase != .forming)) { ctx in
            let forming = phase == .hidden || phase == .forming
            let t = switch phase {
            case .hidden: 0.0
            case .forming: tick(ctx.date)
            case .landed, .leaving: 1.0
            }
            let definition = forming && clock.definitionAt == nil ? nil : job.body
            let arrived = forming ? clock.definitionArrival : 1
            let grain = smooth(0.55, 0.9, t)
            let follow = reduceMotion || !forming ? 1 : arrived * smooth(0.35, 0.85, t)
            let loading = job.tag.kind != .word ? 0
                : forming ? (1 - arrived) * (reduceMotion ? 1 : smooth(0.35, 0.85, t))
                : job.body == nil ? 1 : 0
            ZStack {
                Theme.card.clipShape(Theme.cardShape)
                if forming && !reduceMotion {
                    Self.haze(CardFace(title: job.title, definition: definition, definitionIn: follow,
                                       loading: loading,
                                       alsoMeans: job.alsoMeans, moreCount: job.moreCount, searched: job.searched),
                              t: t, ripple: ripple, paper: paper)
                }
                CardFace(title: job.title, definition: definition, definitionIn: follow,
                         loading: loading,
                         alsoMeans: job.alsoMeans, moreCount: job.moreCount, searched: job.searched)
                    .compositingGroup()
                    .opacity(forming ? (reduceMotion ? t : grain) : 1)
                    .blur(radius: forming && !reduceMotion ? mix(1.6, 0, grain) : 0)
            }
            .transaction { if forming { $0.animation = nil } }
            .animation(.strongEaseOut(0.3), value: job.body == nil)
            .onChange(of: phase == .forming && t >= 1 && (clock.definitionAt == nil || arrived >= 1)) { _, done in
                if done { land() }
            }
        }
        .compositingGroup()
    }

    private let definitionWait = 1.5

    private func tick(_ now: Date) -> Double {
        if clock.definitionAt == nil, job.body != nil { clock.definitionAt = clock.elapsed }
        let waiting = job.tag.kind == .word && clock.definitionAt == nil
            && clock.elapsed < duration + definitionWait
        clock.advance(to: now, formingCap: waiting ? 0.9 * duration : nil)
        return min(1, clock.formed / duration)
    }

    fileprivate static func haze(_ content: some View, t: Double, ripple: Double, paper: Double) -> some View {
        let hz = smooth(0, 0.25, t), form = smooth(0.05, 0.8, t)
        let blur = mix(16, 1.6, 1 - pow(1 - form, 2.2))
        let k = mix(2.4, 1, form)
        let warp = 32 * ripple * pow(1 - smooth(0, 0.85, t), 1.5)
        let freq = 0.006 + 0.0018 * sin(t * 4.4)
        return content
            .distortionEffect(ShaderLibrary.generateRipple(.float(warp), .float(freq)),
                              maxSampleOffset: CGSize(width: 20, height: 20))
            .blur(radius: blur)
            .colorEffect(ShaderLibrary.paperContrast(.float(k), .float(paper)))
            .clipShape(Theme.cardShape)
            .opacity(hz * mix(0.7, 1, form))
    }
}

private struct StageAccessibility: ViewModifier {
    let stays: Bool
    let title: String
    let detail: String?
    let onActivate: () -> Void
    let onEscape: () -> Void

    func body(content: Content) -> some View {
        if stays {
            content
                .overlay {
                    Color.clear
                        .accessibilityElement()
                        .accessibilityLabel([title, detail].compactMap { $0 }.joined(separator: ". "))
                        .allowsHitTesting(false)
                }
                .accessibilityAction(.escape, onEscape)
        } else {
            content
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(title)
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { onActivate() }
        }
    }
}

private final class FrameClock {
    private var last: Date?
    private(set) var elapsed = 0.0
    private(set) var formed = 0.0
    var definitionAt: Double?

    var definitionArrival: Double {
        definitionAt.map { smooth(0, 0.3, elapsed - $0) } ?? 0
    }

    func advance(to now: Date, formingCap: Double?) {
        let dt = last.map { min(max(0, now.timeIntervalSince($0)), 1.0 / 30) } ?? 0
        last = now
        elapsed += dt
        formed = min(formed + dt, max(formed, formingCap ?? .infinity))
    }
}

struct FormingWarmup: View {
    private static var warmed = false
    @State private var done = FormingWarmup.warmed
    @State private var t = 0.15

    var body: some View {
        if !done {
            GenerateStage.haze(CardFace(title: "Aa", definition: "Aa").frame(width: 60, height: 84),
                               t: t, ripple: 0.5, paper: Theme.cardLight)
                .compositingGroup()
                .blur(radius: 4)
                .frame(width: 60, height: 84)
                .opacity(0.01)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .task {
                    await GenerateStage.prewarm()
                    for step in [0.3, 0.5, 0.8] {
                        try? await Task.sleep(for: .milliseconds(120))
                        t = step
                    }
                    try? await Task.sleep(for: .milliseconds(150))
                    guard !Task.isCancelled else { return }
                    Self.warmed = true
                    done = true
                }
        }
    }
}

private func mix(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
private func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
    let u = min(1, max(0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)
}
