import SwiftUI

nonisolated struct GlidePath {
    enum Course: Equatable {
        case rest
        case spring(to: CGFloat, omega: CGFloat)
        case coast(top: CGFloat, bounce: Bool)
    }

    var course = Course.rest
    var x: CGFloat
    var v: CGFloat = 0
    var began: Double = 0

    static let glide: CGFloat = 2.002
    static let edgeOmega: CGFloat = 14

    func state(at time: Double) -> (x: CGFloat, v: CGFloat) {
        let d = CGFloat(max(0, time - began))
        switch course {
        case .rest:
            return (x, 0)
        case .spring(let to, let w):
            let a = x - to, b = v + w * a, f = exp(-w * d)
            return (to + (a + b * d) * f, (b - w * (a + b * d)) * f)
        case .coast(let top, let bounce):
            let g = Self.glide
            guard let edge = hits(top) else {
                let f = exp(-g * d)
                return (x + v / g * (1 - f), v * f)
            }
            let reach = -log(max(1e-9, 1 - (edge - x) * g / v)) / g
            guard d >= reach else {
                let f = exp(-g * d)
                return (x + v / g * (1 - f), v * f)
            }
            guard bounce else { return (edge, 0) }
            let u = v - g * (edge - x), k = d - reach, f = exp(-Self.edgeOmega * k)
            return (edge + u * k * f, u * (1 - Self.edgeOmega * k) * f)
        }
    }

    func rest(within grain: CGFloat, at time: Double) -> CGFloat? {
        let now = state(at: time)
        switch course {
        case .rest: return x
        case .spring(let to, _): return abs(now.x - to) < grain && abs(now.v) < grain * 20 ? to : nil
        case .coast(let top, _):
            guard abs(now.v) < grain * 20 else { return nil }
            guard let edge = hits(top) else { return now.x }
            return abs(now.x - edge) < grain ? edge : nil
        }
    }

    private func hits(_ top: CGFloat) -> CGFloat? {
        guard v != 0 else { return nil }
        let far = x + v / Self.glide
        return far < 0 ? 0 : far > top ? top : nil
    }
}

@MainActor
final class FrameLink: NSObject {
    private var link: CADisplayLink?
    private let tick: (CFTimeInterval) -> Bool

    init(_ tick: @escaping (CFTimeInterval) -> Bool) { self.tick = tick }

    func start() {
        guard link == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    func stop() {
        link?.invalidate()
        link = nil
    }

    @objc private func step(_ link: CADisplayLink) {
        if !tick(link.targetTimestamp) { stop() }
    }
}

@MainActor @Observable
final class Glide {
    private(set) var value: CGFloat
    private(set) var coasting = false
    @ObservationIgnored private(set) var goal: CGFloat
    @ObservationIgnored private let grain: CGFloat
    @ObservationIgnored private var path: GlidePath
    @ObservationIgnored private lazy var frames = FrameLink { [weak self] time in
        self?.step(time)
        return self != nil
    }

    init(_ x: CGFloat = 0, grain: CGFloat = 0.0005) {
        value = x
        goal = x
        path = GlidePath(x: x)
        self.grain = grain
    }

    func set(_ x: CGFloat) {
        halt()
        path = GlidePath(x: x)
        write(x)
    }

    func jump(to x: CGFloat) {
        goal = x
        set(x)
    }

    func go(to target: CGFloat, response: CGFloat = 0.32, push: CGFloat = 0) {
        let now = CACurrentMediaTime(), here = path.state(at: now)
        goal = target
        path = GlidePath(course: .spring(to: target, omega: 2 * .pi / response), x: here.x,
                         v: here.v + push * (target - here.x), began: now)
        settleOrRun(coast: false)
    }

    func knock(by d: CGFloat, response: CGFloat) {
        let now = CACurrentMediaTime(), here = path.state(at: now)
        goal = 0
        path = GlidePath(course: .spring(to: 0, omega: 2 * .pi / response), x: here.x + d, v: here.v, began: now)
        write(path.x)
        settleOrRun(coast: false)
    }

    func coast(_ velocity: CGFloat, top: CGFloat, bounce: Bool) {
        path = GlidePath(course: .coast(top: top, bounce: bounce), x: value, v: velocity, began: CACurrentMediaTime())
        settleOrRun(coast: true)
    }

    private func settleOrRun(coast: Bool) {
        if coasting != coast { coasting = coast }
        frames.start()
    }

    private func halt() {
        frames.stop()
        if coasting { coasting = false }
    }

    private func step(_ time: CFTimeInterval) {
        if let end = path.rest(within: grain, at: time) {
            set(end)
            return
        }
        write(path.state(at: time).x)
    }

    private func write(_ x: CGFloat) {
        guard x != value else { return }
        var still = Transaction()
        still.disablesAnimations = true
        withTransaction(still) { value = x }
    }
}
