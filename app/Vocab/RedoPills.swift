import SwiftUI

enum RedoStyle: String, Hashable {
    case rewrite, simpler, shorter, longer, everyday, literary, custom

    var label: String {
        switch self {
        case .rewrite: "Rewrite"
        case .simpler: "Simpler"
        case .shorter: "Shorter"
        case .longer: "Longer"
        case .everyday: "Everyday"
        case .literary: "Literary"
        case .custom: "Custom"
        }
    }

    static func styles(example: Bool) -> [RedoStyle] {
        example ? [.rewrite, .simpler, .everyday, .literary, .custom] : [.rewrite, .simpler, .shorter, .longer, .custom]
    }
}

enum FogPace {
    case snappy, slow

    func animation(_ on: Bool) -> Animation {
        switch self {
        case .snappy: .strongEaseOut(0.2)
        case .slow: .easeInOut(duration: on ? 0.45 : 0.7)
        }
    }
}

extension EnvironmentValues {
    @Entry var fogPace: FogPace = .snappy
}

struct RedoPills: View {
    let styles: [RedoStyle]
    let working: RedoStyle?
    let shown: Bool
    let upward: Bool
    let unavailable: Set<RedoStyle>
    let hint: String
    @Binding var draft: String
    let onPick: (RedoStyle) -> Void
    let onCustom: (String) -> Void
    var startAsking = false

    @State private var appeared = false
    @State private var asking = false
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let lead: CGFloat = 9.5
    private static let font = Font.system(size: 15, weight: .semibold)
    private static let morph = Animation.easeInOut(duration: 0.4)
    private static let dimFade = Animation.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.2)

    private var visible: Bool { appeared && shown }
    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        RedoFlow(spacing: 8, upward: upward) {
            ForEach(Array(styles.enumerated()), id: \.element) { i, style in
                Group {
                    if style == .custom { custom } else { pill(style) }
                }
                .layoutValue(key: RedoFill.self, value: style == .custom && asking)
                .opacity(dimmed(style) ? 0.35 : 1)
                .animation(Self.dimFade, value: dimmed(style))
                .opacity(visible ? 1 : 0)
                .blur(radius: visible || reduceMotion ? 0 : 2)
                .animation(visible ? .easeInOut(duration: 0.5).delay(0.1 + Double(i) * 0.04)
                                   : .easeInOut(duration: 0.45), value: visible)
            }
        }
        .onAppear {
            appeared = true
            if startAsking { expand() }
        }
        .onChange(of: shown) { _, on in
            if !on { typing = false }
        }
        .onChange(of: working) { _, now in
            if now != nil, asking, now != .custom { collapse() }
        }
    }

    private func dimmed(_ style: RedoStyle) -> Bool {
        if asking { return style != .custom }
        if let working { return working != style }
        return false
    }

    private func label(_ style: RedoStyle) -> some View {
        let active = working == style
        return HStack(spacing: 6) {
            AISparkle(size: 13, pulsing: active)
                .opacity(active ? 1 : 0)
                .scaleEffect(active || reduceMotion ? 1 : 0.6)
                .blur(radius: active || reduceMotion ? 0 : 3)
                .animation(Self.morph, value: active)
            Text(style.label)
        }
        .offset(x: active ? 0 : -Self.lead)
        .animation(reduceMotion ? nil : Self.morph, value: active)
        .font(Self.font)
        .tracking(-0.2)
        .foregroundStyle(unavailable.contains(style) ? Color.ink5 : active ? Color.ink : Color.ink2)
        .animation(Self.dimFade, value: active)
        .padding(.horizontal, 14)
        .frame(height: 36)
    }

    private func pill(_ style: RedoStyle) -> some View {
        Button {
            if asking { collapse() }
            onPick(style)
        } label: {
            label(style)
                .background(Theme.cardControl, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(unavailable.contains(style))
        .accessibilityLabel(style.label)
        .accessibilityValue(working == style ? "Writing" : "")
    }

    private var custom: some View {
        ZStack(alignment: .leading) {
            if asking {
                field
                    .transition(.opacity.animation(.easeInOut(duration: 0.3).delay(0.12)))
            } else {
                Button(action: expand) {
                    label(.custom).contentShape(Capsule())
                }
                .buttonStyle(PressStyle(pressedScale: 0.97))
                .accessibilityLabel("Custom")
                .accessibilityHint("Type your own change")
                .transition(.opacity.animation(.easeInOut(duration: 0.15)))
            }
        }
        .frame(maxWidth: asking ? .infinity : nil, minHeight: 36, maxHeight: 36, alignment: .leading)
        .background(Theme.cardControl, in: Capsule())
    }

    private var field: some View {
        HStack(spacing: 0) {
            TextField("", text: $draft, prompt: Text(hint).foregroundStyle(.ink4))
                .font(.system(size: 15, weight: .medium))
                .tracking(-0.2)
                .foregroundStyle(.ink)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit(submit)
                .accessibilityLabel("Your own change")
            Button(action: submit) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(canSend ? Color.ink3 : Color.ink5)
                    .frame(width: 40, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .disabled(!canSend)
            .animation(Self.dimFade, value: canSend)
            .accessibilityLabel("Send")
        }
        .padding(.leading, 14)
    }

    private func expand() {
        withAnimation(Self.morph) { asking = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.1))
            if asking { typing = true }
        }
    }

    private func collapse() {
        typing = false
        withAnimation(Self.morph) { asking = false }
    }

    private func submit() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        collapse()
        onCustom(text)
    }
}

