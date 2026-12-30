import SwiftUI
import SwiftData
import QuartzCore

enum CardSlide {
    static var enabled: Bool { UserDefaults.standard.object(forKey: "cardSlide") as? Bool ?? true }
    static let armAt: CGFloat = 80
    static let liftAt: CGFloat = 130
    static let dropAt: CGFloat = 112
    static let dwell: Double = 0.32
    static let dwellSpeed: CGFloat = 250
    static let shrinkSpan: CGFloat = 45
    static let chargedScale: CGFloat = 0.98
    static let tension: CGFloat = 0.5
    static let riseSpan: CGFloat = 100
    static let peekHeight: CGFloat = 82
    static let formingTop: CGFloat = 20
    static let rowsAt: CGFloat = 0.5
    static let rowsShowAt: CGFloat = 0.3
    static let rowDelays: [Double] = [0, 0.04, 0.07, 0.09, 0.1]
    static let rowFade: Double = 0.22
    static let rowsReady: Double = 0.32
    static let settled: CGFloat = 1.15
    static let lean: CGFloat = 14
    static let touchSlop: CGFloat = 10
    static let midShare: CGFloat = 0.44
    static let liftedScale: CGFloat = 0.34
    static let hoverScale: CGFloat = 0.28
    static let ring: CGFloat = 1.5
    static let heldUp: CGFloat = 2.2
    static let leastRise: CGFloat = 24
    static let edgeGap: CGFloat = 8
    static let leaveSlop: CGFloat = 32
    static let stay: CGFloat = 8
    static let awaySpeed: CGFloat = 500
    static let rollSpeed: CGFloat = 330
    static let rollZone: CGFloat = 64
    static let rollRest: Double = 0.12
    static let listHead: CGFloat = 96
    static let mostRows: CGFloat = 5.5
    static let mostShare: CGFloat = 0.6
    static let rowHeld: CGFloat = 0.97
    static let rowTaken: CGFloat = 0.95
    static let givesBack = 0.1
    static let leaves = 0.15
    static let pileAfter = 0.08
    static let pileHome = 0.15
    static let catchUp = Animation.spring(duration: 0.3, bounce: 0.1)
    static let peek = Animation.spring(duration: 0.35, bounce: 0)
    static let reduced = Animation.easeOut(duration: 0.2)
    static let take = Animation.spring(duration: 0.16, bounce: 0)
    static let giveBack = Animation.spring(duration: 0.34, bounce: 0.35)

    static func span(start: CGFloat, screen: CGFloat) -> CGFloat {
        guard screen > 0 else { return riseSpan }
        return min(riseSpan, max(leastRise, screen - 48 - start - liftAt))
    }

    static func pull(_ raw: CGFloat, limit: CGFloat) -> CGFloat {
        guard raw > armAt else { return band(raw, limit: limit) }
        return band(armAt, limit: limit) + (band(raw, limit: limit) - band(armAt, limit: limit)) * tension
    }

    static func pullSlope(_ raw: CGFloat, limit: CGFloat) -> CGFloat {
        guard limit > 0 else { return 0 }
        let d = abs(raw) * 0.55 / limit + 1
        return 0.55 / (d * d) * (raw > armAt ? tension : 1)
    }

    private static func band(_ x: CGFloat, limit: CGFloat) -> CGFloat {
        guard limit > 0 else { return 0 }
        let sign: CGFloat = x < 0 ? -1 : 1
        return sign * (1 - 1 / (abs(x) * 0.55 / limit + 1)) * limit
    }
    #if DEBUG
    static let log = ProcessInfo.processInfo.arguments.contains("-slideLog")
    #endif
}

@Observable @MainActor
final class CollectDrop {
    @ObservationIgnored var frames: [PersistentIdentifier: CGRect] = [:]
    @ObservationIgnored var viewport: CGRect = .zero
    var hover: PersistentIdentifier?
    var taken: PersistentIdentifier?
    var give: CGFloat = 1

    func target(at point: CGPoint, holding: PersistentIdentifier? = nil) -> PersistentIdentifier? {
        guard viewport.insetBy(dx: 0, dy: -8).contains(point) else { return nil }
        if let holding, let frame = frames[holding], frame.insetBy(dx: 0, dy: -4 - CardSlide.stay).contains(point) { return holding }
        return frames.first { $0.value.insetBy(dx: 0, dy: -4).contains(point) }?.key
    }
}

struct CollectHold {
    let pull: CGFloat
    let armed: Bool
}

@Observable @MainActor
final class CollectState {
    var word: Word?
    var held: Double?
    var hold: CollectHold?
    var gone = false
    var armed = false
    @ObservationIgnored let follow = SheetFollow(peekHeight: CardSlide.peekHeight, midShare: CardSlide.midShare,
                                                      formingTop: CardSlide.formingTop, rowsAt: CardSlide.rowsShowAt)
}

