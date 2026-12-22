import SwiftUI

@Observable @MainActor
final class Toaster {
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

    func show(_ text: String, undo: (() -> Void)?) {
        present(text, undo: undo, delay: 0)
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
        withAnimation(Self.exit) { current = nil }
    }
}

struct ToastRoot<Content: View>: View {
    @State private var toaster = Toaster()
    @ViewBuilder let content: () -> Content

    var body: some View {
        content()
            .environment(toaster)
            .toastHost(toaster)
    }
}

extension View {
    func toastHost(_ toaster: Toaster) -> some View {
        overlay(alignment: .top) { ToastLayer(toaster: toaster) }
    }
}

private struct ToastLayer: View {
    let toaster: Toaster

    var body: some View {
        ZStack {
            if let toast = toaster.current {
                ToastView(text: toast.text, undo: toast.undo) { toaster.dismiss() }
                    .id(toast.id)
                    .transition(.toast)
            }
        }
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
