import SwiftUI

@MainActor @Observable
final class CardTrack {
    struct Roll: Hashable {
        let section: Int
        let page: Int
    }

    enum Way { case across, down }

    private struct Hold {
        let way: Way?
        let roll: Roll
        let from: CGFloat
        let low: CGFloat
        let high: CGFloat
        let home: Int
        let reach: CGFloat
        let start: CGFloat
        var extra: CGFloat = 0
    }

    let across = Glide()
    let down = Glide()
    private(set) var places: [Int: Int] = [0: 0]
    private(set) var section = 0
    private(set) var page = 0
    private(set) var atTop = true

    @ObservationIgnored var step: CGFloat = 351
    @ObservationIgnored private var count = 1
    @ObservationIgnored private var pages = 1
    @ObservationIgnored private var rolls: [Roll: Glide] = [:]
    @ObservationIgnored private var reaches: [Roll: CGFloat] = [:]
    @ObservationIgnored private var hold: Hold?
    @ObservationIgnored private(set) var busy = false

    static let response: CGFloat = 0.32
    static let push: CGFloat = 9
    static let stretch: CGFloat = 0.16
    static let pageStep: CGFloat = 150
    static let line: CGFloat = 0.28
    static let farLine: CGFloat = 0.6
    private static let nowhere = -1

    func fit(count: Int, pages: Int) {
        self.count = count
        self.pages = max(1, pages)
        if page > self.pages - 1 {
            down.jump(to: CGFloat(self.pages - 1))
            note()
        }
        if section > count - 1 { jump(to: 0) }
    }

    func jump(to target: Int, page: Int = 0) {
        hold = nil
        busy = false
        across.jump(to: 0)
        places = [0: target]
        down.jump(to: CGFloat(min(max(page, 0), pages - 1)))
        rolls.values.forEach { $0.jump(to: 0) }
        note()
    }

    func roll(_ key: Roll) -> Glide {
        if let glide = rolls[key] { return glide }
        let glide = Glide(grain: 0.2)
        rolls[key] = glide
        return glide
    }

    func setReach(_ reach: CGFloat, for key: Roll) {
        reaches[key] = reach
        let glide = roll(key)
        if hold == nil, glide.value > reach { glide.jump(to: reach) }
        noteTop()
    }

    var current: Roll { Roll(section: section, page: section == 0 ? page : 0) }
    var rolling: Bool { roll(current).coasting }

    func offset(of section: Int) -> CGFloat? {
        let k = across.value, floor = k.rounded(.down), rest = k - floor
        if places[Int(floor)] == section { return -rest }
        if rest > 0.00001, places[Int(floor) + 1] == section { return 1 - rest }
        return nil
    }

    func share(of section: Int) -> CGFloat { offset(of: section).map { 1 - abs($0) } ?? 0 }

    func pick(_ target: Int) {
        guard (0..<count).contains(target) else { return }
        let home = slot, now = held(at: home) ?? 0
        guard target != now else { return across.go(to: CGFloat(home), response: Self.response) }
        let way = target > now ? 1 : -1
        var next = home + way
        if abs(CGFloat(next) - across.value) < 0.999, held(at: next) != target { next = home - way }
        places[next] = target
        across.go(to: CGFloat(next), response: Self.response, push: Self.push)
        note()
    }

    func turn(_ target: Int) {
        guard (0..<pages).contains(target), target != page else { return }
        rewind(besides: page)
        down.go(to: CGFloat(target), response: Self.response, push: Self.push)
        note()
    }

    func grab(_ way: Way) {
        busy = true
        let key = current
        if way == .across {
            let home = sides()
            let low = held(at: home - 1) == nil ? home : home - 1
            let high = held(at: home + 1) == nil ? home : home + 1
            hold = Hold(way: .across, roll: key, from: across.value, low: CGFloat(low), high: CGFloat(high),
                        home: home, reach: 0, start: 0)
            return
        }
        let glide = roll(key), reach = reaches[key] ?? 0
        guard section == 0 else {
            hold = Hold(way: nil, roll: key, from: 0, low: 0, high: 0, home: 0, reach: reach, start: glide.value)
            return
        }
        let from = down.value
        rewind(besides: page)
        hold = Hold(way: .down, roll: key, from: from, low: CGFloat(max(0, page - 1)), high: CGFloat(min(pages - 1, page + 1)),
                    home: page, reach: abs(from - CGFloat(page)) < 0.02 ? reach : 0, start: glide.value)
    }

