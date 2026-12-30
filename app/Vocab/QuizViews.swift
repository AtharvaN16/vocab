import SwiftUI

struct QuizCard: View {
    let question: QuizQuestion?
    let answered: Bool
    let width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let padding: CGFloat = 24
    private static let sizes: [CGFloat] = [30, 28, 26, 24, 22, 20, 18]

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let question {
                ViewThatFits(in: .vertical) {
                    ForEach(Self.sizes, id: \.self) {
                        QuizSentence(question: question, answered: answered, size: $0, width: width - Self.padding * 2)
                    }
                }
                .transition(.opacity)
            } else {
                QuizSkeleton().transition(.opacity)
            }
        }
        .padding(Self.padding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.card, in: Theme.cardShape)
        .animation(reduceMotion ? nil : QuizMotion.move, value: question?.id)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private var label: String {
        guard let question else { return "Making a question" }
        let (before, after) = question.parts
        guard question.sentence.contains(QuizQuestion.blank) else { return before }
        return before + (answered ? question.answer : "blank") + after
    }
}

struct QuizSentence: View {
    let question: QuizQuestion
    let answered: Bool
    let size: CGFloat
    let width: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let boxWidth: CGFloat = 5
    private static let focusBlur: CGFloat = 9

    var body: some View {
        let (before, after) = question.parts
        let word = before.isEmpty ? question.answer.capitalizedFirst : question.answer
        let column = max(1, width)
        let natural = Self.width(of: word, size: size)
        let full = min(natural, column)
        let box = min(Self.boxWidth * size, column)
        let gap = Text(Image(size: CGSize(width: max(box, full), height: 1), label: Text(verbatim: "")) { _ in })
            .customAttribute(QuizGap())
        let blank = question.sentence.contains(QuizQuestion.blank)
        (blank ? Text("\(Text(verbatim: before))\(gap)\(Text(verbatim: after))") : Text(verbatim: before))
            .font(.system(size: size, weight: .semibold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink)
            .textRenderer(QuizBlank(elapsed: answered && blank ? QuizBlank.length : 0, size: size, box: box, full: full,
                                    still: reduceMotion))
            .animation(.linear(duration: QuizBlank.length), value: answered)
            .overlayPreferenceValue(Text.LayoutKey.self) { layouts in
                GeometryReader { proxy in
                    if blank, let at = Self.gapOrigin(layouts, in: proxy) {
                        filled(word, scale: full / natural, at: at)
                    }
                }
            }
    }

    private func filled(_ word: String, scale: CGFloat, at: CGPoint) -> some View {
        Text(verbatim: word)
            .font(.system(size: size, weight: .bold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(Theme.quizAnswer)
            .fixedSize()
            .scaleEffect(scale, anchor: UnitPoint(x: 0, y: 0.8))
            .animation(.smoothStep(0.24)) { $0.opacity(answered ? 1 : 0) }
            .animation(.strongEaseOut(0.42)) { $0.blur(radius: answered || reduceMotion ? 0 : Self.focusBlur) }
            .alignmentGuide(.top) { $0[.firstTextBaseline] }
            .frame(width: 0, height: 0, alignment: .topLeading)
            .offset(x: at.x, y: at.y)
    }

    private static func gapOrigin(_ layouts: Text.LayoutKey.Value, in proxy: GeometryProxy) -> CGPoint? {
        for anchored in layouts {
            let origin = proxy[anchored.origin]
            for line in anchored.layout {
                for run in line where run[QuizGap.self] != nil {
                    return CGPoint(x: origin.x + run.typographicBounds.rect.minX, y: origin.y + line.typographicBounds.origin.y)
                }
            }
        }
        return nil
    }

    static func width(of word: String, size: CGFloat) -> CGFloat {
        (word as NSString).size(withAttributes: [.font: UIFont.systemFont(ofSize: size, weight: .bold),
                                                 .kern: Theme.definitionTracking]).width.rounded(.up)
    }
}

nonisolated struct QuizGap: TextAttribute {}

nonisolated struct QuizBlank: TextRenderer {
    static let length: Double = 0.6
    static let read: Double = 1
    static let answered = (Theme.ink3Grey - Theme.cardGrey) / (Theme.inkGrey - Theme.cardGrey)

    var elapsed: Double
    let size: CGFloat
    let box: CGFloat
    let full: CGFloat
    let still: Bool

    var animatableData: Double {
        get { elapsed }
        set { elapsed = newValue }
    }

    static func closed(at elapsed: Double) -> Double {
        guard elapsed > 0 else { return 0 }
        let w = 2 * Double.pi / 0.3
        return 1 - (1 + w * elapsed) * exp(-w * elapsed)
    }

    static func dim(at elapsed: Double) -> Double {
        read + (answered - read) * OpeningCurve.smooth(elapsed, 0, 0.4)
    }

    func width(at elapsed: Double) -> CGFloat {
        box + (full - box) * (still ? (elapsed > 0 ? 1 : 0) : Self.closed(at: elapsed))
    }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        let wide = width(at: elapsed)
        let gone = UnitCurve.strongEaseOut.value(at: min(1, max(0, elapsed / 0.2)))
        var text = context
        text.opacity = Self.dim(at: elapsed)
        for line in layout {
            var shift: CGFloat = 0
            for run in line {
                guard run[QuizGap.self] != nil else {
                    var moved = text
                    moved.translateBy(x: shift, y: 0)
                    moved.draw(run)
                    continue
                }
                let slot = run.typographicBounds.rect
                shift = wide - slot.width
                guard gone < 1 else { continue }
                var fading = context
                fading.opacity = 1 - gone
                let shape = CGRect(x: slot.minX, y: line.typographicBounds.origin.y - size * 0.853, width: wide, height: size * 1.033)
                fading.fill(Path(roundedRect: shape, cornerRadius: size * 0.3, style: .continuous), with: .color(Theme.grey(Theme.controlGrey)))
            }
        }
    }
}

private struct QuizSkeleton: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach([0.92, 0.8, 0.55], id: \.self) { f in
                GeometryReader { g in
                    Capsule().fill(Color.ink.opacity(0.08)).frame(width: g.size.width * f)
                }
                .frame(height: 26)
            }
        }
        .workingPulse()
        .accessibilityHidden(true)
    }
}

