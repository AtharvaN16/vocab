import SwiftUI
import UIKit

struct EdgePill: View {
    let items: [String]
    let current: Int
    let card: CGRect
    @Binding var hold: CGFloat
    @Binding var scrub: CGFloat?
    var onPick: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pinned: CGFloat?
    @State private var touchOffset: CGFloat?
    @State private var dent: CGFloat = 0
    @State private var pull: CGFloat = 0
    @State private var trail = DentTrail()

    static let box: CGFloat = 260
    static let height: CGFloat = 60
    static let dot: CGFloat = 12
    static let rest: CGFloat = 7
    static let held: CGFloat = 38
    static let strip: CGFloat = 44
    static let pullShift: CGFloat = 10
    static let rimInset: CGFloat = 3
    static let rimBlur: CGFloat = 5
    static let rimOpacity: Double = 0.075
    private static let elastic: CGFloat = 0.2
    private static let space = "edgePill"

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let range = range(origin)
            let y = pinned ?? yAt(current, range)
            let gap = items.count > 1 ? (range.upperBound - range.lowerBound) / CGFloat(items.count - 1) : 0
            ZStack(alignment: .topLeading) {
                if !reduceMotion {
                    FluidDent(e: dent, pull: pull, target: y, low: 90, high: proxy.size.height - 90, trail: trail)
                        .allowsHitTesting(false)
                }
                PillBody(g: hold, y: y, pull: pull, titles: items, widths: items.map(Self.labelWidth),
                         top: range.lowerBound, gap: gap, edge: proxy.size.width, reduce: reduceMotion)
                    .animation(touchOffset == nil ? .spring(response: 0.3, dampingFraction: 0.9) : nil, value: current)
                    .allowsHitTesting(false)
                strip(range, size: proxy.size)
            }
            .coordinateSpace(.named(Self.space))
        }
        .onChange(of: current) {
            if touchOffset == nil, pinned != nil {
                withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { pinned = nil }
            }
        }
    }

    private func range(_ origin: CGPoint) -> ClosedRange<CGFloat> {
        let top = card.minY - origin.y + 14
        let bottom = max(top, card.maxY - origin.y + 8)
        return top...bottom
    }

    private func yAt(_ i: Int, _ r: ClosedRange<CGFloat>) -> CGFloat {
        guard items.count > 1 else { return r.lowerBound }
        return r.lowerBound + CGFloat(i) / CGFloat(items.count - 1) * (r.upperBound - r.lowerBound)
    }

    private func position(_ y: CGFloat, _ r: ClosedRange<CGFloat>) -> CGFloat {
        guard items.count > 1, r.upperBound > r.lowerBound else { return 0 }
        let t = (y - r.lowerBound) / (r.upperBound - r.lowerBound)
        return min(1, max(0, t)) * CGFloat(items.count - 1)
    }

    private func indexAt(_ y: CGFloat, _ r: ClosedRange<CGFloat>) -> Int {
        guard items.count > 1, r.upperBound > r.lowerBound else { return 0 }
        let t = (y - r.lowerBound) / (r.upperBound - r.lowerBound)
        return min(items.count - 1, max(0, Int((t * CGFloat(items.count - 1)).rounded())))
    }

    private func band(_ v: CGFloat, _ r: ClosedRange<CGFloat>) -> CGFloat {
        if v < r.lowerBound { return r.lowerBound - (r.lowerBound - v) * Self.elastic }
        if v > r.upperBound { return r.upperBound + (v - r.upperBound) * Self.elastic }
        return v
    }

    private func strip(_ r: ClosedRange<CGFloat>, size: CGSize) -> some View {
        let top = max(0, r.lowerBound - 60)
        let bottom = min(size.height, r.upperBound + 60)
        return Color.clear
            .contentShape(Rectangle())
            .frame(width: Self.strip, height: max(0, bottom - top))
            .offset(x: size.width - Self.strip, y: top)
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
                    .onChanged { v in
                        if touchOffset == nil { press(at: v.startLocation.y, r) }
                        drag(to: v.location.y, r)
                        let reach = min(1, max(0, (size.width - Self.strip - v.location.x) / 140))
                        if abs(reach - pull) > 0.01 {
                            withAnimation(.spring(response: 0.2, dampingFraction: 0.85)) { pull = reach }
                        }
                    }
                    .onEnded { v in release(velocity: v.velocity.height, r) }
            )
            .accessibilityElement()
            .accessibilityLabel("Sections")
            .accessibilityValue(items[current])
            .accessibilityAdjustableAction { direction in
                switch direction {
                case .increment: if current < items.count - 1 { onPick(current + 1) }
                case .decrement: if current > 0 { onPick(current - 1) }
                @unknown default: break
                }
            }
    }

    private func press(at fy: CGFloat, _ r: ClosedRange<CGFloat>) {
        let y = pinned ?? yAt(current, r)
        touchOffset = abs(fy - y) < 34 ? y - fy : 0
        withAnimation(.spring(response: 0.4, dampingFraction: 0.86)) { hold = 1 }
        withAnimation(.spring(response: 0.36, dampingFraction: 0.8).delay(0.05)) { dent = 1 }
    }

    private func drag(to fy: CGFloat, _ r: ClosedRange<CGFloat>) {
        let y = band(fy + (touchOffset ?? 0), r)
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { pinned = y }
        withAnimation(.interactiveSpring(response: 0.1, dampingFraction: 1)) { scrub = position(y, r) }
        let i = indexAt(min(max(y, r.lowerBound), r.upperBound), r)
        if i != current { onPick(i) }
    }

    private func release(velocity: CGFloat, _ r: ClosedRange<CGFloat>) {
        touchOffset = nil
        if let y = pinned {
            let clamped = min(max(y, r.lowerBound), r.upperBound)
            let speed = clamped == y ? velocity : velocity * Self.elastic
            let distance = yAt(current, r) - y
            let rel = abs(distance) < 4 ? 0 : min(20, max(-20, speed / distance))
            withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0.1, initialVelocity: rel)) { pinned = nil }
            withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: rel)) { scrub = nil }
        } else {
            scrub = nil
        }
        withAnimation(.spring(response: 0.09, dampingFraction: 1)) { dent = 0 }
        withAnimation(.spring(response: 0.2, dampingFraction: 0.85)) { pull = 0 }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.95).delay(0.05)) { hold = 0 }
    }

    static func labelWidth(_ title: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: 23, weight: .bold)
        return ceil((title as NSString).size(withAttributes: [.font: font]).width) + 46
    }
}