nonisolated struct RedoFill: LayoutValueKey {
    static let defaultValue = false
}

struct RedoFlow: Layout {
    var spacing: CGFloat = 8
    var upward = false
    static let minFill: CGFloat = 170

    private struct Line { var items: [(index: Int, size: CGSize)] = []; var width: CGFloat = 0 }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        let lines = arrange(width: width, subviews: subviews)
        let heights = lines.map { $0.items.map(\.size.height).max() ?? 0 }
        return CGSize(width: width, height: heights.reduce(0, +) + spacing * CGFloat(max(lines.count - 1, 0)))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let lines = arrange(width: bounds.width, subviews: subviews)
        var y = upward ? bounds.maxY : bounds.minY
        for line in lines {
            let h = line.items.map(\.size.height).max() ?? 0
            if upward { y -= h }
            var x = bounds.minX
            for item in line.items {
                subviews[item.index].place(at: CGPoint(x: x, y: y + (h - item.size.height) / 2),
                                           proposal: ProposedViewSize(item.size))
                x += item.size.width + spacing
            }
            y += upward ? -spacing : h + spacing
        }
    }

    private func arrange(width: CGFloat, subviews: Subviews) -> [Line] {
        var lines = [Line()]
        for i in subviews.indices {
            var size = subviews[i].sizeThatFits(.unspecified)
            let fill = subviews[i][RedoFill.self]
            var start = lines[lines.count - 1].items.isEmpty ? 0 : lines[lines.count - 1].width + spacing
            let room = fill ? Self.minFill : size.width
            if start + room > width, !lines[lines.count - 1].items.isEmpty {
                lines.append(Line())
                start = 0
            }
            if fill { size.width = width - start }
            lines[lines.count - 1].items.append((i, size))
            lines[lines.count - 1].width = start + size.width
        }
        return lines.filter { !$0.items.isEmpty }
    }
}

nonisolated struct RedoIcon: Shape {
    func path(in rect: CGRect) -> Path {
        let s = min(rect.width, rect.height) / 24
        let ox = rect.midX - 12 * s, oy = rect.midY - 12 * s
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: ox + x * s, y: oy + y * s) }
        var path = Path()
        let end = atan2(5.3 - 12, 17.2 - 12) + 2 * .pi
        path.move(to: p(20.5, 12))
        for i in 1...48 {
            let a = end * CGFloat(i) / 48
            path.addLine(to: p(12 + 8.5 * cos(a), 12 + 8.5 * sin(a)))
        }
        path.move(to: p(20.5, 3.5))
        path.addLine(to: p(20.5, 8))
        path.addLine(to: p(16, 8))
        return path
    }
}

nonisolated enum RedoPrompt {
    static func instructions(example: Bool) -> String {
        example
            ? """
            You rewrite one example sentence that shows how a word is used, for a fluent, native \
            English speaker. Reply with the new sentence only: one line, under 25 words, using the \
            word exactly once, in the same meaning. No quotation marks, no labels, no preamble.
            """
            : """
            You rewrite one dictionary definition for a fluent, native English speaker. Reply with \
            the new definition only: one line, keeping the same meaning, with no part-of-speech \
            label, no quotation marks, no numbering and no preamble.
            """
    }

    static func user(word: String, text: String, style: RedoStyle, custom: String?, meaning: String?, example: Bool) -> String {
        var p = "Word: \(word)\n"
        if example, let meaning { p += "Meaning: \(meaning)\n" }
        p += example ? "Example: \(text)\n" : "Definition: \(text)\n"
        p += ask(style, custom: custom, example: example)
        return p
    }

    private static func ask(_ style: RedoStyle, custom: String?, example: Bool) -> String {
        switch style {
        case .rewrite:
            example ? "Write a fresh sentence in a different everyday scene."
                    : "Reword it freshly, about the same length."
        case .simpler: "Make it simpler, in plain everyday words anyone could follow."
        case .shorter: "Make it noticeably shorter, under 8 words."
        case .longer: "Make it a little fuller, under 25 words, adding one useful nuance."
        case .everyday: "Make it casual and conversational, like something said among friends."
        case .literary: "Make it literary, like a line from a good novel."
        case .custom: "Change it like this: \(custom ?? "")"
        }
    }

    static func parse(_ text: String, original: String) -> String? {
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)]|\([a-z]\))\s*"#, with: "", options: .regularExpression)
            line = line.replacingOccurrences(of: #"^(definition|example|sentence|new \w+)\s*:\s*"#, with: "",
                                             options: [.regularExpression, .caseInsensitive])
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'*")).trimmingCharacters(in: .whitespaces)
            guard line.count > 3, !line.hasSuffix(":") else { continue }
            if line.lowercased() == original.lowercased() { return nil }
            if let first = line.first, first.isLowercase { line = first.uppercased() + line.dropFirst() }
            return line
        }
        return nil
    }
}