struct QuizRowPlan: Equatable {
    struct Place: Equatable {
        var slot: Int
        var span = 1
        var shown = true
    }

    static let slots = 4
    let places: [Place]

    init(options: [String], answer: String, picked: String?, grows: Bool = true) {
        let count = options.count
        guard let picked, let r = options.firstIndex(of: answer) else {
            places = (0..<count).map { Place(slot: $0) }
            return
        }
        let w = picked == answer ? nil : options.firstIndex(of: picked)
        var out = (0..<count).map { Place(slot: $0, shown: false) }
        let open = max(2, Self.slots - 1)
        guard grows else {
            let rows = [r, w].compactMap(\.self).sorted()
            for (n, row) in rows.enumerated() { out[row] = Place(slot: min(row, open - rows.count + n)) }
            places = out
            return
        }
        if let w {
            let low = Self.cost(r: r, span: 0, w: w, wSlot: open - 1)
            let high = Self.cost(r: r, span: open - 2, w: w, wSlot: 0)
            if low <= high {
                out[r] = Place(slot: 0, span: open - 1)
                out[w] = Place(slot: open - 1)
            } else {
                out[w] = Place(slot: 0)
                out[r] = Place(slot: 1, span: open - 1)
            }
        } else {
            out[r] = Place(slot: min(r, open - 2), span: 2)
        }
        places = out
    }

    private static func cost(r: Int, span start: Int, w: Int, wSlot: Int) -> Int {
        let end = start + 1
        let rCost = r < start ? start - r : r > end ? r - end : 0
        return rCost + abs(w - wSlot)
    }
}

struct QuizTiles: View {
    let page: String
    let question: QuizQuestion?
    let meaning: String?
    let picked: String?
    let pick: (String) -> Void
    let next: () -> Void
    let tap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let rowHeight: CGFloat = 64
    static let gap: CGFloat = 10
    static let height = CGFloat(QuizRowPlan.slots) * rowHeight + CGFloat(QuizRowPlan.slots - 1) * gap

