import SwiftUI

enum AskGlowPhase: Equatable {
    case idle
    case thinking
    case answered
}

enum AskOpenStyle: String, CaseIterable, Identifiable {
    case settle, gather, ebb, curtain
    static let key = "askOpenStyle"
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum AskRestGlow: String, CaseIterable, Identifiable {
    case stays, exits
    static let key = "askRestGlow"
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
}

enum AskFieldGlow: String, CaseIterable, Identifiable {
    case off, on
    static let key = "askFieldGlow"
    var id: String { rawValue }
    var title: String { self == .on ? "On" : "Off" }
}

private struct GlowLevels {
    var rest = 0.0
    var flash = 0.0
    var field = 0.0
    var k = 0.0
    var tO = 0.0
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
    var bleed = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var springFrom = 0.0
    @State private var springTo = 0.0
    @State private var springAt = Date.distantPast
    @State private var rim = Envelope()
    @State private var crossAt = Date.distantPast
    @State private var openedAt = Date.distantPast
    @State private var closedAt = Date.distantPast
    @State private var closeFrom = 0.0
    @State private var phaseAt = Date.distantPast
    @State private var wake = 0
    @AppStorage(AskOpenStyle.key) private var styleRaw = AskOpenStyle.settle.rawValue
    @AppStorage(AskRestGlow.key) private var restRaw = AskRestGlow.stays.rawValue
    @AppStorage(AskFieldGlow.key) private var fieldRaw = AskFieldGlow.off.rawValue
    @State private var variantCloseFrom = GlowLevels()

    private var style: AskOpenStyle { AskOpenStyle(rawValue: styleRaw) ?? .settle }
    private var stays: Bool { restRaw != AskRestGlow.exits.rawValue }
    private var field: Bool { !stays && fieldRaw == AskFieldGlow.on.rawValue }
    private var variant: Bool { style != .settle || !stays }
    private static let restLevel = 0.55
    private static let flashBoost = 1.2
    private static let hold = 0.2
    private static let leave = 0.9

