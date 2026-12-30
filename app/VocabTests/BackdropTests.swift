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

    @Test func theBlurViewLeavesBeforeTheLastTrace() {
        #expect(PageBlur.shows(Backdrop.blur))
        #expect(PageBlur.shows(PageBlur.least))
        #expect(!PageBlur.shows(PageBlur.least / 2))
        #expect(!PageBlur.shows(0))
    }

    @Test func aPaneOutsideAWindowDoesNotBlur() {
        let pane = BlurPaneView()
        pane.radius = Backdrop.blur
        #expect(!pane.isBlurring)
        #expect(pane.effect == nil)
        pane.rest()
    }

    @Test func theBlurIsHeldAtItsStrength() {
        #expect(Self.held { $0.hold() })
    }

    @Test func theBlurIsHeldWhenAnimationsAreOff() {
        #expect(Self.held { pane in UIView.performWithoutAnimation { pane.hold() } })
    }

    @Test func theBlurIsHeldWhenLayerActionsAreOff() {
        #expect(Self.held { pane in
            CATransaction.begin()
            CATransaction.setDisableActions(true)
            pane.hold()
            CATransaction.commit()
        })
    }

    @Test func holdingLeavesTheAnimationSwitchAlone() {
        let pane = BlurPaneView()
        UIView.performWithoutAnimation {
            pane.hold()
            #expect(!UIView.areAnimationsEnabled)
        }
        #expect(UIView.areAnimationsEnabled)
        pane.rest()
    }

    private static func held(_ hold: (BlurPaneView) -> Void) -> Bool {
        let pane = BlurPaneView()
        pane.frame = CGRect(x: 0, y: 0, width: 100, height: 100)
        pane.radius = Backdrop.blur
        hold(pane)
        let held = animates(pane.layer)
        pane.rest()
        return held
    }

    private static func animates(_ layer: CALayer) -> Bool {
        layer.animationKeys()?.isEmpty == false || (layer.sublayers ?? []).contains(where: animates)
    }
}
