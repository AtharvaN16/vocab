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
    static let drop: CGFloat = 14
    static let keys: CGFloat = 86
    static let top: CGFloat = 4
    static let gap: CGFloat = 22
    static let least: CGFloat = 104
    static let foot: CGFloat = 88
    static let leans: [Double] = [-3, 2.5, -2.5, 3, -3.5, 2.5, -2.5]
    static let between: CGFloat = 19
    static let behind: CGFloat = 0.04

    private var face: CGSize { CGSize(width: box.width * Self.small, height: box.height * Self.small) }

    private func top(of index: Int) -> CGFloat {
        texts.prefix(index).reduce(Self.top) { $0 + min(face.height + Self.gap, max(Self.least, $1 * Self.small + Self.gap)) }
    }

    func rest(_ index: Int) -> Rest {
        let half = face.width / 2, side = WordCards.margin + half, x = index % 2 == 0 ? side : page.width - side
        return Rest(middle: CGPoint(x: (x - box.width / 2).rounded() + box.width / 2, y: top(of: index) + face.height / 2),
                    lean: Self.leans[index % Self.leans.count])
    }

    var open: CGPoint { CGPoint(x: page.width / 2, y: Self.drop + box.height / 2) }

    var step: CGFloat { box.width * (1 - Self.behind / 2) + Self.between }

    func beside(_ index: Int, at place: CGPoint) -> Int? {
        let next = place.x < WordCards.margin ? index - 1 : place.x > page.width - WordCards.margin ? index + 1 : index
        return next != index && texts.indices.contains(next) && abs(place.y - open.y) < box.height / 2 ? next : nil
    }

    var reach: CGFloat { max(0, top(of: max(0, texts.count - 1)) + face.height - (page.height - Self.foot)) }

    func follow(_ index: Int, from scroll: CGFloat) -> CGFloat? {
        let top = top(of: index)
        guard top - scroll < PileEdge.clear || top - scroll > 300 else { return nil }
        let goal = min(max(0, top - 110), reach)
        return goal == scroll ? nil : goal
    }
}

nonisolated enum PileEdge {
    struct Words: Equatable {
        var gone: CGFloat
        var clear: CGFloat

        static let rest = Words(gone: -178, clear: -64)
        static let lifted = Words(gone: -36, clear: -8)
        static let away: CGFloat = -208

        func below(_ other: Words) -> Words { Words(gone: max(gone, other.gone), clear: max(clear, other.clear)) }

        func share(_ t: CGFloat) -> Words {
            Words(gone: OpeningCurve.mix(Self.away, gone, t), clear: OpeningCurve.mix(Self.away, clear, t))
        }
    }

    static let clear: CGFloat = 20
    static let inset: CGFloat = 10
    static let shade: CGFloat = 138
    static let shadeEnds: CGFloat = 110

    static func words(lift: CGFloat, say: CGFloat, rise: CGFloat) -> Words {
        let line = HeadPlan.line(at: rise) - HeadPlan.height
        return Words.rest
            .below(Words(gone: line + 6, clear: line + 50).share(OpeningCurve.smooth(say, 0, 1)))
            .below(Words.lifted.share(OpeningCurve.smooth(lift, 0, 0.1)))
    }

    static func shade(hidden: CGFloat, lift: CGFloat) -> CGFloat {
        OpeningCurve.smooth(hidden, 0, shadeEnds) * (1 - OpeningCurve.smooth(lift, 0, 0.7))
    }

    static func reaches(_ pose: PilePose, box: CGSize, words: Words) -> Bool {
        let lean = abs(pose.lean) * .pi / 180
        return pose.middle.y - (box.height * cos(lean) + box.width * sin(lean)) * pose.scale / 2 < words.clear
    }

    static func band(on pose: PilePose, box: CGSize, words: Words) -> (start: UnitPoint, end: UnitPoint) {
        let lean = pose.lean * .pi / 180, wide = box.width - 2 * inset, tall = box.height - 2 * inset
        func point(_ y: CGFloat) -> UnitPoint {
            let away = (y - pose.middle.y) / max(0.01, pose.scale)
            return UnitPoint(x: 0.5 + away * sin(lean) / wide, y: 0.5 + away * cos(lean) / tall)
        }
        return (point(words.gone), point(words.clear))
    }
}

