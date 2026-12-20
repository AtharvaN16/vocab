import SwiftUI
import UIKit

struct EdgePill: View {
    struct Item: Equatable {
        let title: String
        let motif: SectionMotif.Kind?
    }

    let items: [Item]
    let current: Int
    let card: CGRect
    @Binding var hold: CGFloat
    var onPick: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pinned: CGFloat?
    @State private var touchOffset: CGFloat?
    @State private var dent: CGFloat = 0
    @State private var width: CGFloat = 0
    @State private var labels: [RollItem] = []

    static let box: CGFloat = 260
    static let height: CGFloat = 60
    static let dot: CGFloat = 8
    static let rest: CGFloat = 7
    static let held: CGFloat = 38
    static let strip: CGFloat = 44
    private static let elastic: CGFloat = 0.2
    private static let space = "edgePill"

    var body: some View {
        GeometryReader { proxy in
            let origin = proxy.frame(in: .global).origin
            let range = range(origin)
            let y = pinned ?? yAt(current, range)
            ZStack(alignment: .topLeading) {
                if !reduceMotion {
                    EdgeDent(y: min(max(y, 90), proxy.size.height - 90), e: dent)
                        .fill(.black)
                        .allowsHitTesting(false)
                }
                PillBody(g: hold, w: width, y: y, edge: proxy.size.width, reduce: reduceMotion) {
                    ZStack {
                        ForEach(labels) { item in
                            RollLabel(item: item, content: items[min(item.index, items.count - 1)], reduce: reduceMotion)
                        }
                    }
                }
                .allowsHitTesting(false)
                strip(range, size: proxy.size)
            }
            .coordinateSpace(.named(Self.space))
        }
        .onAppear {
            width = Self.labelWidth(items[current].title)
            labels = [RollItem(index: current, from: 0)]
        }
        .onChange(of: current) { old, new in roll(from: old, to: new) }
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
                    }
                    .onEnded { v in release(velocity: v.velocity.height, r) }
            )
            .accessibilityElement()
            .accessibilityLabel("Sections")
            .accessibilityValue(items[current].title)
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
        let i = indexAt(min(max(y, r.lowerBound), r.upperBound), r)
        if i != current { onPick(i) }
    }

    private func release(velocity: CGFloat, _ r: ClosedRange<CGFloat>) {
        touchOffset = nil
        if let y = pinned {
            let clamped = min(max(y, r.lowerBound), r.upperBound)
            if clamped != y {
                let rel = velocity * Self.elastic / (clamped - y)
                withAnimation(.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: rel)) { pinned = clamped }
            }
        }
        withAnimation(.spring(response: 0.09, dampingFraction: 1)) { dent = 0 }
        withAnimation(.spring(response: 0.3, dampingFraction: 0.95).delay(0.05)) { hold = 0 }
    }

    private func roll(from old: Int, to new: Int) {
        guard items.indices.contains(new) else { return }
        let dir: Double = new > old ? 1 : -1
        withAnimation(.spring(response: 0.22, dampingFraction: 0.9)) { width = Self.labelWidth(items[new].title) }
        if touchOffset == nil, pinned != nil {
            withAnimation(.spring(response: 0.3, dampingFraction: 0.9)) { pinned = nil }
        }
        labels = Array(labels.suffix(1))
        if let last = labels.indices.last {
            let leaving = labels[last].id
            withAnimation(.strongEaseOut(0.19)) {
                labels[last].to = 88 * dir
            } completion: {
                labels.removeAll { $0.id == leaving }
            }
        }
        labels.append(RollItem(index: new, from: -88 * dir))
    }

    static func labelWidth(_ title: String) -> CGFloat {
        let font = UIFont.systemFont(ofSize: 23, weight: .bold)
        return ceil((title as NSString).size(withAttributes: [.font: font]).width) + 86
    }
}

private struct RollItem: Identifiable, Equatable {
    let id = UUID()
    let index: Int
    let from: Double
    var to: Double?
}

private struct RollLabel: View {
    let item: RollItem
    let content: EdgePill.Item
    let reduce: Bool
    @State private var angle: Double

