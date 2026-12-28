import SwiftUI

nonisolated struct PilePlan: Equatable {
    struct Rest: Equatable {
        var middle: CGPoint
        var lean: Double
    }

    let page: CGSize
    let box: CGSize
    let texts: [CGFloat]

    static let small: CGFloat = 244.0 / 327
    static let drop: CGFloat = 21
    static let top: CGFloat = -20
    static let gap: CGFloat = 22
    static let least: CGFloat = 104
    static let foot: CGFloat = 44
    static let leans: [Double] = [-3, 2.5, -2.5, 3, -3.5, 2.5, -2.5]

    private var face: CGSize { CGSize(width: box.width * Self.small, height: box.height * Self.small) }

    private func top(of index: Int) -> CGFloat {
        texts.prefix(index).reduce(Self.top) { $0 + min(face.height + Self.gap, max(Self.least, $1 * Self.small + Self.gap)) }
    }

    func rest(_ index: Int) -> Rest {
        let half = face.width / 2, side = WordCards.margin + half
        return Rest(middle: CGPoint(x: index % 2 == 0 ? side : page.width - side, y: top(of: index) + face.height / 2),
                    lean: Self.leans[index % Self.leans.count])
    }

    var open: CGPoint { CGPoint(x: page.width / 2, y: Self.drop + box.height / 2) }

    var reach: CGFloat { max(0, top(of: max(0, texts.count - 1)) + face.height - (page.height - Self.foot)) }

    func follow(_ index: Int, from scroll: CGFloat) -> CGFloat? {
        let top = top(of: index)
        guard top - scroll < -24 || top - scroll > 300 else { return nil }
        return min(max(0, top - 110), reach)
    }
}

nonisolated struct PilePose: Equatable {
    var middle: CGPoint
    var scale: CGFloat
    var lean: Double
    var shown: CGFloat
    var blur: CGFloat = 0

    static func front(_ index: Int, of plan: PilePlan, lift p: CGFloat, at: CGFloat, chosen: Int, scroll: CGFloat,
                      pull: CGFloat, step: CGFloat, calm: Bool) -> PilePose {
        let on = index == chosen, away = CGFloat(index) - at, far = abs(away)
        var pose = PilePose(middle: plan.open, scale: 1, lean: 0, shown: 0)
        guard p > 0, far < 0.995, on || p > 0.3 else { return pose }
        pose.middle.y += pull
        guard !calm else {
            pose.shown = (1 - far) * OpeningCurve.smooth(p, 0.16, 0.86)
            return pose
        }
        pose.middle.x += away * step
        pose.scale = 1 - 0.04 * far
        pose.shown = 1 - OpeningCurve.smooth(far, 0.6, 1)
        pose.blur = 6 * min(1, max(0, (far - 0.25) / 0.75))
        guard on else {
            pose.shown *= min(1, p)
            return pose
        }
        let rest = plan.rest(index)
        pose.middle.x = OpeningCurve.mix(rest.middle.x, pose.middle.x, p)
        pose.middle.y = OpeningCurve.mix(rest.middle.y - scroll, plan.open.y, p) + pull
        pose.scale *= OpeningCurve.mix(PilePlan.small, 1, p)
        pose.lean = rest.lean * Double(1 - p)
        return pose
    }

    static func kept(_ index: Int, lift p: CGFloat, at: CGFloat, calm: Bool) -> CGFloat {
        guard p > 0, !calm else { return 1 }
        return min(1, abs(CGFloat(index) - at))
    }
}

@MainActor @Observable
final class PileTrack {
    let scroll = Glide(grain: 0.2)
    let lift = Glide()
    let pull = Glide(grain: 0.2)
    let cards: CardTrack
    private(set) var isOpen = false
    private(set) var atTop = true
    private(set) var ticks = 0
    private(set) var texts: [Int: CGFloat] = [:]

    @ObservationIgnored var first = CGRect.zero
    @ObservationIgnored var front = CGRect.zero
    @ObservationIgnored private var reach: CGFloat = 0
    @ObservationIgnored private var from: CGFloat?
    @ObservationIgnored private var armed = false

