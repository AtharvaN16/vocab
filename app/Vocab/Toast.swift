import SwiftUI
import UIKit

struct Toast: Equatable {
    enum Mark: String {
        case done = "checkmark"
        case removed = "trash.fill"
        case failed = "xmark"
        case note = "exclamationmark"
    }

    var mark: Mark
    var lead: String?
    var text: String

    var spoken: String { [lead, text].compactMap(\.self).joined(separator: " ") }

    static func done(_ text: String) -> Toast { Toast(mark: .done, text: text) }
    static func done(_ lead: String, _ name: String) -> Toast { Toast(mark: .done, lead: lead, text: name) }
    static func removed(_ name: String) -> Toast { Toast(mark: .removed, lead: "Removed", text: name) }
    static func failed(_ text: String) -> Toast { Toast(mark: .failed, text: text) }
    static func failed(_ lead: String, _ name: String) -> Toast { Toast(mark: .failed, lead: lead, text: name) }
    static func note(_ text: String) -> Toast { Toast(mark: .note, text: text) }
    static func note(_ lead: String, _ text: String) -> Toast { Toast(mark: .note, lead: lead, text: text) }
}

@Observable @MainActor
final class Toaster {
    static let shared = Toaster()

    private(set) var toast = Toast.done("")
    private(set) var undo: (() -> Void)?
    private(set) var shown = false

    @ObservationIgnored private var arrived = ContinuousClock.now
    @ObservationIgnored private var runner: Task<Void, Never>?
    @ObservationIgnored private var undoWaits = false

    private let hold: Duration = .seconds(1.8)
    private static let entrance: Duration = .seconds(0.35)

    var takesTouches: Bool { shown && ContinuousClock.now - arrived >= Self.entrance }

    func show(_ toast: Toast, after delay: Double = 0, undo: (() -> Void)? = nil) {
        runner?.cancel()
        undoWaits = undo != nil
        runner = Task {
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            undoWaits = false
            ToastWindow.shared.show(self)
            self.toast = toast
            self.undo = undo
            if !shown {
                arrived = .now
                shown = true
            }
            AccessibilityNotification.Announcement(toast.spoken).post()
            let undoHold: Duration = UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(4)
            try? await Task.sleep(for: undo == nil ? hold : undoHold)
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    func clearUndo() {
        if undoWaits {
            undoWaits = false
            runner?.cancel()
        }
        if shown, undo != nil { dismiss() }
    }

    func dismiss() {
        guard shown else { return }
        runner?.cancel()
        shown = false
        runner = Task {
            try? await Task.sleep(for: .seconds(0.45))
            guard !Task.isCancelled, !shown else { return }
            ToastWindow.shared.hide()
        }
    }
}

@MainActor
private final class ToastHit {
    var rect: CGRect = .zero
}

private final class ToastPassthroughWindow: UIWindow {
    let toaster: Toaster
    let hit: ToastHit

    init(windowScene: UIWindowScene, toaster: Toaster, hit: ToastHit) {
        self.toaster = toaster
        self.hit = hit
        super.init(windowScene: windowScene)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override var canBecomeKey: Bool { false }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        toaster.takesTouches && hit.rect.contains(point) ? super.hitTest(point, with: event) : nil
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
        let fresh = window == nil
        if fresh { window = make(toaster) }
        window?.isHidden = false
        if fresh { window?.layoutIfNeeded() }
        window?.rootViewController?.setNeedsStatusBarAppearanceUpdate()
    }

    func hide() {
        window?.isHidden = true
    }

    private func make(_ toaster: Toaster) -> ToastPassthroughWindow? {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return nil }
        let window = ToastPassthroughWindow(windowScene: scene, toaster: toaster, hit: hit)
        let host = ToastHostingController(rootView: ToastLayer(toaster: toaster) { [hit] in hit.rect = $0 })
        host.view.backgroundColor = .clear
        window.rootViewController = host
        window.windowLevel = .normal + 1
        window.backgroundColor = .clear
        window.overrideUserInterfaceStyle = .dark
        return window
    }
}

struct ToastLayer: View {
    let toaster: Toaster
    var placed: (CGRect) -> Void = { _ in }

    var body: some View {
        ToastView(toast: toaster.toast, undo: toaster.undo) { toaster.dismiss() }
            .modifier(ToastMotion(shown: toaster.shown))
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { placed($0) }
            .accessibilityHidden(!toaster.shown)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .ignoresSafeArea(.container)
    }
}

private struct ToastMotion: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .animation(shown ? .spring(duration: 0.35, bounce: 0.12) : .spring(duration: 0.2, bounce: 0)) {
                $0.scaleEffect(shown || reduceMotion ? 1 : 0.92)
                    .blur(radius: shown || reduceMotion ? 0 : 8)
            }
            .animation(.strongEaseOut(shown ? 0.18 : 0.2)) {
                $0.opacity(shown ? 1 : 0)
            }
    }
}

private struct ToastView: View {
    let toast: Toast
    let undo: (() -> Void)?
    let onDismiss: () -> Void

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: toast.mark.rawValue)
                .font(.system(size: 40, weight: .heavy))
                .frame(height: 44)
                .padding(.bottom, 12)
            VStack(spacing: 1) {
                if undo == nil || toast.mark == .done, let lead = toast.lead {
                    Text(lead).foregroundStyle(Theme.toastInk2)
                }
                Text(toast.text)
                if undo != nil { undoButton }
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        }
        .font(.headline)
        .foregroundStyle(Theme.page)
        .padding(.horizontal, 10)
        .padding(.vertical, 18)
        .frame(width: 152)
        .frame(minHeight: 152)
        .background {
            Theme.cardShape.fill(Color.ink)
                .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .contentShape(Theme.cardShape)
        .onTapGesture(perform: onDismiss)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(toast.spoken)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityActions {
            if undo != nil { Button("Undo", action: takeBack) }
        }
    }

    private var undoButton: some View {
        Button(action: takeBack) {
            Text("Undo")
                .foregroundStyle(Theme.toastInk2)
                .padding(.vertical, 12)
                .padding(.horizontal, 30)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -12)
    }

    private func takeBack() {
        undo?()
        onDismiss()
    }
}
