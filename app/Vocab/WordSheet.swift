import SwiftUI
import SwiftData

struct WordSheet: View {
    let pick: SearchPick
    var onAsk: ((String) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query private var saved: [Word]
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    @State private var senses: [Sense] = []
    @State private var details: WordDetails?
    @State private var headword: String
    @State private var loading = true
    @State private var error: String?
    @State private var adds = 0

    private var isSaved: Bool { saved.contains { $0.text.lowercased() == headword.lowercased() } }

    init(pick: SearchPick, onAsk: ((String) -> Void)? = nil) {
        self.pick = pick
        self.onAsk = onAsk
        _headword = State(initialValue: pick.text)
    }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 14) {
                        Text(headword)
                            .font(Theme.wordFont)
                            .lineLimit(2)
                            .minimumScaleFactor(0.5)
                            .contentTransition(.opacity)
                        Button { Speaker.say(headword) } label: {
                            Image(systemName: "speaker.wave.2")
                                .font(.system(size: 16, weight: .semibold))
                                .frame(width: 44, height: 44)
                                .background(Theme.control, in: Circle())
                        }
                        .buttonStyle(PressStyle())
                        .accessibilityLabel("Pronounce \(headword)")
                        Spacer(minLength: 0)
                    }

                    if let note = pick.note {
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            AISparkle(size: 15, muted: true)
                                .alignmentGuide(.firstTextBaseline) { $0.height * 0.88 }
                            Text(note)
                        }
                        .font(.callout)
                        .foregroundStyle(.ink3)
                        .padding(14)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Theme.card, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }

                    if loading {
                        ProgressView().frame(maxWidth: .infinity, alignment: .leading)
                    } else if let error {
                        Text(error).font(.callout).foregroundStyle(.ink3)
                    }
                    ForEach(Array(senses.prefix(3).enumerated()), id: \.offset) { _, s in SenseView(sense: s) }
                    if !senses.isEmpty {
                        Text("From Wiktionary · CC BY-SA 4.0")
                            .font(.footnote.weight(.medium))
                            .foregroundStyle(.ink4)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
                .animation(.strongEaseOut(0.2), value: loading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .sheetEdgeFade { SheetHeader() }

            actions
                .padding(.horizontal, 16)
                .padding(.top, 8)
        }
        .sensoryFeedback(.success, trigger: adds)
        .task(id: pick.text) { await load() }
    }

    private var actions: some View {
        HStack(spacing: 10) {
            if pick.note == nil, let onAsk {
                Button {
                    dismiss()
                    onAsk("How do I use “\(headword)” well, and what are its closest alternatives?")
                } label: {
                    Label { Text("Ask about it") } icon: { AISparkle(size: 20) }
                        .font(.headline)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Theme.control, in: Capsule())
                }
                .buttonStyle(PressStyle())
            }

            if isSaved {
                Label("Saved", systemImage: "checkmark")
                    .font(.headline)
                    .foregroundStyle(.ink3)
                    .frame(maxWidth: .infinity)
                    .frame(height: 52)
                    .background(Theme.control, in: Capsule())
                    .transition(.opacity)
            } else {
                Menu {
                    Button("Just add") { add(to: nil) }
                    ForEach(collections) { c in
                        Button("Add to \(c.name)") { add(to: c) }
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                        .font(.headline)
                        .foregroundStyle(senses.isEmpty ? Color.ink4 : Theme.page)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(senses.isEmpty ? Theme.control : Color.ink, in: Capsule())
                } primaryAction: {
                    add(to: nil)
                }
                .disabled(senses.isEmpty)
            }
        }
        .animation(.strongEaseOut(0.2), value: isSaved)
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let entry = try await Wiktionary.resolve(pick.text)
            withAnimation(.strongEaseOut(0.2)) { headword = entry.headword }
            senses = entry.senses
            details = entry.details
        } catch { self.error = "“\(pick.text)” isn’t in Wiktionary, so it can’t be added yet." }
        loading = false
    }

    private func add(to collection: WordCollection?) {
        guard !senses.isEmpty, !isSaved else { return }
        let word = Word(text: headword, senses: senses)
        word.details = details
        context.insert(word)
        if let collection { word.collections.append(collection) }
        try? context.save()
        adds += 1
    }
}