    static let settle = 0.49
    private static let closeDuration = 0.45
    private static let strongOut = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.23, y: 1), endControlPoint: UnitPoint(x: 0.32, y: 1))
    private static let topGlow: CGFloat = 120
    nonisolated private static let omega = 2 * Double.pi / 0.45
    private static let rimIn = 0.35 / 3
    private static let rimOut = 0.08
    private static let fadeSpan: CGFloat = 100

    var body: some View {
        TimelineView(.animation(paused: !active)) { context in
            GeometryReader { geo in
                frame(at: context.date, size: geo.size)
            }
        }
        .onChange(of: pull) { old, new in
            let now = Date.now
            if abs(new - old) > 0.04 {
                springFrom = Self.shown(from: springFrom, to: springTo, at: springAt, now: now)
                springAt = now
            } else {
                springAt = .distantPast
            }
            springTo = new
        }
        .onChange(of: crossed) { _, now in
            let t = Date.now
            if now && !open { crossAt = t }
            rim.set(now || open, at: t)
        }
        .onChange(of: open) { was, now in
            let t = Date.now
            if now {
                openedAt = t
            } else if was {
                variantCloseFrom = variantLevels(at: t, open: true)
                closeFrom = bandLevel(at: t, open: true)
                closedAt = t
                rim = Envelope(on: false, at: t, from: rim.value(t, rise: Self.rimIn, fall: Self.rimOut) * rimOpenShown(t))
                return
            }
            rim.set(now || crossed, at: t)
        }
        .onChange(of: phase) { phaseAt = .now }
        .task(id: [openedAt, closedAt, phaseAt, springAt, crossAt]) {
            try? await Task.sleep(for: .seconds(Self.settle + 2.6))
            wake += 1
        }
    }

    private var active: Bool {
        _ = wake
        let now = Date.now
        return (pull > 0.002 && !open) || crossed
            || (open && now.timeIntervalSince(openedAt) < Self.settle + 2.5)
            || now.timeIntervalSince(closedAt) < 1
            || now.timeIntervalSince(phaseAt) < 1.2
            || now.timeIntervalSince(springAt) < 1
    }

    private func frame(at now: Date, size: CGSize) -> some View {
        let p = Self.shown(from: springFrom, to: springTo, at: springAt, now: now)
        let palette = Palette(light: scheme == .light)
        return ZStack(alignment: .top) {
            if variant {
                variantFrame(now: now, p: p, size: size, palette: palette)
            } else if !bleed {
                band(now: now, p: p, size: size, palette: palette)
                rimLight(now: now, size: size, palette: palette)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
    }

    private func reach(_ now: Date, _ p: Double) -> Double {
        if !open && now.timeIntervalSince(closedAt) < Self.closeDuration { return 1 }
        return Self.smooth(min(1, max(0, (p - commit) / max(0.01, 1 - commit))) * 1.25)
    }

    private func returnFade(_ now: Date, _ p: Double) -> Double {
        let settled = Self.smooth((now.timeIntervalSince(openedAt) - 0.3) / 0.3)
        let back = Double(max(0, parkDistance * (1 - p)) / Self.fadeSpan)
        return 1 - settled * Self.smooth(back)
    }

    private func band(now: Date, p: Double, size: CGSize, palette: Palette) -> some View {
        let level = bandLevel(at: now, open: open)
        let gather = gathered(now)
        let strength = palette.peak * level * reach(now, p) * returnFade(now, p)
        let edge = restBottom - parkDistance * p - 22 * gather
        let height = 300 * (1 - 0.6 * gather)
        let radius = Theme.cardShape.cornerSize.width
        return Rectangle()
            .fill(.white)
            .colorEffect(ShaderLibrary.askHalo(
                .float2((cardSpan.lowerBound + cardSpan.upperBound) / 2, (cardSpan.upperBound - cardSpan.lowerBound) / 2),
                .float(edge), .float(height), .float(radius), .float(strength),
                .float3(palette.hi.r, palette.hi.g, palette.hi.b),
                .float3(palette.mid.r, palette.mid.g, palette.mid.b),
                .float3(palette.low.r, palette.low.g, palette.low.b),
                .float(3.0 / 255)))
            .frame(width: size.width, height: size.height)
            .mask(LinearGradient(stops: sides(now), startPoint: .leading, endPoint: .trailing))
            .opacity(strength > 0.001 ? 1 : 0)
    }

    private func edgeBleed(now: Date, p: Double, palette: Palette) -> some View {
        let gather = gathered(now)
        let strength = palette.peak * bandLevel(at: now, open: open) * reach(now, p)
        let edge = restBottom - parkDistance * p - 22 * gather
        let spill: CGFloat = 36
        let stops = (0...8).map { i -> Gradient.Stop in
            let t = Double(i) / 8
            return .init(color: palette.hi.color.opacity(strength * 0.68 * Self.smooth(t)), location: t)
        }
        return Rectangle()
            .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
            .frame(height: spill)
            .offset(y: edge - spill)
            .mask(LinearGradient(stops: sides(now), startPoint: .leading, endPoint: .trailing))
            .opacity(strength > 0.001 ? 1 : 0)
    }

    private func sides(_ now: Date) -> [Gradient.Stop] {
        let tO = now.timeIntervalSince(openedAt)
        let spread = open && phase == .idle && !reduceMotion ? Self.smooth((tO - 0.05) / (Self.settle + 0.25)) : 1
        return (0...12).map { i -> Gradient.Stop in
            let x = abs(Double(i) / 6 - 1)
            return .init(color: .black.opacity(spread + (1 - spread) * Self.smooth(pow(x, 0.8))), location: Double(i) / 12)
        }
    }

    private func rimOpenShown(_ now: Date) -> Double {
        1 - Self.smooth((now.timeIntervalSince(openedAt) - Self.settle - 0.25) / 0.5)
    }

    private func rimLight(now: Date, size: CGSize, palette: Palette) -> some View {
        let light = scheme == .light
        let a = rim.value(now, rise: Self.rimIn, fall: Self.rimOut) * palette.peak / 0.62 * (light ? 0.7 : 1)
        let settle = Self.settle
        let tO = now.timeIntervalSince(openedAt)
        let radius: CGFloat = island.hasIsland ? 55 : 39
        let bandEnd = restBottom - parkDistance + 240
        let drop: CGFloat = open ? 170 + (max(170, bandEnd - radius) - 170) * Self.smooth(tO / (settle + 0.2)) : 170
        let top = open ? 1 - Self.smooth((tO - settle) / 0.35) : 1
        let side = open ? rimOpenShown(now) : 1
        let reach = reduceMotion ? 1 : 1 - pow(1 - min(1, max(0, now.timeIntervalSince(crossAt) / 0.6)), 3)
        let h = max(1, size.height)
        let at = { (y: CGFloat) in Double(min(1, max(0, y / h))) }
        let fade: [Gradient.Stop] = [
            (0, top), (radius * 0.9, (top + side) / 2), (radius + drop * 0.3, side),
            (radius + drop * 0.55, 0.6 * side), (radius + drop * 0.8, 0.18 * side), (radius + drop, 0)
        ].map { .init(color: .black.opacity($0.1), location: at($0.0)) }
        let ring = 70 + 490 * reach
        let path = RimPath(radius: radius, drop: drop)
        return ZStack(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(stops: (0...10).map { i in
                    let t = Double(i) / 10
                    let tone = t < 0.4 ? palette.hi.mix(palette.mid, t / 0.4) : palette.mid.mix(palette.low, (t - 0.4) / 0.6)
                    return .init(color: tone.color.opacity(0.5 * a * (1 - Self.smooth(t))), location: t)
                }, startPoint: .top, endPoint: .bottom))
                .frame(height: Self.topGlow)
            path.stroke(palette.low.color.opacity(0.3 * a), lineWidth: 64).blur(radius: 30)
            path.stroke(palette.mid.color.opacity(0.28 * a), lineWidth: 34).blur(radius: 16)
            path.stroke(palette.hi.color.opacity(0.2 * a), lineWidth: 14).blur(radius: 8)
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
        .opacity(a > 0.002 ? 1 : 0)
    }

    private func bandLevel(at now: Date, open: Bool) -> Double {
        guard open else {
            let t = max(0, now.timeIntervalSince(closedAt)) / Self.closeDuration
            return t >= 1 ? 0 : closeFrom * (1 - Self.strongOut.value(at: t))
        }
        let since = now.timeIntervalSince(phaseAt)
        switch phase {
        case .thinking:
            return 0.55 * (1 - Self.smooth(since / 0.6))
        case .answered:
            return 0.22 * (1 - exp(-since / 0.25))
        case .idle:
            let tO = now.timeIntervalSince(openedAt), settle = Self.settle
            return Self.smooth(tO / (settle + 0.3)) * (1 - 0.45 * Self.smooth((tO - settle - 0.4) / 0.8))
        }
    }

    private func gathered(_ now: Date) -> Double {
        let since = max(0, now.timeIntervalSince(phaseAt))
        switch phase {
        case .thinking: return 1 - exp(-since / 0.12)
        case .answered: return exp(-since / 0.12)
        case .idle: return 0
        }
    }

    @ViewBuilder
    private func variantFrame(now: Date, p: Double, size: CGSize, palette: Palette) -> some View {
        let levels = variantLevels(at: now, open: open)
        if bleed {
            let settleLevel = bandLevel(at: now, open: open)
            edgeBleed(now: now, p: p, palette: palette)
                .opacity(stays ? 1 : min(1, (levels.rest + levels.flash) / max(0.001, settleLevel)))
        } else {
            variantBands(now: now, p: p, size: size, palette: palette, levels: levels)
            variantField(strength: palette.peak * levels.field * reach(now, p), k: levels.k, palette: palette)
            variantRimLight(now: now, size: size, palette: palette, levels: levels)
        }
    }

    private func variantBands(now: Date, p: Double, size: CGSize, palette: Palette, levels: GlowLevels) -> some View {
        let gather = gathered(now)
        let r = reach(now, p)
        let edge = restBottom - parkDistance * p
        let k = reduceMotion ? 0 : levels.k
        var flashEdge = edge
        var flashHeight: CGFloat = style == .curtain ? 380 : 300
        switch style {
        case .gather:
            flashEdge -= 34 * k
            flashHeight *= 1 - 0.82 * k
        case .ebb:
            flashHeight *= 1 - 0.25 * k
        case .curtain:
            flashHeight += (300 - flashHeight) * k
        case .settle:
            break
        }
        return ZStack(alignment: .top) {
            variantLayer(strength: palette.peak * levels.rest * r, edge: edge - 22 * gather,
                         height: 300 * (1 - 0.6 * gather), palette: palette)
            variantLayer(strength: palette.peak * levels.flash * r, edge: flashEdge, height: flashHeight, palette: palette)
                .mask { variantFlashMask(k: k, size: size, cardBottom: edge) }
        }
        .frame(width: size.width, height: size.height, alignment: .top)
        .mask { variantEntryMask(now: now, tO: levels.tO, size: size, cardBottom: edge) }
    }

    private func variantLayer(strength: Double, edge: CGFloat, height: CGFloat, palette: Palette) -> some View {
        let end = max(1, edge + height)
        let stops = [Gradient.Stop(color: palette.mid.color.opacity(strength * 0.45), location: 0)]
            + (0...12).map { i -> Gradient.Stop in
                let t = Double(i) / 12
                let tone = t < 0.4 ? palette.hi.mix(palette.mid, t / 0.4) : palette.mid.mix(palette.low, (t - 0.4) / 0.6)
                let falloff = exp(-3.2 * t * t) * (1 - Self.smooth((t - 0.75) / 0.25))
                return .init(color: tone.color.opacity(strength * 0.8 * falloff), location: min(1, max(0, (edge + height * t) / end)))
            }
        return Rectangle()
            .fill(LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom))
            .colorEffect(ShaderLibrary.askDither(.float(3.0 / 255)))
            .frame(height: end)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .opacity(strength > 0.001 ? 1 : 0)
    }

    private func variantField(strength: Double, k: Double, palette: Palette) -> some View {
        let height: CGFloat = reduceMotion ? 260 : 260 - 40 * (1 - Self.smooth((k - 0.15) / 0.7))
        let stops = (0...12).map { i -> Gradient.Stop in
            let t = Double(i) / 12
            let tone = t < 0.4 ? palette.hi.mix(palette.mid, t / 0.4) : palette.mid.mix(palette.low, (t - 0.4) / 0.6)
            return .init(color: tone.color.opacity(strength * 0.8 * (1 - Self.smooth(t))), location: t)
        }
        return Rectangle()
            .fill(LinearGradient(stops: stops, startPoint: .bottom, endPoint: .top))
            .colorEffect(ShaderLibrary.askDither(.float(3.0 / 255)))
            .frame(height: height)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .opacity(strength > 0.001 ? 1 : 0)
    }

    @ViewBuilder
    private func variantFlashMask(k: Double, size: CGSize, cardBottom: CGFloat) -> some View {
        let w = Double(size.width)
        if k <= 0.001 {
            Color.black
        } else {
            switch style {
            case .gather:
                let wide = w * 1.28
                let hw = wide + (Double(island.rest.width) / 2 + 6 - wide) * k
                LinearGradient(stops: Self.across(w) { d in 1 - Self.smooth((d - hw * 0.35) / (hw * 0.65)) },
                               startPoint: .leading, endPoint: .trailing)
            case .ebb:
                let keep = { (n: Double) in (1 - k) + k * Self.smooth(pow(min(1, max(0, n)), 0.8)) }
                let h = max(1, Double(size.height)), bottom = max(1, Double(cardBottom))
                ZStack {
                    LinearGradient(stops: Self.across(w) { d in keep(d / (w / 2)) }, startPoint: .leading, endPoint: .trailing)
                    LinearGradient(stops: (0...24).map { i in
                        let y = bottom * Double(i) / 24
                        return .init(color: .black.opacity(keep(1 - y / bottom)), location: min(1, y / h))
                    }, startPoint: .top, endPoint: .bottom)
                }
            case .settle, .curtain:
                Color.black
            }
        }
    }

    @ViewBuilder
    private func variantEntryMask(now: Date, tO: Double, size: CGSize, cardBottom: CGFloat) -> some View {
        if style == .curtain && open && !reduceMotion {
            let h = max(1, size.height)
            let front = cardBottom - 10 + 470 * Self.easeOut(tO / 0.75)
            let lower = min(1, max(0, (front - 160) / h)), upper = min(1, max(lower + 0.0001, front / h))
            LinearGradient(stops: [.init(color: .black, location: lower), .init(color: .clear, location: upper)],
                           startPoint: .top, endPoint: .bottom)
        } else {
            let spread = open && phase == .idle && !reduceMotion && style != .curtain
                ? Self.smooth((now.timeIntervalSince(openedAt) - 0.05) / (Self.settle + 0.25)) : 1
            LinearGradient(stops: (0...12).map { i -> Gradient.Stop in
                let x = abs(Double(i) / 6 - 1)
                return .init(color: .black.opacity(spread + (1 - spread) * Self.smooth(pow(x, 0.8))), location: Double(i) / 12)
            }, startPoint: .leading, endPoint: .trailing)
        }
    }

    private func variantRimLight(now: Date, size: CGSize, palette: Palette, levels: GlowLevels) -> some View {
        let light = scheme == .light
        let tO = now.timeIntervalSince(openedAt)
        let cut: Double = style != .curtain ? 1 : open ? 1 - Self.smooth(tO / 0.2) : 0
        let a = rim.value(now, rise: Self.rimIn, fall: Self.rimOut) * palette.peak / 0.62 * (light ? 0.7 : 1) * cut
        let settle = Self.settle
        let radius: CGFloat = island.hasIsland ? 55 : 39
        let bandEnd = restBottom - parkDistance + 240
        let drop: CGFloat = open ? 170 + (max(170, bandEnd - radius) - 170) * Self.smooth(tO / (settle + 0.2)) : 170
        let top = open ? 1 - Self.smooth((tO - settle) / 0.35) : 1
        let side = !open ? 1
            : style == .ebb && !reduceMotion ? 1 - Self.smooth((levels.k - 0.2) / 0.8)
            : rimOpenShown(now)
        let reach = reduceMotion ? 1 : 1 - pow(1 - min(1, max(0, now.timeIntervalSince(crossAt) / 0.6)), 3)
        let h = max(1, size.height)
        let at = { (y: CGFloat) in Double(min(1, max(0, y / h))) }
        let fade: [Gradient.Stop] = [
            (0, top), (radius * 0.9, (top + side) / 2), (radius + drop * 0.3, side),
            (radius + drop * 0.55, 0.6 * side), (radius + drop * 0.8, 0.18 * side), (radius + drop, 0)
        ].map { .init(color: .black.opacity($0.1), location: at($0.0)) }
        let ring = 70 + 490 * reach
        let path = RimPath(radius: radius, drop: drop)
        return ZStack(alignment: .top) {
            Rectangle()
                .fill(LinearGradient(stops: (0...10).map { i in
                    let t = Double(i) / 10
                    let tone = t < 0.4 ? palette.hi.mix(palette.mid, t / 0.4) : palette.mid.mix(palette.low, (t - 0.4) / 0.6)
                    return .init(color: tone.color.opacity(0.5 * a * (1 - Self.smooth(t))), location: t)
                }, startPoint: .top, endPoint: .bottom))
                .frame(height: Self.topGlow)
            path.stroke(palette.low.color.opacity(0.3 * a), lineWidth: 64).blur(radius: 30)
            path.stroke(palette.mid.color.opacity(0.28 * a), lineWidth: 34).blur(radius: 16)
            path.stroke(palette.hi.color.opacity(0.2 * a), lineWidth: 14).blur(radius: 8)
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
        .opacity(a > 0.002 ? 1 : 0)
    }

    private func variantLevels(at now: Date, open: Bool) -> GlowLevels {
        guard open else {
            let t = max(0, now.timeIntervalSince(closedAt)) / Self.closeDuration
            let f = t >= 1 ? 0 : 1 - Self.strongOut.value(at: t)
            var closing = variantCloseFrom
            closing.rest *= f
            closing.flash *= f
            closing.field *= f
            return closing
        }
        let tO = now.timeIntervalSince(openedAt)
        let fill = style != .curtain
        let peakAt = fill ? Self.settle + 0.3 : 0.75
        let entry = fill ? Self.smooth(tO / peakAt) : Self.easeOut(tO / 0.5)
        let k = Self.smooth((tO - peakAt - Self.hold) / Self.leave)
        let restTarget = stays ? Self.restLevel : 0
        let fieldTarget = field ? Self.restLevel : 0
        let boost = reduceMotion ? 1 : Self.flashBoost
        let flash: Double
        switch style {
        case .settle: flash = (1 - restTarget) * entry * (1 - k)
        case .gather: flash = boost * entry * (1 - Self.smooth((k - 0.45) / 0.55))
        case .ebb: flash = boost * entry * (1 - Self.smooth((k - 0.5) / 0.5))
        case .curtain: flash = boost * entry * (1 - k)
        }
        let settled = style == .settle ? entry : Self.smooth((k - 0.15) / 0.7)
        let since = now.timeIntervalSince(phaseAt)
        func phased(_ idle: Double, _ target: Double) -> Double {
            switch phase {
            case .thinking: return target * (1 - Self.smooth(since / 0.6))
            case .answered: return 0.4 * target * (1 - exp(-since / 0.25))
            case .idle: return idle
            }
        }
        return GlowLevels(rest: phased(restTarget * settled, restTarget), flash: flash,
                          field: phased(fieldTarget * Self.smooth((k - 0.15) / 0.7), fieldTarget), k: k, tO: tO)
    }

    private static func across(_ w: Double, _ keep: (Double) -> Double) -> [Gradient.Stop] {
        (0...24).map { i in
            let x = Double(i) / 24 * w
            return .init(color: .black.opacity(min(1, max(0, keep(abs(x - w / 2))))), location: Double(i) / 24)
        }
    }

    nonisolated private static func easeOut(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return 1 - pow(1 - t, 3)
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

    init(light: Bool) {
        hi = Tone(light ? 0xB488F2 : 0xE8D5FF)
        mid = Tone(light ? 0x9D6EDD : 0xB488F2)
        low = Tone(0x9D6EDD)
        peak = light ? 0.5 : 0.62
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
