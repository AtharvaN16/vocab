import SwiftUI

nonisolated enum LightPiece: Hashable {
    case definitions, examples(Int), similar, opposite, related, origin

    var isLow: Bool {
        switch self {
        case .examples, .opposite: true
        default: false
        }
    }
}

nonisolated struct LightBand: Identifiable, Equatable {
    let id: Int
    var place: CGFloat = 0
    var drop: CGFloat = 0
    var height: CGFloat = 210
    var below: CGFloat = 1.45
    var sway: CGFloat = 0
    var alpha: CGFloat
    var wrap: CGFloat = 0

    static let strength: CGFloat = 0.46

    static func sway(_ t: Double) -> CGFloat { sin(t * 1.05) * 70 }
    static func entry(_ t: Double) -> CGFloat { OpeningCurve.smooth(t, 0.05, 1.15) }
}

nonisolated struct LightEdge: Equatable {
    let run: CGFloat
    let behind: CGFloat
    let strength: CGFloat

    static let start: CGFloat = 70
    static let ahead: CGFloat = 120
}

nonisolated struct LightLens: Equatable {
    var spread: CGFloat = 1
    var bend: CGFloat = 0
    var zoom: CGFloat = 1
    var text: CGFloat = 1
    var rest: CGFloat = 1
    var label: CGFloat = 0
    var lowLabel: CGFloat = 0

    static let soft: CGFloat = 110
    static let first: CGFloat = 120
    static let lowFirst: CGFloat = 0.68
    static let lowBend: CGFloat = 0.3

    var isClear: Bool { bend == 0 && zoom == 1 && text == 1 && (spread == 1 || rest == 1) }

    func reach(in card: CGSize, low: Bool = false) -> CGFloat {
        OpeningCurve.mix(low ? card.height * Self.lowFirst : Self.first, hypot(card.width / 2, card.height) + Self.soft + 12, spread)
    }
}

nonisolated struct LightWait: Equatable {
    let id: Int
    let began: Double
    let calm: Bool
    private(set) var ended: Double?
    private var sinks = false

    static let fade = 0.2
    static let sink = 0.35

    init(id: Int, began: Double, calm: Bool) {
        self.id = id
        self.began = began
        self.calm = calm
    }

    mutating func stop(at now: Double, sinking: Bool) {
        guard ended == nil else { return }
        ended = now
        sinks = sinking && !calm
    }

    func over(at now: Double) -> Bool { ended.map { now >= $0 + (sinks ? Self.sink : Self.fade) } ?? false }

    func band(at now: Double) -> LightBand {
        let t = now - began, entry = calm ? LightShow.ease(.strongEaseOut, t / 0.3) : LightBand.entry(t)
        var band = LightBand(id: id, sway: calm ? 0 : LightBand.sway(t), alpha: LightBand.strength * entry)
        guard let ended else { return band }
        let s = now - ended
        if sinks {
            band.alpha *= pow(1 - min(1, max(0, s / Self.sink)), 1.4)
            band.drop = LightShow.ease(.strongEaseOut, s / Self.sink) * 60
        } else {
            band.alpha *= 1 - OpeningCurve.smooth(s, 0, Self.fade)
        }
        return band
    }
}

