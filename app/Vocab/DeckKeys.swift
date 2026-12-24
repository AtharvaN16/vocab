import SwiftUI
import SwiftData

enum DeckKeys {
    static let side: CGFloat = 56
    static let shuffle = CGSize(width: 128, height: 64)
    static let glyph: CGFloat = 42
    static let shuffleGlyph: CGFloat = 48
    static let practiceFont = Font.system(size: 18.5, weight: Theme.glyphWeight)
}

struct DeckKey<Glyph: View>: View {
    @ViewBuilder var glyph: () -> Glyph

    var body: some View {
        glyph()
            .frame(width: DeckKeys.side, height: DeckKeys.side)
            .background(Theme.control, in: Circle())
            .contentShape(Circle())
    }
}

struct PracticeKey: View {
    var body: some View {
        DeckKey { Image(systemName: "dumbbell.fill").font(DeckKeys.practiceFont) }
    }
}

struct CardsCrossGlyph: View, Animatable {
    var cross: CGFloat

    var animatableData: CGFloat {
        get { cross }
        set { cross = newValue }
    }

    var body: some View {
        let gap = CardEdge.gap(at: cross)
        let front = CardEdge(rest: .front, end: .rising, cross: cross)
        ZStack {
            CardEdge(rest: .back, end: .falling, cross: cross)
            if gap > 0 {
                front.stroke(Theme.control, lineWidth: 2 * gap * DeckKeys.glyph / CardEdge.grid)
            }
            front
        }
        .frame(width: DeckKeys.glyph, height: DeckKeys.glyph)
    }
}

nonisolated private struct CardEdge: Shape {
    struct Pose {
        let x, y, width, height, radius, angle: CGFloat

        static let back = Pose(x: 16.25, y: 15.75, width: 14.2, height: 17.6, radius: 3.3, angle: -9.5)
        static let front = Pose(x: 20.7, y: 19.85, width: 14.2, height: 17.6, radius: 3.3, angle: 0)
        static let falling = Pose(x: 18, y: 18, width: 2.8, height: 16.9, radius: 1.4, angle: -45)
        static let rising = Pose(x: 18, y: 18, width: 2.8, height: 16.9, radius: 1.4, angle: 45)
    }

    static let grid: CGFloat = 36
    let rest: Pose
    let end: Pose
    let cross: CGFloat

    static func gap(at t: CGFloat) -> CGFloat {
        let gap = 1.45 * (1 - phase(t, 0.1, 0.6))
        return gap < 0.3 ? 0 : gap
    }

    private static func phase(_ t: CGFloat, _ from: CGFloat, _ to: CGFloat) -> CGFloat {
        let u = min(1, max(0, (t - from) / (to - from)))
        return u * u * (3 - 2 * u)
    }

    func path(in rect: CGRect) -> Path {
        let thin = Self.phase(cross, 0, 0.7), meet = Self.phase(cross, 0.05, 0.75), turn = Self.phase(cross, 0.15, 1)
        func mix(_ value: KeyPath<Pose, CGFloat>, _ p: CGFloat) -> CGFloat {
            rest[keyPath: value] + (end[keyPath: value] - rest[keyPath: value]) * p
        }
        let width = mix(\.width, thin), height = mix(\.height, thin)
        let scale = rect.width / Self.grid
        let place = CGAffineTransform(translationX: rect.minX + mix(\.x, meet) * scale,
                                      y: rect.minY + mix(\.y, meet) * scale)
            .rotated(by: mix(\.angle, turn) * .pi / 180)
            .scaledBy(x: scale, y: scale)
        return Path(roundedRect: CGRect(x: -width / 2, y: -height / 2, width: width, height: height),
                    cornerRadius: min(mix(\.radius, thin), width / 2), style: .circular)
            .applying(place)
    }
}

struct ShuffleGlyph: View {
    var swap: CGFloat = 1

