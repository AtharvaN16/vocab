import SwiftUI

enum AskGlowPhase: Equatable {
    case idle
    case thinking
    case writing
    case answered
    case failed
}

struct AskGlow: View {
    let pull: Double
    let commit: Double
    let open: Bool
    let crossed: Bool
    let phase: AskGlowPhase
    let restBottom: CGFloat
    let parkDistance: CGFloat
    let island: IslandGeometry
    let cardSpan: ClosedRange<CGFloat>
    var corner: CGFloat = Theme.cardShape.cornerSize.width
    var settled = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var springFrom = 0.0
    @State private var springTo = 0.0
    @State private var springAt = Date.distantPast
    @State private var springTossed = false
    @State private var rim = Envelope()
    @State private var crossAt = Date.distantPast
    @State private var spreadAt = Date.distantPast
    @State private var openedAt = Date.distantPast
    @State private var carried = 0.0
    @State private var closedAt = Date.distantPast
    @State private var closeFrom = 0.0
    @State private var phaseAt = Date.distantPast
    @State private var phaseFrom = 0.0
    @State private var breathAt: Date?
    @State private var dim = false
    @State private var wake = 0

    static let settle = 0.49
    private static let closeDuration = 0.45
    private static let strongOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))
    private static let topGlow: CGFloat = 120
    nonisolated private static let omega = 2 * Double.pi / 0.45
    private static let rimIn = 0.35 / 3
    private static let rimOut = 0.08
    private static let rimSettle = 1.0
    private static let rimGone = 0.01
    private static let fadeSpan: CGFloat = 100
    static let reachIn = 0.6
    private static let armed = 0.42
    private static let rimRest = 0.35
    private static let rimLeaves = 0.29

    var body: some View {
        let live = active
        TimelineView(.animation(paused: !live)) { context in
            GeometryReader { geo in
                frame(at: live ? context.date : .now, size: geo.size)
            }
        }
        .onChange(of: pull) { old, new in
            let now = Date.now
            if abs(new - old) > 0.04 {
                springFrom = springing(now) ? Self.shown(from: springFrom, to: springTo, at: springAt, now: now,
                                                         tossed: springTossed) : old
                springTossed = settled && old < 0.05 && new > 0.95
                springAt = now
                springTo = new
            } else if springAt != .distantPast {
                springAt = .distantPast
            }
        }
        .onChange(of: crossed) { _, now in
            let t = Date.now
            if now && !open {
                crossAt = t
                if rim.value(t, rise: Self.rimIn, fall: Self.rimOut) < Self.rimGone { spreadAt = t }
            }
            rim.set(now || open, at: t)
        }
        .onChange(of: open) { was, now in
            let t = Date.now
            if now {
                openedAt = t
                carried = crossed ? rim.value(t, rise: Self.rimIn, fall: Self.rimOut) : 0
            } else if was {
                closeFrom = max(held(t), bandLevel(at: t, open: true)) * breathOpacity(at: t)
                stopBreath()
                closedAt = t
                rim = Envelope(on: false, at: t, from: rim.value(t, rise: Self.rimIn, fall: Self.rimOut) * rimOpenShown(t))
                return
            }
            rim.set(now || crossed, at: t)
        }
        .onChange(of: phase) { old, new in
            if old == .thinking && new == .writing { return }
            let t = Date.now
            phaseFrom = level(of: old, at: t) * breathOpacity(at: t)
            stopBreath()
            phaseAt = t
        }
        .task(id: phaseAt) {
            guard breathing, open, !reduceMotion else { return }
            guard (try? await Task.sleep(for: .seconds(Self.breathIn))) != nil, breathing, open else { return }
            breathAt = .now
            withAnimation(.easeInOut(duration: Self.breath / 2).repeatForever(autoreverses: true)) { dim = true }
        }
        .task(id: [openedAt, closedAt, phaseAt, springAt, crossAt]) {
            try? await Task.sleep(for: .seconds(Self.settle + 2.6))
            wake += 1
        }
        .task {
            _ = try? await ShaderLibrary.askRim(.float2(1, 1), .float(1), .float(1), .float(0), .float(Self.rimSigma),
                                                .color(.clear), .color(.clear), .color(.clear))
                .compile(as: .colorEffect)
            _ = try? await AskSpark.shader(turn: 0, grey: 0, pixel: 1).compile(as: .colorEffect)
        }
        .task(id: rim.at) {
            guard (try? await Task.sleep(for: .seconds(Self.rimSettle))) != nil else { return }
            wake += 1
        }
    }

    private var active: Bool {
        _ = wake
        let now = Date.now
        return (crossed && now.timeIntervalSince(crossAt) < Self.reachIn)
            || (open && now.timeIntervalSince(openedAt) < Self.settle + 2.5)
            || now.timeIntervalSince(closedAt) < 1
            || now.timeIntervalSince(phaseAt) < 1.2
            || now.timeIntervalSince(springAt) < 1
            || now.timeIntervalSince(rim.at) < Self.rimSettle
    }

    private func frame(at now: Date, size: CGSize) -> some View {
        let p = springing(now) ? Self.shown(from: springFrom, to: springTo, at: springAt, now: now, tossed: springTossed) : pull
        let palette = Palette()
        return ZStack(alignment: .top) {
            band(now: now, p: p, size: size, palette: palette)
            rimLight(now: now, size: size, palette: palette)
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private var opened: Bool { openedAt > closedAt }

    private func springing(_ now: Date) -> Bool {
        now.timeIntervalSince(springAt) < 2
    }

    private func reach(_ now: Date, _ p: Double) -> Double {
        if !opened && now.timeIntervalSince(closedAt) < Self.closeDuration { return 1 }
        return Self.smooth(min(1, max(0, (p - commit) / max(0.01, 1 - commit))) * 1.25)
    }

    private func returnFade(_ now: Date, _ p: Double) -> Double {
        let settled = Self.smooth((now.timeIntervalSince(openedAt) - 0.3) / 0.3)
        let back = Double(max(0, parkDistance * (1 - p)) / Self.fadeSpan)
        return 1 - settled * Self.smooth(back)
    }

    private func band(now: Date, p: Double, size: CGSize, palette: Palette) -> some View {
        let strength = palette.peak * lamp(now, p)
        let shown = strength > 0.001
        return halo(strength: shown ? strength : 0, edge: shown ? restBottom - parkDistance * p + failSink(now) : 0,
                    width: size.width, spread: shown ? spread(now) : 1, ring: 640 + 760 * spreading(now), height: 300, palette: palette)
            .frame(width: size.width, height: size.height)
            .drawingGroup()
            .opacity(shown ? 1 : 0)
            .transaction { $0.animation = nil }
            .opacity(dim ? Self.breathLow : 1)
    }

    private func lamp(_ now: Date, _ p: Double) -> Double {
        let level = bandLevel(at: now, open: opened), reach = reach(now, p)
        guard opened else {
            let armed = !settled && crossAt > closedAt ? Self.armed * rim.value(now, rise: Self.rimIn, fall: Self.rimOut) : 0
            return max(level * reach * returnFade(now, p), armed)
        }
        let held = held(now)
        return max(held, held + (level - held) * reach) * returnFade(now, p)
    }

    private func held(_ now: Date) -> Double {
        Self.armed * carried * (1 - Self.smooth((now.timeIntervalSince(openedAt) - Self.settle - 0.4) / 0.3))
    }

    private func spreading(_ now: Date) -> Double {
        reduceMotion ? 1 : 1 - pow(1 - min(1, max(0, now.timeIntervalSince(spreadAt) / Self.reachIn)), 3)
    }

    private func breathOpacity(at now: Date) -> Double {
        guard let breathAt, dim else { return 1 }
        let half = Self.breath / 2
        let cycle = now.timeIntervalSince(breathAt).truncatingRemainder(dividingBy: Self.breath)
        let x = cycle < half ? cycle / half : 2 - cycle / half
        return 1 - (1 - Self.breathLow) * UnitCurve.easeInOut.value(at: x)
    }

    private func stopBreath() {
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { dim = false }
        breathAt = nil
    }

    private func halo(strength: Double, edge: CGFloat, width: CGFloat, spread: Double, ring: Double, height: CGFloat,
                      palette: Palette) -> some View {
        Rectangle()
            .fill(.white)
            .colorEffect(ShaderLibrary.askHalo(
                .float2((cardSpan.lowerBound + cardSpan.upperBound) / 2, (cardSpan.upperBound - cardSpan.lowerBound) / 2),
                .float(edge), .float(height), .float(corner), .float(strength),
                .float3(palette.hi.r, palette.hi.g, palette.hi.b),
                .float3(palette.mid.r, palette.mid.g, palette.mid.b),
                .float3(palette.low.r, palette.low.g, palette.low.b),
                .float(3.0 / 255), .float(width), .float(spread),
                .float2(island.rest.midX, island.rest.midY), .float(ring)))
    }

    private func spread(_ now: Date) -> Double {
        let tO = now.timeIntervalSince(openedAt)
        return opened && phase == .idle && !reduceMotion && !settled && carried == 0 ? Self.smooth((tO - 0.05) / (Self.settle + 0.25)) : 1
    }

    private func rimOpenShown(_ now: Date) -> Double {
        let t = now.timeIntervalSince(openedAt)
        return carried > 0 ? 1 - Self.smooth((t - Self.rimLeaves) / Self.rimRest) : 1 - Self.smooth((t - Self.settle - 0.25) / 0.5)
    }

    private func rimLight(now: Date, size: CGSize, palette: Palette) -> some View {
        let lit = settled ? 0 : rim.value(now, rise: Self.rimIn, fall: Self.rimOut)
        let tone = palette.peak / 0.62
        let a = lit * tone
        let settle = Self.settle
        let tO = now.timeIntervalSince(openedAt)
        let radius: CGFloat = island.hasIsland ? 55 : 39
        let bandEnd = restBottom - parkDistance + 240
        let drop: CGFloat = opened && carried == 0 ? 170 + (max(170, bandEnd - radius) - 170) * Self.smooth(tO / (settle + 0.2)) : 170
        let top = opened ? 1 - Self.smooth((tO - (carried > 0 ? Self.rimLeaves : settle)) / Self.rimRest) : 1
        let side = opened ? rimOpenShown(now) : 1
        let reach = spreading(now)
        let h = max(1, size.height)
        let at = { (y: CGFloat) in Double(min(1, max(0, y / h))) }
        let fade: [Gradient.Stop] = [
            (0, top), (radius * 0.9, (top + side) / 2), (radius + drop * 0.3, side),
            (radius + drop * 0.55, 0.6 * side), (radius + drop * 0.8, 0.18 * side), (radius + drop, 0)
        ].map { .init(color: .black.opacity($0.1), location: at($0.0)) }
        let ring = 70 + 490 * reach
        return ZStack(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(stops: (0...10).map { i in
                    let t = Double(i) / 10
                    let shade = t < 0.4 ? palette.hi.mix(palette.mid, t / 0.4) : palette.mid.mix(palette.low, (t - 0.4) / 0.6)
                    return .init(color: shade.color.opacity(0.5 * tone * (1 - Self.smooth(t))), location: t)
                }, startPoint: .top, endPoint: .bottom))
                .frame(height: Self.topGlow)
            Rectangle()
                .fill(.white)
                .frame(width: size.width, height: size.height)
                .colorEffect(ShaderLibrary.askRim(.float2(size), .float(radius), .float(drop), .float(tone),
                                                  .float(Self.rimSigma), .color(palette.low.color),
                                                  .color(palette.mid.color), .color(palette.hi.color)))
        }
        .mask {
            LinearGradient(stops: fade, startPoint: .top, endPoint: .bottom)
                .mask {
                    RadialGradient(stops: [.init(color: .black, location: 0),
                                           .init(color: .black, location: max(0, (ring - 140) / ring)),
                                           .init(color: .clear, location: 1)],
                                   center: UnitPoint(x: 0.5, y: island.rest.midY / h), startRadius: 0, endRadius: ring)
                }
        }
        .drawingGroup()
        .opacity(a > 0.002 ? lit : 0)
        .transaction { $0.animation = nil }
    }

    private static let breath = 2.4
    private static let rimSigma = 0.91
    private static let breathIn = 0.5
    private static let breathHigh = 0.45
    private static let breathLow = 0.19 / 0.45
    private static let breathStill = 0.32

    private func bandLevel(at now: Date, open: Bool) -> Double {
        guard open else {
            let t = max(0, now.timeIntervalSince(closedAt)) / Self.closeDuration
            return t >= 1 ? 0 : closeFrom * (1 - Self.strongOut.value(at: t))
        }
        return level(of: phase, at: now)
    }

    private static let settleToDim = 0.8
    private static let failFade = 0.35
    private static let failDrop: CGFloat = 24

    private func failSink(_ now: Date) -> CGFloat {
        guard phase == .failed, !reduceMotion else { return 0 }
        let t = min(1, max(0, now.timeIntervalSince(phaseAt)) / Self.failFade)
        return Self.failDrop * CGFloat(Self.strongOut.value(at: t))
    }
    private static let rest = 0.55
    private static let settledIn = 0.65

    private var breathing: Bool { phase == .thinking || phase == .writing }

    private func level(of phase: AskGlowPhase, at now: Date) -> Double {
        let since = max(0, now.timeIntervalSince(phaseAt))
        switch phase {
        case .thinking, .writing:
            let target = reduceMotion ? Self.breathStill : Self.breathHigh
            return phaseFrom + (target - phaseFrom) * Self.smooth(since / Self.breathIn)
        case .failed:
            return phaseFrom * (1 - Self.strongOut.value(at: min(1, since / Self.failFade)))
        case .answered:
            return phaseFrom + (0.22 - phaseFrom) * Self.strongOut.value(at: min(1, since / Self.settleToDim))
        case .idle:
            let tO = now.timeIntervalSince(openedAt), settle = Self.settle
            if settled { return Self.rest * Self.smooth(tO / Self.settledIn) }
            let crest = settle + (carried > 0 ? 0.15 : 0.3), ebb = settle + (carried > 0 ? 0.15 : 0.4)
            return Self.smooth(tO / crest) * (1 - 0.45 * Self.smooth((tO - ebb) / 0.8))
        }
    }

    nonisolated private static func shown(from: Double, to: Double, at: Date, now: Date, tossed: Bool) -> Double {
        let t = now.timeIntervalSince(at)
        guard t >= 0, t < 2 else { return to }
        guard tossed else { return to + (from - to) * (1 + omega * t) * exp(-omega * t) }
        return to + (from - to) * (1 + (tossOmega - tossSpeed) * t) * exp(-tossOmega * t)
    }

    nonisolated private static let tossOmega = 2 * Double.pi / IslandToss.duration
    nonisolated private static let tossSpeed = IslandToss.speed

    nonisolated private static func smooth(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }
}

