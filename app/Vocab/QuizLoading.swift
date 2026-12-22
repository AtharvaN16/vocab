import SwiftUI

struct QuizLoading: Identifiable, Equatable {
    enum Phase: Equatable { case waiting, filling, cancelled }
    let id = UUID()
    var phase: Phase = .waiting
}

struct QuizLoadingOverlay: View {
    let loading: QuizLoading
    let cancel: () -> Void

    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var started = Date.now
    @State private var endedAt: Date?
    @State private var statusShown = false
    @State private var statusGone = false

    private static let fillDuration = 0.55

    var body: some View {
        ZStack {
            TimelineView(.animation(paused: reduceMotion && loading.phase == .waiting)) { ctx in
                let now = ctx.date
                let t = now.timeIntervalSince(started)
                let s = endedAt.map { now.timeIntervalSince($0) } ?? -1
                HorizonGlowLayer { size in band(size: size, t: t, s: s) }
                    .allowsHitTesting(false)
            }
            GeometryReader { geo in
                status.position(x: geo.size.width / 2, y: geo.size.height * 0.72)
            }
        }
        .task { await HorizonBand.precompile() }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { if loading.phase == .waiting { cancel() } }
        .allowsHitTesting(loading.phase != .cancelled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Generating quiz")
        .accessibilityAction(.escape) { cancel() }
        .onAppear {
            started = .now
            withAnimation(.strongEaseOut(0.35)) { pageCover?(.standard) }
            withAnimation(.strongEaseOut(0.3).delay(0.2)) { statusShown = true }
        }
        .onChange(of: loading.phase) { _, phase in
            guard phase != .waiting else { return }
            endedAt = .now
            withAnimation(.strongEaseOut(0.12), completionCriteria: .removed) {
                statusShown = false
            } completion: {
                if !statusShown { statusGone = true }
            }
            guard phase == .filling else {
                withAnimation(.strongEaseOut(0.35)) { pageCover?(nil) }
                return
            }
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(Self.fillDuration - 0.3))
                withAnimation(.strongEaseOut(0.3)) { pageCover?(nil) }
            }
        }
    }

    private var status: some View {
        Text("Generating quiz")
            .font(.system(size: 17, weight: .bold))
            .tracking(-0.3)
            .foregroundStyle(.ink3)
            .overlay { if !reduceMotion { shimmer } }
            .opacity(statusShown ? 1 : 0)
            .blur(radius: statusShown || reduceMotion ? 0 : 4)
    }

    private var shimmer: some View {
        TimelineView(.animation(paused: statusGone)) { ctx in
            let ph = (ctx.date.timeIntervalSince(started) - 0.2).truncatingRemainder(dividingBy: 3.5)
            GeometryReader { geo in
                let w = geo.size.width
                LinearGradient(stops: [.init(color: .ink.opacity(0), location: 0), .init(color: .ink, location: 0.5),
                                       .init(color: .ink.opacity(0), location: 1)],
                               startPoint: .leading, endPoint: .trailing)
                    .frame(width: w * 0.6, height: geo.size.height)
                    .position(x: Self.lerp(-0.5 * w, 1.5 * w, clamp(ph / 2.8)), y: geo.size.height / 2)
            }
        }
        .mask { Text("Generating quiz").font(.system(size: 17, weight: .bold)).tracking(-0.3) }
    }

    private func band(size: CGSize, t: Double, s: Double) -> HorizonBand {
        let k = size.width / 375
        let entry = UnitCurve.strongEaseOut.value(at: clamp((t - 0.12) / 0.5))
        let breath = reduceMotion ? 1 : 1 + 0.05 * sin(2 * .pi * t / 4.2)
        if s < 0 || loading.phase == .cancelled || reduceMotion {
            let fade = s < 0 ? 1 : pow(1 - clamp(s / 0.35), 1.4)
            let sink = s < 0 || reduceMotion ? 0 : UnitCurve.strongEaseOut.value(at: clamp(s / 0.35)) * 60
            let rise = reduceMotion ? 0 : (1 - entry) * 60
            return HorizonBand(base: size.height + (sink + rise) * k, height: 150 * k * breath, below: 0.55,
                               flow: reduceMotion ? 0 : t * 0.045, alpha: entry * fade, edge: 1, scale: k)
        }
        let g = 1 - pow(1 - clamp(s / 0.5), 3)
        let grow = Self.lerp(1, 7, g)
        let alpha = pow(1 - clamp(s / 0.55), 1.5)
        return HorizonBand(base: size.height, height: 150 * k * breath * grow, below: 0.55,
                           flow: t * 0.045, alpha: alpha, edge: grow, core: clamp(s / 0.1) * alpha, scale: k)
    }

    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
}

struct QuizLoadingHost: ViewModifier {
    let loading: QuizLoading?
    let ready: Bool
    let failures: Int
    let cancel: () -> Void
    let finish: () -> Void
    let failed: () -> Void

    func body(content: Content) -> some View {
        content
            .pageOverlay(item: loading) { loading in
                QuizLoadingOverlay(loading: loading, cancel: cancel)
            }
            .onChange(of: ready) { _, now in if now { finish() } }
            .onChange(of: failures) { _, _ in failed() }
    }
}