    var body: some View {
        let unit = DeckKeys.shuffleGlyph / ShuffleStrands.grid
        ZStack {
            ShuffleStrands(swap: swap, part: .lines)
                .stroke(style: StrokeStyle(lineWidth: 2.7 * unit, lineCap: .round, lineJoin: .round))
            ShuffleStrands(swap: swap, part: .heads)
            ShuffleStrands(swap: swap, part: .heads)
                .stroke(style: StrokeStyle(lineWidth: 1.6 * unit, lineCap: .round, lineJoin: .round))
        }
        .frame(width: DeckKeys.shuffleGlyph, height: DeckKeys.shuffleGlyph)
        .compositingGroup()
    }
}

nonisolated private struct ShuffleStrands: Shape {
    enum Part { case lines, heads }

    static let grid: CGFloat = 36
    var swap: CGFloat
    let part: Part

    var animatableData: CGFloat {
        get { swap }
        set { swap = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let mid: CGFloat = 17.95
        var path = Path()
        for side in [swap, -swap] {
            let from = mid - 5.2 * side, to = mid + 5.2 * side
            switch part {
            case .lines:
                path.move(to: CGPoint(x: 7.1, y: from))
                path.addLine(to: CGPoint(x: 9.6, y: from))
                path.addCurve(to: CGPoint(x: 15.65, y: mid), control1: CGPoint(x: 12.6, y: from),
                              control2: CGPoint(x: 13.7, y: mid - 2.6 * side))
                path.addCurve(to: CGPoint(x: 21.7, y: to), control1: CGPoint(x: 17.6, y: mid + 2.6 * side),
                              control2: CGPoint(x: 18.7, y: to))
                path.addLine(to: CGPoint(x: 25, y: to))
            case .heads:
                path.move(to: CGPoint(x: 24.8, y: to - 3.6))
                path.addLine(to: CGPoint(x: 24.8, y: to + 3.6))
                path.addLine(to: CGPoint(x: 29.4, y: to))
                path.closeSubpath()
            }
        }
        let scale = rect.width / Self.grid
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }
}

private struct ShuffleSpin: View, Animatable {
    var turn: Double

    nonisolated var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    var body: some View { ShuffleGlyph(swap: cos(.pi * turn)) }
}

struct ShuffleKey: View {
    let touch: WordFanTouch
    let enabled: Bool
    let action: () -> Bool
    @State private var turns = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button {
            if action() { turns += 1 }
        } label: {
            ShuffleSpin(turn: Double(turns))
                .animation(reduceMotion ? nil : CardSwap.spring, value: turns)
                .foregroundStyle(enabled ? Color.ink : Color.ink5)
                .frame(width: DeckKeys.shuffle.width, height: DeckKeys.shuffle.height)
                .background(Theme.control, in: Capsule())
                .modifier(FanHidden(touch: touch))
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle())
        .allowsHitTesting(enabled)
        .accessibilityLabel("Shuffle")
        .accessibilityHint("Jumps to a random word")
    }
}

nonisolated struct PillToBar: Shape {
    var progress: CGFloat
    let pill: CGRect
    let bar: CGRect

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        func mix(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * progress }
        let frame = CGRect(x: mix(pill.minX, bar.minX), y: mix(pill.minY, bar.minY),
                           width: mix(pill.width, bar.width), height: mix(pill.height, bar.height))
        return Capsule().path(in: frame.offsetBy(dx: rect.minX, dy: rect.minY))
    }
}

@MainActor
final class ShuffleBag {
    private var seen: Set<PersistentIdentifier> = []

    func saw(_ word: Word) { seen.insert(word.persistentModelID) }

    func forget(_ word: Word) { seen.remove(word.persistentModelID) }

    func empty() { seen = [] }

    func next(in deck: [Word], from current: Int) -> Int? {
        guard deck.indices.contains(current) else { return nil }
        saw(deck[current])
        let fresh = deck.indices.filter { !seen.contains(deck[$0].persistentModelID) }
        if let pick = fresh.randomElement() { return pick }
        seen = [deck[current].persistentModelID]
        return deck.indices.filter { $0 != current }.randomElement()
    }
}