nonisolated struct LightShow: Equatable {
    enum Kind { case full, late, brief }

    struct Look: Equatable {
        var band: LightBand?
        var edge: LightEdge?
        var lift: CGFloat = 0
        var lens = LightLens()
    }

    private struct Pace {
        let climb: Double
        let lens: Double
        let spread: Double
        let clear: Double
        let label: (from: Double, to: Double)
        let bend: CGFloat
    }

    let id: Int
    let kind: Kind
    let began: Double
    let setOff: Double
    let carries: Bool
    private(set) var left: Double?

    static let lead = 0.12
    static let lowLater = 0.14
    static let leaving = 0.2
    static let linger = 0.3
    private static let run = 0.98
    private static let glide = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.42, y: 0), endControlPoint: UnitPoint(x: 0.4, y: 1))
    private static let drawer = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.32, y: 0.72), endControlPoint: UnitPoint(x: 0, y: 1))

    private var pace: Pace {
        switch kind {
        case .full: Pace(climb: 0.98, lens: 0.70, spread: 1.1, clear: 0.8, label: (0.60, 0.72), bend: 1.4)
        case .late: Pace(climb: 0.60, lens: 0.42, spread: 0.9, clear: 0.7, label: (0.32, 0.44), bend: 1.4)
        case .brief: Pace(climb: 0.98, lens: 0.12, spread: 0.9, clear: 0.6, label: (0.02, 0.14), bend: 1)
        }
    }

    var opensAt: Double { setOff + pace.lens - Self.lead }

    var restsAt: Double {
        let lens = pace.lens + max(pace.spread, pace.clear)
        let whole = setOff + (kind == .brief ? lens : max(lens, 2.1 - Self.run + pace.climb))
        return left.map { min(whole, $0 + Self.leaving) } ?? whole
    }

    func over(at now: Double) -> Bool { now >= restsAt + Self.linger }

    mutating func leave(at now: Double) { if left == nil { left = now } }

    func look(at now: Double) -> Look {
        let u = max(0, now - setOff), pace = pace
        let gone = left.map { OpeningCurve.smooth(now - $0, 0, Self.leaving) } ?? 0, stays = 1 - gone
        var look = Look()
        look.lens = lens(u, pace, gone, since: left.map { now - $0 })
        let glow = LightBand.entry(now - began) * stays, sway = LightBand.sway(now - began)
        guard kind != .brief else {
            let alpha = LightBand.strength * glow * (1 - OpeningCurve.smooth(u, 0, 0.6))
            if carries, alpha > 0 { look.band = LightBand(id: id, sway: sway, alpha: alpha) }
            return look
        }
        let v = u < pace.climb ? u / pace.climb * Self.run : Self.run + u - pace.climb
        let along = Self.ease(Self.glide, v / Self.run), up = OpeningCurve.smooth(along, 0, 0.74)
        let sets = OpeningCurve.smooth(v, 1.05, 2.1)
        let alpha = OpeningCurve.mix(LightBand.strength, 0.26, OpeningCurve.smooth(v, 0, 0.6)) * glow * (1 - sets)
        if carries, alpha > 0 {
            look.band = LightBand(id: id, place: up, drop: 34 * sets,
                                  height: OpeningCurve.mix(210, 88, up) * (1 - 0.5 * sets),
                                  below: OpeningCurve.mix(1.45, 2.5, up), sway: sway, alpha: alpha,
                                  wrap: OpeningCurve.smooth(up, 0.35, 0.95))
        }
        let strength = 0.34 * OpeningCurve.smooth(v, 0, 0.3) * (1 - OpeningCurve.smooth(v, 0.92, 1.77)) * stays
        if strength > 0 {
            let tail = OpeningCurve.mix(OpeningCurve.mix(110, 170, OpeningCurve.smooth(v, 0, 0.4)), 60, OpeningCurve.smooth(v, 0.9, 1.7))
            look.edge = LightEdge(run: along, behind: 1.5 * tail, strength: strength)
        }
        look.lift = 0.55 * Self.ease(.strongEaseInOut, v / 0.5) * (1 - OpeningCurve.smooth(v, 0.5, 0.92)) * stays
        return look
    }

    private func lens(_ u: Double, _ pace: Pace, _ gone: CGFloat, since left: Double?) -> LightLens {
        let r = u - pace.lens, dims = 1 - OpeningCurve.smooth(left ?? 0, 0, 0.1)
        func label(_ later: Double) -> CGFloat {
            dims * (1 - OpeningCurve.smooth(u, pace.label.from + later, pace.label.to + later))
        }
        return LightLens(spread: Self.ease(Self.drawer, r / pace.spread),
                         bend: pace.bend * (1 - OpeningCurve.smooth(r, 0, pace.clear)) * (1 - gone),
                         zoom: OpeningCurve.mix(OpeningCurve.mix(0.95, 1, Self.ease(.strongEaseOut, r / pace.clear)), 1, gone),
                         text: OpeningCurve.mix(OpeningCurve.smooth(r, 0, 0.1), 1, gone),
                         rest: gone,
                         label: label(0), lowLabel: label(Self.lowLater))
    }

    static func ease(_ curve: UnitCurve, _ x: Double) -> CGFloat {
        x <= 0 ? 0 : x >= 1 ? 1 : curve.value(at: x)
    }
}