struct StackPinchGate: ViewModifier {
    let pinch: StackPinch

    func body(content: Content) -> some View {
        content
            .background {
                Color.clear.contentShape(Rectangle()).ignoresSafeArea()
                    .allowsHitTesting(pinch.enabled)
            }
            .gesture(pinch)
    }
}

@Observable @MainActor
final class LiftTracker {
    var finger: CGPoint = .zero
    var lift: CardLiftState?
    var hidden: PersistentIdentifier?
    var pileAway = false
    var c: CGFloat = 0
    var f: CGFloat = 0
    var fx: CGFloat = 0
    var fy: CGFloat = 0
    var h: CGFloat = 0
    var s: CGFloat = 0
    var ticks = 0
    var hovers = 0
    var lands = 0
    var touches = 0
    @ObservationIgnored var pileWaits = 0.0
    @ObservationIgnored var broken = false
    @ObservationIgnored var catchUntil: CFTimeInterval = 0
    @ObservationIgnored var ticked: PersistentIdentifier?
    @ObservationIgnored var rowsSince: CFTimeInterval?
    @ObservationIgnored var up = false
    @ObservationIgnored var rise: CGFloat = 0
    @ObservationIgnored var flick = Flick()
    @ObservationIgnored var rolledAt: CFTimeInterval = 0
    @ObservationIgnored var aimedAt: CFTimeInterval?
    @ObservationIgnored var aiming: FrameLink?

    var center: CGPoint {
        lift?.center(finger: finger, c: c, h: h, s: s) ?? finger
    }
}

struct LiftGoal {
    let point: CGPoint
    let scale: CGFloat
    let dissolves: Bool
}

struct CardLiftState {
    let word: Word
    let grab: CGSize
    let size: CGSize
    let home: CGPoint
    let start: CGPoint
    var from: CGFloat = 1
    var span: CGFloat = CardSlide.riseSpan
    var goal: LiftGoal?
    let id = UUID()

    func shrink(finger: CGPoint, c: CGFloat, s: CGFloat) -> CGFloat {
        let u = min(1, max(0, (finger.y - start.y - CardSlide.liftAt) / CardSlide.shrinkSpan))
        let pulled = c * (1 - (1 - u) * (1 - u))
        return pulled + (c - pulled) * s
    }

    func scale(finger: CGPoint, c: CGFloat, h: CGFloat, s: CGFloat) -> CGFloat {
        let lifted = CardSlide.liftedScale + (CardSlide.hoverScale - CardSlide.liftedScale) * h
        return from + (lifted - from) * shrink(finger: finger, c: c, s: s)
    }

    func heldBottom(finger: CGPoint) -> CGFloat {
        let s = CardSlide.liftedScale
        return finger.y - grab.height * s + size.height * s / 2
    }

    func deck(finger: CGPoint) -> CGPoint {
        CGPoint(x: home.x, y: home.y + CardSlide.pull(finger.y - start.y, limit: size.height * 0.6))
    }

    func center(finger: CGPoint, c: CGFloat, h: CGFloat, s small: CGFloat) -> CGPoint {
        let s = scale(finger: finger, c: c, h: h, s: small)
        let deck = deck(finger: finger)
        return CGPoint(x: deck.x + (finger.x - grab.width * s - deck.x) * c,
                       y: deck.y + (finger.y - grab.height * s - deck.y) * c)
    }
}

struct LiftPlacement: ViewModifier, Animatable {
    var c: CGFloat
    var f: CGFloat
    var h: CGFloat
    var s: CGFloat
    let lift: CardLiftState
    let finger: CGPoint
    let origin: CGPoint
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(c, f), AnimatablePair(h, s)) }
        set { c = newValue.first.first; f = newValue.first.second; h = newValue.second.first; s = newValue.second.second }
    }

    func body(content: Content) -> some View {
        let held = lift.center(finger: finger, c: c, h: h, s: s)
        let heldScale = lift.scale(finger: finger, c: c, h: h, s: s)
        let goal = lift.goal ?? LiftGoal(point: held, scale: heldScale, dissolves: false)
        let dissolves = goal.dissolves
        let center = CGPoint(x: held.x - origin.x, y: held.y - origin.y)
        let scale = dissolves ? heldScale * (1 - (reduceMotion ? 0 : 0.08) * f) : heldScale + (goal.scale - heldScale) * f
        let ring = lift.shrink(finger: finger, c: c, s: s) * (dissolves ? 1 : 1 - f)
        return content
            .frame(width: lift.size.width, height: lift.size.height)
            .overlay {
                Theme.cardShape
                    .strokeBorder(Theme.cardOutline, lineWidth: CardSlide.ring / max(0.1, scale))
                    .opacity(ring)
            }
            .scaleEffect(scale)
            .blur(radius: dissolves && !reduceMotion ? 4 * f : 0)
            .opacity(dissolves ? 1 - f : 1)
            .position(center)
    }
}