private struct PillBody: View, Animatable {
    var g: CGFloat
    var y: CGFloat
    var pull: CGFloat
    let titles: [String]
    let widths: [CGFloat]
    let top: CGFloat
    let gap: CGFloat
    let edge: CGFloat
    let reduce: Bool

    var animatableData: AnimatablePair<CGFloat, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(g, AnimatablePair(y, pull)) }
        set { g = newValue.first; y = newValue.second.first; pull = newValue.second.second }
    }

    var body: some View {
        let last = CGFloat(max(0, titles.count - 1))
        let exact = gap > 0 ? min(last, max(0, (y - top) / gap)) : 0
        let q = reduce ? exact.rounded() : exact
        let i0 = Int(q.rounded(.down))
        let i1 = min(titles.count - 1, i0 + 1)
        let w = widths[i0] + (widths[i1] - widths[i0]) * (q - CGFloat(i0))
        let gc = min(1, max(0, g))
        let gs = reduce ? 1 : max(0, g)
        let pw = EdgePill.dot + (w - EdgePill.dot) * gs
        let ph = EdgePill.dot + (EdgePill.height - EdgePill.dot) * gs
        let mr = reduce ? EdgePill.held : EdgePill.rest + (EdgePill.held - EdgePill.rest) * g
        let t = reduce ? 1 : min(1, max(0, (gc - 0.35) / 0.55))
        ZStack {
            Rectangle().fill(reduce ? Theme.cardControl : Color.ink3.mix(with: Theme.cardControl, by: Double(gc), in: .device))
            VStack(spacing: 0) {
                ForEach(titles.indices, id: \.self) { i in
                    Text(titles[i])
                        .font(.system(size: 23, weight: .bold))
                        .foregroundStyle(.ink)
                        .lineLimit(1)
                        .padding(.trailing, 6)
                        .frame(width: EdgePill.box, height: EdgePill.height)
                }
            }
            .frame(width: EdgePill.box, height: EdgePill.height, alignment: .top)
            .offset(y: -q * EdgePill.height)
            .opacity(t * t * (3 - 2 * t))
            InnerRim(width: pw, height: ph, inset: EdgePill.rimInset)
                .fill(Color.white.opacity(EdgePill.rimOpacity), style: FillStyle(eoFill: true))
                .blur(radius: EdgePill.rimBlur)
                .opacity(reduce ? 1 : gc)
        }
        .frame(width: EdgePill.box, height: EdgePill.height)
        .clipShape(CentredCapsule(width: pw, height: ph))
        .opacity(reduce ? gc : 1)
        .offset(x: edge - mr - pw / 2 - EdgePill.box / 2 - EdgePill.pullShift * pull, y: y - EdgePill.height / 2)
    }
}