@MainActor @Observable
final class GenerateLight {
    typealias Reveal = @MainActor (_ lit: Bool) -> Void

    private struct Answer {
        let at: Double
        let seen: @MainActor () -> Bool
        let reveal: Reveal
    }

    private struct Job {
        let piece: LightPiece
        let section: Int
        let asked: Double
        var answer: Answer?
    }

    private struct Running {
        var show: LightShow
        let piece: LightPiece
        var reveal: Reveal?
        var lit = false
    }

    private(set) var bands: [LightBand] = []
    private(set) var shade: CGFloat = 0
    private(set) var lift: CGFloat = 0
    private(set) var edge: LightEdge?
    private(set) var lenses: [LightPiece: LightLens] = [:]
    private(set) var open: Set<LightPiece> = []
    private(set) var section = 0

    @ObservationIgnored var size = CGSize.zero
    @ObservationIgnored var apart = false
    @ObservationIgnored private var calm = false
    @ObservationIgnored private var asleep = false
    @ObservationIgnored private var played = false
    @ObservationIgnored private var made = 0
    @ObservationIgnored private var jobs: [Job] = []
    @ObservationIgnored private var waits: [LightWait] = []
    @ObservationIgnored private var shows: [Running] = []
    @ObservationIgnored private let live: Bool
    @ObservationIgnored private lazy var frames = FrameLink { [weak self] time in self?.step(time) ?? false }

    nonisolated static let card = "word-card"
    static let earliest = AIPacing.minimumWait - 0.5

    init(live: Bool = true) { self.live = live }

    func isLow(_ piece: LightPiece) -> Bool { piece.isLow && !(apart && piece == .opposite) }

    var isIdle: Bool { jobs.isEmpty && waits.isEmpty && shows.isEmpty }

    func begin(_ piece: LightPiece, on section: Int, at now: Double = CACurrentMediaTime(), waited: Bool = false) {
        guard !jobs.contains(where: { $0.piece == piece }) else { return }
        jobs.append(Job(piece: piece, section: section, asked: waited ? now - AIPacing.minimumWait : now))
        shine(now)
    }

    func answer(_ piece: LightPiece, at now: Double = CACurrentMediaTime(), seen: @escaping @MainActor () -> Bool,
                reveal: @escaping Reveal) {
        guard !asleep, let i = jobs.firstIndex(where: { $0.piece == piece }) else {
            jobs.removeAll { $0.piece == piece }
            return reveal(false)
        }
        jobs[i].answer = Answer(at: now, seen: seen, reveal: reveal)
    }

    func fail(_ piece: LightPiece, at now: Double = CACurrentMediaTime()) {
        jobs.removeAll { $0.piece == piece }
        if jobs.isEmpty { douse(now, sinking: true) }
    }

    func leave(at now: Double = CACurrentMediaTime()) {
        guard shows.contains(where: { $0.show.left == nil }) else { return }
        var late: [Reveal] = []
        for i in shows.indices {
            shows[i].show.leave(at: now)
            if let reveal = shows[i].reveal { late.append(reveal) }
            shows[i].reveal = nil
        }
        draw(now)
        late.forEach { $0(false) }
    }

    func handOver(at now: Double = CACurrentMediaTime()) {
        let ready = jobs.compactMap(\.answer)
        jobs = []
        douse(now, sinking: false)
        leave(at: now)
        ready.forEach { $0.reveal(false) }
    }

    func sleep() {
        guard !asleep else { return }
        asleep = true
        let ready = shows.compactMap(\.reveal) + jobs.compactMap(\.answer?.reveal)
        jobs.removeAll { $0.answer != nil }
        waits = []
        shows = []
        if live { frames.stop() }
        clear()
        ready.forEach { $0(false) }
    }

    func wake(at now: Double = CACurrentMediaTime()) {
        guard asleep else { return }
        asleep = false
        if !jobs.isEmpty { shine(now) }
    }

    func setCalm(_ on: Bool, at now: Double = CACurrentMediaTime()) {
        guard calm != on else { return }
        calm = on
        if on { leave(at: now) }
        guard !jobs.isEmpty else { return }
        douse(now, sinking: false)
        shine(now)
    }