    var body: some View {
        ZStack(alignment: .topLeading) {
            QuizRows(question: question, meaning: meaning, picked: picked, pick: pick, tap: tap)
                .id(page)
                .transition(QuizSwap.page(delay: 0.05, reduce: reduceMotion))
            nextKey.zIndex(1)
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: Self.height, alignment: .top)
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new, let question else { return nil }
            return new == question.answer ? .success : .error
        }
        .padding(.bottom, 8)
    }

    static func top(_ slot: Int) -> CGFloat { CGFloat(slot) * (rowHeight + gap) }

    private var nextKey: some View {
        let on = picked != nil
        return Button(action: next) {
            CircleKey(inked: 1) {
                Image(systemName: "arrow.right")
                    .font(.system(size: 18, weight: Theme.glyphWeight))
            }
        }
        .buttonStyle(PressStyle())
        .frame(maxWidth: .infinity, alignment: .trailing)
        .offset(y: Self.top(QuizRowPlan.slots - 1) + (Self.rowHeight - Theme.headerKey) / 2)
        .animation(on ? QuizMotion.come(0.11) : QuizMotion.leave) {
            $0.opacity(on ? 1 : 0).blur(radius: on || reduceMotion ? 0 : QuizMotion.blur)
        }
        .allowsHitTesting(on)
        .accessibilityLabel("Next question")
        .accessibilityHidden(!on)
    }
}

private struct QuizRows: View {
    let question: QuizQuestion?
    let meaning: String?
    let picked: String?
    let pick: (String) -> Void
    let tap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
    private static let fontSize: CGFloat = 26
    private static let tracking: CGFloat = -0.4
    private static let inset: CGFloat = 22
    private static let meaningFont = Font.system(size: 20, weight: .semibold)
    @State private var width: CGFloat = 0
    @State private var armed = false

    private struct Slot: Identifiable {
        let id: String
        let index: Int
        let word: String
    }

