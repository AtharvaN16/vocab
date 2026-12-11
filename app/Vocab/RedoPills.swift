import SwiftUI

enum RedoStyle: String, Hashable {
    case rewrite, simpler, shorter, longer, everyday, literary, custom

    var unchanged: String {
        switch self {
        case .rewrite: "Couldn’t rewrite it"
        case .simpler: "Already simple"
        case .shorter: "Already short"
        case .longer: "Nothing more to add"
        case .everyday: "Already casual"
        case .literary: "Already literary"
        case .custom: "No change needed"
        }
    }

    func label(example: Bool) -> String {
        switch self {
        case .rewrite: example ? "Try a new sentence" : "Rewrite in another way"
        case .simpler: example ? "Use simpler words" : "Make it simpler"
        case .shorter: "Make it shorter"
        case .longer: "Add more detail"
        case .everyday: "Make it casual"
        case .literary: "Make it literary"
        case .custom: "Write your own…"
        }
    }

    func working(example: Bool) -> String {
        switch self {
        case .rewrite: example ? "Trying a new sentence…" : "Rewriting in another way…"
        case .simpler: example ? "Using simpler words…" : "Making it simpler…"
        case .shorter: "Making it shorter…"
        case .longer: "Adding more detail…"
        case .everyday: "Making it casual…"
        case .literary: "Making it literary…"
        case .custom: "Writing your change…"
        }
    }

    static func styles(example: Bool) -> [RedoStyle] {
        example ? [.rewrite, .simpler, .everyday, .literary, .custom] : [.rewrite, .simpler, .shorter, .longer]
    }
}

enum FogPace {
    case snappy, slow

    var fadesElements: Bool { self == .snappy }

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

extension View {
    func fogged(_ on: Bool, _ pace: FogPace) -> some View {
        opacity(on && pace.fadesElements ? 1 - Backdrop.fog : 1)
            .blur(radius: on ? Backdrop.blur : 0)
    }
}

struct FogLayer: View {
    let on: Bool
    @State private var appeared = false

    var body: some View {
        let shown = appeared && on
        Theme.page
            .opacity(shown ? Backdrop.fog : 0)
            .animation(.easeInOut(duration: shown ? 0.45 : 0.7), value: shown)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .onAppear { appeared = true }
    }
}

struct RedoPills: View {
    let styles: [RedoStyle]
    let example: Bool
    let working: RedoStyle?
    var landed = false
    let shown: Bool
    let unavailable: Set<RedoStyle>
    let hint: String
    @Binding var draft: String
    @Binding var asking: Bool
    let onPick: (RedoStyle) -> Void
    let onCustom: (String) -> Void
    var startAsking = false

    @State private var appeared = false
    @State private var lastWorking: RedoStyle?
    @FocusState private var typing: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let font = Font.system(size: 15, weight: .semibold)
    private static let morph = Animation.strongEaseOut(0.3)
    private static let entryGaps: [Double] = [0, 0.05, 0.09, 0.12, 0.14]
    private static let dimFade = Animation.timingCurve(0.25, 0.1, 0.25, 1, duration: 0.2)
    private static let intoFog = Animation.easeInOut(duration: 0.45)

    private var visible: Bool { appeared && shown }
    private var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    private var fieldIn: AnyTransition {
        reduceMotion ? .opacity : AnyTransition(.blurReplace)
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(styles.enumerated()), id: \.element) { i, style in
                pill(style)
                    .opacity(gone(style) ? 0 : 1)
                    .blur(radius: gone(style) && !reduceMotion ? 8 : 0)
                    .allowsHitTesting(!gone(style))
                    .accessibilityHidden(gone(style))
                    .animation(Self.intoFog, value: gone(style))
                    .opacity(asking ? 0 : 1)
                    .blur(radius: asking && !reduceMotion ? 2 : 0)
                    .allowsHitTesting(!asking)
                    .accessibilityHidden(asking)
                    .animation(asking ? .easeInOut(duration: 0.25) : .easeInOut(duration: 0.35).delay(0.1), value: asking)
                    .opacity(visible ? 1 : 0)
                    .blur(radius: visible || reduceMotion ? 0 : 2)
                    .animation(visible ? .easeInOut(duration: 0.5).delay(0.1 + Self.entryGaps[min(i, Self.entryGaps.count - 1)])
                                       : .easeInOut(duration: 0.45), value: visible)
            }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if asking {
                field
                    .opacity(visible ? 1 : 0)
                    .animation(.easeInOut(duration: 0.45), value: visible)
                    .transition(.asymmetric(insertion: fieldIn.animation(.easeInOut(duration: 0.35).delay(0.12)),
                                            removal: fieldIn.animation(.easeInOut(duration: 0.2))))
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
            if let now { lastWorking = now }
            if now != nil, asking, now != .custom { collapse() }
        }
    }

