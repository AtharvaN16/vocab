import SwiftUI
import UIKit

// MARK: - Model

/// A pill inside an AI answer. In the answer text, `[[word]]` marks a word that can
/// become a card and `{{add}}` ends an example sentence that can be kept.
nonisolated struct PillTag: TextAttribute, Hashable {
    enum Kind: Hashable { case word, example }
    let kind: Kind
    /// The word, or the example sentence the pill ends.
    let payload: String

    var id: String { kind == .word ? "w:" + payload.lowercased() : "e:" + payload }
}

nonisolated enum PillState: Hashable { case new, generating, added }

/// What an answer needs to draw live pills: each pill's state and what a tap does.
struct PillContext {
    let state: (PillTag) -> PillState
    let onTap: (PillTag) -> Void
}

// MARK: - Look

/// The word page's add pill (`HoldToAdd`), scaled to sit in the answer's 20 pt text: a dull
/// grey capsule led by a small raised round button with a plus; added, it fills like a saved word.
/// Nonisolated: the placeholder's drawing closure can run on SwiftUI's async renderer.
nonisolated enum WordPill {
    /// The word page's 44 pt pill and 28 pt button, at about 0.73.
    static let height: CGFloat = 32
    static let button: CGFloat = 22
    static let labelSize: CGFloat = 16
    /// The button sits as far in from the pill's edge as from its top and bottom.
    static var lead: CGFloat { (height - button) / 2 }
    static let gap: CGFloat = 6
    static let trailing: CGFloat = 13
    private static let labelFont = UIFont.systemFont(ofSize: labelSize, weight: .semibold)

    /// The pill's footprint, kept once added (the label centres in it) so the answer never
    /// reflows. Example pills are sized for "Added" so the label can change without reflow too.
    static func size(for tag: PillTag) -> CGSize {
        let text = tag.kind == .word ? tag.payload : "Added"
        let w = (text as NSString).size(withAttributes: [.font: labelFont]).width
        return CGSize(width: ceil(lead + button + gap + w + trailing), height: height)
    }

    /// Reserves the pill's place in the answer text, so it wraps like a word. The
    /// button itself is laid over this spot (see `PillOverlay`).
    static func placeholder(_ tag: PillTag) -> Text {
        Text(Image(size: size(for: tag), label: Text(tag.kind == .word ? tag.payload : "Add")) { _ in })
            // Centred on the 20 pt text's capitals.
            .baselineOffset(-9)
            .customAttribute(tag)
    }
}

/// The word page's add pill: `Theme.quietControl` with the word in ink3, led by a raised round
/// button with a plus. The button sinks while pressed and while the word's card is being made.
/// Added, the button folds away and the pill fills `Theme.control` with the word in ink.
struct PillFace: View {
    let tag: PillTag
    let state: PillState
    var pressed = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Held down while its card is being made, like `PressStyle(held:)`.
    private var down: Bool { pressed || state == .generating }
    private var isWord: Bool { tag.kind == .word }
    private var filled: Bool { state == .added }

    var body: some View {
        let size = WordPill.size(for: tag)
        HStack(spacing: filled ? 0 : WordPill.gap) {
            ZStack {
                RaisedFace(shape: Circle(), down: down)
                Path { p in
                    p.move(to: CGPoint(x: 4.5, y: 0)); p.addLine(to: CGPoint(x: 4.5, y: 9))
                    p.move(to: CGPoint(x: 0, y: 4.5)); p.addLine(to: CGPoint(x: 9, y: 4.5))
                }
                .stroke(Color.ink, style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                .frame(width: 9, height: 9)
            }
            .frame(width: filled ? 0 : WordPill.button, height: WordPill.button, alignment: .leading)
            .scaleEffect(filled && !reduceMotion ? 0.4 : 1)
            .opacity(filled ? 0 : 1)
            .blur(radius: filled && !reduceMotion ? 2 : 0)
            Text(isWord ? tag.payload : (filled ? "Added" : "Add"))
                .font(.system(size: WordPill.labelSize, weight: .semibold))
                .foregroundStyle(filled ? Color.ink : Color.ink3)
                .lineLimit(1)
                .fixedSize()
        }
        .padding(.leading, filled ? 0 : WordPill.lead)
        .padding(.trailing, filled ? 0 : WordPill.trailing)
        .frame(width: size.width, height: size.height, alignment: filled ? .center : .leading)
        .background(filled ? Theme.control : Theme.quietControl, in: Capsule())
        .scaleEffect(pressed ? 0.97 : 1)
        .animation(pressed ? .spring(duration: 0.12, bounce: 0) : .spring(duration: 0.2, bounce: 0), value: pressed)
        .animation(.spring(duration: 0.3, bounce: 0), value: state)
    }
}

/// The raised key surface: a soft top-to-bottom gradient, light along the top
/// edge, a darker lip at the bottom and a tight neutral shadow. Pressed, it
/// goes flat and sinks.
struct RaisedFace<S: InsettableShape>: View {
    let shape: S
    var down = false
    @Environment(\.colorScheme) private var scheme

    private var dark: Bool { scheme == .dark }

