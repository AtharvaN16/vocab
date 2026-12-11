import SwiftUI

struct IslandRipple: View {
    let voice: Dictation?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var bars = RippleBars()
    @State private var running = false
    @State private var settle: Task<Void, Never>?

    var body: some View {
        TimelineView(.animation(paused: !running)) { context in
            Canvas { g, size in
                let frame = bars.step(at: context.date, level: Double(voice?.level ?? 0),
                                      listening: voice != nil, gentle: reduceMotion)
                RippleBars.draw(frame, in: &g, size: size)
            }
        }
        .frame(width: RippleBars.width, height: RippleBars.maxHeight)
        .onChange(of: voice != nil, initial: true) { _, on in
            settle?.cancel()
            print("[ripple] voice=\(on) reduce=\(reduceMotion) running=\(running)")
            if on {
                bars.reset()
                running = true
            } else if running {
                settle = Task {
                    guard (try? await Task.sleep(for: .seconds(0.25))) != nil else { return }
                    running = false
                }
            }
        }
    }
}

final class RippleBars {
    struct Bar {
        var height: CGFloat
    }

    static let count = 9
    static let barWidth: CGFloat = 3
    static let gap: CGFloat = 3
    static let minHeight: CGFloat = 3
    static let maxHeight: CGFloat = 18
    static let width = CGFloat(count) * barWidth + CGFloat(count - 1) * gap

    private static let arriveDelay = 80.0
    private static let arriveStagger = 24.0
    private static let liftLength = 380.0
    private static let liftSize = 0.55
    private static let echoStep = 55.0
    private static let gain = 1.7
    private static let edgeFalloff = 0.07
    private static let memory = 800.0

    private var start: Date?
    private var last: Date?
    private var stoppedAt: Double?
    private var samples: [(time: Double, level: Double)] = []
    private var shown = Array(repeating: 0.0, count: count)

    func reset() {
        start = nil
        last = nil
        stoppedAt = nil
        samples = []
        shown = Array(repeating: 0, count: Self.count)
    }

    private var probe = 0
    func step(at date: Date, level: Double, listening: Bool, gentle: Bool) -> [Bar] {
        probe += 1
        if probe % 20 == 0 { print("[ripple] frame=\(probe) level=\(level) listening=\(listening) mid=\(shown[4])") }
        let start = self.start ?? date
        self.start = start
        let now = date.timeIntervalSince(start) * 1000
        let frames = min(2, date.timeIntervalSince(last ?? date) * 60)
        last = date
        if !listening, stoppedAt == nil { stoppedAt = now }

        samples.append((now, level))
        samples.removeAll { now - $0.time > Self.memory }

        return (0..<Self.count).map { i in
            let away = Self.distance(i)
            let since = now - Self.arriveDelay - away * Self.arriveStagger
            let echo = gentle ? 0 : away * Self.echoStep
            var goal = min(1, past(echo, now: now) * Self.gain * (1 - away * Self.edgeFalloff))
            if !gentle, since > 0, since < Self.liftLength {
                goal = max(goal, Self.liftSize * sin(.pi * since / Self.liftLength) * Self.centre(i))
            }
            if stoppedAt != nil { goal = 0 }
            let rate = goal > shown[i] ? 0.6 : 0.3
            shown[i] += (goal - shown[i]) * (1 - pow(1 - rate, frames))
            return Bar(height: Self.minHeight + (Self.maxHeight - Self.minHeight) * max(0, shown[i]))
        }
    }

    private func past(_ ms: Double, now: Double) -> Double {
        samples.last { now - $0.time >= ms }?.level ?? samples.first?.level ?? 0
    }

    static func draw(_ bars: [Bar], in g: inout GraphicsContext, size: CGSize) {
        for (i, bar) in bars.enumerated() {
            let h = max(barWidth, bar.height)
            let rect = CGRect(x: CGFloat(i) * (barWidth + gap), y: (size.height - h) / 2, width: barWidth, height: h)
            g.fill(Path(roundedRect: rect, cornerRadius: barWidth / 2), with: .color(Theme.islandInk))
        }
    }

    private static func distance(_ i: Int) -> Double { abs(Double(i) - Double(count - 1) / 2) }

    private static func centre(_ i: Int) -> Double {
        0.55 + 0.45 * cos(distance(i) / (Double(count - 1) / 2) * .pi / 2)
    }

    private static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
}
