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
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: question?.id)
        .animation(reduceMotion ? nil : .smooth(duration: 0.3), value: answered)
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
    @State private var dim = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach([0.92, 0.8, 0.55], id: \.self) { f in
                GeometryReader { g in
                    Capsule().fill(Color.ink.opacity(0.08)).frame(width: g.size.width * f)
                }
                .frame(height: 26)
            }
        }
        .opacity(dim ? 0.45 : 1)
        .task {
            guard !reduceMotion else { return }
            while !Task.isCancelled {
                withAnimation(.easeInOut(duration: 0.7)) { dim.toggle() }
                try? await Task.sleep(for: .seconds(0.7))
            }
        }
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
        .animation(.smooth(duration: 0.3), value: question?.id)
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

struct StudySheet: Identifiable, Equatable {
    let id = UUID()
    let scope: DeckScope
    var needsKey = false
    var shown = true
    var hazy = false
}

struct StudySheetOverlay: View {
    let sheet: StudySheet
    let close: () -> Void
    let cards: () -> Void
    let quiz: () -> Void
    let addKey: () -> Void
    @State private var appeared = false
    @AppStorage("accent") private var accentRaw = Accent.ink.rawValue
    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var visible: Bool { appeared && sheet.shown }
    private static let inset: CGFloat = 8
    private static let shape = RoundedRectangle(cornerRadius: 32, style: .continuous)
    private static let tileShape = RoundedRectangle(cornerRadius: 24, style: .continuous)

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                if visible {
                    (pageCover == nil ? Theme.page.opacity(Backdrop.fog) : Color.clear)
                        .contentShape(Rectangle())
                        .onTapGesture(perform: close)
                        .accessibilityHidden(true)
                        .transition(.opacity)
                    card(bottom: max(8, geo.safeAreaInsets.bottom - Self.inset))
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            .ignoresSafeArea(.container, edges: .bottom)
        }
        .animation(visible ? .drawerOpen : .drawerClose, value: visible)
        .onAppear { appeared = true }
        .onChange(of: visible, initial: true) { _, v in
            withAnimation(v ? .drawerOpen : .drawerClose) { pageCover?(v ? .standard : nil) }
        }
    }

    private func card(bottom: CGFloat) -> some View {
        Group {
            if sheet.needsKey { needsKey.transition(.blurReplace) } else { choices.transition(.blurReplace) }
        }
        .animation(.smooth(duration: 0.3), value: sheet.needsKey)
        .padding([.top, .horizontal], 8)
        .padding(.bottom, bottom)
        .background {
            Self.shape.fill(Theme.sheet)
                .shadow(color: .black.opacity(0.18), radius: 24, y: 8)
        }
        .padding(Self.inset)
        .overlay { Theme.page.opacity(sheet.hazy ? Backdrop.fog : 0).allowsHitTesting(false) }
        .blur(radius: sheet.hazy && !reduceMotion ? Backdrop.Depth.hazy.blur : 0)
        .animation(.strongEaseOut(0.35), value: sheet.hazy)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityHidden(sheet.hazy)
    }

    private var choices: some View {
        VStack(spacing: 18) {
            Text("Study \(sheet.scope.title)")
                .font(.headline).foregroundStyle(.ink)
                .lineLimit(1)
                .padding(.top, 10)
                .padding(.horizontal, 8)
            HStack(spacing: 10) {
                tile("rectangle.on.rectangle", "Flashcards", action: cards)
                tile("square.grid.2x2", "Quiz", action: quiz)
            }
        }
    }

    private func tile(_ symbol: String, _ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 28, weight: .medium))
                    .frame(height: 34)
                Text(title).font(.system(size: 18, weight: .semibold))
            }
            .foregroundStyle(.ink)
            .frame(maxWidth: .infinity)
            .frame(height: 132)
            .background(Theme.row, in: Self.tileShape)
            .contentShape(Self.tileShape)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
    }

    private var needsKey: some View {
        let accent = Accent(rawValue: accentRaw) ?? .ink
        return VStack(spacing: 18) {
            VStack(spacing: 6) {
                Text("Quizzes need AI").font(.headline).foregroundStyle(.ink)
                Text("Add your own AI key in Settings to make quizzes from your words.")
                    .font(.subheadline).foregroundStyle(.ink3)
            }
            .multilineTextAlignment(.center)
            .padding(.top, 10)
            .padding(.horizontal, 8)
            HStack(spacing: 10) {
                Button(action: close) {
                    Text("Not now")
                        .font(.headline).foregroundStyle(.ink)
                        .frame(maxWidth: .infinity).frame(height: 52)
                        .background(Theme.control, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
                Button(action: addKey) {
                    Text("Add key")
                        .font(.headline).foregroundStyle(accent.glyph)
                        .frame(maxWidth: .infinity).frame(height: 52)
                        .background(accent.fill, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle())
            }
        }
    }
}

struct StudyQuizHost: ViewModifier {
    let sheet: StudySheet?
    let feed: QuizFeed
    let close: () -> Void
    let cards: (DeckScope) -> Void
    let quiz: (DeckScope) -> Void
    let addKey: () -> Void
    let dropFailed: () -> Void
    let problem: (String) -> Void

    func body(content: Content) -> some View {
        content
            .pageOverlay(item: sheet) { sheet in
                StudySheetOverlay(sheet: sheet, close: close,
                                  cards: { cards(sheet.scope) },
                                  quiz: { quiz(sheet.scope) },
                                  addKey: addKey)
            }
            .onChange(of: feed.failed.count) { _, _ in dropFailed() }
            .onChange(of: feed.problem) { _, message in
                if let message { problem(message) }
            }
    }
}
