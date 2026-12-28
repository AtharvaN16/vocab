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

    private struct Slide {
        let first: Int
        var now: Int
    }

    let across = Glide()
    let nudge = Glide()
    let raise = Glide()
    let down = Glide()
    private(set) var section = 0
    private(set) var page = 0
    private(set) var atTop = true
    private(set) var clicks = 0

    @ObservationIgnored var step: CGFloat = 351
    @ObservationIgnored private var count = 1
    @ObservationIgnored private var pages = 1
    @ObservationIgnored private var turns = true
    @ObservationIgnored private var rolls: [Roll: Glide] = [:]
    @ObservationIgnored private var reaches: [Roll: CGFloat] = [:]
    @ObservationIgnored private var hold: Hold?
    @ObservationIgnored private var slide: Slide?
    @ObservationIgnored private(set) var busy = false

    static let response: CGFloat = 0.32
    static let push: CGFloat = 9
    static let stretch: CGFloat = 0.16
    static let pageStep: CGFloat = 150
    static let line: CGFloat = 0.28
    static let farLine: CGFloat = 0.6
    static let click: CGFloat = 52
    static let lean: CGFloat = 0.4
    static let stick: CGFloat = 0.06
    static let flick: CGFloat = 200

    func fit(count: Int, pages: Int) {
        turns = pages > 0
        self.count = max(1, count)
        self.pages = max(1, pages)
        if page > self.pages - 1 {
            down.jump(to: CGFloat(self.pages - 1))
            note()
        }
        if section > self.count - 1 { jump(to: 0) }
    }

    func jump(to target: Int, page: Int = 0) {
        hold = nil
        slide = nil
        busy = false
        across.jump(to: CGFloat(target))
        nudge.jump(to: 0)
        raise.jump(to: 0)
        down.jump(to: CGFloat(min(max(page, 0), pages - 1)))
        rolls.values.forEach { $0.jump(to: 0) }
        note(felt: true)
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

    func unroll(in response: CGFloat) {
        for glide in rolls.values where glide.value != 0 { glide.go(to: 0, response: response) }
    }

    var current: Roll { Roll(section: section, page: section == 0 ? page : 0) }
    var rolling: Bool { roll(current).coasting }
    var isTall: Bool { (reaches[current] ?? 0) > 0 }

    var at: CGFloat { across.value + nudge.value }

    func offset(of section: Int) -> CGFloat? {
        let away = CGFloat(section) - at
        return abs(away) < 1 ? away : nil
    }

    func share(of section: Int) -> CGFloat { offset(of: section).map { 1 - abs($0) } ?? 0 }

    func pick(_ target: Int) {
        guard (0..<count).contains(target) else { return }
        across.go(to: CGFloat(target), response: Self.response, push: target == section ? 0 : Self.push)
        note()
    }

    func turn(_ target: Int) {
        guard (0..<pages).contains(target), target != page else { return }
        rewind(besides: page)
        down.go(to: CGFloat(target), response: Self.response, push: Self.push)
        note()
    }

    func pickUp() {
        guard hold == nil, slide == nil else { return }
        busy = true
        nudge.knock(by: across.value - CGFloat(section), response: 0.3)
        across.set(CGFloat(section))
        slide = Slide(first: section, now: section)
        raise.go(to: 1, response: 0.26)
    }

    func slide(_ d: CGFloat) {
        guard var s = slide else { return }
        let raw = CGFloat(s.first) - d / Self.click, next = limited(Int(raw.rounded()))
        if next != s.now, abs(raw - CGFloat(s.now)) > 0.5 + Self.stick {
            nudge.knock(by: Self.leaning(raw, from: s.now) - Self.leaning(raw, from: next), response: 0.22)
            s.now = next
            slide = s
            clicks += 1
        }
        across.set(Self.leaning(raw, from: s.now))
    }

    func drop(_ speed: CGFloat = 0, beside: Int = 0) {
        guard let s = slide else { return }
        slide = nil
        rest()
        let way = speed < 0 ? 1 : -1
        let flicked = s.now == s.first && abs(speed) > Self.flick && CGFloat(way) * (across.value - CGFloat(s.first)) > 0
        let next = CGFloat(limited(s.now + (flicked ? way : beside))), left = next - across.value
        let push = abs(left) > 0.001 ? min(17, max(0, -speed * Self.lean / Self.click / left)) : 0
        across.go(to: next, response: 0.3, push: push)
        raise.go(to: 0, response: 0.34)
        note(felt: !flicked && beside == 0)
    }

    static func leaning(_ raw: CGFloat, from n: Int) -> CGFloat {
        let d = raw - CGFloat(n), near = min(0.5, max(-0.5, d))
        return CGFloat(n) + lean * near + stick * (d - near)
    }

    func grab(_ way: Way) {
        guard slide == nil else { return }
        busy = true
        let key = current
        if way == .across {
            let here = at
            nudge.jump(to: 0)
            across.set(here)
            hold = Hold(way: .across, roll: key, from: here, low: CGFloat(limited(section - 1)),
                        high: CGFloat(limited(section + 1)), home: section, reach: 0, start: 0)
            return
        }
        let glide = roll(key), reach = reaches[key] ?? 0
        guard section == 0, turns else {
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
        rest()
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

    func touch() { busy = true }

    func endCatch() { rest() }

    private func rest() {
        Task { @MainActor in if hold == nil, slide == nil { busy = false } }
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

    private func limited(_ section: Int) -> Int { min(max(section, 0), count - 1) }

    private func rewind(besides kept: Int) {
        for i in 0..<pages where i != kept && abs(down.value - CGFloat(i)) > 0.98 {
            rolls[Roll(section: 0, page: i)]?.jump(to: 0)
        }
    }

    private func note(felt: Bool = false) {
        let now = limited(Int(across.goal.rounded())), turned = min(max(Int(down.goal.rounded()), 0), pages - 1)
        if section != now {
            section = now
            if !felt { clicks += 1 }
        }
        if page != turned { page = turned }
        noteTop()
    }

    func noteTop() {
        let top = (section > 0 || page == 0) && roll(current).value < 0.5
        if atTop != top { atTop = top }
    }
}