    @discardableResult
    func step(_ now: Double) -> Bool {
        var ready: [(reveal: Reveal, lit: Bool)] = []
        for job in jobs {
            guard let answer = job.answer else { continue }
            let due = job.asked + (calm ? AIPacing.minimumWait : Self.earliest)
            guard now >= max(answer.at, due) else { continue }
            jobs.removeAll { $0.piece == job.piece }
            guard !calm, answer.seen() else {
                if jobs.isEmpty { douse(now, sinking: false) }
                ready.append((answer.reveal, false))
                continue
            }
            setOff(job, answer, late: answer.at > due, at: now)
        }
        for i in shows.indices {
            if let reveal = shows[i].reveal, now >= shows[i].show.opensAt {
                shows[i].reveal = nil
                shows[i].lit = true
                open.insert(shows[i].piece)
                ready.append((reveal, true))
            }
            if now >= shows[i].show.restsAt, open.contains(shows[i].piece) { open.remove(shows[i].piece) }
        }
        shows.removeAll { $0.show.over(at: now) }
        waits.removeAll { $0.over(at: now) }
        draw(now)
        ready.forEach { $0.reveal($0.lit) }
        return !isIdle
    }

    private func setOff(_ job: Job, _ answer: Answer, late: Bool, at now: Double) {
        let last = jobs.isEmpty, wait = waits.firstIndex { $0.ended == nil }
        let grand = last && !played && shows.isEmpty
        var began = now
        if last, let wait { began = waits.remove(at: wait).began }
        if grand {
            played = true
            section = job.section
        }
        shows.append(Running(show: LightShow(id: next(), kind: grand ? (late ? .late : .full) : .brief, began: began, setOff: now,
                                             carries: last && wait != nil),
                             piece: job.piece, reveal: answer.reveal))
    }

    private func shine(_ now: Double) {
        guard !asleep else { return }
        if !waits.contains(where: { $0.ended == nil }) { waits.append(LightWait(id: next(), began: now, calm: calm)) }
        draw(now)
        if live { frames.start() }
    }

    private func douse(_ now: Double, sinking: Bool) {
        for i in waits.indices { waits[i].stop(at: now, sinking: sinking) }
    }

    private func next() -> Int {
        made += 1
        return made
    }

    private func draw(_ now: Double) {
        var bands = waits.map { $0.band(at: now) }, lift: CGFloat = 0, edge: LightEdge?, lenses: [LightPiece: LightLens] = [:]
        for running in shows {
            let look = running.show.look(at: now)
            if let band = look.band { bands.append(band) }
            if let light = look.edge { edge = light }
            lift = max(lift, look.lift)
            if running.lit { lenses[running.piece] = look.lens }
        }
        let shade = min(1, (bands.map(\.alpha).max() ?? 0) * 3)
        if self.bands != bands { self.bands = bands }
        if self.shade != shade { self.shade = shade }
        if self.lift != lift { self.lift = lift }
        if self.edge != edge { self.edge = edge }
        if self.lenses != lenses { self.lenses = lenses }
    }

    private func clear() {
        if !open.isEmpty { open = [] }
        draw(0)
    }

    static func precompile() async {
        let tone = Shader.Argument.color(.clear), one = Shader.Argument.float(1), pair = Shader.Argument.float2(1, 1)
        _ = try? await ShaderLibrary.lightBehind(pair, .float4(0, 0, 1, 1), one, one, one, one, one, one, one, tone, tone, tone)
            .compile(as: .colorEffect)
        _ = try? await ShaderLibrary.lightOnEdge(pair, one, one, one, one, one, one, tone, tone).compile(as: .colorEffect)
        _ = try? await ShaderLibrary.lightLens(pair, one, one, one, one, one, one).compile(as: .layerEffect)
        _ = try? await ShaderLibrary.lightWipe(pair, one, one, one, one, one).compile(as: .colorEffect)
    }
}

struct LightBehindCard: View {
    let light: GenerateLight
    let card: CGRect
    let opening: PageOpening?
    let covered: Bool

    @State private var canvas = CGRect.zero

