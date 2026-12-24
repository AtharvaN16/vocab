import SwiftUI

struct QuizCard: View {
    let question: QuizQuestion?
    let answered: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let size = Theme.cardDefinitionSize

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let question {
                sentence(question)
                    .transition(.opacity)
            } else {
                QuizSkeleton().transition(.opacity)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Theme.card, in: Theme.cardShape)
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: question?.id)
        .animation(reduceMotion ? nil : .spring(duration: 0.3, bounce: 0), value: answered)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    private func sentence(_ q: QuizQuestion) -> some View {
        let (before, after) = q.parts
        let gap: Text = answered
            ? Text(q.answer).foregroundStyle(Color(uiColor: .systemGreen)).fontWeight(.bold)
            : Text(Self.blank)
        return Text("\(Text(before))\(gap)\(Text(after))")
            .font(.system(size: Self.size, weight: .semibold))
            .tracking(Theme.definitionTracking)
            .foregroundStyle(.ink)
            .minimumScaleFactor(Theme.cardDefinitionMinScale)
    }

    private static var blank: Image {
        let width = (size * 3.4).rounded(), height = max(3, (size / 9).rounded())
        return Image(size: CGSize(width: width, height: height), label: Text("blank")) { ctx in
            ctx.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: width, height: height), cornerRadius: height / 2),
                     with: .color(.ink4))
        }
    }

    private var label: String {
        guard let question else { return "Making a question" }
        let (before, after) = question.parts
        return before + (answered ? question.answer : "blank") + after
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

    init(options: [String], answer: String, picked: String?) {
        let count = options.count
        guard let picked, let r = options.firstIndex(of: answer) else {
            places = (0..<count).map { Place(slot: $0) }
            return
        }
        let w = picked == answer ? nil : options.firstIndex(of: picked)
        var out = (0..<count).map { Place(slot: $0, shown: false) }
        let open = max(2, Self.slots - 1)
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
    let question: QuizQuestion?
    let meaning: String?
    let picked: String?
    let pick: (String) -> Void
    let next: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let rowHeight: CGFloat = 64
    static let gap: CGFloat = 10
    static let height = CGFloat(QuizRowPlan.slots) * rowHeight + CGFloat(QuizRowPlan.slots - 1) * gap
    private static let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
    private static let fontSize: CGFloat = 26
    private static let tracking: CGFloat = -0.4
    private static let inset: CGFloat = 22
    private static let meaningFont = Font.system(size: 20, weight: .semibold)
    @State private var width: CGFloat = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let question {
                let size = sharedSize(question.options)
                let plan = QuizRowPlan(options: question.options, answer: question.answer, picked: picked)
                ForEach(Array(question.options.enumerated()), id: \.element) { i, word in
                    row(word, answer: question.answer, place: plan.places[i], size: size)
                }
            } else {
                ForEach(0..<QuizRowPlan.slots, id: \.self) { i in
                    Self.shape.fill(Theme.control)
                        .frame(height: Self.rowHeight)
                        .offset(y: Self.top(i))
                }
                .accessibilityHidden(true)
            }
            nextKey
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .frame(height: Self.height, alignment: .top)
        .animation(.spring(duration: 0.3, bounce: 0), value: question?.id)
        .animation(reduceMotion ? .strongEaseOut(0.2) : .spring(duration: 0.3, bounce: 0), value: picked)
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new, let question else { return nil }
            return new == question.answer ? .success : .error
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .padding(.bottom, 8)
    }

    private static func top(_ slot: Int) -> CGFloat { CGFloat(slot) * (rowHeight + gap) }

    private static func span(_ n: Int) -> CGFloat { CGFloat(n) * rowHeight + CGFloat(n - 1) * gap }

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
        .opacity(on ? 1 : 0)
        .animation(.strongEaseOut(0.2), value: on)
        .allowsHitTesting(on)
        .accessibilityLabel("Next question")
        .accessibilityHidden(!on)
    }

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

    private func row(_ word: String, answer: String, place: QuizRowPlan.Place, size: CGFloat) -> some View {
        let state = picked.map { p in word == answer ? 1 : word == p ? -1 : 0 }
        let fill: Color = state == 1 ? Theme.quizRight : state == -1 ? Theme.quizWrong : Theme.control
        let ink: Color = state == 1 ? Theme.quizRightInk : state == -1 ? Theme.quizWrongInk : .ink
        let grown = state == 1 && place.span > 1
        return Button {
            if picked == nil { pick(word) } else { next() }
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                Text(word.capitalizedFirst)
                    .font(.system(size: size, weight: .bold))
                    .tracking(Self.tracking * size / Self.fontSize)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .frame(height: 32)
                if grown, let meaning {
                    Text(meaning)
                        .font(Self.meaningFont)
                        .foregroundStyle(Theme.quizMeaning)
                        .lineLimit(2)
                        .minimumScaleFactor(0.75)
                        .fixedSize(horizontal: false, vertical: true)
                        .transition(.identity)
                }
            }
            .padding(.horizontal, Self.inset)
            .padding(.top, 16)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .frame(height: Self.span(place.span))
            .background(fill, in: Self.shape)
            .clipShape(Self.shape)
            .contentShape(Self.shape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .opacity(place.shown ? 1 : 0)
        .blur(radius: place.shown || reduceMotion ? 0 : 8)
        .animation(.strongEaseOut(0.2), value: place.shown)
        .allowsHitTesting(place.shown)
        .offset(y: Self.top(place.slot))
        .accessibilityHidden(!place.shown)
        .accessibilityLabel(word)
        .accessibilityValue(state == 1 ? "Right answer" + (grown ? ", " + (meaning ?? "") : "") : state == -1 ? "Your answer, wrong" : "")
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
            .modifier(ArrivesOnAppear(delay: 0.08, enabled: true))
            HStack(spacing: 0) {
                stat("checkmark", "Right", right)
                stat("xmark", "Missed", results.count - right)
                stat("flame.fill", "Best run", bestRun)
            }
            .modifier(ArrivesOnAppear(delay: 0.14, enabled: true))
            ScrollView {
                LazyVStack(spacing: 8) {
                    ForEach(Array(results.enumerated()), id: \.offset) { _, r in item(r) }
                }
                .padding(.bottom, 28)
            }
            .scrollIndicators(.hidden)
            .mask(BottomFade())
            .modifier(ArrivesOnAppear(delay: 0.2, enabled: true))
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
    private static let rowHeight: CGFloat = 52
    private static let trailing: CGFloat = 22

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
        Text("Study")
            .font(Theme.pillFont)
            .foregroundStyle(.ink)
            .padding(.horizontal, 24)
            .frame(height: 48)
            .background(Theme.control, in: Capsule())
            .contentShape(Capsule())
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
            Text(title)
                .font(Self.font)
                .foregroundStyle(bright ? Color.ink : Color.ink4)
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
