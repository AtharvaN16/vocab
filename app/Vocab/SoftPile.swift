import SwiftUI

nonisolated struct SoftBlend: Equatable {
    var sharp: CGFloat
    var near: CGFloat
    var far: CGFloat
    var shadow: CGFloat

    static let nearRadius: CGFloat = 2.5
    static let farRadius: CGFloat = 7
    private static let covered: CGFloat = 2

    init(radius: CGFloat) {
        let x = min(1, max(0, radius / Self.covered))
        let y = min(1, max(0, (radius - Self.covered) / (Self.farRadius - Self.covered)))
        near = x * (1.6 - 0.6 * x)
        far = y * (1.45 - 0.45 * y)
        shadow = 1 - near
        sharp = 1 - OpeningCurve.smooth(y, 0, 0.5)
        near *= 1 - OpeningCurve.smooth(y, 0.7, 1)
    }

    static let still = SoftBlend(radius: 0)
}

@MainActor @Observable
final class SoftPile {
    private(set) var drawn = 0
    private(set) var ready = false

    static let wanted = !PerfProbe.on("-pileRealBlur")
    static let blur: CGFloat = 10

    func draw(_ count: Int, moving: () -> Bool) async {
        if drawn > count { drawn = count }
        if ready != (drawn == count) { ready = drawn == count }
        while drawn < count {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
            if !moving() { drawn += 1 }
        }
        repeat {
            try? await Task.sleep(for: .milliseconds(60))
            guard !Task.isCancelled else { return }
        } while moving()
        ready = true
    }

    func blend(_ index: Int, _ track: PileTrack) -> SoftBlend {
        ready ? SoftBlend(radius: min(SoftBlend.farRadius, Self.blur * track.move(index, lean: 0).haze)) : .still
    }
}

struct SoftCard: View {
    let soft: SoftPile
    let track: PileTrack
    let index: Int
    let page: WordCard.Page
    let last: Bool
    let box: CGSize

    var body: some View {
        if index < soft.drawn {
            ZStack(alignment: .topLeading) {
                SoftPicture(radius: SoftBlend.nearRadius, page: page, last: last, box: box)
                    .modifier(SoftShown(soft: soft, track: track, index: index, part: \.near))
                SoftPicture(radius: SoftBlend.farRadius, page: page, last: last, box: box)
                    .modifier(SoftShown(soft: soft, track: track, index: index, part: \.far))
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

private struct SoftPicture: View {
    let radius: CGFloat
    let page: WordCard.Page
    let last: Bool
    let box: CGSize

    private static let size: CGFloat = 0.2
    private static let room: CGFloat = 45

    var body: some View {
        let q = Self.size, wide = box.width + 2 * Self.room, tall = box.height + 2 * Self.room
        PileCopy(page: page, last: last, height: box.height) { _ in }
            .frame(width: box.width, height: box.height)
            .background { Theme.cardShape.fill(Theme.tabCard).shadow(color: .black.opacity(PileShadow.dark), radius: PileShadow.radius, y: PileShadow.drop) }
            .padding(Self.room)
            .blur(radius: radius / PilePlan.small)
            .scaleEffect(q, anchor: .topLeading)
            .frame(width: wide * q, height: tall * q, alignment: .topLeading)
            .drawingGroup()
            .scaleEffect(1 / q, anchor: .topLeading)
            .frame(width: wide, height: tall, alignment: .topLeading)
            .offset(x: -Self.room, y: -Self.room)
            .frame(width: box.width, height: box.height, alignment: .topLeading)
    }
}

private struct SoftShown: ViewModifier {
    let soft: SoftPile
    let track: PileTrack
    let index: Int
    let part: KeyPath<SoftBlend, CGFloat>

    func body(content: Content) -> some View { content.modifier(SoftParked(shown: soft.blend(index, track)[keyPath: part])) }
}

struct SoftParked: ViewModifier {
    let shown: CGFloat

    private static let parked: CGFloat = 4000

    func body(content: Content) -> some View {
        content
            .opacity(shown > 0.004 ? shown : 1)
            .offset(x: shown > 0.004 ? 0 : Self.parked)
    }
}

struct SoftSharp: ViewModifier {
    let soft: SoftPile
    let track: PileTrack
    let index: Int

    func body(content: Content) -> some View { content.opacity(soft.blend(index, track).sharp) }
}

struct PileShadow: ViewModifier {
    let soft: SoftPile
    let track: PileTrack
    let index: Int

    static let dark: CGFloat = 0.35
    static let radius: CGFloat = 20
    static let drop: CGFloat = 10

    func body(content: Content) -> some View {
        content.shadow(color: .black.opacity(Self.dark * soft.blend(index, track).shadow), radius: Self.radius, y: Self.drop)
    }
}

struct PileDusk: View {
    let track: PileTrack

    var body: some View {
        ZStack {
            Theme.grey(Theme.tabPageGrey)
            WordLight()
        }
        .opacity(OpeningCurve.smooth(track.lift.value, 0, 0.62))
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
