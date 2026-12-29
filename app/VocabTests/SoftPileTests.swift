import SwiftUI
import Testing
@testable import Vocab

@MainActor struct SoftPileTests {
    private let steps = stride(from: CGFloat(0), through: SoftBlend.farRadius, by: 0.05).map { SoftBlend(radius: $0) }

    @Test func aSharpCardHasNoSoftPictureOnIt() {
        #expect(SoftBlend.still == SoftBlend(radius: 0))
        #expect(SoftBlend.still.sharp == 1 && SoftBlend.still.shadow == 1)
        #expect(SoftBlend.still.near == 0 && SoftBlend.still.far == 0)
    }

    @Test func aFullySoftCardIsOnePicture() {
        let end = SoftBlend(radius: SoftBlend.farRadius)
        #expect(end.far == 1 && end.near == 0 && end.sharp == 0 && end.shadow == 0)
        #expect(SoftBlend(radius: 50) == end)
    }

    @Test func theCardUnderAPictureOnlyLeavesWhenItIsCovered() {
        for blend in steps {
            if blend.sharp > 0, blend.sharp < 1 { #expect(blend.near > 0.999) }
        }
    }

    @Test func theCardNeverTurnsSeeThrough() {
        for blend in steps {
            #expect(1 - (1 - blend.sharp) * (1 - blend.near) * (1 - blend.far) > 0.94)
        }
    }

    @Test func nothingJumpsFromOneFrameToTheNext() {
        for (a, b) in zip(steps, steps.dropFirst()) {
            #expect(abs(a.sharp - b.sharp) < 0.08 && abs(a.near - b.near) < 0.08)
            #expect(abs(a.far - b.far) < 0.08 && abs(a.shadow - b.shadow) < 0.08)
        }
    }

    @Test func theRealBlurStaysUntilEveryPictureIsDrawn() async {
        let soft = SoftPile(), track = PileTrack(cards: CardTrack())
        track.lift.set(1)
        #expect(!soft.ready && soft.blend(3, track) == .still)
        await soft.draw(3) { false }
        #expect(soft.ready && soft.drawn == 3)
        #expect(soft.blend(3, track) == SoftBlend(radius: SoftBlend.farRadius))
        #expect(soft.blend(0, track) == .still)
    }

    @Test func aNewCardWaitsForItsPicture() async {
        let soft = SoftPile()
        await soft.draw(2) { false }
        let more = Task { await soft.draw(4) { true } }
        try? await Task.sleep(for: .milliseconds(150))
        #expect(!soft.ready && soft.drawn == 2)
        more.cancel()
        await more.value
        #expect(!soft.ready)
    }
}