    init(item: RollItem, content: EdgePill.Item, reduce: Bool) {
        self.item = item
        self.content = content
        self.reduce = reduce
        _angle = State(initialValue: item.from)
    }

    var body: some View {
        let a = item.to ?? angle
        let seen = reduce ? (abs(a) < 1 ? 1 : 0) : 1 - 0.75 * min(1, abs(a) / 88)
        HStack(spacing: 10) {
            if let motif = content.motif { SectionMotif(kind: motif, size: 30, still: true) }
            Text(content.title)
                .font(.system(size: 23, weight: .bold))
                .foregroundStyle(.ink)
                .lineLimit(1)
        }
        .padding(.trailing, 6)
        .frame(width: EdgePill.box, height: EdgePill.height)
        .rotation3DEffect(.degrees(reduce ? 0 : a), axis: (x: 1, y: 0, z: 0), anchorZ: -30, perspective: 0.37)
        .opacity(seen)
        .onAppear {
            guard angle != 0 else { return }
            withAnimation(.strongEaseOut(0.19)) { angle = 0 }
        }
    }
}

private struct PillBody<Label: View>: View, Animatable {
    var g: CGFloat
    var w: CGFloat
    var y: CGFloat
    let edge: CGFloat
    let reduce: Bool
    @ViewBuilder let label: Label

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, CGFloat> {
        get { AnimatablePair(AnimatablePair(g, w), y) }
        set { g = newValue.first.first; w = newValue.first.second; y = newValue.second }
    }

    var body: some View {
        let gc = min(1, max(0, g))
        let gs = reduce ? 1 : max(0, g)
        let pw = EdgePill.dot + (w - EdgePill.dot) * gs
        let ph = EdgePill.dot + (EdgePill.height - EdgePill.dot) * gs
        let mr = reduce ? EdgePill.held : EdgePill.rest + (EdgePill.held - EdgePill.rest) * g
        let t = reduce ? 1 : min(1, max(0, (gc - 0.35) / 0.55))
        ZStack {
            Rectangle().fill(reduce ? Theme.cardControl : Color.ink3.mix(with: Theme.cardControl, by: Double(gc), in: .device))
            label.opacity(t * t * (3 - 2 * t))
        }
        .frame(width: EdgePill.box, height: EdgePill.height)
        .clipShape(CentredCapsule(width: pw, height: ph))
        .opacity(reduce ? gc : 1)
        .offset(x: edge - mr - pw / 2 - EdgePill.box / 2, y: y - EdgePill.height / 2)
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

nonisolated private struct EdgeDent: Shape {
    var y: CGFloat
    var e: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(y, e) }
        set { y = newValue.first; e = newValue.second }
    }

    private static let depth: CGFloat = 18
    private static let flat: CGFloat = 26
    private static let falloff: CGFloat = 42
    private static let wave: CGFloat = 80

    func path(in rect: CGRect) -> Path {
        var p = Path()
        guard e > 0.002 else { return p }
        let ec = min(1, max(0, e))
        let d = Self.depth * e
        let a = Self.flat * ec
        let kk = min(1, max(0, (ec - 0.3) / 0.7))
        let k = kk * kk * (3 - 2 * kk)
        let l = Self.falloff
        let span = max(a + l, Self.wave * (1 - k) + (a + l) * k)
        let x0 = rect.maxX
        p.move(to: CGPoint(x: x0 + 1, y: y - span))
        var yy = y - span
        while yy <= y + span + 0.01 {
            let dy = abs(yy - y)
            let wave = dy < Self.wave ? 0.5 * (1 + cos(.pi * dy / Self.wave)) : 0
            let z = dy - a
            let soft: CGFloat
            if z <= 0 { soft = 1 } else if z >= l { soft = 0 } else {
                let t = z / l
                soft = 1 - t * t * t * (t * (6 * t - 15) + 10)
            }
            p.addLine(to: CGPoint(x: x0 - d * (wave * (1 - k) + soft * k), y: yy))
            yy += 1
        }
        p.addLine(to: CGPoint(x: x0 + 1, y: y + span))
        p.closeSubpath()
        return p
    }
}
