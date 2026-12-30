import SwiftUI

nonisolated enum LabMode { nonisolated(unsafe) static var new = false }

@MainActor enum LabClock {
    static var now: Double = 1000
    static var links: [ObjectIdentifier: FrameLink] = [:]
    static var flights: [ObjectIdentifier: LabFlight] = [:]
    static func step(_ dt: Double) {
        now += dt
        for l in Array(links.values) { l.beat(now) }
        for f in Array(flights.values) { f.beat(now) }
    }
}

nonisolated struct LabSpring { var d: CGFloat; var v: CGFloat }

@MainActor final class LabFlight {
    private var from: (CGFloat, CGFloat, CGFloat) = (0, 0, 0), to: CGFloat = 0, spring = LabSpring(d: 0.3, v: 0), began = 0.0
    private weak var page: PageOpening?
    private var done: (() -> Void)?
    func go(_ page: PageOpening, to: CGFloat, _ spring: LabSpring, done: @escaping () -> Void) {
        self.page = page; self.to = to; self.spring = spring; self.done = done
        from = (page.open, page.grip, page.pull); began = LabClock.now
        LabClock.flights[ObjectIdentifier(self)] = self
    }
    func beat(_ now: Double) {
        let w = 2 * CGFloat.pi / spring.d, t = CGFloat(now - began), k = (1 + (w - spring.v) * t) * exp(-w * t)
        page?.open = to + (from.0 - to) * k; page?.grip = from.1 * k; page?.pull = from.2 * k
        if abs(k) < 0.0005, t > 0.1 { LabClock.flights[ObjectIdentifier(self)] = nil; done?(); done = nil }
    }
}

@MainActor @Observable final class LabStage {
    static let it = LabStage()
    static var pile = PileTrack(cards: CardTrack())
    static var opening = PageOpening()
    static var openTop: () -> Void = {}
    static var count = 0
    var word: Word?
    var at = CGPoint.zero
    var down: CGFloat = 0
    var up: Bool { word != nil }
}

struct LabHand: View {
    var body: some View {
        let h = LabStage.it
        Circle().fill(.white.opacity(0.30)).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1)).frame(width: 44, height: 44)
            .scaleEffect(1.25 - 0.25 * h.down).opacity(h.down).position(h.at).allowsHitTesting(false)
    }
}

struct LabPage: View {
    var body: some View {
        if let word = LabStage.it.word {
            WordDetailView(word: word, onClose: { LabStage.opening.close { LabStage.it.word = nil } }, opening: LabStage.opening)
        }
    }
}

nonisolated enum LabEntry {
    static let corner: CGFloat = 40
    static func wallGone(_ p: CGFloat) -> CGFloat { OpeningCurve.smooth(p, 0.35, 0.95) }
    static func rect(_ p: CGFloat, deck: CGRect, pull: CGFloat = 0) -> CGRect {
        func m(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * p }
        return CGRect(x: m(deck.minX, 0), y: m(deck.minY, 0) + pull, width: m(deck.width, 375), height: m(deck.height, 812))
    }
    static func shape(_ p: CGFloat) -> RoundedRectangle { RoundedRectangle(cornerRadius: 28 + (corner - 28) * p, style: .continuous) }
}

struct LabWindow: ViewModifier {
    let opening: PageOpening?
    func body(content: Content) -> some View {
        content.mask(alignment: .topLeading) {
            let cut = LabMode.new && opening?.inFlight == true, p = opening?.open ?? 1
            let r = cut ? LabEntry.rect(p, deck: opening?.origin.card ?? .zero, pull: opening?.pull ?? 0) : CGRect(x: -400, y: -400, width: 1200, height: 1700)
            LabEntry.shape(cut ? p : 0).frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY - (cut ? 44 : 0))
        }
    }
}

struct LabPlate: View {
    let opening: PageOpening, word: Word
    var body: some View {
        let p = opening.open, deck = opening.origin.card, r = LabEntry.rect(p, deck: deck), shape = LabEntry.shape(p)
        let out = OpeningCurve.leaves(p), w = OpeningCurve.lead(p)
        let _ = opening.track(open: p, grip: opening.grip)
        ZStack(alignment: .topLeading) {
            ZStack {
                shape.fill(Theme.grey(OpeningCurve.mix(Theme.cardGrey, opening.style.pageGrey, OpeningCurve.smooth(p, 0, 0.5))))
                ZStack { CardSurface(); CardLightPool() }.clipShape(shape).opacity(1 - OpeningCurve.smooth(p, 0, 0.5))
            }
            .frame(width: r.width, height: r.height).offset(x: r.minX, y: r.minY)
            CardFace(word: word, surface: false)
                .environment(\.cardFacePart, .meaning)
                .opacity(out)
                .frame(width: deck.width, height: deck.height, alignment: .topLeading)
                .offset(x: OpeningCurve.mix(deck.minX, opening.word.minX - 32, w), y: OpeningCurve.mix(deck.minY, opening.word.minY - 32, w))
            CardFace(word: word, surface: false)
                .environment(\.cardFacePart, .marks)
                .opacity(1 - OpeningCurve.smooth(p, 0, 0.4))
                .frame(width: deck.width, height: deck.height, alignment: .topLeading)
                .offset(x: deck.minX, y: deck.minY)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .ignoresSafeArea()
        .modifier(PulledBy(pull: opening.pull, opening: opening))
    }
}

struct LabShade: View {
    var body: some View {
        let o = LabStage.opening, on = LabMode.new && LabStage.it.up && o.stage == .flying
        let p = o.open, deck = o.origin.card.isEmpty ? CGRect(x: 24, y: 174, width: 327, height: 458) : o.origin.card, r = LabEntry.rect(p, deck: deck, pull: o.pull)
        LabEntry.shape(p).fill(Theme.grey(Theme.cardGrey)).shadow(color: .black.opacity(0.35 * OpeningCurve.smooth(p, 0, 0.4)), radius: 20, y: 10)
            .frame(width: r.width, height: r.height).position(x: r.midX, y: r.midY).opacity(on ? 1 : 0)
    }
}

struct LabOver: ViewModifier {
    let track: PileTrack, index: Int
    func body(content: Content) -> some View {
        let p = track.lift.value
        content.opacity(index > track.cards.section && p > 0 ? 1 - OpeningCurve.smooth(p, 0, 0.45) : 0).allowsHitTesting(false)
    }
}