    private static func slots(_ q: QuizQuestion) -> [Slot] {
        q.options.enumerated().map { Slot(id: "\(q.id)|\($0.element)", index: $0.offset, word: $0.element) }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let question {
                let size = sharedSize(question.options)
                let plan = QuizRowPlan(options: question.options, answer: question.answer, picked: picked,
                                       grows: note(question) != nil)
                ForEach(Self.slots(question)) { slot in
                    let place = plan.places[slot.index]
                    row(slot.word, answer: question.answer, note: note(question), place: place, size: size)
                        .zIndex(place.shown ? 1 : 0)
                        .transition(QuizSwap(delay: 0, reduce: reduceMotion))
                }
            } else {
                ForEach(0..<QuizRowPlan.slots, id: \.self) { i in
                    Self.shape.fill(Theme.control)
                        .frame(height: QuizTiles.rowHeight)
                        .offset(y: QuizTiles.top(i))
                        .transition(QuizSwap(delay: 0, reduce: reduceMotion))
                }
                .accessibilityHidden(true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: QuizTiles.height, alignment: .top)
        .animation(reduceMotion ? nil : QuizMotion.move, value: question?.id)
        .animation(reduceMotion ? nil : QuizMotion.move, value: picked)
        .task(id: question?.id) {
            armed = false
            guard (try? await Task.sleep(for: .seconds(QuizMotion.settle))) != nil else { return }
            armed = true
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func note(_ q: QuizQuestion) -> String? {
        q.asksMeaning == true ? q.example?.capitalizedFirst : meaning.map(Self.firstClause)
    }

    private static func firstClause(_ meaning: String) -> String {
        let head = meaning.split(separator: ";", maxSplits: 1).first.map(String.init) ?? meaning
        let trimmed = head.trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? meaning : trimmed
    }

    private static func span(_ n: Int) -> CGFloat { CGFloat(n) * QuizTiles.rowHeight + CGFloat(n - 1) * QuizTiles.gap }

    private func sharedSize(_ options: [String]) -> CGFloat {
        guard width > 0 else { return Self.fontSize }
        let room = width - Self.inset * 2
        let font = UIFont.systemFont(ofSize: Self.fontSize, weight: .bold)
        let widest = options.map {
            ($0.capitalizedFirst as NSString).size(withAttributes: [.font: font, .kern: Self.tracking]).width
        }.max() ?? 0
        guard widest > room else { return Self.fontSize }
        return max(Self.fontSize * 0.6, Self.fontSize * room / widest)
    }

    private var noteArrival: AnyTransition {
        let fade = AnyTransition.opacity.animation(.smoothStep(0.18).delay(0.05))
        guard !reduceMotion else { return fade }
        return .asymmetric(insertion: fade.combined(with: AnyTransition.modifier(active: _BlurEffect(radius: 5, opaque: false),
                                                                                 identity: _BlurEffect(radius: 0, opaque: false))
                                .animation(.strongEaseOut(0.26).delay(0.05))),
                           removal: .identity)
    }

    private func row(_ word: String, answer: String, note: String?, place: QuizRowPlan.Place, size: CGFloat) -> some View {
        let state = picked.map { p in word == answer ? 1 : word == p ? -1 : 0 }
        let fill: Color = state == 1 ? Theme.quizRight : state == -1 ? Theme.quizWrong : Theme.control
        let ink: Color = state == 1 ? Theme.quizRightInk : state == -1 ? Theme.quizWrongInk : .ink
        let grown = state == 1 && place.span > 1
        return Button {
            if picked == nil {
                if armed { pick(word) }
            } else {
                tap()
            }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text(word.capitalizedFirst)
                    .font(.system(size: size, weight: .bold))
                    .tracking(Self.tracking * size / Self.fontSize)
                    .animation(QuizMotion.verdict) { $0.foregroundStyle(ink) }
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: 32)
                if grown, let note {
                    Text(note)
                        .font(Self.meaningFont)
                        .foregroundStyle(Theme.quizMeaning)
                        .lineLimit(3)
                        .minimumScaleFactor(0.75)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(noteArrival)
                }
            }
            .padding(.horizontal, Self.inset)
            .padding(.top, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frame(height: Self.span(place.span))
            .background { Self.shape.animation(QuizMotion.verdict) { $0.foregroundStyle(fill) } }
            .clipShape(Self.shape)
            .contentShape(Self.shape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .animation(QuizMotion.leave) {
            $0.opacity(place.shown ? 1 : 0).blur(radius: place.shown || reduceMotion ? 0 : 8)
        }
        .allowsHitTesting(place.shown)
        .offset(y: QuizTiles.top(place.slot))
        .accessibilityHidden(!place.shown)
        .accessibilityLabel(word)
        .accessibilityValue(state == 1 ? "Right answer" + (grown ? ", " + (note ?? "") : "") : state == -1 ? "Your answer, wrong" : "")
    }
}

struct QuizResult: Equatable {
    let word: String
    let right: Bool
}

struct QuizResultsCard: View {
    let results: [QuizResult]

    private static let rowShape = RoundedRectangle(cornerRadius: 18, style: .continuous)

    private var right: Int { results.filter(\.right).count }

    private var bestRun: Int {
        var best = 0, run = 0
        for r in results {
            run = r.right ? run + 1 : 0
            best = max(best, run)
        }
        return best
    }

    var body: some View {
        VStack(spacing: 22) {
            HStack(spacing: 10) {
                Image(systemName: "trophy.fill").font(.system(size: 22, weight: Theme.glyphWeight))
                Text("Quiz done").font(.system(size: 26, weight: Theme.titleWeight))
            }
            .foregroundStyle(.ink)
            .accessibilityElement(children: .combine)
            .modifier(QuizArrives(delay: 0.04))
            HStack(spacing: 0) {
                stat("checkmark", "Right", right)
                stat("xmark", "Missed", results.count - right)
                stat("flame.fill", "Best run", bestRun)
            }
            .modifier(QuizArrives(delay: 0.07))
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(results.enumerated()), id: \.offset) { _, r in item(r) }
                }
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .mask(BottomFade())
            .modifier(QuizArrives(delay: 0.1))
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }

    private func stat(_ glyph: String, _ label: String, _ n: Int) -> some View {
        VStack(spacing: 4) {
            HStack(spacing: 5) {
                Image(systemName: glyph).font(.system(size: 11, weight: Theme.glyphWeight))
                Text(label).font(.system(size: 12, weight: .bold))
            }
            .foregroundStyle(.ink3)
            Text(n.formatted())
                .font(.system(size: 30, weight: Theme.titleWeight).monospacedDigit())
                .foregroundStyle(.ink)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label), \(n)")
    }

    private func item(_ r: QuizResult) -> some View {
        HStack(spacing: 12) {
            Text(r.word.capitalizedFirst)
                .font(.system(size: 20, weight: .bold))
                .tracking(-0.3)
                .foregroundStyle(.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            Image(systemName: r.right ? "checkmark" : "xmark")
                .font(.system(size: 17, weight: Theme.glyphWeight))
                .foregroundStyle(r.right ? Theme.quizRightInk : Theme.quizWrongInk)
        }
        .padding(.horizontal, 20)
        .frame(height: 56)
        .background(Theme.control, in: Self.rowShape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(r.word.capitalizedFirst), \(r.right ? "right" : "missed")")
    }
}

struct StudyFan: Identifiable, Equatable {
    let id = UUID()
    let scope: DeckScope
    let anchor: CGRect
    let last: StudyMode
    let due: Int
    var shown = true
    var hazy = false
    var hovered: StudyMode?
    var picked: StudyMode?
}

struct StudyFanOverlay: View {
    let fan: StudyFan
    let close: () -> Void
    let pick: (StudyMode) -> Void
    let frames: ([StudyMode: CGRect]) -> Void
    @State private var appeared = false
    @State private var rowFrames: [StudyMode: CGRect] = [:]
    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var visible: Bool { appeared && fan.shown }
    private var choosing: Bool { visible && !fan.hazy }
    private static let rows: [(mode: StudyMode, title: String)] = [(.cards, "Flashcards"), (.quiz, "Quiz")]
    private static let font = Font.system(size: 22, weight: .semibold)
    private static let countFont = Font.system(size: 17).monospacedDigit()
    private static let rowHeight: CGFloat = 52
    private static let trailing: CGFloat = 20

    var body: some View {
        GeometryReader { geo in
            let box = geo.frame(in: .global)
            ZStack(alignment: .topLeading) {
                if visible {
                    StandInFog()
                        .contentShape(Rectangle())
                        .onTapGesture(perform: close)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                }
                studyStandIn
                    .position(x: fan.anchor.midX - box.minX, y: fan.anchor.midY - box.minY)
                    .opacity(choosing ? 1 : 0)
                    .animation(.strongEaseOut(choosing ? 0.2 : 0.18), value: choosing)
                column
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, max(0, box.maxX - fan.anchor.maxX - Self.trailing))
                    .padding(.bottom, max(0, box.maxY - fan.anchor.minY + 8))
            }
        }
        .ignoresSafeArea()
        .animation(.strongEaseOut(0.35), value: visible)
        .onAppear { appeared = true }
        .onChange(of: visible, initial: true) { _, v in
            withAnimation(.strongEaseOut(0.35)) { pageCover?(v ? .standard : nil) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var studyStandIn: some View {
        PracticeKey()
            .foregroundStyle(.ink)
            .onTapGesture(perform: close)
            .allowsHitTesting(choosing)
            .accessibilityLabel("Close")
            .accessibilityAddTraits(.isButton)
    }

    private var column: some View {
        VStack(alignment: .trailing, spacing: 0) {
            ForEach(Array(Self.rows.enumerated()), id: \.offset) { i, row in
                item(row.mode, row.title, order: Self.rows.count - 1 - i)
            }
        }
        .allowsHitTesting(choosing && fan.picked == nil)
    }

    private func item(_ mode: StudyMode, _ title: String, order: Int) -> some View {
        let on = choosing && (fan.picked == nil || fan.picked == mode)
        let lit = fan.hovered == mode
        let bright = lit || fan.picked == mode || (fan.hovered == nil && fan.picked == nil && fan.last == mode)
        let shown = on || reduceMotion
        return Button { pick(mode) } label: {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(fan.due.formatted())
                    .font(Self.countFont)
                    .foregroundStyle(bright ? Color.ink3 : Color.ink5)
                Text(title)
                    .font(Self.font)
                    .foregroundStyle(bright ? Color.ink : Color.ink4)
            }
            .animation(.linear(duration: 0.12), value: bright)
            .lineLimit(1)
            .padding(.trailing, Self.trailing)
            .padding(.leading, 40)
            .frame(height: Self.rowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .offset(x: lit ? -6 : 0)
        .animation(.spring(duration: 0.2, bounce: 0), value: lit)
        .opacity(on ? 1 : 0)
        .blur(radius: shown ? 0 : 6)
        .offset(y: shown ? 0 : 12)
        .animation(on ? .spring(duration: 0.35, bounce: 0).delay(Double(order) * 0.045)
                      : .easeOut(duration: fan.picked == nil ? 0.18 : 0.12), value: on)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { r in
            rowFrames[mode] = r
            frames(rowFrames)
        }
        .accessibilityLabel("\(title), \(fan.due) due")
        .accessibilityAddTraits(fan.last == mode ? .isSelected : [])
    }
}

struct StudyFanHost: ViewModifier {
    let fan: StudyFan?
    let feed: QuizFeed
    let close: () -> Void
    let pick: (StudyMode) -> Void
    let frames: ([StudyMode: CGRect]) -> Void
    let dropFailed: () -> Void
    let problem: (String) -> Void

    func body(content: Content) -> some View {
        content
            .pageOverlay(item: fan) { fan in
                StudyFanOverlay(fan: fan, close: close, pick: pick, frames: frames)
            }
            .onChange(of: feed.failed.count) { _, _ in dropFailed() }
            .onChange(of: feed.problem) { _, message in
                if let message { problem(message) }
            }
    }
}