    private func gone(_ style: RedoStyle) -> Bool {
        if landed { return true }
        if let working { return working != style }
        return false
    }

    private func isActive(_ style: RedoStyle) -> Bool {
        working == style || (landed && working == nil && lastWorking == style)
    }

    private var swap: AnyTransition { reduceMotion ? .opacity : AnyTransition(.blurReplace) }

    private func label(_ style: RedoStyle) -> some View {
        let active = isActive(style)
        return HStack(spacing: 6) {
            if active {
                AISparkle(size: 13, pulsing: true)
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.6)))
            }
            Text(active ? style.working(example: example) : style.label(example: example))
                .id(active)
                .transition(swap)
        }
        .font(Self.font)
        .tracking(-0.2)
        .foregroundStyle(unavailable.contains(style) ? Color.ink5 : active ? Color.ink : Color.ink2)
        .padding(.horizontal, 14)
        .frame(height: 36)
        .background(Theme.cardControl, in: Capsule())
        .animation(Self.morph, value: active)
    }

    private func pill(_ style: RedoStyle) -> some View {
        Button {
            if style == .custom { expand() } else { onPick(style) }
        } label: {
            label(style)
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(unavailable.contains(style))
        .accessibilityLabel(style.label(example: example))
        .accessibilityHint(style == .custom ? "Type your own change" : "")
        .accessibilityValue(isActive(style) ? "Writing" : "")
    }

    private static let goReady = Theme.cardControl.mix(with: .ink, by: 0.28)

    private var field: some View {
        HStack(spacing: 8) {
            TextField("", text: $draft, prompt: Text(hint).foregroundStyle(.ink4))
                .font(.system(size: 15, weight: .medium))
                .tracking(-0.2)
                .foregroundStyle(.ink)
                .focused($typing)
                .submitLabel(.send)
                .onSubmit(submit)
                .accessibilityLabel("Your own change")
                .padding(.horizontal, 14)
                .frame(maxWidth: .infinity, minHeight: 36, maxHeight: 36)
                .background(Theme.cardControl, in: Capsule())
            Button(action: submit) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(canSend ? Color.ink : Color.ink5)
                    .scaleEffect(canSend || reduceMotion ? 1 : 0.9)
                    .offset(y: canSend || reduceMotion ? 0 : 1.5)
                    .animation(.strongEaseOut(0.22), value: canSend)
                    .frame(width: 36, height: 36)
                    .background {
                        ZStack {
                            Circle().fill(Theme.cardControl.opacity(0.55))
                            Circle().fill(Self.goReady).opacity(canSend ? 1 : 0)
                        }
                    }
                    .animation(Self.dimFade, value: canSend)
                    .contentShape(Circle())
            }
            .buttonStyle(PressStyle(pressedScale: 0.94))
            .disabled(!canSend)
            .accessibilityLabel("Send")
        }
        .overlay(alignment: .leading) {
            Button(action: collapse) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.ink3)
                    .frame(width: 32, height: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Close custom")
            .offset(x: -36)
        }
    }

    private func expand() {
        asking = true
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.15))
            if asking { typing = true }
        }
    }

    private func collapse() {
        typing = false
        asking = false
    }

    private func submit() {
        let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        collapse()
        onCustom(text)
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
            word exactly once, in the same meaning. No quotation marks, no labels, no preamble. \
            If the sentence already does what is asked and can't reasonably change, reply with exactly: SAME
            """
            : """
            You rewrite one dictionary definition for a fluent, native English speaker. Reply with \
            the new definition only: one line, keeping the same meaning, with no part-of-speech \
            label, no quotation marks, no numbering and no preamble. If the definition already \
            does what is asked and can't reasonably change, reply with exactly: SAME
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

    enum Outcome { case text(String), unchanged, failed }

    static func outcome(_ text: String, original: String) -> Outcome {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines.union(.punctuationCharacters))
        if trimmed.uppercased() == "SAME" { return .unchanged }
        guard let line = parse(text, original: original) else { return .failed }
        return line.lowercased() == original.lowercased() ? .unchanged : .text(line)
    }

    static func parse(_ text: String, original: String) -> String? {
        for raw in text.components(separatedBy: .newlines) {
            var line = raw.trimmingCharacters(in: .whitespaces)
            line = line.replacingOccurrences(of: #"^([-•*]|\d+[.)]|\([a-z]\))\s*"#, with: "", options: .regularExpression)
            line = line.replacingOccurrences(of: #"^(definition|example|sentence|new \w+)\s*:\s*"#, with: "",
                                             options: [.regularExpression, .caseInsensitive])
            line = line.trimmingCharacters(in: CharacterSet(charactersIn: "\"“”'*")).trimmingCharacters(in: .whitespaces)
            guard line.count > 3, !line.hasSuffix(":") else { continue }
            if let first = line.first, first.isLowercase { line = first.uppercased() + line.dropFirst() }
            return line
        }
        return nil
    }
}
