import SwiftUI

enum DescribeIdeas {
    static let visits = [
        ["villains", "the sea", "nostalgia"],
        ["a ghost story", "calm", "an argument"],
        ["voices", "rain", "pride"],
        ["soft light", "courage", "an excuse"],
        ["a busy market", "boredom", "mountains"],
        ["liars", "joy", "a feast"],
        ["an apology", "wonder", "tiredness"],
        ["secrets", "anger", "doubt"],
    ]

    private static let key = "describeVisit"

    static func row(_ visit: Int) -> [String] {
        visits[(visit % visits.count + visits.count) % visits.count]
    }

    static func current(in store: UserDefaults = .standard) -> [String] { row(store.integer(forKey: key)) }

    static func passed(in store: UserDefaults = .standard) {
        store.set((store.integer(forKey: key) + 1) % visits.count, forKey: key)
    }
}

enum DescribeType {
    static let size: CGFloat = 28
    static let small: CGFloat = 22
    static let long = 72
    static let tracking: CGFloat = -0.5
    static let left: CGFloat = 32
    static let first: CGFloat = 20
    static let second: CGFloat = 60
    static let height: CGFloat = 94
    static let font = Font.system(size: size, weight: .semibold)
    static let ascent = UIFont.systemFont(ofSize: size, weight: .semibold).ascender

    static func size(for text: String) -> CGFloat { text.count > long ? small : size }

    static func font(for text: String) -> Font { .system(size: size(for: text), weight: .semibold) }

    static func tracking(for text: String) -> CGFloat { text.count > long ? -0.3 : tracking }

    static func width(_ text: String) -> CGFloat {
        width(text, UIFont.systemFont(ofSize: size, weight: .semibold), tracking: tracking)
    }

    static func width(_ text: String, _ font: UIFont, tracking: CGFloat = 0) -> CGFloat {
        NSAttributedString(string: text, attributes: [.font: font, .kern: tracking]).size().width
    }
}

@MainActor @Observable
final class DescribeLine {
    private(set) var ideas: [String]
    private(set) var at: CGFloat = 0
    private(set) var held = false
    var away = false

    @ObservationIgnored var live: CGFloat = 0
    @ObservationIgnored var frame = CGRect.zero
    @ObservationIgnored private(set) var widths: [CGFloat]
    @ObservationIgnored private let store: UserDefaults
    @ObservationIgnored private var seen = false

    static let every = 2.4
    static let travel: CGFloat = 18
    static let clear: CGFloat = 12
    static let soft: CGFloat = 3

    init(store: UserDefaults = .standard) {
        let ideas = DescribeIdeas.current(in: store)
        self.store = store
        self.ideas = ideas
        widths = ideas.map(DescribeType.width)
    }

    init(ideas: [String]) {
        store = .standard
        self.ideas = ideas
        widths = ideas.map(DescribeType.width)
    }

    var idea: String { ideas[min(max(Int(at.rounded()), 0), ideas.count - 1)] }

    func turn() async {
        if !seen {
            seen = true
            DescribeIdeas.passed(in: store)
        }
        while !held, Int(at) < ideas.count - 1 {
            try? await Task.sleep(for: .seconds(Self.every))
            guard !Task.isCancelled, !held else { return }
            withAnimation(.spring(duration: 0.6, bounce: 0)) { at += 1 }
        }
    }

    func hold() {
        held = true
        at = live
    }

    func settle() {
        withAnimation(.spring(duration: 0.3, bounce: 0)) { at = CGFloat(min(max(Int(live.rounded()), 0), ideas.count - 1)) }
    }

    func leave() {
        guard seen else { return }
        seen = false
        held = false
        ideas = DescribeIdeas.current(in: store)
        widths = ideas.map(DescribeType.width)
        at = 0
        live = 0
    }

    func width(at x: CGFloat) -> CGFloat {
        let i = min(max(Int(x.rounded(.down)), 0), widths.count - 1), j = min(widths.count - 1, i + 1)
        let p = min(1, max(0, x - CGFloat(i)))
        let share = widths[j] > widths[i] ? 1 - pow(1 - p, 3) : p * p * p
        return widths[i] + (widths[j] - widths[i]) * share
    }
}