nonisolated struct PileMove: Equatable {
    var across: CGFloat = 0
    var down: CGFloat = 0
    var grow: CGFloat = 0
    var lean: Double = 0
    var gone: CGFloat = 0
    var haze: CGFloat = 0

    static let still = PileMove()
    static let way: CGFloat = 460

    static func aside(_ index: Int, from chosen: Int, lift p: CGFloat, lean: Double) -> PileMove {
        guard abs(index - chosen) > 1, p > 0 else { return still }
        return PileMove(down: index < chosen ? -way * p : way * p, lean: 0.6 * lean * Double(min(1, p)),
                        gone: min(1, max(0, (p - 0.2) / 0.6)), haze: min(1, p))
    }

    func plus(_ other: PileMove, _ share: CGFloat) -> PileMove {
        PileMove(across: across + other.across * share, down: down + other.down * share, grow: grow + other.grow * share,
                 lean: lean + other.lean * Double(share), gone: min(1, gone + other.gone * share),
                 haze: min(1, haze + other.haze * share))
    }
}

nonisolated struct PilePose: Equatable {
    var middle: CGPoint
    var scale: CGFloat
    var lean: Double
    var shown: CGFloat

    static let gone: CGFloat = 0.82

    struct Deal: Equatable {
        var open: CGFloat
        var grip: CGFloat
        var slide: CGFloat
        var rise: CGFloat
        var growth: CGFloat
        var carried: Bool

        static let done = Deal(open: 1, grip: 0, slide: 0, rise: 0, growth: 0, carried: false)
    }

    static func dealt(_ index: Int, to rest: PilePlan.Rest, _ deal: Deal) -> PilePose {
        let back = OpeningCurve.arrives(deal.open), left = (1 - deal.open) * (1 - deal.grip)
        guard deal.carried else {
            let below = min(108, 24 + 28 * CGFloat(index)) * (1 - back)
            return PilePose(middle: CGPoint(x: rest.middle.x, y: rest.middle.y + below), scale: PilePlan.small, lean: rest.lean, shown: back)
        }
        let scale = OpeningCurve.mix(1, PilePlan.small, deal.open)
        return PilePose(middle: CGPoint(x: rest.middle.x - deal.slide * left,
                                        y: rest.middle.y - deal.rise * left - deal.growth * (1 - deal.open) / 2 * (1 - scale)),
                        scale: scale, lean: rest.lean * Double(deal.open), shown: back)
    }

    static func front(_ index: Int, of plan: PilePlan, lift p: CGFloat, at: CGFloat, chosen: Int, scroll: CGFloat,
                      pull: CGFloat, calm: Bool, left: PileMove = .still) -> PilePose {
        let on = index == chosen, away = CGFloat(index) - at, far = abs(away)
        var pose = PilePose(middle: plan.open, scale: 1, lean: 0, shown: 0)
        guard p > 0, isNear(index, chosen) || p > gone && far < 1.5 else { return pose }
        pose.middle.x += away * plan.step
        pose.scale = 1 - PilePlan.behind * min(1, far)
        guard !calm else {
            pose.middle.y += on ? pull : 0
            pose.shown = OpeningCurve.smooth(p, 0.16, 0.86)
            return pose
        }
        let rest = plan.rest(index), home = rest.middle.y - scroll
        pose.shown = 1
        pose.middle.x = OpeningCurve.mix(rest.middle.x, pose.middle.x, on ? p : early(p))
        pose.middle.y = OpeningCurve.mix(home, plan.open.y, on ? p : p * p) + (on ? pull - tug(pull) * (home - plan.open.y) : 0)
        pose.scale = OpeningCurve.mix(PilePlan.small, pose.scale, p)
        pose.lean = rest.lean * Double(1 - p) + left.lean
        pose.middle.x += left.across
        pose.middle.y += left.down
        pose.scale *= 1 + left.grow
        pose.shown *= 1 - left.gone
        return pose
    }

    static func tug(_ pull: CGFloat) -> CGFloat { PileTrack.hint * min(1, max(0, pull) / PileTrack.line) }

    static func isNear(_ index: Int, _ chosen: Int) -> Bool { abs(index - chosen) < 2 }

    static func early(_ p: CGFloat) -> CGFloat { 1 - (1 - p) * (1 - p) }

    static func grown(_ p: CGFloat) -> CGFloat { OpeningCurve.smooth(p, 0, 1 - PileTrack.hint) }

    static func foot(_ index: Int, chosen: Int, lift p: CGFloat) -> CGFloat {
        OpeningCurve.smooth(p, index == chosen ? 0.4 : 0.7, 0.96)
    }

    static func room(_ index: Int, at: CGFloat, lift p: CGFloat) -> CGFloat {
        OpeningCurve.smooth(p, 0.6, 1) * OpeningCurve.smooth(abs(CGFloat(index) - at), 0.6, 1)
    }

    static func kept(_ index: Int, chosen: Int, lift p: CGFloat, calm: Bool) -> CGFloat {
        p > 0 && !calm && isNear(index, chosen) ? 0 : 1
    }
}

