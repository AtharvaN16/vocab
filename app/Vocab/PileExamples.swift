import SwiftUI

@MainActor @Observable
final class ExampleTrack {
    let at = Glide()
    private(set) var page = 0
    private(set) var count = 1
    private(set) var clicks = 0

    @ObservationIgnored var area: ClosedRange<CGFloat>?
    @ObservationIgnored private var from: CGFloat?
    @ObservationIgnored private var home = 0

    static let step: CGFloat = 110
    static let above: CGFloat = 24

    func fit(_ count: Int) {
        guard self.count != count else { return }
        self.count = max(1, count)
        if page > self.count - 1 { reset(to: self.count - 1) }
    }

    func reset(to page: Int = 0) {
        from = nil
        at.jump(to: CGFloat(page))
        note()
    }

    func takes(_ down: CGFloat, from y: CGFloat, tall: Bool) -> Bool {
        guard count > 1, let area else { return false }
        let on = y > area.lowerBound - Self.above
        return down < 0 ? on || !tall : on && page > 0
    }

    func grab() {
        from = at.value
        home = page
        at.set(at.value)
    }

    func drag(_ d: CGFloat) {
        guard let from else { return }
        at.set(CardTrack.pulled(from - d / Self.step, low, high))
    }

    func letGo(_ speed: CGFloat) {
        guard let from else { return }
        self.from = nil
        let pace = -speed / Self.step
        let next = CardTrack.landing(x: at.value, home: home, from: from, speed: pace, far: false, low: low, high: high)
        let left = next - at.value
        at.go(to: next, response: CardTrack.response, push: abs(left) > 0.001 ? min(17, max(0, pace / left)) : 0)
        note(felt: true)
    }

    func turn(by n: Int) {
        let next = min(max(page + n, 0), count - 1)
        guard next != page else { return }
        at.go(to: CGFloat(next), response: CardTrack.response, push: CardTrack.push)
        note(felt: true)
    }

    private var low: CGFloat { CGFloat(max(0, home - 1)) }
    private var high: CGFloat { CGFloat(min(count - 1, home + 1)) }

    private func note(felt: Bool = false) {
        let now = min(max(Int(at.goal.rounded()), 0), count - 1)
        guard page != now else { return }
        page = now
        if felt { clicks += 1 }
    }
}

struct PileExamples<Line: View>: View {
    let track: ExampleTrack
    let spoken: [String]
    @ViewBuilder let line: (Int) -> Line
    @Environment(\.pileCopy) private var copy

    var body: some View {
        ZStack(alignment: .leading) {
            ForEach(spoken.indices, id: \.self) { i in
                line(i)
                    .frame(maxWidth: WordCards.readingWidth, alignment: .leading)
                    .modifier(ExamplePose(track: track, index: i))
            }
        }
        .frame(maxWidth: .infinity, minHeight: ExampleDots.height(spoken.count), alignment: .leading)
        .overlay(alignment: .trailing) { ExampleDots(track: track, count: spoken.count) }
        .onGeometryChange(for: ClosedRange<CGFloat>.self) {
            let place = $0.frame(in: .named(GenerateLight.card))
            return place.minY...max(place.minY, place.maxY)
        } action: { if !copy { track.area = $0 } }
        .onChange(of: spoken.count, initial: true) { _, count in track.fit(count) }
        .sensoryFeedback(.selection, trigger: track.clicks)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Example \(track.page + 1) of \(spoken.count)")
        .accessibilityValue(spoken.indices.contains(track.page) ? spoken[track.page] : "")
        .accessibilityAdjustableAction { track.turn(by: $0 == .increment ? 1 : -1) }
    }
}

private struct ExamplePose: ViewModifier {
    let track: ExampleTrack
    let index: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let far: CGFloat = 56

    func body(content: Content) -> some View {
        let away = CGFloat(index) - track.at.value, shown = 1 - OpeningCurve.smooth(abs(away), 0.06, 0.72)
        content
            .blur(radius: reduceMotion || shown > 0.99 || shown < 0.004 ? 0 : 6 * (1 - shown))
            .opacity(shown < 0.004 ? 0 : shown)
            .offset(y: reduceMotion ? 0 : min(1, max(-1, away)) * Self.far)
    }
}

private struct ExampleDots: View {
    let track: ExampleTrack
    let count: Int

    private static let size: CGFloat = 6
    private static let most: CGFloat = 134

    private static func gap(_ count: Int) -> CGFloat {
        min(10, max(3, (most - CGFloat(count) * size) / CGFloat(max(1, count - 1))))
    }

    static func height(_ count: Int) -> CGFloat { CGFloat(count) * (size + gap(count)) - gap(count) }

    var body: some View {
        VStack(spacing: Self.gap(count)) {
            ForEach(0..<count, id: \.self) { i in
                Circle()
                    .fill(Theme.grey(OpeningCurve.mix(0.30, 0.88, 1 - min(1, abs(CGFloat(i) - track.at.value)))))
                    .frame(width: Self.size, height: Self.size)
            }
        }
        .allowsHitTesting(false)
    }
}
