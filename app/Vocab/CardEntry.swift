import SwiftUI

struct CardPose: Equatable {
    let top: CGFloat
    let height: CGFloat
    let groups: [CGFloat?]
    var above: CGFloat = 0
    var below: CGFloat = 0

    static let label: CGFloat = 22
    static let labelGap: CGFloat = 12
    static let titleGap: CGFloat = 20
    static var headGap: CGFloat { WordPageStyle.now == .pile ? titleGap : labelGap }
    static let head: CGFloat = 24
    static let between: CGFloat = 28
    static let tail: CGFloat = 26
    nonisolated static let tileGap: CGFloat = 8

    static func group(rows: Int, gap: CGFloat = labelGap) -> CGFloat {
        label + gap + CGFloat(rows) * (WordTile.height + tileGap) - tileGap
    }

    var alone: CardPose {
        CardPose(top: top, height: height, groups: groups.filter { $0 != nil }, above: above, below: below)
    }

    static func fitting(_ rows: [Int?], focus: Int, floor: CGFloat, ceiling: CGFloat, gap: CGFloat = labelGap) -> CardPose {
        var y = head, tops: [CGFloat?] = [], shown: CGFloat = 0
        for (i, count) in rows.enumerated() {
            guard let count else {
                tops.append(nil)
                continue
            }
            if y > head { y += between }
            tops.append(y)
            y += group(rows: count, gap: gap)
            if i == focus { shown = y + tail }
        }
        let whole = y + tail, height = min(whole, max(0, floor - ceiling))
        let above = min(max(0, shown - height), whole - height), top = floor - height
        return CardPose(top: top, height: height, groups: tops.map { $0.map { top + $0 - above } },
                        above: above, below: whole - height - above)
    }

    nonisolated static func lines(_ widths: [CGFloat], in room: CGFloat) -> [Int] {
        var line = 0, x: CGFloat = 0
        return widths.enumerated().map { i, width in
            if i > 0, x + width > room {
                x = 0
                line += 1
            }
            x += width + tileGap
            return line
        }
    }

    static func rows(_ widths: [CGFloat], in room: CGFloat) -> Int { lines(widths, in: room).last.map { $0 + 1 } ?? 0 }
}

nonisolated struct FirstLetter {
    private var lowered = false

    mutating func take(_ typed: String) -> (shown: String, raw: String) {
        let shown = typed.prefix(1).uppercased() + typed.dropFirst()
        if shown != typed || typed.isEmpty { lowered = shown != typed }
        return (shown, lowered ? shown.prefix(1).lowercased() + shown.dropFirst() : shown)
    }
}

@Observable
final class CardWriter {
    typealias Kind = WordDetailView.Relation

    private(set) var kinds: [Kind] = []
    private(set) var focus: Kind?
    private(set) var added: [Kind: [String]] = [:]
    private(set) var drafts: [Kind: String] = [:]
    private(set) var pose: CardPose?
    private(set) var filled = false
    private(set) var turns = 0
    private(set) var wrote: Set<String> = []

    @ObservationIgnored var box = CGRect.zero
    @ObservationIgnored private var own = ""
    @ObservationIgnored private var calm = false
    @ObservationIgnored private var keyboardTop: CGFloat = 0
    @ObservationIgnored private var heard = false
    private static var keyboard: CGFloat = 335

    static let order: [Kind] = [.synonyms, .antonyms]
    private static let edge: CGFloat = 8

    var isOpen: Bool { !kinds.isEmpty }
    var move: Animation { calm ? .strongEaseOut(0.2) : .spring(duration: 0.42, bounce: 0) }

