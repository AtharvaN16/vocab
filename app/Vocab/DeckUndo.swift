import SwiftUI
import SwiftData

@Observable @MainActor
final class DeckUndo {
    private(set) var shown = false
    private(set) var taken = false
    @ObservationIgnored private(set) var word: PersistentIdentifier?
    @ObservationIgnored private var clock: Task<Void, Never>?
    @ObservationIgnored private var rests = ContinuousClock.now

    static let grace: Duration = .seconds(0.3)
    static let rest: Duration = .seconds(0.35)

    var resting: Bool { ContinuousClock.now < rests }

    func offer(_ word: PersistentIdentifier, for hold: Duration = Toaster.undoHold, over: @escaping () -> Void) {
        clock?.cancel()
        self.word = word
        taken = false
        shown = true
        clock = Task {
            try? await Task.sleep(for: hold)
            guard !Task.isCancelled else { return }
            shown = false
            try? await Task.sleep(for: Self.grace)
            guard !Task.isCancelled else { return }
            self.word = nil
            over()
        }
    }

    func take() -> PersistentIdentifier? {
        guard let word else { return nil }
        taken = true
        end()
        rests = .now + Self.rest
        return word
    }

    func end() {
        clock?.cancel()
        clock = nil
        word = nil
        if shown { shown = false }
    }
}

struct UndoSwap: ViewModifier, Animatable {
    var t: CGFloat
    let arrives: Bool
    let reduce: Bool

    init(on: Bool, arrives: Bool, reduce: Bool) {
        t = on ? 1 : 0
        self.arrives = arrives
        self.reduce = reduce
    }

    nonisolated var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    nonisolated static func opacity(_ t: CGFloat, arrives: Bool) -> Double {
        Double(min(1, max(0, arrives ? t * 2 - 1 : 1 - t * 2)))
    }

    nonisolated static func blur(_ t: CGFloat, arrives: Bool) -> CGFloat {
        let away = arrives ? 1 - t : t
        return away > 0.01 && away < 0.6 ? 9 * away : 0
    }

    func body(content: Content) -> some View {
        content
            .blur(radius: reduce ? 0 : Self.blur(t, arrives: arrives))
            .opacity(Self.opacity(t, arrives: arrives))
    }
}

extension Animation {
    static func undoSwap(on: Bool, taken: Bool) -> Animation {
        on ? .spring(duration: 0.32, bounce: 0).delay(0.05)
            : taken ? .strongEaseOut(0.2) : .spring(duration: 0.32, bounce: 0)
    }
}

struct UndoTitle: ViewModifier {
    let undo: DeckUndo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let on = undo.shown
        content
            .modifier(UndoSwap(on: on, arrives: false, reduce: reduceMotion))
            .overlay {
                Text("Deleted")
                    .font(.system(size: WordFanOverlay.titleSize, weight: .bold))
                    .foregroundStyle(.ink)
                    .fixedSize()
                    .modifier(UndoSwap(on: on, arrives: true, reduce: reduceMotion))
                    .allowsHitTesting(false)
                    .accessibilityHidden(!on)
            }
            .animation(.undoSwap(on: on, taken: undo.taken), value: on)
    }
}

struct UndoLabel: ViewModifier {
    let undo: DeckUndo
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let on = undo.shown
        content
            .modifier(UndoSwap(on: on, arrives: false, reduce: reduceMotion))
            .overlay {
                HStack(spacing: 8) {
                    Image(systemName: "arrow.uturn.backward").font(.system(size: 18, weight: .bold))
                    Text("Undo").font(.system(size: 18, weight: .semibold))
                }
                .foregroundStyle(.ink)
                .fixedSize()
                .modifier(UndoSwap(on: on, arrives: true, reduce: reduceMotion))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            .animation(.undoSwap(on: on, taken: undo.taken), value: on)
    }
}

struct UndoQuiet: ViewModifier {
    let quiet: Bool
    var taken = false
    let lift: Double

    static func opacity(quiet: Bool, lift: Double) -> Double {
        min(1 - Backdrop.fog * lift, quiet ? 1 - Backdrop.fog : 1)
    }

    func body(content: Content) -> some View {
        content
            .opacity(Self.opacity(quiet: quiet, lift: lift))
            .animation(taken ? .strongEaseOut(0.14) : .undoSwap(on: false, taken: false), value: quiet)
            .blur(radius: Backdrop.blur * lift)
    }
}

struct CoveredCard: Identifiable {
    let id = UUID()
    let word: Word
}