@MainActor @Observable
final class PileTrack {
    let scroll = Glide(grain: 0.2)
    let lift = Glide(grain: 0.0001)
    let settle = Glide()
    let pull = Glide(grain: 0.2)
    let voice = Glide()
    let cards: CardTrack
    private(set) var isOpen = false
    private(set) var atTop = true
    private(set) var ticks = 0
    private(set) var lifts = 0
    private(set) var lands = 0
    private(set) var rootsDrop: CGFloat = 0
    private(set) var texts: [Int: CGFloat] = [:]

    @ObservationIgnored private var examples: [Int: ExampleTrack] = [:]
    @ObservationIgnored var first = CGRect.zero
    @ObservationIgnored var front = CGRect.zero
    @ObservationIgnored var head: HeadPlan?
    @ObservationIgnored var headTop: CGFloat?
    @ObservationIgnored private var reach: CGFloat = 0
    @ObservationIgnored private var from: CGFloat?
    @ObservationIgnored private var armed = false
    @ObservationIgnored private var inAir = false
    @ObservationIgnored private var roots: (small: CGFloat?, open: CGFloat?) = (nil, nil)
    @ObservationIgnored private var left: [Int: PileMove] = [:]

    nonisolated static let line: CGFloat = 110
    static let flick: CGFloat = 700
    nonisolated static let hint: CGFloat = 0.15
    static let opening: CGFloat = 0.38
    static let closing: CGFloat = 0.34
    static let touch: CGFloat = 0.95
    private static let farthest: CGFloat = 560
    private static let swaps: CGFloat = 0.4

    init(cards: CardTrack) { self.cards = cards }

    func left(of index: Int) -> PileMove {
        let share = settle.value
        return share > 0 ? PileMove.still.plus(left[index] ?? .still, share) : .still
    }

    func move(_ index: Int, lean: Double) -> PileMove {
        PileMove.aside(index, from: cards.section, lift: lift.value, lean: lean).plus(left(of: index), 1)
    }

    func smallPose(_ index: Int, on plan: PilePlan, calm: Bool) -> PilePose {
        let rest = plan.rest(index), move = calm ? .still : move(index, lean: rest.lean)
        return PilePose(middle: CGPoint(x: rest.middle.x + move.across, y: rest.middle.y - scroll.value + move.down),
                        scale: PilePlan.small * (1 + move.grow), lean: rest.lean + move.lean, shown: 1 - move.gone)
    }

    func frontPose(_ index: Int, on plan: PilePlan, calm: Bool) -> PilePose {
        let p = lift.value, chosen = cards.section
        guard p > 0 else { return PilePose(middle: plan.open, scale: 1, lean: 0, shown: 0) }
        return PilePose.front(index, of: plan, lift: p, at: cards.at, chosen: chosen, scroll: p == 1 ? 0 : scroll.value,
                              pull: index == chosen ? pull.value : 0, calm: calm, left: left(of: index))
    }

    var landed: Bool { isOpen && lift.value > 0.999 && pull.value < 1 }
    var arrived: Bool { isOpen ? lift.value > Self.touch : lift.value < 1 - Self.touch }
    var rolling: Bool { isOpen ? cards.rolling : scroll.coasting }

    var landing: PageOpening.Landing? {
        guard !first.isEmpty else { return nil }
        guard !isOpen else { return PageOpening.Landing(card: front, head: headPose) }
        return PageOpening.Landing(card: first.offsetBy(dx: 0, dy: -min(scroll.value, Self.farthest)), scale: PilePlan.small,
                                   lean: PilePlan.leans[0], holds: scroll.value < 0.5, head: headPose)
    }

