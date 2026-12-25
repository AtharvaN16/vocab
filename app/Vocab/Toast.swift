import SwiftUI
import UIKit

@Observable @MainActor
final class Toaster {
    static let shared = Toaster()

    struct Toast: Identifiable, Equatable {
        let id = UUID()
        var text: String
        var undo: (() -> Void)?

        static func == (l: Toast, r: Toast) -> Bool { l.id == r.id && l.text == r.text }
    }

    private(set) var current: Toast?
    private var runner: Task<Void, Never>?

    static let enter = Animation.spring(duration: 0.35, bounce: 0.12)
    static let exit = Animation.spring(duration: 0.3, bounce: 0)
    private let hold: Duration = .seconds(1.8)

    func show(_ text: String, after delay: Double = 0) {
        present(text, undo: nil, delay: delay)
    }

    func show(_ text: String, after delay: Double = 0, undo: (() -> Void)?) {
        present(text, undo: undo, delay: delay)
    }

    func clearUndo() {
        if current?.undo != nil { dismiss() }
    }

    private func present(_ text: String, undo: (() -> Void)?, delay: Double) {
        runner?.cancel()
        runner = Task {
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            if current == nil {
                ToastWindow.shared.show(self)
                withAnimation(Self.enter) { current = Toast(text: text, undo: undo) }
            } else {
                current?.text = text
                current?.undo = undo
            }
            AccessibilityNotification.Announcement(text).post()
            let undoHold: Duration = UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(4)
            try? await Task.sleep(for: undo == nil ? hold : undoHold)
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    func dismiss() {
        runner?.cancel()
        guard current != nil else { return }
        withAnimation(Self.exit) { current = nil }
        runner = Task {
            try? await Task.sleep(for: .seconds(0.45))
            guard !Task.isCancelled, current == nil else { return }
            ToastWindow.shared.hide()
        }
    }
}

@MainActor
private final class ToastHit {
    var rect: CGRect = .zero
}

private final class ToastPassthroughWindow: UIWindow {
    let hit: ToastHit

    init(windowScene: UIWindowScene, hit: ToastHit) {
        self.hit = hit
        super.init(windowScene: windowScene)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var canBecomeKey: Bool { false }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        hit.rect.contains(point) ? super.hitTest(point, with: event) : nil
    }
}

private final class ToastHostingController: UIHostingController<ToastLayer> {
    override var prefersStatusBarHidden: Bool { appController?.prefersStatusBarHidden ?? false }
    override var preferredStatusBarStyle: UIStatusBarStyle { appController?.preferredStatusBarStyle ?? .lightContent }

    private var appController: UIViewController? {
        guard let windows = view.window?.windowScene?.windows,
              var top = windows.first(where: { !($0 is ToastPassthroughWindow) && !$0.isHidden })?.rootViewController
        else { return nil }
        while let next = top.presentedViewController ?? top.childForStatusBarHidden { top = next }
        return top
    }
}

@MainActor
final class ToastWindow {
    static let shared = ToastWindow()

    private let hit = ToastHit()
    private var window: ToastPassthroughWindow?

    func show(_ toaster: Toaster) {
        if window == nil { window = make(toaster) }
        window?.isHidden = false
        window?.rootViewController?.setNeedsStatusBarAppearanceUpdate()
    }

    func hide() {
        window?.isHidden = true
        hit.rect = .zero
    }

    private func make(_ toaster: Toaster) -> ToastPassthroughWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return nil }
        let window = ToastPassthroughWindow(windowScene: scene, hit: hit)
        let host = ToastHostingController(rootView: ToastLayer(toaster: toaster, hit: hit))
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.overrideUserInterfaceStyle = .dark
        return window
    }
}

private struct ToastLayer: View {
    let toaster: Toaster
    let hit: ToastHit

    var body: some View {
        ZStack {
            if let toast = toaster.current {
                ToastView(text: toast.text, undo: toast.undo) { toaster.dismiss() }
                    .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [hit] in hit.rect = $0 }
                    .id(toast.id)
                    .transition(.toast)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

private struct ToastView: View {
    private static let undoInk = Theme.page.mix(with: .ink, by: 0.3, in: .device)

    let text: String
    var undo: (() -> Void)?
    let onDismiss: () -> Void
    @State private var armed = false

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "checkmark")
                .font(.system(size: 14, weight: .bold))
            Text(text)
                .lineLimit(2)
                .contentTransition(.opacity)
            if let undo {
                Button {
                    undo()
                    onDismiss()
                } label: {
                    Text("Undo")
                        .foregroundStyle(Self.undoInk)
                        .padding(.horizontal, 6)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .fixedSize()
                .padding(.trailing, -12)
            }
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.page)
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .background(Color.ink, in: Theme.cardActionShape)
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .contentShape(Theme.cardActionShape)
        .onTapGesture(perform: onDismiss)
        .gesture(DragGesture(minimumDistance: 8).onEnded { v in
            if v.translation.height < 0 { onDismiss() }
        })
        .allowsHitTesting(armed)
        .task {
            guard (try? await Task.sleep(for: .seconds(0.35))) != nil else { return }
            armed = true
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityActions {
            if let undo {
                Button("Undo") {
                    undo()
                    onDismiss()
                }
            }
        }
    }
}

private extension AnyTransition {
    static var toast: AnyTransition {
        .modifier(active: ToastIn(shown: false), identity: ToastIn(shown: true))
    }
}

private struct ToastIn: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .blur(radius: shown || reduceMotion ? 0 : 4)
            .offset(y: shown || reduceMotion ? 0 : -110)
    }
}
