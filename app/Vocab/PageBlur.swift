import SwiftUI
import UIKit

struct PageBlur: View, Animatable {
    var radius: CGFloat

    static let wanted = !PerfProbe.on("-fogRealBlur")

    nonisolated var animatableData: CGFloat {
        get { radius }
        set { radius = newValue }
    }

    var body: some View {
        ZStack {
            if radius > 0 {
                BlurPane(radius: radius).transition(.identity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct BlurPane: UIViewRepresentable {
    let radius: CGFloat

    func makeUIView(context: Context) -> BlurPaneView { BlurPaneView() }

    func updateUIView(_ pane: BlurPaneView, context: Context) { pane.radius = radius }

    static func dismantleUIView(_ pane: BlurPaneView, coordinator: ()) { pane.rest() }
}

final class BlurPaneView: UIVisualEffectView {
    static let fullRadius: CGFloat = 20

    var radius: CGFloat = 0 {
        didSet { amount?.fractionComplete = Self.share(radius) }
    }

    private var amount: UIViewPropertyAnimator?

    init() {
        super.init(effect: nil)
        isUserInteractionEnabled = false
        NotificationCenter.default.addObserver(self, selector: #selector(start),
                                               name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    static func share(_ radius: CGFloat) -> CGFloat { min(1, max(0, radius / fullRadius)) }

    var isBlurring: Bool { amount != nil }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        window == nil ? rest() : start()
    }

    @objc private func start() {
        rest()
        guard window != nil else { return }
        let blurring = UIViewPropertyAnimator(duration: 1, curve: .linear) { [weak self] in
            self?.effect = UIBlurEffect(style: .dark)
        }
        blurring.pausesOnCompletion = true
        blurring.fractionComplete = Self.share(radius)
        amount = blurring
    }

    func rest() {
        amount?.stopAnimation(true)
        amount = nil
        effect = nil
    }
}