    var headPose: HeadPose? {
        guard let head, let headTop else { return nil }
        var pose = head.pose(rise: rise(calm: false), over: over)
        pose.baseline += headTop
        return pose
    }

    var over: CGFloat { max(0, -scroll.value) }

    func rise(calm: Bool) -> CGFloat {
        guard calm else { return HeadPlan.rise(scroll: scroll.value, lift: lift.value) }
        return lift.value < Self.swaps ? HeadPlan.rise(scroll: scroll.value, lift: 0) : 0
    }

    func headShown(calm: Bool) -> CGFloat {
        guard calm, lift.value > 0, scroll.value > 0 else { return 1 }
        return min(1, abs(lift.value / Self.swaps - 1))
    }

    var words: PileEdge.Words {
        PileEdge.words(lift: lift.value, say: voice.value, rise: HeadPlan.rise(scroll: scroll.value, lift: lift.value))
    }

    func say(_ on: Bool, calm: Bool) {
        if calm { voice.jump(to: on ? 1 : 0) } else { voice.go(to: on ? 1 : 0, response: on ? 0.3 : 0.35) }
    }

    func note(_ height: CGFloat, of index: Int) {
        let height = height.rounded()
        guard texts[index] != height else { return }
        guard texts[index] != nil else { return texts[index] = height }
        withAnimation(.strongEaseOut(0.25)) { texts[index] = height }
    }

    func note(roots top: CGFloat, copy: Bool) {
        if copy { roots.small = top } else { roots.open = top }
        guard let small = roots.small, let open = roots.open, rootsDrop != small - open else { return }
        rootsDrop = small - open
    }

    func land() {
        guard inAir else { return }
        inAir = false
        lands += 1
    }

    func examples(of index: Int) -> ExampleTrack {
        if let track = examples[index] { return track }
        let track = ExampleTrack()
        examples[index] = track
        return track
    }

    func open(_ index: Int, on plan: PilePlan? = nil) {
        examples.values.forEach { $0.reset() }
        if index != cards.section, lift.value > 0 {
            if let plan { carryOn(plan) }
            lift.jump(to: 0)
        }
        cards.jump(to: index)
        scroll.jump(to: min(max(scroll.value, 0), reach))
        if lift.value > 0 { pull.go(to: 0, response: Self.opening) } else { pull.jump(to: 0) }
        isOpen = true
        inAir = true
        lifts += 1
        lift.go(to: 1, response: Self.opening, push: 4)
    }

    private func carryOn(_ plan: PilePlan) {
        let old = cards.section
        left = Dictionary(uniqueKeysWithValues: plan.texts.indices.map { index in
            let home = plan.rest(index), left = left(of: index)
            guard PilePose.isNear(index, old) else { return (index, move(index, lean: home.lean)) }
            let front = PilePose.front(index, of: plan, lift: lift.value, at: cards.at, chosen: old, scroll: scroll.value,
                                       pull: pull.value, calm: false, left: left)
            return (index, PileMove(across: front.middle.x - home.middle.x, down: front.middle.y - (home.middle.y - scroll.value),
                                    grow: front.scale / PilePlan.small - 1, lean: front.lean - home.lean, gone: 1 - front.shown,
                                    haze: left.haze))
        })
        settle.jump(to: 1)
        settle.go(to: 0, response: Self.closing, push: 4)
    }

    func close(_ pulled: CGFloat? = nil) {
        guard isOpen else { return }
        let speed = pulled ?? 0
        isOpen = false
        inAir = true
        if pulled == nil { lifts += 1 }
        armed = false
        cards.pick(cards.section)
        cards.unroll(in: Self.closing)
        lift.go(to: 0, response: Self.closing, push: 4)
        pull.go(to: 0, response: Self.closing, push: pull.value > 1 ? min(4, max(-12, -speed / pull.value)) : 0)
    }

    func dragBack(_ d: CGFloat) {
        let d = max(0, d), over = d > Self.line
        pull.set(d < 160 ? d : 160 + (d - 160) * 0.35)
        let up = 1 - PilePose.tug(pull.value)
        if lift.value < up - 0.002 { lift.go(to: up, response: Self.opening) } else { lift.set(up) }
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
        stay()
    }

    func stay() {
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
        if lift.value > PilePose.gone { scroll.jump(to: y) } else { scroll.go(to: y, response: 0.5) }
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