    var body: some View {
        shape.fill(fill)
            // Inset light along the top, a darker lip along the bottom.
            .overlay {
                shape.strokeBorder(LinearGradient(colors: [highlight, .clear, lip],
                                                  startPoint: .top, endPoint: .bottom),
                                   lineWidth: 1)
                    .opacity(down ? 0 : 1)
            }
            .overlay { shape.strokeBorder(edge, lineWidth: 0.5) }
            // Tight, neutral drop shadow. No coloured glow.
            .shadow(color: drop.opacity(down ? 0 : 1), radius: 0.5, y: 1)
            .shadow(color: drop.opacity(down ? 0 : 0.8), radius: 1.5, y: 2)
    }

    private var fill: AnyShapeStyle {
        let top = Color(white: dark ? 0.23 : 1), bottom = Color(white: dark ? 0.17 : 0.945)
        if down { return AnyShapeStyle(bottom) }
        return AnyShapeStyle(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
    }

    private var highlight: Color { .white.opacity(dark ? 0.16 : 0.85) }
    private var lip: Color { .black.opacity(dark ? 0.35 : 0.06) }
    private var edge: Color { dark ? .white.opacity(0.07) : .black.opacity(0.14) }
    /// Lighter than it was (0.6 / 0.14): the key should lift off the page, not cast a pool.
    private var drop: Color { .black.opacity(dark ? 0.35 : 0.08) }
}

/// A button drawn as a raised key in the given shape: sinks 1pt and scales
/// slightly while pressed.
struct RaisedButtonStyle<S: InsettableShape>: ButtonStyle {
    let shape: S
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background { RaisedFace(shape: shape, down: configuration.isPressed) }
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .offset(y: configuration.isPressed ? 1 : 0)
            // In fast, out gentler, as PressStyle.
            .animation(configuration.isPressed ? .spring(duration: 0.12, bounce: 0)
                                               : .spring(duration: 0.2, bounce: 0),
                       value: configuration.isPressed)
    }
}

private struct PillPress: ButtonStyle {
    let tag: PillTag
    let state: PillState
    func makeBody(configuration: Configuration) -> some View {
        PillFace(tag: tag, state: state, pressed: configuration.isPressed)
    }
}

// MARK: - Placement over the answer text

/// Finds every reserved pill spot in the answer's laid-out text and puts a real button
/// on it. Pills pop in when the streaming answer reaches them.
struct PillOverlay: View {
    let layouts: Text.LayoutKey.Value
    let now: Date
    let context: PillContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    struct Placed: Identifiable {
        let id: Int
        let tag: PillTag
        let rect: CGRect
        let born: Date?
    }

    var body: some View {
        GeometryReader { proxy in
            ForEach(Self.place(layouts, in: proxy)) { p in
                let state = context.state(p.tag)
                Button { context.onTap(p.tag) } label: { EmptyView() }
                    .buttonStyle(PillPress(tag: p.tag, state: state))
                    .allowsHitTesting(state == .new)
                    .accessibilityLabel(label(p.tag, state))
                    .modifier(PillArrival(progress: arrival(p.born), reduceMotion: reduceMotion))
                    .position(x: p.rect.midX, y: p.rect.midY)
                    #if DEBUG
                    .task { await DebugPillTap.maybeTap(index: p.id) { context.onTap(p.tag) } }
                    #endif
            }
        }
    }

    private func arrival(_ born: Date?) -> Double {
        guard let born else { return 1 }
        return min(1, max(0, now.timeIntervalSince(born) / 0.45))
    }

    private func label(_ tag: PillTag, _ state: PillState) -> String {
        switch (tag.kind, state) {
        case (.word, .added): "\(tag.payload), in your deck"
        case (.word, _): "Add \(tag.payload) to your deck"
        case (.example, .added): "Example added"
        case (.example, _): "Add this example"
        }
    }

    static func place(_ layouts: Text.LayoutKey.Value, in proxy: GeometryProxy) -> [Placed] {
        var out: [Placed] = []
        for anchored in layouts {
            let origin = proxy[anchored.origin]
            for line in anchored.layout {
                for run in line {
                    guard let tag = run[PillTag.self] else { continue }
                    let rect = run.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
                    out.append(Placed(id: out.count, tag: tag, rect: rect, born: run[BornAt.self]?.date))
                }
            }
        }
        return out
    }
}

/// Fade, un-blur and a small overshoot into place, in step with the words around it.
private struct PillArrival: ViewModifier {
    let progress: Double
    let reduceMotion: Bool
    func body(content: Content) -> some View {
        let p = progress
        // Ease-out-back: lands slightly past full size, then settles.
        let s = 1 + 2.2 * pow(p - 1, 3) + 1.2 * pow(p - 1, 2)
        content
            .opacity(min(1, p * 1.6))
            .scaleEffect(reduceMotion ? 1 : 0.86 + 0.14 * s)
            .blur(radius: reduceMotion ? 0 : (1 - p) * 4)
    }
}

#if DEBUG
/// `-tapPill N` taps the Nth pill of the first answer once it has settled, for recordings.
enum DebugPillTap {
    private static var done = false
    static func maybeTap(index: Int, _ tap: () -> Void) async {
        let args = ProcessInfo.processInfo.arguments
        guard !done, let i = args.firstIndex(of: "-tapPill"), let n = Int(args[safe: i + 1] ?? ""), n == index else { return }
        try? await Task.sleep(for: .seconds(1.5))
        guard !Task.isCancelled, !done else { return }
        done = true
        tap()
    }
}
#endif
