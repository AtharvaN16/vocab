import SwiftUI

struct DescribeSentence: View {
    @Bindable var session: DescribeSession
    let focus: FocusState<Bool>.Binding

    var body: some View {
        let layout = session.grid.layout, width = layout.size.width - 2 * DescribeType.left
        let bare = session.text.isEmpty && !session.lit
        ZStack(alignment: .topLeading) {
            DescribeVerb(grown: session.grown)
                .offset(y: DescribeType.first - DescribeType.ascent)
            ZStack(alignment: .topLeading) {
                DescribeIdeaText(at: session.line.at, ink: 0.88 + (DescribeSession.ideaInk - 0.88) * session.opened,
                                 arrow: session.arrow, line: session.line, calm: session.calm)
                    .opacity(bare ? 1 : 1 - session.opened)
                    .accessibilityHidden(true)
                if session.step == .writing || !session.lit { field.opacity(session.lit ? 0 : session.opened) }
                if session.lit {
                    DescribeLitText(text: session.text, from: session.from, dim: session.dimmed, wait: session.wait, calm: session.calm)
                        .opacity(session.opened)
                        .transition(.identity)
                }
            }
            .frame(width: width, alignment: .topLeading)
            .offset(y: DescribeType.second - DescribeType.ascent)
        }
        .frame(width: width, alignment: .topLeading)
        .modifier(DescribeDissolve(shown: session.sentence, calm: session.calm))
        .offset(x: DescribeType.left, y: layout.line + session.lifted)
        .allowsHitTesting(session.step == .writing)
    }

    private var field: some View {
        TextField("", text: $session.text, axis: .vertical)
            .focused(focus)
            .font(DescribeType.font(for: session.text))
            .tracking(DescribeType.tracking(for: session.text))
            .foregroundStyle(Color.ink)
            .lineLimit(1...7)
            .textInputAutocapitalization(.never)
            .submitLabel(.search)
            .onSubmit(session.send)
            .onChange(of: session.text) { _, text in
                guard text.contains("\n") else { return }
                session.text = text.replacingOccurrences(of: "\n", with: "")
                session.send()
            }
            .capped($session.text, at: DescribeRequest.longest)
            .transaction(value: session.text.count > DescribeType.long) { $0.animation = nil }
            .accessibilityLabel("Find words for")
            .transition(.identity)
    }
}

private struct DescribeDissolve: ViewModifier, Animatable {
    var shown: Double
    let calm: Bool

    nonisolated var animatableData: Double {
        get { shown }
        set { shown = newValue }
    }

    func body(content: Content) -> some View {
        content
            .blur(radius: calm || shown >= 0.99 || shown <= 0 ? 0 : 6 * (1 - shown))
            .opacity(shown)
    }
}
