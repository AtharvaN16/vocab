import SwiftUI
import SwiftData

enum DeckKeys {
    static let side: CGFloat = 56
    static let shuffle = CGSize(width: 128, height: 64)
    static let glyph: CGFloat = 42
    static let shuffleGlyph: CGFloat = 48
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

struct StudyMark: View {
    static let side: CGFloat = 44
    static let inset: CGFloat = 12
    private static let glyph: CGFloat = 34

    var body: some View {
        QuestionCardGlyph(size: Self.glyph)
            .foregroundStyle(.ink4)
            .frame(width: Self.side, height: Self.side)
            .contentShape(Rectangle())
    }
}

private struct QuestionCardGlyph: View {
    let size: CGFloat

    var body: some View {
        let unit = size / 36
        ZStack {
            RoundedRectangle(cornerRadius: 3.7 * unit, style: .circular)
                .frame(width: 16 * unit, height: 20.8 * unit)
            Group {
                QuestionMark().stroke(style: StrokeStyle(lineWidth: 2.6 * unit, lineCap: .round, lineJoin: .round))
                Circle().frame(width: 3.2 * unit, height: 3.2 * unit).offset(y: 5.3 * unit)
            }
            .blendMode(.destinationOut)
        }
        .compositingGroup()
        .rotationEffect(.degrees(8))
        .frame(width: size, height: size)
    }
}

struct CollectionsGlyph: View {
    var adds = false
    var size: CGFloat = 24.7
    var line: CGFloat = 2.6

    var body: some View {
        let unit = size / 24
        FilledIcon(glyph: BookmarkIcon(), lineWidth: line)
            .overlay {
                if adds {
                    Group {
                        Capsule().frame(width: 8.6 * unit, height: 2.5 * unit)
                        Capsule().frame(width: 2.5 * unit, height: 8.6 * unit)
                    }
                    .offset(y: -2.2 * unit)
                    .blendMode(.destinationOut)
                }
            }
            .compositingGroup()
            .frame(width: size, height: size)
    }
}

struct WordViewGlyph: View {
    let cards: Bool

    var body: some View {
        let unit = DeckKeys.glyph / 36
        ZStack {
            if cards {
                ForEach(0..<4) { i in
                    RoundedRectangle(cornerRadius: 2 * unit, style: .circular)
                        .frame(width: 7 * unit, height: 9 * unit)
                        .offset(x: (i % 2 == 0 ? -4.6 : 4.6) * unit, y: (i < 2 ? -5.6 : 5.6) * unit)
                }
            } else {
                ForEach(0..<3) { i in
                    Capsule().frame(width: 18 * unit, height: 3 * unit).offset(y: CGFloat(i - 1) * 6.4 * unit)
                }
            }
        }
        .frame(width: DeckKeys.glyph, height: DeckKeys.glyph)
    }
}

nonisolated private struct QuestionMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: 15, y: 14.9))
        path.addCurve(to: CGPoint(x: 18, y: 12.1), control1: CGPoint(x: 15, y: 13.1), control2: CGPoint(x: 16.3, y: 12.1))
        path.addCurve(to: CGPoint(x: 21, y: 14.8), control1: CGPoint(x: 19.7, y: 12.1), control2: CGPoint(x: 21, y: 13.2))
        path.addCurve(to: CGPoint(x: 18, y: 19.3), control1: CGPoint(x: 21, y: 17), control2: CGPoint(x: 18, y: 17))
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY)
            .scaledBy(x: rect.width / 36, y: rect.height / 36))
    }
}

struct DeckLeadGlyph: View {
    let back: Bool

    var body: some View {
        ZStack {
            if back {
                Image(systemName: "chevron.left")
                    .font(.system(size: 18, weight: Theme.glyphWeight))
                    .transition(.blurReplace)
            } else {
                GearGlyph().transition(.blurReplace)
            }
        }
        .frame(width: 36, height: 36)
    }
}

