import SwiftUI
import UIKit

struct PageActions {
    let isAdded: (String) -> Bool
    let canAddExamples: Bool
    let addWord: (String) -> Void
    let addExample: (String) -> Void
    let openWord: (String) -> Void
    let openExample: (String) -> Void
    var language: Language = .english

    static func wordKey(_ w: String) -> String { "w:" + w.lowercased() }
    static func exampleKey(_ e: String) -> String { "e:" + e }
}

struct PageAnswerView: View {
    let page: PageAnswer
    let base: Int
    let word: String
    let actions: PageActions

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !page.quiz.isEmpty {
            AskQuiz(items: page.quiz, language: actions.language)
                .modifier(ArriveOnce(delay: 0, reduceMotion: reduceMotion))
        } else if let origin = page.origin {
            originView(origin)
        } else {
            sectionsView
        }
    }

    private func arrive(_ unit: Int, after lead: (unit: Int, hold: Double)? = nil) -> ArriveOnce {
        let r = max(0, unit - base)
        var delay = Self.stagger[min(r, 5)] + Double(max(0, r - 5)) * 0.01
        if let lead, lead.unit >= base, unit > lead.unit { delay += lead.hold }
        return ArriveOnce(delay: delay, reduceMotion: reduceMotion)
    }

    private var leadHold: (unit: Int, hold: Double)? {
        var unit = 0
        for s in page.sections {
            if let lead = s.lead {
                let words = lead.split(whereSeparator: \.isWhitespace).count
                return (unit, max(0, Double(words) * WordHighlight.step - 0.08))
            }
            unit += (s.label == nil ? 0 : 1) + s.items.count
        }
        return nil
    }

    private static let stagger: [Double] = [0, 0.05, 0.09, 0.12, 0.14, 0.15]

    private var sectionsView: some View {
        let starts = page.sections.reduce(into: [0]) { acc, s in
            acc.append(acc.last! + (s.lead == nil ? 0 : 1) + (s.label == nil ? 0 : 1) + s.items.count)
        }
        let lead = leadHold
        return VStack(alignment: .leading, spacing: 36) {
            ForEach(page.sections.indices, id: \.self) { si in
                let s = page.sections[si]
                let first = starts[si]
                VStack(alignment: .leading, spacing: 16) {
                    if let lead = s.lead {
                        WrittenText(text: PageText.rich(lead) { $0.fontWeight(.semibold) }, plain: lead)
                            .font(Theme.detailDefinitionFont)
                            .tracking(Theme.definitionTracking)
                            .lineSpacing(2)
                            .foregroundStyle(.ink)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let label = s.label {
                        Text(label)
                            .font(.system(size: 15, weight: .semibold))
                            .tracking(-0.1)
                            .foregroundStyle(.ink4)
                            .modifier(arrive(first + (s.lead == nil ? 0 : 1), after: lead))
                    }
                    if !s.items.isEmpty {
                        let itemStart = first + (s.lead == nil ? 0 : 1) + (s.label == nil ? 0 : 1)
                        VStack(alignment: .leading, spacing: 24) {
                            ForEach(s.items.indices, id: \.self) { ii in
                                item(s.items[ii])
                                    .modifier(arrive(itemStart + ii, after: lead))
                            }
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func item(_ it: PageItem) -> some View {
        switch it.kind {
        case .example:
            exampleRow(it.text)
        case .word:
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .center, spacing: 12) {
                    Text(it.head)
                        .font(.system(size: 22, weight: .semibold))
                        .tracking(-0.3)
                        .foregroundStyle(.ink)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    HoldToAdd(text: "Add", added: actions.isAdded(PageActions.wordKey(it.head)), style: .inline,
                              addedText: "Added", spoken: it.head) {
                        actions.addWord(it.head)
                    } onFolded: {} onTap: {
                        actions.openWord(it.head)
                    }
                }
                if !it.text.isEmpty {
                    PageText.rich(it.text) { $0.foregroundStyle(.ink2).fontWeight(.semibold) }
                        .font(.system(size: 18, weight: .medium))
                        .tracking(-0.2)
                        .foregroundStyle(.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        case .pair:
            InlineHold(text: PageText.rich(it.text) { $0.foregroundStyle(.ink) }, leading: true,
                       label: it.head, addedLabel: nil, key: PageActions.wordKey(it.head), spoken: it.head,
                       hint: "Hold to add to your words", actions: actions,
                       add: { actions.addWord(it.head) }, open: { actions.openWord(it.head) })
                .font(Theme.detailDefinitionFont)
                .tracking(Theme.definitionTracking)
                .lineSpacing(6)
                .foregroundStyle(.ink3)
        case .note:
            if it.head.isEmpty {
                PageText.rich(it.text) { $0.foregroundStyle(.ink).fontWeight(.semibold) }
                    .font(Theme.detailDefinitionFont)
                    .tracking(Theme.definitionTracking)
                    .lineSpacing(2)
                    .foregroundStyle(.ink3)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    Text(it.head)
                        .font(.system(size: 22, weight: .semibold))
                        .tracking(-0.3)
                        .foregroundStyle(.ink)
                    PageText.rich(it.text) { $0.foregroundStyle(.ink2).fontWeight(.semibold) }
                        .font(.system(size: 18, weight: .medium))
                        .tracking(-0.2)
                        .foregroundStyle(.ink3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    @ViewBuilder
    private func exampleRow(_ raw: String) -> some View {
        let marked = PageText.marked(raw, word: word)
        let plain = marked.replacingOccurrences(of: "**", with: "").replacingOccurrences(of: "~~", with: "")
        let sentence = Text("\u{201C}\(PageText.rich(marked) { $0.foregroundStyle(.ink) })\u{201D}")
        Group {
            if actions.canAddExamples {
                InlineHold(text: sentence, leading: false, label: "Add", addedLabel: "Added",
                           key: PageActions.exampleKey(plain), spoken: "Example",
                           hint: "Hold to add to this word’s examples", actions: actions,
                           add: { actions.addExample(plain) }, open: { actions.openExample(plain) })
            } else {
                sentence.fixedSize(horizontal: false, vertical: true)
            }
        }
        .font(Theme.detailDefinitionFont)
        .tracking(Theme.definitionTracking)
        .lineSpacing(4)
        .foregroundStyle(.ink3)
    }

    private func originView(_ origin: WordOrigin) -> some View {
        VStack(alignment: .leading, spacing: 40) {
            PageText.rich(origin.text, marker: "*") { $0.foregroundStyle(.ink).fontWeight(.semibold) }
                .font(Theme.detailDefinitionFont)
                .tracking(Theme.definitionTracking)
                .foregroundStyle(.ink3)
                .fixedSize(horizontal: false, vertical: true)
                .modifier(arrive(0))
            if !origin.relatives.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    Text("Same root")
                        .font(.system(size: 15))
                        .foregroundStyle(.ink4)
                        .modifier(arrive(1))
                    FlowLayout(spacing: 10, lineSpacing: 10) {
                        ForEach(Array(origin.relatives.enumerated()), id: \.element) { i, w in
                            HoldToAdd(text: w, added: actions.isAdded(PageActions.wordKey(w))) {
                                actions.addWord(w)
                            } onFolded: {} onTap: {
                                actions.openWord(w)
                            }
                            .modifier(arrive(2 + i))
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

nonisolated struct HoldSlot: TextAttribute {}

struct InlineHold: View {
    let text: Text
    let leading: Bool
    let label: String
    let addedLabel: String?
    let key: String
    let spoken: String
    let hint: String
    let actions: PageActions
    let add: () -> Void
    let open: () -> Void

    @State private var width: CGFloat?

    private static let gap: CGFloat = 6
    private static let font = UIFont.systemFont(ofSize: 17, weight: .semibold)
    private static let body = UIFont.systemFont(ofSize: 22, weight: .medium)

    private static func measure(_ s: String) -> CGFloat {
        ceil((s as NSString).size(withAttributes: [.font: font]).width)
    }

    private static func slotWidth(label: String, addedLabel: String?, added: Bool) -> CGFloat {
        let style = HoldStyle.inline
        let filled = style.padding * 2 + measure(addedLabel ?? label)
        if added { return filled }
        let open = (style.height - style.button) / 2 + style.button + 8 + measure(label) + style.padding
        return max(open, filled)
    }

    var body: some View {
        let added = actions.isAdded(key)
        let w = width ?? Self.slotWidth(label: label, addedLabel: addedLabel, added: added)
        let slot = Text(Image(size: CGSize(width: w + Self.gap, height: Self.body.ascender - Self.body.descender),
                              label: Text(verbatim: "")) { _ in })
            .baselineOffset(Self.body.descender)
            .customAttribute(HoldSlot())
        let joined = leading ? Text("\(slot)\(text)") : Text("\(text)\u{2060}\(slot)")
        joined
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { proxy in
                    if let r = Self.slotRect(layouts, in: proxy) {
                        HoldToAdd(text: label, added: added, style: .inline, addedText: addedLabel, spoken: spoken,
                                  hint: hint, onAdd: add, onFolded: {}, onTap: open)
                            .frame(width: w, alignment: .leading)
                            .position(x: (leading ? r.minX : r.minX + Self.gap) + w / 2, y: r.midY)
                    }
                }
            }
            .onAppear { if width == nil { width = w } }
    }

    private static func slotRect(_ layouts: Text.LayoutKey.Value, in proxy: GeometryProxy) -> CGRect? {
        for anchored in layouts {
            let origin = proxy[anchored.origin]
            for line in anchored.layout {
                for run in line where run[HoldSlot.self] != nil {
                    return run.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
                }
            }
        }
        return nil
    }
}

enum PageText {
    static func rich(_ s: String, marker: String = "**", strong: (Text) -> Text) -> Text {
        var out = Text(verbatim: "")
        var buffer = ""
        var bold = false, struck = false
        var i = s.startIndex
        func flush() {
            guard !buffer.isEmpty else { return }
            var piece = Text(verbatim: buffer)
            if bold { piece = strong(piece) }
            if struck { piece = piece.strikethrough().foregroundStyle(.ink4) }
            out = Text("\(out)\(piece)")
            buffer = ""
        }
        while i < s.endIndex {
            if s[i...].hasPrefix(marker) {
                flush()
                bold.toggle()
                i = s.index(i, offsetBy: marker.count)
            } else if s[i...].hasPrefix("~~") {
                flush()
                struck.toggle()
                i = s.index(i, offsetBy: 2)
            } else {
                buffer.append(s[i])
                i = s.index(after: i)
            }
        }
        flush()
        return out
    }

    static func marked(_ s: String, word: String) -> String {
        guard !s.contains("**") else { return s }
        var stem = word.lowercased().trimmingCharacters(in: .whitespaces)
        guard stem.count >= 3 else { return s }
        if stem.count > 4, stem.hasSuffix("e") || stem.hasSuffix("y") { stem.removeLast() }
        let pattern = "\\b" + NSRegularExpression.escapedPattern(for: stem) + "\\w*"
        guard let re = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive) else { return s }
        return re.stringByReplacingMatches(in: s, range: NSRange(s.startIndex..., in: s), withTemplate: "**$0**")
    }
}

struct WrittenText: View {
    let text: Text
    let plain: String
    var delay: Double = 0

    @State private var elapsed: Double = 0
    @State private var done = false
    @State private var faded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var words: [Int] { WordHighlight.wordMap(plain) }
    private var total: Double {
        Double(max(0, (words.last ?? 0))) * WordHighlight.step + WordHighlight.duration
    }

    var body: some View {
        text
            .textRenderer(WordHighlight(fill: .clear, elapsed: done || reduceMotion ? WordHighlight.all : elapsed,
                                        words: words))
            .opacity(reduceMotion && !faded ? 0 : 1)
            .task {
                guard !done, !faded else { return }
                if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
                guard !Task.isCancelled else { return }
                if reduceMotion {
                    withAnimation(.easeOut(duration: 0.2)) { faded = true }
                    return
                }
                withAnimation(.linear(duration: total)) { elapsed = total } completion: { done = true }
            }
    }
}

struct AskQuiz: View {
    let items: [QuizItem]
    var language: Language = .english

    @State private var index = 0
    @State private var picked: Int?
    @State private var pillsIn = false
    @State private var swapping = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let gaps: [Double] = [0, 0.05, 0.09, 0.12, 0.14]
    private static let promptFont = UIFont.systemFont(ofSize: 22, weight: .medium)
    private static let answerFont = UIFont.systemFont(ofSize: 22, weight: .semibold)

    private var item: QuizItem { items[min(index, items.count - 1)] }

    private enum Row: Hashable {
        case pill(Int)
        case meaning(Int)
    }

    private var rows: [Row] {
        guard let picked else { return item.options.indices.map { .pill($0) } }
        let kept = item.options.indices.filter { $0 == picked || $0 == item.answer }
        return kept.flatMap { [Row.pill($0), .meaning($0)] }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("\(index + 1) of \(items.count)")
                .font(.system(size: 13, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(.ink5)
                .padding(.bottom, 6)
            prompt
            VStack(alignment: .leading, spacing: 8) {
                ForEach(rows, id: \.self) { row in
                    switch row {
                    case .pill(let j): pill(j)
                    case .meaning(let j): meaning(j)
                    }
                }
            }
            .padding(.top, 28)
            HStack {
                Spacer(minLength: 0)
                next
            }
            .padding(.top, picked == nil ? 32 : 20)
        }
        .opacity(swapping ? 0 : 1)
        .blur(radius: swapping && !reduceMotion ? 6 : 0)
        .frame(maxWidth: .infinity, alignment: .leading)
        .onAppear { pillsIn = true }
        .sensoryFeedback(trigger: picked) { _, now in
            guard let now else { return nil }
            return now == item.answer ? .success : .error
        }
    }

    private var parts: (before: String, tail: String, after: String)? {
        let p = item.prompt
        guard let r = p.range(of: #"_{2,}"#, options: .regularExpression) else { return nil }
        let after = String(p[r.upperBound...])
        let tail = String(after.prefix { ".,;:?!".contains($0) })
        return (String(p[..<r.lowerBound]), tail, String(after.dropFirst(tail.count)))
    }

    @ViewBuilder
    private var prompt: some View {
        if let parts {
            let width = item.options.map { option in
                ceil(((language.plain(option) + parts.tail) as NSString).size(withAttributes: [.font: Self.answerFont]).width)
            }.max() ?? 80
            let f = Self.promptFont
            let slot = Text(Image(size: CGSize(width: width, height: f.ascender - f.descender),
                                  label: Text(verbatim: "blank")) { _ in })
                .baselineOffset(f.descender)
                .customAttribute(HoldSlot())
            Text("\(parts.before)\(slot)\(parts.after)")
                .font(Theme.detailDefinitionFont)
                .tracking(Theme.definitionTracking)
                .lineSpacing(2)
                .foregroundStyle(.ink)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                    GeometryReader { proxy in
                        if let r = slotRect(in: layouts, proxy) { blank(r, width: width, tail: parts.tail) }
                    }
                }
                .accessibilityLabel(item.prompt.replacingOccurrences(of: #"_{2,}"#, with: "blank", options: .regularExpression))
        } else {
            Text(item.prompt)
                .font(Theme.detailDefinitionFont)
                .tracking(Theme.definitionTracking)
                .lineSpacing(2)
                .foregroundStyle(.ink)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func slotRect(in layouts: Text.LayoutKey.Value, _ proxy: GeometryProxy) -> CGRect? {
        for anchored in layouts {
            let origin = proxy[anchored.origin]
            for line in anchored.layout {
                for run in line where run[HoldSlot.self] != nil {
                    return run.typographicBounds.rect.offsetBy(dx: origin.x, dy: origin.y)
                }
            }
        }
        return nil
    }

    @ViewBuilder
    private func blank(_ r: CGRect, width: CGFloat, tail: String) -> some View {
        if picked == nil {
            Capsule()
                .fill(Color.ink4)
                .frame(width: width, height: 3)
                .position(x: r.minX + width / 2, y: r.maxY - 5.5)
                .transition(.opacity.animation(.strongEaseOut(0.2)))
        } else {
            let answer = language.plain(item.options[item.answer]) + tail
            let f = Self.promptFont
            WrittenText(text: Text(answer).fontWeight(.semibold).foregroundStyle(Theme.quizRightInk), plain: answer)
                .font(Theme.detailDefinitionFont)
                .tracking(Theme.definitionTracking)
                .lineLimit(1)
                .fixedSize()
                .frame(width: width, height: f.lineHeight, alignment: .leading)
                .position(x: r.minX + width / 2, y: r.maxY + f.descender - f.ascender + f.lineHeight / 2)
                .id(index)
        }
    }

    private func pill(_ j: Int) -> some View {
        let right = picked != nil && j == item.answer
        let wrong = picked == j && j != item.answer
        let i = item.options.indices.firstIndex(of: j) ?? 0
        return Button { pick(j) } label: {
            Text(item.options[j])
                .font(.system(size: 15, weight: .semibold))
                .tracking(-0.2)
                .foregroundStyle(right ? Theme.quizRightInk : wrong ? Theme.quizWrongInk : Color.ink2)
                .padding(.horizontal, 14)
                .frame(height: 36)
                .background(right ? Theme.quizRight : wrong ? Theme.quizWrong : Theme.cardControl, in: Capsule())
                .animation(nil, value: picked)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97, anchor: .leading))
        .allowsHitTesting(picked == nil && pillsIn)
        .opacity(pillsIn ? 1 : 0)
        .blur(radius: pillsIn || reduceMotion ? 0 : 2)
        .animation(pillsIn ? .easeInOut(duration: 0.5).delay(0.1 + Self.gaps[min(i, Self.gaps.count - 1)]) : nil,
                   value: pillsIn)
        .transition(.asymmetric(insertion: .identity,
                                removal: AnyTransition.modifier(active: QuizFog(gone: true, blurs: !reduceMotion),
                                                                identity: QuizFog(gone: false, blurs: !reduceMotion))
                                    .animation(.easeInOut(duration: 0.45))))
        .accessibilityLabel(right ? "\(item.options[j]), correct" : wrong ? "\(item.options[j]), wrong" : item.options[j])
    }

    private func meaning(_ j: Int) -> some View {
        let kept = [item.answer, picked ?? item.answer].sorted()
        let order = kept.firstIndex(of: j) ?? 0
        let text = item.means[safe: j] ?? ""
        return WrittenText(text: Text(text), plain: text, delay: 0.18 + Double(order) * 0.12)
            .font(.system(size: 18, weight: .medium))
            .tracking(-0.2)
            .foregroundStyle(.ink2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, -2)
            .padding(.bottom, 12)
            .transition(.identity)
    }

    private var next: some View {
        let last = index == items.count - 1
        return Button(action: advance) {
            HStack(spacing: 6) {
                Text(last ? "Start again" : "Next question")
                Image(systemName: last ? "arrow.counterclockwise" : "arrow.right")
                    .font(.system(size: 13, weight: .semibold))
            }
            .font(.system(size: 15, weight: .semibold))
            .tracking(-0.2)
            .foregroundStyle(.ink)
            .padding(.leading, 20)
            .padding(.trailing, 16)
            .frame(height: 44)
        }
        .buttonStyle(RaisedButtonStyle(shape: Capsule()))
        .opacity(picked == nil ? 0 : 1)
        .blur(radius: picked != nil || reduceMotion ? 0 : 2)
        .animation(picked == nil ? nil : .easeInOut(duration: 0.35).delay(0.5), value: picked)
        .allowsHitTesting(picked != nil && !swapping)
        .accessibilityHidden(picked == nil)
    }

    private func pick(_ j: Int) {
        guard picked == nil else { return }
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .strongEaseOut(0.45)) { picked = j }
    }

    private func advance() {
        guard !swapping else { return }
        withAnimation(.strongEaseOut(0.15)) { swapping = true }
        Task {
            try? await Task.sleep(for: .seconds(reduceMotion ? 0 : 0.16))
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                index = (index + 1) % items.count
                picked = nil
                pillsIn = false
            }
            withAnimation(.strongEaseOut(0.2)) { swapping = false }
            pillsIn = true
        }
    }
}

private struct QuizFog: ViewModifier {
    let gone: Bool
    let blurs: Bool
    func body(content: Content) -> some View {
        content
            .opacity(gone ? 0 : 1)
            .blur(radius: gone && blurs ? 8 : 0)
    }
}