struct DescribeIdeaText: View, Animatable {
    var at: CGFloat
    var ink: Double
    var arrow: Double
    let line: DescribeLine
    let calm: Bool

    nonisolated var animatableData: AnimatablePair<CGFloat, AnimatablePair<Double, Double>> {
        get { .init(at, .init(ink, arrow)) }
        set {
            at = newValue.first
            ink = newValue.second.first
            arrow = newValue.second.second
        }
    }

    var body: some View {
        line.live = at
        return ZStack(alignment: .topLeading) {
            ForEach(line.ideas.indices, id: \.self) { i in
                let d = CGFloat(i) - at, far = StackZoom.window(0, 1, calm ? abs(d) * 2 : abs(d) * DescribeLine.travel / DescribeLine.clear)
                Text(line.ideas[i])
                    .font(DescribeType.font)
                    .tracking(DescribeType.tracking)
                    .foregroundStyle(Theme.grey(ink))
                    .fixedSize()
                    .blur(radius: calm || far >= 1 || far < 0.02 ? 0 : DescribeLine.soft * far)
                    .opacity(1 - far)
                    .offset(y: calm ? 0 : d * DescribeLine.travel)
            }
            DescribeChevron()
                .stroke(Color.ink4, style: StrokeStyle(lineWidth: 3.6, lineCap: .round, lineJoin: .round))
                .frame(width: 6.6, height: 13.2)
                .offset(x: line.width(at: at) + 12.8, y: DescribeType.ascent - 9.5 - 6.6)
                .opacity(arrow)
        }
        .frame(height: ceil(DescribeType.size * 1.2), alignment: .topLeading)
    }
}

nonisolated struct DescribeChevron: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        }
    }
}

struct DescribeVerb: View, Animatable {
    var grown: Double

    nonisolated var animatableData: Double {
        get { grown }
        set { grown = newValue }
    }

    private static let short = DescribeType.width("Find")
    private static let more = DescribeType.width("Finding") - short

    var body: some View {
        let open = max(0, grown) * Self.more
        ZStack(alignment: .topLeading) {
            word("Find")
            word("ing")
                .opacity(StackZoom.window(0.1, 0.6, grown))
                .frame(width: open + 1, alignment: .leading)
                .clipped()
                .offset(x: Self.short)
            word(" words for")
                .offset(x: Self.short + open)
        }
        .foregroundStyle(Color.ink4)
        .accessibilityHidden(true)
    }

    private func word(_ text: String) -> some View {
        Text(text)
            .font(DescribeType.font)
            .tracking(DescribeType.tracking)
            .fixedSize()
    }
}

struct DescribeRow: View {
    let line: DescribeLine
    let zoom: StackZoom
    let act: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let still = zoom.settledOnStack && !zoom.editing && !line.away
        Button(action: act) {
            ZStack(alignment: .topLeading) {
                DescribeVerb(grown: 0)
                    .offset(y: DescribeType.first - DescribeType.ascent)
                DescribeIdeaText(at: line.at, ink: 0.88, arrow: 1, line: line, calm: reduceMotion)
                    .offset(y: DescribeType.second - DescribeType.ascent)
            }
            .padding(.leading, DescribeType.left - 24)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .frame(height: DescribeType.height, alignment: .topLeading)
            .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97, anchor: UnitPoint(x: 0.3, y: 0.5)))
        .opacity(line.away ? 0 : 1)
        .accessibilityLabel("Find words for a new collection")
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [line] in line.frame = $0 }
        .modifier(DescribeRowZoom(zoom: zoom, line: line))
        .task(id: still) { if still { await line.turn() } }
    }
}

private struct DescribeRowZoom: ViewModifier {
    let zoom: StackZoom
    let line: DescribeLine
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let moving = zoom.active && !reduceMotion
        content
            .scaleEffect(moving ? zoom.tileScale(at: line.frame) : 1)
            .offset(y: moving ? zoom.tileShift(at: line.frame) : zoom.arrivalShift(at: line.frame))
    }
}
