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
        .padding(32)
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

struct QuizTiles: View {
    let question: QuizQuestion?
    let picked: String?
    let pick: (String) -> Void
    let next: () -> Void

    private static let shape = RoundedRectangle(cornerRadius: 22, style: .continuous)
    private static let columns = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
    private static let fontSize: CGFloat = 26
    private static let tracking: CGFloat = -0.4
    @State private var gridWidth: CGFloat = 0

    var body: some View {
        LazyVGrid(columns: Self.columns, spacing: 12) {
            if let question {
                let size = sharedSize(question.options)
                ForEach(question.options, id: \.self) { tile($0, answer: question.answer, size: size) }
            } else {
                ForEach(0..<4, id: \.self) { _ in
                    Self.shape.fill(Theme.card.opacity(0.5)).frame(height: 104)
                }
            }
        }
        .animation(.spring(duration: 0.3, bounce: 0), value: question?.id)
        .animation(.smooth(duration: 0.25), value: picked)
        .sensoryFeedback(trigger: picked) { _, new in
            guard let new, let question else { return nil }
            return new == question.answer ? .success : .error
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
        .padding(.bottom, 8)
    }

    private func sharedSize(_ options: [String]) -> CGFloat {
        guard gridWidth > 0 else { return Self.fontSize }
        let room = (gridWidth - 12) / 2 - 24
        let font = UIFont.systemFont(ofSize: Self.fontSize, weight: .bold)
        let widest = options.map {
            ($0.capitalizedFirst as NSString).size(withAttributes: [.font: font, .kern: Self.tracking]).width
        }.max() ?? 0
        guard widest > room else { return Self.fontSize }
        return max(Self.fontSize * 0.6, Self.fontSize * room / widest)
    }

    private func tile(_ word: String, answer: String, size: CGFloat) -> some View {
        let state = picked.map { p in word == answer ? 1 : word == p ? -1 : 0 }
        let tint: UIColor? = state == 1 ? .systemGreen : state == -1 ? .systemRed : nil
        let fill: Color = tint.map { Theme.solidTint($0, opacity: 0.14) } ?? Theme.card.opacity(state == 0 ? 0.5 : 1)
        let ink: Color = tint.map { Color(uiColor: $0) } ?? (state == 0 ? .ink4 : .ink)
        return Button {
            if picked == nil { pick(word) } else { next() }
        } label: {
            Text(word.capitalizedFirst)
                .font(.system(size: size, weight: .bold))
                .tracking(Self.tracking * size / Self.fontSize)
                .foregroundStyle(ink)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 12)
                .frame(maxWidth: .infinity, minHeight: 104)
                .background(fill, in: Self.shape)
                .contentShape(Self.shape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .accessibilityLabel(word)
        .accessibilityValue(state == 1 ? "Right answer" : state == -1 ? "Your answer, wrong" : "")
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
            .padding(.horizontal, 28)
            .frame(height: 64)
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
