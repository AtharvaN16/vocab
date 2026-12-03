import SwiftUI
import SwiftData

/// A word picked in Search, shown in the pushback sheet: the word with its
/// pronunciation, the AI's reason if it suggested the word, the first senses
/// from Wiktionary, and Add.
struct WordSheet: View {
    let pick: SearchPick
    /// Runs a question about this word back in Search.
    var onAsk: ((String) -> Void)?

    @Environment(\.modelContext) private var context
    @Environment(\.sheetDismiss) private var dismiss
    @Query private var saved: [Word]
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    @State private var senses: [Sense] = []
    /// The rest of the entry, saved with the word so its card and page never re-rank later.
    @State private var details: WordDetails?
    /// The word shown and saved: the one picked, or the word it points at ("brambles" → bramble).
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
                .animation(.easeOut(duration: 0.2), value: loading)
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
            // Words the AI suggested already have their reason; plain lookups can ask.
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
                        .foregroundStyle(Theme.page)
                        .frame(maxWidth: .infinity)
                        .frame(height: 52)
                        .background(Color.ink, in: Capsule())
                } primaryAction: {
                    add(to: nil)
                }
                .disabled(senses.isEmpty)
                .opacity(senses.isEmpty ? 0.4 : 1)
            }
        }
        .animation(.easeOut(duration: 0.2), value: isSaved)
    }

    private func load() async {
        loading = true
        error = nil
        do {
            let entry = try await Wiktionary.resolve(pick.text)
            withAnimation(.easeOut(duration: 0.2)) { headword = entry.headword }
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

/// A word tapped in Search, formed in front of you as the deck card it would become,
/// Ask AI and Add under it and Back near the bottom of the screen. Its definition comes from Wiktionary while the
/// card is still soft. Add sends the card up to the deck; Ask AI hands the word to the
/// Ask panel as the card blurs out; Back (or a tap around it) drops it back the way it
/// came, and Search comes back up ready for the next word.
struct SearchWordStage: View {
    let pick: SearchPick
    /// Opens the Ask panel under Search on this word (its headword), with suggested questions.
    let onAsk: (String) -> Void
    /// The card has left: clear the pick.
    let onDone: () -> Void
    /// The word was saved and its card is on its way up.
    var onSaved: () -> Void = {}
    /// The word was inserted, before the card exits.
    var onAdded: (Word) -> Void = { _ in }

    @Environment(\.modelContext) private var context
    @Query private var saved: [Word]
    @Query(sort: WordCollection.userOrder) private var collections: [WordCollection]

    @State private var job: GenerateJob
    @State private var senses: [Sense] = []
    /// The rest of the entry, saved with the word: its sense labels pick the definition the
    /// card leads with, so the card forms with the one it will keep.
    @State private var details: WordDetails?
    /// The word the card becomes and saves: the one searched, or the word it points at
    /// ("brambles" → bramble).
    @State private var headword: String
    @State private var exit: StageExit?
    /// Read once, so adding doesn't swap Add for Saved while the actions fade.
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

    /// Closes the card; Search comes back up for the next word.
    private var backButton: some View {
        Button { exit = .drop } label: {
            // A step over the 17 pt button labels: alone on the fog, with no button behind
            // it, it read lighter than they do.
            Text("Back")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 32)
                .frame(height: 50)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    /// Ask AI and Add side by side, in the deck card's long-press row style. Ask AI opens on
    /// questions about the word rather than asking one for you.
    private var actions: some View {
        HStack(spacing: 12) {
            Button {
                exit = .fade
                onAsk(headword)
            } label: {
                // The app's solid button grey: no see-through tint over the fog.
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
                    row("Add", ink: Theme.page, fill: .ink) { Image(systemName: "plus") }
                } primaryAction: {
                    add(to: nil)
                }
                .disabled(senses.isEmpty)
                .opacity(senses.isEmpty ? 0.4 : 1)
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
            // Both before the definition shows: without the labels an obsolete sense can lead
            // ("quaint": "cunning, crafty"), and the card and its page would swap it out later.
            // An inflection with no meanings of its own ("brambles": plural of bramble)
            // becomes the word it points at, which carries them.
            let entry = try await Wiktionary.resolve(pick.text)
            let found = entry.senses
            details = entry.details
            senses = found
            headword = entry.headword
            wasSaved = saved.contains { $0.text.lowercased() == entry.headword.lowercased() }
            // The ranker's top two (current, not near-copies), so a word searched for its second
            // meaning ("sanguine": optimistic, not blood red) shows it; the rest are counted.
            let shown = SenseRanker.rank(found, tags: details?.senseTags).shown
            let top = Array((shown.isEmpty ? Array(found.prefix(1)) : shown).prefix(2))
            // One change, so the new headword crossfades in with its definition.
            var next = job
            next.title = entry.headword
            next.searched = entry.searched
            next.alsoMeans = top.dropFirst().map(\.definition)
            next.moreCount = max(0, Set(found.map(\.definition)).count - top.count)
            next.body = top.first?.definition ?? "No definition found."
            job = next
        } catch {
            // Said on the card, so it lands now instead of waiting out the definition.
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
