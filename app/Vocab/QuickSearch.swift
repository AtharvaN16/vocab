import Foundation
import SwiftData

enum QuickAnswer {
    case found(WordLookup)
    case missing
    case offline
}

final class QuickSearch {
    enum Phase: Equatable { case waiting, found, missing, offline, nothing }

    static let shared = QuickSearch(reload: QuickCardIntent.reload)

    private static let openWait = 0.3
    private static let barsStay = 0.7
    private static let patience = 8.0
    private static let settle = 0.16
    private static let breath = 1.1

    private(set) var phase = Phase.waiting
    private(set) var face = QuickFace()
    private(set) var typed = ""
    private(set) var owned = false

    private let reload: () -> Void
    private let look: (String) async -> QuickAnswer
    private let guess: (String) async -> QuickAnswer
    private let context: () -> ModelContext
    private var entry: WordLookup?
    private var search: Task<QuickAnswer, Never>?
    private var reveal: Task<Void, Never>?
    private var barsSince = Date.distantPast

    init(reload: @escaping () -> Void,
         look: @escaping (String) async -> QuickAnswer = QuickSearch.dictionary,
         guess: @escaping (String) async -> QuickAnswer = QuickSearch.closest,
         context: @escaping () -> ModelContext = { VocabStore.container.mainContext }) {
        self.reload = reload
        self.look = look
        self.guess = guess
        self.context = context
    }

    var pick: SearchPick {
        SearchPick(text: entry?.headword ?? typed, missing: phase == .missing)
    }

    var canAdd: Bool { (phase == .found && !owned) || phase == .offline }

    func begin(_ word: String) async {
        end()
        typed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        entry = nil
        owned = false
        phase = .waiting
        face = QuickFace(word: typed.capitalizedFirst)
        let typed = typed
        let search = Task { await look(typed) }
        self.search = search
        if let answer = await first(search, within: Self.openWait) {
            take(answer)
        } else {
            showBars()
            await finish(search)
        }
    }

    func lookUp() async {
        phase = .waiting
        showBars()
        let typed = typed
        let search = Task { await guess(typed) }
        self.search = search
        await finish(search)
        if phase == .missing { phase = .nothing }
    }

    func present() {
        reveal?.cancel()
        if !face.bars { settleText() }
        reveal = Task {
            if !face.bars { try? await Task.sleep(for: .seconds(Self.settle)) }
            guard !Task.isCancelled else { return }
            settleText()
            face.bars = false
            face.faint = false
            face.shown = true
            reload()
        }
    }

    func keep() {
        defer { end() }
        guard let entry else { return LaterWords.add(typed) }
        let context = context()
        guard Word.save(entry.headword, senses: entry.senses, details: entry.details, leading: nil, in: context) != nil else { return }
        try? context.save()
    }

    func end() {
        search?.cancel()
        reveal?.cancel()
        search = nil
        reveal = nil
    }

    private func showBars() {
        reveal?.cancel()
        barsSince = .now
        face.shown = false
        face.bars = true
        face.faint = false
        reload()
        reveal = Task {
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(Self.breath))
                guard !Task.isCancelled else { return }
                face.faint.toggle()
                reload()
            }
        }
    }

    private func finish(_ search: Task<QuickAnswer, Never>) async {
        let answer = await first(search, within: Self.patience) ?? .offline
        let left = Self.barsStay - Date.now.timeIntervalSince(barsSince)
        if left > 0 { try? await Task.sleep(for: .seconds(left)) }
        take(answer)
    }

    private func take(_ answer: QuickAnswer) {
        switch answer {
        case .found(let found):
            entry = found
            owned = Word.find(found.headword, in: context()) != nil
            phase = .found
        case .missing: phase = .missing
        case .offline: phase = .offline
        }
    }

    private func settleText() {
        let word = (entry?.headword ?? typed).capitalizedFirst
        face.renamed = word != face.word
        face.word = word
        switch phase {
        case .waiting: break
        case .found: face.text = entry.flatMap(Self.meaning) ?? ""
        case .missing: face.text = "Word not found"
        case .offline: face.text = "No connection"
        case .nothing: face.text = "No definition found"
        }
    }

    private func first(_ search: Task<QuickAnswer, Never>, within seconds: Double) async -> QuickAnswer? {
        await withCheckedContinuation { continuation in
            var waiting: CheckedContinuation<QuickAnswer?, Never>? = continuation
            Task {
                let answer = await search.value
                waiting?.resume(returning: answer)
                waiting = nil
            }
            Task {
                try? await Task.sleep(for: .seconds(seconds))
                waiting?.resume(returning: nil)
                waiting = nil
            }
        }
    }

    static func meaning(_ entry: WordLookup) -> String? {
        SenseRanker.different(entry.senses, tags: entry.details?.senseTags, headword: entry.headword, limit: 1)
            .first?.definition.capitalizedFirst
    }

    static func dictionary(_ word: String) async -> QuickAnswer {
        do {
            guard let found = try await Wiktionary.known(word, in: .english), meaning(found) != nil else { return .missing }
            return .found(found)
        } catch {
            return .offline
        }
    }

    static func closest(_ word: String) async -> QuickAnswer {
        do {
            let found = try await LookUp.find(word, ask: Engine.forClosestWord(), guesses: LookUp.guesses(for: word)) {
                guard let found = try await Wiktionary.known($0, in: .english), meaning(found) != nil else { return nil }
                return found
            }
            return found.map(QuickAnswer.found) ?? .missing
        } catch {
            return AskFailure(error) == .offline ? .offline : .missing
        }
    }
}
