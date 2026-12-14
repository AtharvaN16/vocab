#if DEBUG
import SwiftUI
import UIKit
import UIKit.UIGestureRecognizerSubclass

enum TouchSpots {
    static let enabled = ProcessInfo.processInfo.arguments.contains("-showTouches")
}

struct TouchSpotsHost: UIViewRepresentable {
    func makeUIView(context: Context) -> TouchSpotsAnchor { TouchSpotsAnchor() }
    func updateUIView(_ uiView: TouchSpotsAnchor, context: Context) {}
}

final class TouchSpotsAnchor: UIView {
    private var overlay: UIWindow?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        guard overlay == nil, let window, let scene = window.windowScene else { return }
        let canvas = UIWindow(windowScene: scene)
        canvas.windowLevel = .alert + 1
        canvas.isUserInteractionEnabled = false
        canvas.backgroundColor = .clear
        let root = UIViewController()
        root.view.backgroundColor = .clear
        root.view.isUserInteractionEnabled = false
        canvas.rootViewController = root
        canvas.isHidden = false
        overlay = canvas
        let tracker = TouchTracker(target: nil, action: nil)
        tracker.canvas = root.view
        window.addGestureRecognizer(tracker)
    }
}

final class TouchTracker: UIGestureRecognizer {
    weak var canvas: UIView?
    private var spots: [ObjectIdentifier: UIView] = [:]
    private static let size: CGFloat = 44

    override init(target: Any?, action: Selector?) {
        super.init(target: target, action: action)
        cancelsTouchesInView = false
        delaysTouchesBegan = false
        delaysTouchesEnded = false
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool { false }
    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool { false }

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        for touch in touches { show(touch) }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        guard let canvas else { return }
        for touch in touches { spots[ObjectIdentifier(touch)]?.center = touch.location(in: canvas) }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) { lift(touches, event) }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) { lift(touches, event) }

    private func show(_ touch: UITouch) {
        guard let canvas else { return }
        let spot = UIView(frame: CGRect(x: 0, y: 0, width: Self.size, height: Self.size))
        spot.layer.cornerRadius = Self.size / 2
        spot.backgroundColor = UIColor.white.withAlphaComponent(0.32)
        spot.center = touch.location(in: canvas)
        spot.alpha = 0
        spot.transform = CGAffineTransform(scaleX: 1.15, y: 1.15)
        canvas.addSubview(spot)
        spots[ObjectIdentifier(touch)] = spot
        UIView.animate(withDuration: 0.15, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
            spot.alpha = 1
            spot.transform = CGAffineTransform(scaleX: 0.9, y: 0.9)
        }
    }

    private func lift(_ touches: Set<UITouch>, _ event: UIEvent) {
        for touch in touches {
            guard let spot = spots.removeValue(forKey: ObjectIdentifier(touch)) else { continue }
            UIView.animate(withDuration: 0.25, delay: 0, options: [.curveEaseOut, .beginFromCurrentState]) {
                spot.alpha = 0
                spot.transform = CGAffineTransform(scaleX: 1.1, y: 1.1)
            } completion: { _ in spot.removeFromSuperview() }
        }
        if spots.isEmpty { state = .failed }
    }
}
#endif