struct SearchWordStage: View {
    let pick: SearchPick
    let onAsk: (String) -> Void
    let onDone: () -> Void
    var onSaved: () -> Void = {}
    var onAdded: (Word) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Query private var saved: [Word]
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    @State private var job: GenerateJob
    @State private var senses: [Sense] = []
    @State private var details: WordDetails?
    @State private var headword: String
    @State private var exit: StageExit?
    @State private var wasSaved = false
    @State private var adds = 0

    init(pick: SearchPick, onAsk: @escaping (String) -> Void, onDone: @escaping () -> Void,
         onSaved: @escaping () -> Void = {}, onAdded: @escaping (Word) -> Void = { _ in }) {
        self.onAdded = onAdded
        self.pick = pick
        self.onAsk = onAsk
        self.onDone = onDone
        self.onSaved = onSaved
        _job = State(initialValue: GenerateJob(tag: PillTag(kind: .word, payload: pick.text), hostWord: ""))
        _headword = State(initialValue: pick.text)
    }

    var body: some View {
        GenerateStage(job: job, actions: AnyView(actions), actionsHeight: 56,
                      back: AnyView(backButton), exit: exit,
                      onDismiss: { exit = .drop },
                      onLanded: {}, onDone: onDone)
            .sensoryFeedback(.success, trigger: adds)
            .onAppear { wasSaved = saved.contains { $0.text.lowercased() == pick.text.lowercased() } }
            .task { await load() }
    }

    private var backButton: some View {
        Button { exit = .drop } label: {
            Text("Back")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 32)
                .frame(height: 50)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var actions: some View {
        HStack(spacing: 12) {
            Button {
                exit = .fade
                onAsk(headword)
            } label: {
                row("Ask AI", ink: .ink, fill: Theme.control) { AISparkle(size: 20) }
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .accessibilityHint("Suggests questions about \(headword)")

            if wasSaved {
                row("Saved", ink: .ink3, fill: Color.ink.opacity(0.16)) { Image(systemName: "checkmark") }
            } else {
                Menu {
                    Button("Just add") { add(to: nil) }
                    ForEach(collections) { c in
                        Button("Add to \(c.name)") { add(to: c) }
                    }
                } label: {
                    row("Add", ink: senses.isEmpty ? .ink4 : Theme.page, fill: senses.isEmpty ? Theme.control : .ink) {
                        Image(systemName: "plus")
                    }
                } primaryAction: {
                    add(to: nil)
                }
                .disabled(senses.isEmpty)
            }
        }
    }

    private func row(_ title: String, ink: Color, fill: Color, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: 8) {
            icon()
            Text(title)
        }
        .font(.body.weight(.semibold))
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(fill, in: Theme.cardActionShape)
        .contentShape(Theme.cardActionShape)
    }

    private func load() async {
        do {
            let entry = try await Wiktionary.resolve(pick.text)
            let found = entry.senses
            details = entry.details
            senses = found
            headword = entry.headword
            wasSaved = saved.contains { $0.text.lowercased() == entry.headword.lowercased() }
            let shown = SenseRanker.rank(found, tags: details?.senseTags).shown
            let top = Array((shown.isEmpty ? Array(found.prefix(1)) : shown).prefix(2))
            var next = job
            next.title = entry.headword
            next.searched = entry.searched
            next.alsoMeans = top.dropFirst().map(\.definition)
            next.moreCount = max(0, Set(found.map(\.definition)).count - top.count)
            next.body = top.first?.definition ?? "No definition found."
            job = next
        } catch {
            job.body = "Not in Wiktionary, so it can’t be added yet."
        }
    }

    private func add(to collection: WordCollection?) {
        guard !senses.isEmpty, exit == nil,
              !saved.contains(where: { $0.text.lowercased() == headword.lowercased() }) else { return }
        let word = Word(text: headword, senses: senses)
        word.details = details
        context.insert(word)
        if let collection { word.collections.append(collection) }
        try? context.save()
        adds += 1
        onAdded(word)
        exit = .toDeck
        onSaved()
    }
}
