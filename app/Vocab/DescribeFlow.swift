import SwiftData
import SwiftUI

@MainActor
struct DescribeShelf {
    var show: (WordCollection) -> Void
    var frame: (WordCollection) -> CGRect?
    var hang: (CGRect) -> Void
    var arrive: () -> Void
    var land: () -> Void
    var done: () -> Void
}

struct DescribeFlow: View {
    let session: DescribeSession
    let shelf: DescribeShelf

    @State private var saving = false
    @FocusState private var focused: Bool
    @Environment(\.modelContext) private var context
    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        DescribePage(session: session, focus: $focused, save: save)
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity, alignment: .topLeading)
            .ignoresSafeArea()
            .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
                guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
                KeyboardWarmth.warm = true
                session.keyboard(max(0, session.grid.layout.size.height - end.minY))
            }
            .onChange(of: session.focus) { _, on in focused = on }
            .onAppear(perform: begin)
            .onDisappear { session.stop() }
    }

    private func begin() {
        session.cover = { pageCover?($0) }
        session.warn = { Toaster.shared.show($0 == "No more words" ? .note($0) : .failed($0)) }
        session.done = shelf.done
        session.find = { request, heard in
            guard let explainer = Engine.forClosestWord() else { throw URLError(.notConnectedToInternet) }
            return try await DescribeWords.find(request, ask: explainer, heard: heard)
        }
        session.begin(calm: reduceMotion)
    }

    private func save() {
        guard !saving, session.step == .cards, let run = session.grid.run else { return }
        let words = session.grid.picked().map(\.word)
        guard !words.isEmpty else { return }
        saving = true
        session.clear()
        let made = DescribeSave.save(words, named: run.description, in: context)
        session.made = StackTile(lead: .collection(made.persistentModelID), name: made.name, count: words.count, icon: .mark(made.color))
        shelf.show(made)
        Task {
            var tile: CGRect?
            for _ in 0..<20 {
                try? await Task.sleep(for: .milliseconds(16))
                let now = shelf.frame(made)
                if now != nil, now == tile { break }
                tile = now
            }
            guard let tile, !reduceMotion else {
                shelf.land()
                session.dissolve()
                try? await Task.sleep(for: .milliseconds(320))
                return shelf.done()
            }
            shelf.hang(tile)
            session.hang(on: tile)
            try? await Task.sleep(for: .milliseconds(20))
            shelf.arrive()
            session.shrink(fan: MiniFan.fan(for: made.createdAt))
            try? await Task.sleep(for: .milliseconds(680))
            shelf.land()
            shelf.done()
        }
    }
}

enum DescribeSave {
    static func name(for description: String) -> String {
        let text = description.trimmingCharacters(in: .whitespacesAndNewlines).capitalizedFirst
        guard text.count > TextLimit.collectionName else { return text }
        let cut = text.prefix(TextLimit.collectionName)
        return String(cut.lastIndex(of: " ").map { cut[..<$0] } ?? cut)
    }

    @discardableResult
    static func save(_ words: [DescribedWord], named description: String, in context: ModelContext) -> WordCollection {
        let shelves = (try? context.fetch(FetchDescriptor<WordCollection>())) ?? []
        let made = WordCollection(name: name(for: description), order: (shelves.map(\.order).max() ?? 0) + 1,
                                  color: WordCollection.nextColor(among: shelves))
        context.insert(made)
        let old = Dictionary(((try? context.fetch(FetchDescriptor<Word>())) ?? []).map { ($0.key, $0) }) {
            WordMerge.older($0, $1) ? $0 : $1
        }
        let now = Date.now
        var added: [Word] = []
        for (i, item) in words.enumerated() {
            let word = old[WordKey.key(item.text, .english)] ?? {
                let word = Word(text: item.text, senses: item.senses, createdAt: now.addingTimeInterval(-0.01 * Double(i)))
                word.curated = curated(item)
                context.insert(word)
                return word
            }()
            word.collections.append(made)
            added.append(word)
        }
        made.wordOrder = added.map(\.token)
        made.sortKey = WordSort.custom.rawValue
        try? context.save()
        return made
    }

    private static func curated(_ item: DescribedWord) -> Curated {
        var out = Curated()
        for sense in [item.lead] + item.others {
            let own = CuratedSense(partOfSpeech: sense.partOfSpeech, definition: sense.definition)
            out.senses.append(own)
            if let example = sense.examples.first { out.examples.append(CuratedExample(text: example, senseID: own.id)) }
        }
        return out
    }
}
