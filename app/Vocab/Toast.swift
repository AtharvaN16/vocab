import SwiftUI
import UIKit

struct Toast: Equatable {
    enum Mark: String {
        case done = "checkmark"
        case removed = "trash.fill"
        case failed = "xmark"
        case note = "exclamationmark"
    }

    enum Form { case square, pill }

    var mark: Mark
    var lead: String?
    var text: String
    var form = Form.square

    var spoken: String { [lead, text].compactMap(\.self).joined(separator: " ") }

    static func done(_ text: String) -> Toast { Toast(mark: .done, text: text) }
    static func done(_ lead: String, _ name: String) -> Toast { Toast(mark: .done, lead: lead, text: name) }
    static func pill(_ lead: String, _ name: String) -> Toast { Toast(mark: .done, lead: lead, text: name, form: .pill) }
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
    private(set) var pill = Toast.pill("", "")
    private(set) var pillShown = false

    @ObservationIgnored private var arrived = ContinuousClock.now
    @ObservationIgnored private var runner: Task<Void, Never>?
    @ObservationIgnored private var undoWaits = false

    private let hold: Duration = .seconds(1.8)
    private static let entrance: Duration = .seconds(0.35)
    static var undoHold: Duration { UIAccessibility.isVoiceOverRunning ? .seconds(10) : .seconds(4) }

    var takesTouches: Bool { (shown || pillShown) && ContinuousClock.now - arrived >= Self.entrance }

    func show(_ toast: Toast, after delay: Double = 0, undo: (() -> Void)? = nil) {
        runner?.cancel()
        undoWaits = undo != nil
        runner = Task {
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
            guard !Task.isCancelled else { return }
            undoWaits = false
            ToastWindow.shared.show(self)
            place(toast, undo: undo)
            AccessibilityNotification.Announcement(toast.spoken).post()
            try? await Task.sleep(for: undo == nil ? hold : Self.undoHold)
            guard !Task.isCancelled else { return }
            dismiss()
        }
    }

    private func place(_ toast: Toast, undo: (() -> Void)?) {
        let pills = toast.form == .pill
        if !(pills ? pillShown : shown) { arrived = .now }
        if pills {
            pill = toast
        } else {
            self.toast = toast
            self.undo = undo
        }
        slide(pills)
        shown = !pills
    }

    private func slide(_ up: Bool) {
        guard pillShown != up else { return }
        withAnimation(up ? .spring(duration: 0.35, bounce: 0.12) : .spring(duration: 0.3, bounce: 0)) { pillShown = up }
    }

    func clearUndo() {
        if undoWaits {
            undoWaits = false
            runner?.cancel()
        }
        if shown, undo != nil { dismiss() }
    }

    func dismiss() {
        guard shown || pillShown else { return }
        runner?.cancel()
        shown = false
        slide(false)
        runner = Task {
            try? await Task.sleep(for: .seconds(0.45))
            guard !Task.isCancelled, !shown, !pillShown else { return }
            ToastWindow.shared.hide()
        }
    }
}

@MainActor
private final class ToastHit {
    var rects: [Toast.Form: CGRect] = [:]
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
        guard toaster.takesTouches, hit.rects[toaster.pillShown ? .pill : .square]?.contains(point) == true else { return nil }
        return super.hitTest(point, with: event)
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
        let host = ToastHostingController(rootView: ToastLayer(toaster: toaster) { [hit] in hit.rects[$0] = $1 })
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
    var placed: (Toast.Form, CGRect) -> Void = { _, _ in }

    var body: some View {
        ZStack {
            ToastView(toast: toaster.toast, undo: toaster.undo) { toaster.dismiss() }
                .modifier(ToastMotion(shown: toaster.shown))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { placed(.square, $0) }
                .accessibilityHidden(!toaster.shown)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .ignoresSafeArea(.container)
            ToastPill(toast: toaster.pill) { toaster.dismiss() }
                .modifier(ToastDrop(shown: toaster.pillShown))
                .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { placed(.pill, $0) }
                .accessibilityHidden(!toaster.pillShown)
                .padding(.horizontal, Theme.headerKey + 32)
                .padding(.top, 8)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        }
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

private struct ToastDrop: ViewModifier {
    let shown: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .compositingGroup()
            .animation(shown ? .strongEaseOut(0.12) : .spring(duration: 0.3, bounce: 0)) {
                $0.opacity(shown ? 1 : 0)
            }
            .blur(radius: shown || reduceMotion ? 0 : 4)
            .offset(y: shown || reduceMotion ? 0 : -110)
    }
}

private struct ToastPill: View {
    let toast: Toast
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: toast.mark.rawValue)
                .font(.system(size: 14, weight: Theme.glyphWeight))
            Text(toast.spoken)
                .lineLimit(1)
        }
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(Theme.page)
        .padding(.horizontal, 18)
        .padding(.vertical, 4)
        .frame(minHeight: 44)
        .background(Color.ink, in: Theme.cardActionShape)
        .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .contentShape(Theme.cardActionShape)
        .onTapGesture(perform: onDismiss)
        .gesture(DragGesture(minimumDistance: 8).onEnded { if $0.translation.height < 0 { onDismiss() } })
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(toast.spoken)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityAction(.default, onDismiss)
    }
}

private struct ToastView: View {
    let toast: Toast
    let undo: (() -> Void)?
    let onDismiss: () -> Void

    private var side: CGFloat { undo == nil ? 152 : 168 }

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: toast.mark.rawValue)
                .font(.system(size: 40, weight: .heavy))
                .frame(height: 44)
                .padding(.bottom, undo == nil ? 12 : 10)
            VStack(spacing: 1) {
                if undo == nil || toast.mark == .done, let lead = toast.lead {
                    Text(lead).foregroundStyle(Theme.toastInk2)
                }
                Text(toast.text)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            if undo != nil {
                Text("Undo")
                    .foregroundStyle(Theme.toastInk2)
                    .padding(.top, 14)
            }
        }
        .font(.headline)
        .foregroundStyle(Theme.page)
        .padding(.horizontal, 10)
        .padding(.vertical, undo == nil ? 18 : 16)
        .frame(width: side)
        .frame(minHeight: side)
        .background {
            Theme.cardShape.fill(Color.ink)
                .shadow(color: .black.opacity(0.35), radius: 24, y: 10)
        }
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .contentShape(Theme.cardShape)
        .onTapGesture(perform: undo == nil ? onDismiss : takeBack)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(toast.spoken)
        .accessibilityAddTraits(.isStaticText)
        .accessibilityAction(.default, onDismiss)
        .accessibilityActions {
            if undo != nil { Button("Undo", action: takeBack) }
        }
    }

    private func takeBack() {
        undo?()
        onDismiss()
    }
}