    static let line: CGFloat = 110
    static let flick: CGFloat = 700
    static let hint: CGFloat = 0.15
    static let opening: CGFloat = 0.38
    static let closing: CGFloat = 0.34
    private static let farthest: CGFloat = 560

    init(cards: CardTrack) { self.cards = cards }

    var landed: Bool { isOpen && lift.value > 0.999 && pull.value < 1 }
    var rolling: Bool { isOpen ? cards.rolling : scroll.coasting }

    var landing: PageOpening.Landing? {
        guard !first.isEmpty else { return nil }
        guard !isOpen else { return PageOpening.Landing(card: front) }
        return PageOpening.Landing(card: first.offsetBy(dx: 0, dy: -min(scroll.value, Self.farthest)), scale: PilePlan.small,
                                   lean: PilePlan.leans[0])
    }

    func note(_ height: CGFloat, of index: Int) {
        let height = height.rounded()
        guard texts[index] != height else { return }
        guard texts[index] != nil else { return texts[index] = height }
        withAnimation(.strongEaseOut(0.25)) { texts[index] = height }
    }

    func open(_ index: Int) {
        if index != cards.section, lift.value > 0 { lift.jump(to: 0) }
        cards.jump(to: index)
        scroll.jump(to: min(max(scroll.value, 0), reach))
        pull.jump(to: 0)
        isOpen = true
        lift.go(to: 1, response: Self.opening, push: 4)
    }

    func close(_ speed: CGFloat = 0) {
        guard isOpen else { return }
        isOpen = false
        armed = false
        cards.pick(cards.section)
        cards.unroll(in: Self.closing)
        lift.go(to: 0, response: Self.closing, push: 4)
        pull.go(to: 0, response: Self.closing, push: pull.value > 1 ? min(4, max(-12, -speed / pull.value)) : 0)
    }

    func dragBack(_ d: CGFloat) {
        let d = max(0, d), over = d > Self.line
        pull.set(d < 160 ? d : 160 + (d - 160) * 0.35)
        lift.set(1 - Self.hint * min(1, d / Self.line))
        guard over != armed else { return }
        armed = over
        if over { ticks += 1 }
    }

    func letBack(_ speed: CGFloat) {
        let goes = armed ? speed > -300 : speed > Self.flick && pull.value > 24
        if goes {
            if !armed { ticks += 1 }
            return close(speed)
        }
        armed = false
        lift.go(to: 1, response: 0.3)
        pull.go(to: 0, response: 0.3)
    }

    func grab() { from = scroll.value }

    func drag(_ d: CGFloat) {
        guard let from else { return }
        scroll.set(CardTrack.pulled(from - d, 0, reach))
        noteTop()
    }

    func letGo(_ speed: CGFloat, calm: Bool) {
        guard from != nil else { return }
        from = nil
        let y = scroll.value
        if y < 0 || y > reach {
            scroll.go(to: min(max(y, 0), reach), response: 0.4)
        } else {
            scroll.coast(-speed, top: reach, bounce: !calm)
        }
        noteTop()
    }

    func catchRoll() {
        let y = scroll.value, rest = min(max(y, 0), reach)
        if y == rest { scroll.set(y) } else { scroll.go(to: rest, response: 0.4) }
        noteTop()
    }

    func turn(_ pages: CGFloat, of height: CGFloat) {
        scroll.go(to: min(max(0, scroll.value + pages * height), reach), response: 0.4)
        noteTop()
    }

    func follow(_ plan: PilePlan) {
        guard isOpen, let y = plan.follow(cards.section, from: scroll.goal) else { return }
        scroll.go(to: y, response: 0.5)
    }

    func fit(_ reach: CGFloat) {
        self.reach = reach
        if from == nil, scroll.value > reach { scroll.go(to: reach, response: 0.4) }
        noteTop()
    }

    func noteTop() {
        let top = scroll.value < 0.5
        if atTop != top { atTop = top }
    }
}