    var body: some View {
        ZStack {
            Color.clear
            ForEach(light.bands) { band in
                Rectangle().visualEffect { [shape, tall = canvas.width / 375] content, proxy in
                    content.colorEffect(ShaderLibrary.lightBehind(
                        .float2(proxy.size), .float4(shape.minX, shape.minY, shape.width, shape.height), .float(28),
                        .float(OpeningCurve.mix(shape.maxY - 30, shape.minY + 18, band.place) + band.drop),
                        .float(band.height * tall), .float(band.below), .float(band.sway * tall), .float(band.alpha), .float(band.wrap),
                        .color(Theme.aiGlow.low), .color(Theme.aiGlow.mid), .color(Theme.aiGlow.hi)))
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { canvas = $0 }
        .onChange(of: opening?.leaving == true) { _, leaving in if leaving { light.leave() } }
        .modifier(LightGivesWay(pull: opening?.pull ?? 0, open: opening?.open ?? 1))
        .opacity(covered ? 0 : 1)
        .animation(.easeInOut(duration: 0.4), value: covered)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var shape: CGRect {
        card.offsetBy(dx: -canvas.minX, dy: -canvas.minY - LightLift.rise * light.lift)
            .insetBy(dx: -card.width * LightLift.grow * light.lift / 2, dy: -card.height * LightLift.grow * light.lift / 2)
    }
}

private struct LightGivesWay: ViewModifier, Animatable {
    var pull: CGFloat
    var open: CGFloat

    nonisolated var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(pull, open) }
        set { pull = newValue.first; open = newValue.second }
    }

    func body(content: Content) -> some View {
        content.opacity((1 - OpeningCurve.smooth(abs(pull), 0, 70)) * OpeningCurve.smooth(open, 0.6, 1))
    }
}

struct LightOnEdge: View {
    let light: GenerateLight?
    let index: Int

    var body: some View {
        if let light, light.section == index, let edge = light.edge {
            Rectangle().visualEffect { content, proxy in
                content.colorEffect(ShaderLibrary.lightOnEdge(
                    .float2(proxy.size), .float(28), .float(LightEdge.start), .float(edge.run), .float(LightEdge.ahead),
                    .float(edge.behind), .float(edge.strength), .color(Theme.aiGlow.mid), .color(Theme.aiGlow.hi)))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

struct LitShadow: ViewModifier {
    let light: GenerateLight?

    func body(content: Content) -> some View {
        content.shadow(color: .black.opacity(0.35 * (1 - 0.85 * (light?.shade ?? 0))), radius: 20, y: 10)
    }
}

struct LightLift: ViewModifier {
    let light: GenerateLight?
    let index: Int

    static let grow: CGFloat = 0.022
    static let rise: CGFloat = 5

    func body(content: Content) -> some View {
        let lift = light?.section == index ? light?.lift ?? 0 : 0
        content.scaleEffect(1 + Self.grow * lift).offset(y: -Self.rise * lift)
    }
}

struct LensOpening: ViewModifier {
    let light: GenerateLight
    let piece: LightPiece

    func body(content: Content) -> some View {
        let lens = light.lenses[piece] ?? LightLens(), size = light.size, low = light.isLow(piece)
        content.visualEffect { content, proxy in
            let place = proxy.frame(in: .named(GenerateLight.card))
            return content.layerEffect(ShaderLibrary.lightLens(
                .float2(size.width / 2 - place.minX, 2 - place.minY), .float(lens.reach(in: size, low: low)), .float(LightLens.soft),
                .float(low ? lens.bend * LightLens.lowBend : lens.bend), .float(lens.zoom), .float(lens.text), .float(lens.rest)),
                maxSampleOffset: CGSize(width: 150, height: 150), isEnabled: !lens.isClear)
        }
    }
}

struct LensWipe: ViewModifier {
    let light: GenerateLight
    let piece: LightPiece

    func body(content: Content) -> some View {
        let lens = light.lenses[piece], size = light.size, low = light.isLow(piece)
        content.visualEffect { content, proxy in
            let place = proxy.frame(in: .named(GenerateLight.card)), lens = lens ?? LightLens(text: 0, label: 1, lowLabel: 1)
            return content.colorEffect(ShaderLibrary.lightWipe(
                .float2(size.width / 2 - place.minX, 2 - place.minY), .float(lens.reach(in: size, low: low)), .float(LightLens.soft),
                .float(lens.text), .float(lens.rest), .float(low ? lens.lowLabel : lens.label)),
                isEnabled: lens.text > 0 || lens.label < 1)
        }
        .allowsHitTesting(lens == nil)
    }
}