struct LiftLayer<Face: View>: View {
    let tracker: LiftTracker
    @ViewBuilder let face: (Word) -> Face
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            if let lift = tracker.lift {
                LiftAxisView(tracker: tracker, lift: lift, vertical: true) {
                    LiftAxisView(tracker: tracker, lift: lift, vertical: false) {
                        face(lift.word)
                            .modifier(LiftPlacement(c: tracker.c, f: tracker.f, h: tracker.h, s: tracker.s, lift: lift,
                                                    finger: tracker.finger, origin: geo.frame(in: .global).origin))
                    }
                }
                .onAppear(perform: catchUp)
                .id(lift.id)
                .transition(.identity)
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .sensoryFeedback(.impact(weight: .medium), trigger: tracker.ticks)
        .sensoryFeedback(.selection, trigger: tracker.hovers)
        .sensoryFeedback(.impact(weight: .heavy), trigger: tracker.lands)
        .sensoryFeedback(.impact(weight: .light, intensity: 0.6), trigger: tracker.touches)
    }
}

struct LiftAxisView<Content: View>: View {
    let tracker: LiftTracker
    let lift: CardLiftState
    let vertical: Bool
    @ViewBuilder let content: Content

    var body: some View {
        content.modifier(LiftAxis(p: vertical ? tracker.fy : tracker.fx, c: tracker.c, h: tracker.h, s: tracker.s,
                                  lift: lift, finger: tracker.finger, vertical: vertical))
    }
}

struct LiftAxis: ViewModifier, Animatable {
    var p: CGFloat
    var c: CGFloat
    var h: CGFloat
    var s: CGFloat
    let lift: CardLiftState
    let finger: CGPoint
    let vertical: Bool

    nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { AnimatablePair(AnimatablePair(p, c), AnimatablePair(h, s)) }
        set { p = newValue.first.first; c = newValue.first.second; h = newValue.second.first; s = newValue.second.second }
    }

    func body(content: Content) -> some View {
        let held = lift.center(finger: finger, c: c, h: h, s: s)
        let goal = lift.goal.flatMap { $0.dissolves ? nil : $0.point } ?? held
        let shift = vertical ? (goal.y - held.y) * p : (goal.x - held.x) * p
        #if DEBUG
        if CardSlide.log { print(String(format: "PLACE %.3f %@ held=%.1f shift=%.1f", CACurrentMediaTime(), vertical ? "y" : "x", vertical ? held.y : held.x, shift)) }
        #endif
        return content.offset(x: vertical ? 0 : shift, y: vertical ? shift : 0)
    }
}

extension LiftLayer {
    private func catchUp() {
        withAnimation(reduceMotion ? CardSlide.reduced : CardSlide.catchUp) { tracker.c = 1 }
    }
}

struct LiftHidden: ViewModifier {
    let tracker: LiftTracker
    let word: PersistentIdentifier
    let reduce: Bool

    func body(content: Content) -> some View {
        let hidden = tracker.hidden == word
        content.animation(hidden ? nil : .strongEaseOut(0.24)) {
            $0.scaleEffect(hidden && !reduce ? 0.97 : 1)
                .blur(radius: hidden && !reduce ? 4 : 0)
                .opacity(hidden ? 0 : 1)
        }
    }
}

struct PileAway: ViewModifier {
    let tracker: LiftTracker

    func body(content: Content) -> some View {
        let away = tracker.pileAway
        content.animation(away ? nil : .strongEaseOut(0.2).delay(tracker.pileWaits)) {
            $0.opacity(away ? 0 : 1)
        }
    }
}

struct LiftObscured: ViewModifier {
    let tracker: LiftTracker
    let pulled: Bool

    func body(content: Content) -> some View {
        content.pageObscured(pulled || tracker.hidden != nil)
    }
}

struct LiftRelease {
    let x: Double
    let y: Double
    let scale: Double

    init(velocity v: CGSize, from a: CGPoint, to b: CGPoint) {
        let dx = b.x - a.x, dy = b.y - a.y
        let d2 = dx * dx + dy * dy
        x = Self.axis(v.width, distance: dx)
        y = Self.axis(v.height, distance: dy)
        scale = d2 > 1 ? Double(max(0, (v.width * dx + v.height * dy) / d2)) : 0
    }

    private static func axis(_ speed: CGFloat, distance: CGFloat) -> Double {
        guard abs(distance) >= 1 else { return 0 }
        return Double(min(2500, max(-2500, speed)) / distance)
    }
}

@MainActor
final class LiftSettle {
    private var left: Int
    private let finish: () -> Void

    init(springs: Int, finish: @escaping () -> Void) {
        left = springs
        self.finish = finish
    }

    func done() {
        left -= 1
        if left == 0 { finish() }
    }
}
