import SwiftUI
import VoiceGlowKit

enum AskGlowPhase: Equatable {
    case idle
    case thinking
    case answered
}

struct AskGlow: View {
    let pull: Double
    let commit: Double
    let open: Bool
    let phase: AskGlowPhase
    let thinkingSince: Date

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var closedAt: Date?
    @State private var closeFrom = 0.0
    @State private var openedAt = Date.distantPast
    @State private var springFrom = 0.0
    @State private var springTo = 0.0
    @State private var springAt = Date.distantPast
    @State private var springTick = 0
    @State private var settledTick = 0

    private static let full = 0.31
    private static let breathe = 2.6
    private static let settle = 0.47
    private static let ease = 0.6
    private static let closeFade = 0.2
    private static let omega = 2 * Double.pi / 0.45

    var body: some View {
        Color.clear
            .voiceGlow(type: .mobile, levelProvider: levelProvider, active: active,
                       colorVariant: .mono, cornerRadius: 40, options: options)
            .onChange(of: pull) { old, new in
                let now = Date.now
                if abs(new - old) > 0.04 {
                    springFrom = Self.shown(from: springFrom, to: springTo, at: springAt, now: now)
                    springAt = now
                } else {
                    springAt = .distantPast
                }
                if !open, old == 0, new > 0 { closedAt = nil }
                springTo = new
            }
            .onChange(of: open) { was, now in
                if was && !now {
                    closeFrom = level(open: true, closedAt: nil)()
                    closedAt = .now
                }
                if now { openedAt = .now; closedAt = nil }
            }
            .task(id: springAt) {
                guard springAt != .distantPast else { return }
                try? await Task.sleep(for: .seconds(0.65))
                springTick += 1
            }
            .task(id: openedAt) {
                guard openedAt != .distantPast else { return }
                try? await Task.sleep(for: .seconds(Self.settle + Self.ease))
                settledTick += 1
            }
    }

    private var options: VoiceGlowOptions {
        var o = VoiceGlowOptions()
        o.attack = 0.06
        o.release = 0.06
        o.idle = 0
        o.reach = reduceMotion ? 0 : 3.16
        o.bend = reduceMotion ? 0 : 77
        o.flow = reduceMotion ? 0 : 18
        o.breatheDuration = 8
        return o
    }

    private var active: Bool {
        _ = springTick
        _ = settledTick
        let settling = open && Date.now.timeIntervalSince(openedAt) < Self.settle + Self.ease
        return Self.pinned != nil || phase == .thinking
            || (phase != .answered && ((pull > 0.002 && !open) || settling || springAt.timeIntervalSinceNow > -0.6))
    }

    private static let pinned: Double? = {
        #if DEBUG
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-glowLevel"), i + 1 < args.count { return Double(args[i + 1]) }
        #endif
        return nil
    }()

    private var levelProvider: () -> Double { level(open: open, closedAt: closedAt) }

    private func level(open: Bool, closedAt: Date?) -> () -> Double {
        let phase = phase, since = thinkingSince, closeFrom = closeFrom
        let commit = max(commit, 0.01)
        let from = springFrom, to = springTo, at = springAt, openedAt = openedAt
        let reduce = reduceMotion, pinned = Self.pinned
        return {
            if let pinned { return pinned }
            let now = Date.now
            if let closedAt, !open {
                let t = now.timeIntervalSince(closedAt) / Self.closeFade
                return t >= 1 ? 0 : closeFrom * (1 - UnitCurve.strongEaseOut.value(at: max(0, t)))
            }
            switch phase {
            case .answered:
                return 0
            case .thinking:
                let t = now.timeIntervalSince(since)
                let e = Self.smooth((t - 0.05) / 1.1)
                let breath = reduce ? 0 : 0.025 * (1 - cos(t * 2 * .pi / Self.breathe)) * e
                return Self.full * e - breath
            case .idle:
                let p = Self.shown(from: from, to: to, at: at, now: now)
                if open {
                    return Self.full * (1 - Self.smooth((now.timeIntervalSince(openedAt) - Self.settle) / Self.ease))
                }
                return Self.full * pow(min(1, max(0, p / commit)), 1.4)
            }
        }
    }

    nonisolated private static func shown(from: Double, to: Double, at: Date, now: Date) -> Double {
        let t = now.timeIntervalSince(at)
        guard t >= 0, t < 2 else { return to }
        return to + (from - to) * (1 + omega * t) * exp(-omega * t)
    }

    nonisolated private static func smooth(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }
}