nonisolated private struct InnerRim: Shape {
    let width: CGFloat
    let height: CGFloat
    let inset: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path(rect.insetBy(dx: -20, dy: -20))
        let w = max(0, width - inset * 2)
        let h = max(0, height - inset * 2)
        p.addRoundedRect(in: CGRect(x: rect.midX - w / 2, y: rect.midY - h / 2, width: w, height: h),
                         cornerSize: CGSize(width: h / 2, height: h / 2), style: .continuous)
        return p
    }
}

nonisolated private struct CentredCapsule: Shape {
    let width: CGFloat
    let height: CGFloat

    func path(in rect: CGRect) -> Path {
        let r = CGRect(x: rect.midX - width / 2, y: rect.midY - height / 2, width: width, height: height)
        return Path(roundedRect: r, cornerRadius: height / 2, style: .continuous)
    }
}

private final class DentTrail {
    private(set) var y: CGFloat = 0
    private(set) var velocity: CGFloat = 0
    private var last: Date?
    private static let stiffness: CGFloat = 4874
    private static let damping: CGFloat = 83.8

    func settled(at target: CGFloat) -> Bool {
        abs(y - target) < 0.05 && abs(velocity) < 1
    }

    func step(to target: CGFloat, at now: Date, snap: Bool) {
        defer { last = now }
        guard !snap, let last else {
            y = target
            velocity = 0
            return
        }
        let dt = CGFloat(min(0.05, now.timeIntervalSince(last)))
        guard dt > 0 else { return }
        let h: CGFloat = dt / 6
        for _ in 0..<6 {
            let force: CGFloat = -Self.stiffness * (y - target) - Self.damping * velocity
            velocity += force * h
            y += velocity * h
        }
        if settled(at: target) {
            y = target
            velocity = 0
        }
    }
}

private struct FluidDent: View, Animatable {
    var e: CGFloat
    var pull: CGFloat
    let target: CGFloat
    let low: CGFloat
    let high: CGFloat
    let trail: DentTrail

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(e, pull) }
        set { e = newValue.first; pull = newValue.second }
    }

    var body: some View {
        TimelineView(.animation(paused: e <= 0.002 || trail.settled(at: target))) { context in
            let _ = trail.step(to: target, at: context.date, snap: e < 0.05)
            EdgeDent(y: min(max(trail.y, low), max(low, high)), e: e,
                     stretch: min(1, max(-1, trail.velocity / 1400)), pull: pull)
                .fill(.black)
        }
    }
}

nonisolated private struct EdgeDent: Shape {
    let y: CGFloat
    let e: CGFloat
    let stretch: CGFloat
    let pull: CGFloat

    private static let depth: CGFloat = 18
    private static let flat: CGFloat = 26
    private static let falloff: CGFloat = 42
    private static let wave: CGFloat = 80

    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard e > 0.002 else { return p }
        let ec = min(1, max(0, e))
        let st = stretch
        let d = Self.depth * e * (1 + 0.6 * pull) * (1 - 0.15 * abs(st))
        let a = Self.flat * ec * (1 - 0.4 * abs(st))
        let kk = min(1, max(0, (ec - 0.3) / 0.7))
        let k = kk * kk * (3 - 2 * kk)
        let lUp = Self.falloff * (1 + 1.1 * max(0, st) - 0.3 * max(0, -st))
        let lDown = Self.falloff * (1 + 1.1 * max(0, -st) - 0.3 * max(0, st))
        let spanUp = max(a + lUp, Self.wave * (1 - k) + (a + lUp) * k)
        let spanDown = max(a + lDown, Self.wave * (1 - k) + (a + lDown) * k)
        let x0 = rect.maxX
        p.move(to: CGPoint(x: x0 + 1, y: y - spanUp))
        var yy = y - spanUp
        while yy <= y + spanDown + 0.01 {
            let dy = abs(yy - y)
            let wave = dy < Self.wave ? 0.5 * (1 + cos(.pi * dy / Self.wave)) : 0
            let l = yy < y ? lUp : lDown
            let z = dy - a
            let soft: CGFloat
            if z <= 0 { soft = 1 } else if z >= l { soft = 0 } else {
                let t = z / l
                soft = 1 - t * t * t * (t * (6 * t - 15) + 10)
            }
            p.addLine(to: CGPoint(x: x0 - d * (wave * (1 - k) + soft * k), y: yy))
            yy += 1
        }
        p.addLine(to: CGPoint(x: x0 + 1, y: y + spanDown))
        p.closeSubpath()
        return p
    }
}