private struct GearGlyph: View {
    var body: some View {
        ZStack {
            ForEach(0..<6) { tooth in
                RoundedRectangle(cornerRadius: 2.7, style: .circular)
                    .frame(width: 7.2, height: 8)
                    .offset(y: -7)
                    .rotationEffect(.degrees(Double(tooth) * 60))
            }
            Circle().frame(width: 16, height: 16)
            Circle().frame(width: 7, height: 7).blendMode(.destinationOut)
        }
        .compositingGroup()
        .frame(width: 36, height: 36)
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

nonisolated struct ShufflePull: Equatable {
    var head = 0.0
    var tail = 0.0
}

nonisolated struct ShuffleStretch {
    static let rest = 1.5
    static let longestFrame = 1.0 / 50
    private static let forgets = 1.4

    private var clock = 0.0
    private var taps: [Double] = []
    private var last: Date?

    mutating func tap() { taps.append(clock) }

    mutating func pull(at date: Date) -> ShufflePull {
        if let last { clock += min(Self.longestFrame, max(0, date.timeIntervalSince(last))) }
        last = date
        taps.removeAll { clock - $0 > Self.forgets }
        var head = 0.0, tail = 0.0
        for tap in taps {
            head += Self.kick(clock - tap)
            tail += Self.kick(clock - tap - 0.07)
        }
        return ShufflePull(head: Self.soft(4 * head, limit: 5.5), tail: Self.soft(3.3 * tail, limit: 4.5))
    }

    private static func kick(_ time: Double) -> Double {
        guard time > 0 else { return 0 }
        let damping = 0.85, speed = 2 * .pi / 0.4
        let swing = speed * (1 - damping * damping).squareRoot()
        func height(_ t: Double) -> Double { exp(-damping * speed * t) * sin(swing * t) }
        return height(time) / height(atan2(swing, damping * speed) / swing)
    }

    private static func soft(_ value: Double, limit: Double) -> Double { limit * tanh(value / limit) }
}

struct ShuffleGlyph: View {
    var pull = ShufflePull()

    var body: some View {
        let unit = DeckKeys.shuffleGlyph / ShuffleStrands.grid
        ZStack {
            ShuffleStrands(pull: pull, part: .lines)
                .stroke(style: StrokeStyle(lineWidth: 2.7 * unit, lineCap: .round, lineJoin: .round))
            ShuffleStrands(pull: pull, part: .heads)
            ShuffleStrands(pull: pull, part: .heads)
                .stroke(style: StrokeStyle(lineWidth: 1.6 * unit, lineCap: .round, lineJoin: .round))
        }
        .frame(width: DeckKeys.shuffleGlyph, height: DeckKeys.shuffleGlyph)
        .compositingGroup()
    }
}

nonisolated private struct ShuffleStrands: Shape {
    enum Part { case lines, heads }

    static let grid: CGFloat = 36
    let pull: ShufflePull
    let part: Part

    func path(in rect: CGRect) -> Path {
        let mid: CGFloat = 17.95, start: CGFloat = 7.1, end: CGFloat = 25
        func x(_ rest: CGFloat) -> CGFloat {
            start + pull.tail + (rest - start) * (end - start + pull.head - pull.tail) / (end - start)
        }
        var path = Path()
        for side in [CGFloat(1), -1] {
            let from = mid - 5.2 * side, to = mid + 5.2 * side
            switch part {
            case .lines:
                path.move(to: CGPoint(x: x(start), y: from))
                path.addLine(to: CGPoint(x: x(9.6), y: from))
                path.addCurve(to: CGPoint(x: x(15.65), y: mid), control1: CGPoint(x: x(12.6), y: from),
                              control2: CGPoint(x: x(13.7), y: mid - 2.6 * side))
                path.addCurve(to: CGPoint(x: x(21.7), y: to), control1: CGPoint(x: x(17.6), y: mid + 2.6 * side),
                              control2: CGPoint(x: x(18.7), y: to))
                path.addLine(to: CGPoint(x: x(end), y: to))
            case .heads:
                let neck = end - 0.2 + pull.head
                path.move(to: CGPoint(x: neck, y: to - 3.6))
                path.addLine(to: CGPoint(x: neck, y: to + 3.6))
                path.addLine(to: CGPoint(x: neck + 4.6, y: to))
                path.closeSubpath()
            }
        }
        let scale = rect.width / Self.grid
        return path.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: scale, y: scale))
    }
}

private struct ShuffleArrows: View {
    let taps: Int
    @State private var stretch = Stretch()
    @State private var moving = false

    private final class Stretch {
        var state = ShuffleStretch()
    }

    var body: some View {
        TimelineView(.animation(paused: !moving)) { frame in
            ShuffleGlyph(pull: stretch.state.pull(at: frame.date))
        }
        .onChange(of: taps) {
            stretch.state.tap()
            moving = true
        }
        .task(id: taps) {
            try? await Task.sleep(for: .seconds(ShuffleStretch.rest))
            if !Task.isCancelled { moving = false }
        }
    }
}

private struct ShufflePillStyle: ButtonStyle {
    let touch: WordFanTouch

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.94 : 1)
            .animation(.spring(duration: configuration.isPressed ? 0.12 : 0.2, bounce: 0), value: configuration.isPressed)
            .frame(width: DeckKeys.shuffle.width, height: DeckKeys.shuffle.height)
            .background(Theme.control, in: Capsule())
            .modifier(FanHidden(touch: touch))
            .contentShape(Capsule())
    }
}

struct ShuffleKey: View {
    let touch: WordFanTouch
    let enabled: Bool
    let action: () -> Bool
    let takeBack: () -> Bool
    @State private var shuffles = 0
    @State private var undos = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let undoing = touch.undo.shown
        Button {
            if touch.undo.resting { return }
            if touch.undo.word != nil {
                if takeBack() { undos += 1 }
            } else if enabled, action() {
                shuffles += 1
            }
        } label: {
            ShuffleArrows(taps: reduceMotion ? 0 : shuffles)
                .foregroundStyle(enabled ? Color.ink : Color.ink5)
                .modifier(UndoLabel(undo: touch.undo))
        }
        .buttonStyle(ShufflePillStyle(touch: touch))
        .sensoryFeedback(.impact(weight: .light), trigger: shuffles)
        .sensoryFeedback(.impact(weight: .medium), trigger: undos)
        .allowsHitTesting(enabled || undoing)
        .accessibilityLabel(undoing ? "Undo" : "Shuffle")
        .accessibilityHint(undoing ? "Brings the deleted word back" : "Jumps to a random word")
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