private struct Envelope {
    var on = false
    var at = Date.distantPast
    var from = 0.0

    func value(_ now: Date, rise: Double, fall: Double) -> Double {
        let dt = max(0, now.timeIntervalSince(at))
        return on ? 1 - (1 - from) * exp(-dt / rise) : from * exp(-dt / fall)
    }

    mutating func set(_ v: Bool, at now: Date) {
        guard v != on else { return }
        from = value(now, rise: 0.35 / 3, fall: 0.08)
        on = v
        at = now
    }
}

private struct Tone {
    let r: Double, g: Double, b: Double

    init(_ hex: UInt32) {
        r = Double(hex >> 16 & 0xFF) / 255
        g = Double(hex >> 8 & 0xFF) / 255
        b = Double(hex & 0xFF) / 255
    }

    private init(r: Double, g: Double, b: Double) {
        self.r = r
        self.g = g
        self.b = b
    }

    var color: Color { Color(red: r, green: g, blue: b) }

    func mix(_ o: Tone, _ t: Double) -> Tone {
        let t = min(1, max(0, t))
        return Tone(r: r + (o.r - r) * t, g: g + (o.g - g) * t, b: b + (o.b - b) * t)
    }
}

private struct Palette {
    let hi: Tone, mid: Tone, low: Tone, peak: Double

    init() {
        let h = Theme.aiGlowHex
        hi = Tone(h.hi)
        mid = Tone(h.mid)
        low = Tone(h.low)
        peak = 0.62
    }
}

nonisolated private struct RimPath: Shape {
    let radius: CGFloat
    let drop: CGFloat

    func path(in rect: CGRect) -> Path {
        let e: CGFloat = 1.5, w = rect.width, r = radius
        var p = Path()
        p.move(to: CGPoint(x: e, y: r + drop))
        p.addLine(to: CGPoint(x: e, y: r))
        p.addArc(tangent1End: CGPoint(x: e, y: e), tangent2End: CGPoint(x: r, y: e), radius: r - e)
        p.addLine(to: CGPoint(x: w - r, y: e))
        p.addArc(tangent1End: CGPoint(x: w - e, y: e), tangent2End: CGPoint(x: w - e, y: r), radius: r - e)
        p.addLine(to: CGPoint(x: w - e, y: r + drop))
        return p
    }
}
