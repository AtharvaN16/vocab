import SwiftUI

nonisolated struct DescribeLight {
    static let period = AIPacing.Pace.work.period
    static let run = 0.75
    static let catchUp = 0.4
    static let base = 0.54
    static let peak = 0.94
    static let kept = 0.88
    static let half = AIPacing.half

    private static let speed = 1.6 / period
    private static let start = -0.3
    private static let end = 1.3

    private struct Finish {
        var at: Double
        var x: Double
        var push: Double
        var full: Double
    }

    private(set) var x = start
    private(set) var share = 0.0
    private var began: Double?
    private var pass = 0
    private var edge = 0.0
    private var before: Double?
    private var stopped = false
    private var late = 0.0
    private var finish: Finish?

    var lit: Bool { began != nil }
    var full: Double? { finish?.full }

    mutating func begin(at time: Double) { began = time }

    mutating func end(at time: Double) {
        guard began != nil, finish == nil else { return }
        let left = Self.end - x, need = left / Self.speed
        let fast = pass > 0 && need > Self.run
        finish = Finish(at: time, x: x, push: fast ? 2 * (left - Self.speed * Self.run) / (Self.run * Self.run) : 0,
                        full: time + max(fast ? Self.run : need, Self.catchUp))
    }

    mutating func step(to time: Double, share now: Double) {
        guard let began else { return }
        share = now
        if let finish {
            let d = max(0, time - finish.at)
            x = min(Self.end, finish.x + Self.speed * d + finish.push * d * d / 2)
            late = Self.smooth(d / Self.catchUp)
            return
        }
        let t = max(0, time - began), turn = Int(t / Self.period)
        if turn > pass {
            pass = turn
            before = max(edge, before ?? 0)
            edge = 0
            stopped = false
        }
        x = Self.start + Self.speed * (t - Double(turn) * Self.period)
        guard !stopped else { return }
        if x > now { stopped = true } else { edge = max(0, x) }
    }

    func tone(_ f: Double) -> Double {
        guard began != nil else { return Self.base }
        let old = before.map { held(f, by: $0) } ?? 0
        let new = finish.map { f > $0.x ? 1 : max(late, held(f, by: edge)) } ?? held(f, by: edge)
        let ground = Self.base + (Self.kept - Self.base) * (f < x ? max(old, new) : old)
        return ground + (Self.peak - ground) * max(0, 1 - abs(f - x) / Self.half)
    }

    private func held(_ f: Double, by edge: Double) -> Double {
        edge <= 0 ? 0 : 1 - Self.smooth((f - edge + 0.05) / 0.1)
    }

    static func smooth(_ x: Double) -> Double {
        let t = min(1, max(0, x))
        return t * t * (3 - 2 * t)
    }
}

@MainActor @Observable
final class DescribeWait {
    private(set) var light = DescribeLight()
    private(set) var shown = 0

    @ObservationIgnored var full: () -> Void = {}
    @ObservationIgnored private var began: Double?
    @ObservationIgnored private var heard = 0
    @ObservationIgnored private var total: Int?
    @ObservationIgnored private var last: (at: Double, shown: Int)?
    @ObservationIgnored private var ended = false
    @ObservationIgnored private lazy var frames = FrameLink { [weak self] time in self?.step(to: time) ?? false }

    static let early = 16
    static let pace = 1.3

    func reset() {
        frames.stop()
        light = DescribeLight()
        shown = 0
        began = nil
        heard = 0
        total = nil
        last = nil
        ended = false
    }

    func begin(at time: Double = CACurrentMediaTime()) {
        guard began == nil else { return }
        began = time
        light.begin(at: time)
        frames.start()
    }

    func hear(_ words: Int) { heard = max(heard, words) }

    func finish(_ words: Int) { total = words }

    func stop() { frames.stop() }

    @discardableResult
    func step(to time: Double) -> Bool {
        guard let began, !ended else { return false }
        let t = time - began
        if let total, last == nil, t >= 0 {
            last = (time, min(shown, total))
            light.end(at: time)
        }
        let count: Int
        if let total, let last, let full = light.full {
            let p = full > last.at ? min(1, max(0, (time - last.at) / (full - last.at))) : 1
            count = last.shown + Int((Double(total - last.shown) * p).rounded(.down))
        } else {
            let known = heard * Self.early / DescribeRequest(description: "").asked
            count = max(shown, min(Self.early, known, Int(Double(Self.early) * t / Self.pace)))
        }
        if count != shown { shown = count }
        light.step(to: time, share: Double(count) / Double(total.map { max(1, $0) } ?? DescribeRequest.count))
        guard let end = light.full, time >= end else { return true }
        ended = true
        full()
        return false
    }
}

struct DescribeLitText: View, Animatable {
    let text: String
    let from: Double
    var dim: Double
    let wait: DescribeWait
    let calm: Bool

    private static let grain = 40

    nonisolated var animatableData: Double {
        get { dim }
        set { dim = newValue }
    }

    var body: some View {
        let light = wait.light
        Text(text)
            .font(DescribeType.font(for: text))
            .tracking(DescribeType.tracking(for: text))
            .foregroundStyle(LinearGradient(stops: stops(light), startPoint: .leading, endPoint: .trailing))
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func stops(_ light: DescribeLight) -> [Gradient.Stop] {
        guard !calm else {
            let tone = DescribeLight.base + (DescribeLight.kept - DescribeLight.base) * light.share
            return [.init(color: Theme.grey(from + (tone - from) * dim), location: 0)]
        }
        return (0...Self.grain).map { i in
            let f = Double(i) / Double(Self.grain)
            return .init(color: Theme.grey(from + (light.tone(f) - from) * dim), location: f)
        }
    }
}