    func drag(_ d: CGFloat) {
        guard var h = hold else { return }
        switch h.way {
        case .across:
            across.set(Self.pulled(h.from - d / step, h.low, h.high))
        case .down:
            if h.reach > 0 {
                let u = h.start - d, s = min(max(u, 0), h.reach)
                h.extra = u - s
                roll(h.roll).set(s)
            }
            down.set(Self.pulled(h.from + (h.reach > 0 ? h.extra : -d) / Self.pageStep, h.low, h.high))
            hold = h
        case nil:
            guard h.reach > 0 else { return }
            roll(h.roll).set(Self.pulled(h.start - d, 0, h.reach))
        }
        noteTop()
    }

    func letGo(_ speed: CGFloat, calm: Bool = false) {
        guard let h = hold else { return }
        hold = nil
        Task { @MainActor in if hold == nil { busy = false } }
        if h.way == nil || (h.way == .down && h.reach > 0 && abs(h.extra) < 0.5) {
            guard h.reach > 0 else { return }
            let glide = roll(h.roll), x = glide.value
            if x < 0 || x > h.reach {
                glide.go(to: min(max(x, 0), h.reach), response: 0.4)
            } else {
                glide.coast(-speed, top: h.reach, bounce: !calm)
            }
            if h.way == .down { down.go(to: CGFloat(h.home), response: Self.response) }
            return noteTop()
        }
        let across = h.way == .across
        let glide = across ? self.across : down, size = across ? step : Self.pageStep
        let far = h.reach > 0 && !(h.extra > 0 ? h.start >= h.reach - 1 : h.start <= 1)
        let next = Self.landing(x: glide.value, home: h.home, from: h.from, speed: -speed / size, far: far,
                                low: h.low, high: h.high)
        let left = next - glide.value
        glide.go(to: next, response: Self.response, push: abs(left) > 0.001 ? min(17, max(0, -speed / size / left)) : 0)
        note()
    }

    func catchRoll() {
        let glide = roll(current), x = glide.value, rest = min(max(x, 0), reaches[current] ?? 0)
        if x == rest { glide.set(x) } else { glide.go(to: rest, response: 0.4) }
        busy = true
        noteTop()
    }

    func endCatch() {
        Task { @MainActor in if hold == nil { busy = false } }
    }

    static func landing(x: CGFloat, home: Int, from: CGFloat, speed: CGFloat, far: Bool, low: CGFloat, high: CGFloat) -> CGFloat {
        let j = CGFloat(home), line = far ? farLine : Self.line
        let flick: CGFloat = !far && abs(speed) > 1 ? (speed > 0 ? 1 : -1) : 0
        let wanted = if flick != 0 { flick * (x - from) > 0 ? j + flick : j }
            else if x > j + line { j + 1 }
            else if x < j - line { j - 1 }
            else { j }
        return min(max(wanted, low), high)
    }

    static func pulled(_ x: CGFloat, _ low: CGFloat, _ high: CGFloat) -> CGFloat {
        x < low ? low - (low - x) * stretch : x > high ? high + (x - high) * stretch : x
    }

    private var slot: Int { Int(across.goal.rounded()) }

    private func held(at slot: Int) -> Int? { places[slot].flatMap { $0 == Self.nowhere ? nil : $0 } }

    private func sides() -> Int {
        let home = slot, now = held(at: home) ?? 0
        for way in [-1, 1] where abs(CGFloat(home + way) - across.value) >= 0.999 || places[home + way] == nil {
            let next = (0..<count).contains(now + way) ? now + way : Self.nowhere
            if places[home + way] != next { places[home + way] = next }
        }
        return home
    }

    private func rewind(besides kept: Int) {
        for i in 0..<pages where i != kept && abs(down.value - CGFloat(i)) > 0.98 {
            rolls[Roll(section: 0, page: i)]?.jump(to: 0)
        }
    }

    private func note() {
        let now = held(at: slot) ?? 0, turned = min(max(Int(down.goal.rounded()), 0), pages - 1)
        if section != now { section = now }
        if page != turned { page = turned }
        noteTop()
    }

    func noteTop() {
        let top = (section > 0 || page == 0) && roll(current).value < 0.5
        if atTop != top { atTop = top }
    }
}
