import CoreGraphics
import Testing
import UIKit
@testable import Vocab

@MainActor
struct BackdropTests {
    @Test func theBlurFollowsTheFog() {
        #expect(Backdrop.Depth.standard.radius(0) == 0)
        #expect(Backdrop.Depth.standard.radius(0.5) == Backdrop.blur / 2)
        #expect(Backdrop.Depth.standard.radius(1) == Backdrop.blur)
        #expect(Backdrop.Depth.dim.radius(1) == Backdrop.blur)
    }

    @Test func aHeldSheetKeepsTheWholeBlur() {
        #expect(Backdrop.Depth.standard.radius(0.4, held: true) == Backdrop.blur)
        #expect(Backdrop.Depth.standard.radius(0, held: true) == 0)
    }

    @Test(arguments: [CGFloat(0), 0.5, 1])
    func theDeepFogHasNoBlur(p: CGFloat) {
        #expect(Backdrop.Depth.deep.radius(p) == 0)
        #expect(Backdrop.Depth.deep.radius(p, held: true) == 0)
    }

    @Test func theSystemBlurStaysInRange() {
        #expect(BlurPaneView.share(-1) == 0)
        #expect(BlurPaneView.share(Backdrop.blur) == 0.4)
        #expect(BlurPaneView.share(100) == 1)
    }

    @Test func aPaneOutsideAWindowDoesNotBlur() {
        let pane = BlurPaneView()
        pane.radius = Backdrop.blur
        #expect(!pane.isBlurring)
        #expect(pane.effect == nil)
        pane.rest()
    }
}