    func open(_ wanted: [Kind], for word: String, calm: Bool) {
        guard !isOpen, !wanted.isEmpty, !box.isEmpty else { return }
        own = word.lowercased()
        self.calm = calm
        heard = false
        keyboardTop = KeyWindow.metrics.size.height - Self.keyboard
        withAnimation(move) {
            kinds = Self.order.filter(wanted.contains)
            focus = kinds.first
            added = [:]
            drafts = [:]
            wrote = []
            filled = false
            pose = fitted()
        }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(1.2))
            guard let self, isOpen, !heard else { return }
            keyboard(top: .infinity)
        }
    }

    func keyboard(top: CGFloat) {
        let window = KeyWindow.metrics
        if window.size.height - top > 100 { Self.keyboard = window.size.height - top }
        guard isOpen else { return }
        heard = true
        keyboardTop = min(top, window.size.height - window.insets.bottom)
        place()
    }

    func pick(_ kind: Kind) {
        guard kinds.contains(kind), focus != kind else { return }
        focus = kind
        place()
    }

    func type(_ text: String, in kind: Kind) {
        guard isOpen, drafts[kind] != text else { return }
        drafts[kind] = text
        note()
    }

    func enter(_ kind: Kind) -> Bool {
        guard isOpen, let word = draft(kind) else { return false }
        if isNew(word, in: kind) {
            wrote.insert(word)
            added[kind, default: []].append(word)
        }
        drafts[kind] = ""
        turns += 1
        note()
        return true
    }

    func back(_ kind: Kind) {
        guard isOpen, (drafts[kind] ?? "").isEmpty, added[kind]?.popLast() != nil else { return }
        note()
    }

    func finish() -> [(kind: Kind, words: [String])] {
        kinds.map { kind in
            var words = added[kind] ?? []
            if let word = draft(kind), isNew(word, in: kind) {
                wrote.insert(word)
                words.append(word)
            }
            return (kind, words)
        }
    }

    func close() {
        kinds = []
        focus = nil
        added = [:]
        pose = nil
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .seconds(0.5))
            guard let self, !isOpen else { return }
            wrote = []
        }
    }

    private func draft(_ kind: Kind) -> String? {
        let text = (drafts[kind] ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? nil : text
    }

    private func isNew(_ word: String, in kind: Kind) -> Bool {
        let key = word.lowercased()
        return key != own && added[kind]?.contains { $0.lowercased() == key } != true
    }

    private func note() {
        let now = kinds.contains { draft($0) != nil || added[$0]?.isEmpty == false }
        if filled != now { filled = now }
        place()
    }

    private func place() {
        let next = fitted()
        guard isOpen, next != pose else { return }
        withAnimation(move) { pose = next }
    }

    private func fitted() -> CardPose {
        let room = box.width - WordCards.sideLead - WordCards.sideTrail
        let rows = Self.order.map { kind -> Int? in
            guard kinds.contains(kind) else { return nil }
            let words = (added[kind] ?? []).map { WordTile.newWidth($0.capitalizedFirst) }
            return CardPose.rows(words + [EntryTile.width(drafts[kind] ?? "")], in: room)
        }
        return .fitting(rows, focus: focus.flatMap(Self.order.firstIndex) ?? 0,
                        floor: keyboardTop - box.minY - EntryKeys.height - 2 * EntryKeys.gap,
                        ceiling: KeyWindow.metrics.insets.top + Self.edge - box.minY, gap: CardPose.headGap)
    }
}

struct EntryKeys: View {
    let writer: CardWriter
    let onDone: () -> Void
    let onCancel: () -> Void

    static let height: CGFloat = 52
    static let gap: CGFloat = 12
    private static let done: CGFloat = 112

    var body: some View {
        HStack(spacing: 8) {
            Button(action: onDone) {
                face("Done", ink: writer.filled ? Accent.ink.glyph : .ink4, fill: writer.filled ? Accent.ink.fill : Theme.tile)
                    .frame(width: Self.done)
                    .animation(.strongEaseOut(0.15), value: writer.filled)
            }
            Button(action: onCancel) { face("Cancel", ink: .ink, fill: Theme.tile) }
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
    }

    private func face(_ title: String, ink: Color, fill: Color) -> some View {
        Text(title)
            .font(.system(size: 17, weight: .semibold))
            .tracking(-0.2)
            .foregroundStyle(ink)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background(fill, in: Theme.cardActionShape)
            .contentShape(Theme.cardActionShape)
    }
}

struct EntryTile: View {
    let writer: CardWriter
    let kind: CardWriter.Kind
    let tone: WordTone
    let onDone: () -> Void

    @Environment(\.pileCopy) private var copy

    private static let prompt = "Add word"

    static func width(_ draft: String) -> CGFloat { WordTile.newWidth(draft.isEmpty ? prompt : draft.capitalizedFirst) }

    var body: some View {
        let draft = writer.drafts[kind] ?? "", width = Self.width(draft)
        ZStack(alignment: .leading) {
            tone.dim
            TilePlus()
                .foregroundStyle(tone.ink(0))
                .offset(x: TilePlus.lead)
            WordField(text: draft, prompt: Self.prompt, tone: tone, focused: writer.focus == kind && !copy,
                      label: tone == .plain ? kind == .antonyms ? "Add an antonym" : "Add a synonym"
                          : kind == .antonyms ? "Add an opposite" : "Add a similar word",
                      onText: { writer.type($0, in: kind) },
                      onReturn: { if !writer.enter(kind) { onDone() } },
                      onBack: { writer.back(kind) },
                      onFocus: { writer.pick(kind) })
                .frame(width: width - WordTile.plusRoom, height: WordTile.height)
                .offset(x: WordTile.plusRoom)
        }
        .frame(width: width, height: WordTile.height, alignment: .leading)
        .clipShape(WordTile.shape)
        .contentShape(Rectangle())
        .onTapGesture { writer.pick(kind) }
        .keyframeAnimator(initialValue: 1.0, trigger: writer.turns) { tile, shown in
            tile.opacity(shown)
        } keyframes: { _ in
            MoveKeyframe(writer.focus == kind ? 0.0 : 1.0)
            LinearKeyframe(1.0, duration: 0.16, timingCurve: .easeOut)
        }
    }
}

struct WordField: UIViewRepresentable {
    let text: String
    let prompt: String
    let tone: WordTone
    let focused: Bool
    let label: String
    let onText: (String) -> Void
    let onReturn: () -> Void
    let onBack: () -> Void
    let onFocus: () -> Void

    final class Field: UITextField {
        var wanted = false
        var onBack: () -> Void = {}

        override func didMoveToWindow() {
            super.didMoveToWindow()
            takeFocus()
        }

        override func deleteBackward() {
            if text?.isEmpty ?? true { onBack() }
            super.deleteBackward()
        }

        func takeFocus() {
            if wanted, window != nil, !isFirstResponder { becomeFirstResponder() }
        }
    }

    final class Hand: NSObject, UITextFieldDelegate {
        var field: WordField
        private var first = FirstLetter()

        init(_ field: WordField) { self.field = field }

        @objc func changed(_ view: UITextField) {
            guard view.markedTextRange == nil else { return }
            let typed = String((view.text ?? "").prefix(TextLimit.relatedWord))
            let next = first.take(typed)
            if view.text != next.shown {
                let place = view.selectedTextRange
                view.text = next.shown
                view.selectedTextRange = place
            }
            field.onText(next.raw)
        }

        func clear(_ view: UITextField) {
            view.text = ""
            _ = first.take("")
        }

        func textFieldShouldReturn(_ view: UITextField) -> Bool {
            changed(view)
            field.onReturn()
            return false
        }

        func textFieldDidBeginEditing(_ view: UITextField) { field.onFocus() }
    }

    func makeCoordinator() -> Hand { Hand(self) }

    func makeUIView(context: Context) -> Field {
        let field = Field()
        let font = UIFont.systemFont(ofSize: WordTile.textSize, weight: .semibold)
        field.font = font
        field.textColor = UIColor(.ink)
        field.tintColor = UIColor(.ink)
        field.attributedPlaceholder = NSAttributedString(string: prompt, attributes: [
            .font: font, .foregroundColor: tone.quietInk.withAlphaComponent(0.62)
        ])
        field.autocapitalizationType = .none
        field.autocorrectionType = .no
        field.spellCheckingType = .no
        field.returnKeyType = .next
        field.accessibilityLabel = label
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.delegate = context.coordinator
        field.addTarget(context.coordinator, action: #selector(Hand.changed), for: .editingChanged)
        return field
    }

    func updateUIView(_ view: Field, context: Context) {
        context.coordinator.field = self
        view.onBack = onBack
        view.wanted = focused
        if text.isEmpty, view.markedTextRange == nil, view.text?.isEmpty == false { context.coordinator.clear(view) }
        if focused, !view.isFirstResponder { Task { @MainActor in view.takeFocus() } }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: Field, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions(by: CGSize(width: 100, height: WordTile.height))
    }
}

struct SetAside: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(on ? 0 : 1)
            .blur(radius: on && !reduceMotion ? Backdrop.blur : 0)
            .allowsHitTesting(!on)
            .accessibilityHidden(on)
            .animation(.strongEaseOut(0.3).delay(on ? 0 : 0.12), value: on)
    }
}

struct BehindEntry: ViewModifier {
    let on: Bool

    func body(content: Content) -> some View {
        content
            .backdropFaded(on ? 1 : 0)
            .allowsHitTesting(!on)
            .accessibilityHidden(on)
            .animation(.easeInOut(duration: on ? 0.45 : 0.5), value: on)
    }
}
