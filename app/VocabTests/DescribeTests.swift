import Foundation
import QuartzCore
import SwiftData
import SwiftUI
import Testing
@testable import Vocab

@MainActor
@Suite struct DescribeWordsTests {
    private struct Canned: Explainer {
        var label = "Canned"
        var reply: String

        func respond(instructions: String, prompt: String) -> AsyncThrowingStream<String, Error> {
            AsyncThrowingStream { out in
                out.yield(reply)
                out.finish()
            }
        }
    }

    private func page(_ title: String, _ lines: [(labels: String, text: String)]) -> BatchPage {
        let body = lines.map { "# " + ($0.labels.isEmpty ? "" : "{{lb|en|\($0.labels)}} ") + $0.text }.joined(separator: "\n")
        return BatchPage(title: title, wikitext: "==English==\n\n===Noun===\n{{en-noun}}\n\n\(body)\n")!
    }

    private func find(_ reply: String, _ description: String = "words", count: Int = 10, seen: [String] = [],
                      pages: [BatchPage]) async throws -> [DescribedWord] {
        let shelf = Dictionary(uniqueKeysWithValues: pages.map { ($0.title, $0) })
        let dictionary = DescribeDictionary(
            pages: { titles in Dictionary(titles.compactMap { t in shelf[t].map { (t, $0) } }) { a, _ in a } },
            render: { $0 })
        return try await DescribeWords.find(DescribeRequest(description: description, count: count, seen: seen),
                                            ask: Canned(reply: reply), dictionary: dictionary)
    }

    @Test func untidyListsAreRead() {
        let text = """
        Here are some words:
        1. **knackered** | very tired
        - brolly | umbrella
        Knackered | exhausted
        chuffed
        loo | toilet
        """
        let found = DescribePrompt.parse(text, seen: ["Loo"])
        #expect(found.map(\.word) == ["knackered", "brolly"])
        #expect(found.first?.meaning == "very tired")
    }

    @Test func aPageGivesMeaningsLabelsAndExamples() throws {
        let text = """
        ==English==

        ===Etymology 1===
        # not a meaning

        ====Noun====
        {{en-noun}}

        # {{lb|en|British|{{l|en|slang}}}} A [[chap]].
        #: {{ux|en|He is a good '''bloke'''.}}
        #: {{ux|en|Second example.}}
        # A group:
        ## {{lb|en|dated}} The first of the group.

        ==French==

        ===Noun===
        # {{lb|fr|slang}} Not this one.
        """
        let page = try #require(BatchPage(title: "bloke", wikitext: text))
        #expect(page.lines.map(\.wikitext) == ["A [[chap]].", "A group:", "The first of the group."])
        #expect(page.lines[0].labels.first == "british")
        #expect(page.lines[0].example == "He is a good '''bloke'''.")
        #expect(page.lines.map(\.isGroup) == [false, true, false])
        #expect(page.lines[2].labels == ["dated"])
        #expect(BatchPage(title: "chat", wikitext: "==French==\n\n===Noun===\n# A cat.") == nil)
    }

    @Test func rudeWordsAreLeftOutUnlessAskedFor() async throws {
        let pages = [page("knackered", [("mildly|vulgar", "very tired")]), page("damn", [("vulgar", "a curse")]),
                     page("mate", [("", "a friend")]), page("slurred", [("ethnic slur", "a bad name")]),
                     page("tosser", [("", "a person who tosses"), ("vulgar", "a"), ("vulgar", "b"), ("coarse", "c")])]
        let reply = pages.map { "\($0.title) | a word" }.joined(separator: "\n")
        #expect(try await find(reply, pages: pages).map(\.text) == ["knackered", "mate"])
        #expect(try await find(reply, "British swear words", pages: pages).map(\.text) == ["knackered", "damn", "mate", "tosser"])
        #expect(!RudeWords.asked(in: "parts of a sextant"))
    }

    @Test func theListKeepsItsOrderAndItsCount() async throws {
        let pages = [page("one", [("", "first")]), page("two", [("", "second")]), page("three", [("", "third")])]
        let reply = "three | third\nmadeupword | nothing\nOne | first\ntwo | second"
        #expect(try await find(reply, count: 2, pages: pages).map(\.text) == ["three", "one"])
        #expect(try await find(reply, seen: ["THREE"], pages: pages).map(\.text) == ["one", "two"])
        #expect(try await find("Sorry, no.", pages: pages).isEmpty)
    }

    @Test func theMeaningThatFitsIsFirst() async throws {
        let bouquet = page("bouquet", [("", "a bunch of cut flowers"), ("wine", "the scent of a wine"), ("obsolete", "a forest")])
        let word = try #require(try await find("bouquet | the scent of a wine", "words about wine", pages: [bouquet]).first)
        #expect(word.lead.definition == "the scent of a wine")
        #expect(word.others.map(\.definition) == ["a bunch of cut flowers"])
        #expect(word.senses.count == 3)
    }

    @Test func datesAtTheEndOfAMeaningAreCut() {
        #expect(DescribeWords.tidy("A silly person. [from 20th c.]") == "A silly person.")
        #expect(DescribeWords.tidy("To make nonsense of;") == "To make nonsense of.")
        #expect(DescribeWords.tidy("Money [in coins] only.") == "Money [in coins] only.")
    }

    @Test func savingMakesOneCollectionInOrder() throws {
        let context = try makeTestContext()
        let old = Word(text: "Mate", senses: [Sense(partOfSpeech: "Noun", definition: "My own meaning", examples: [])])
        context.insert(old)
        try context.save()
        let words = ["loo", "mate", "brolly"].map { text in
            let lead = Sense(partOfSpeech: "Noun", definition: "About \(text)", examples: ["Use \(text)."])
            return DescribedWord(text: text, lead: lead, others: [Sense(partOfSpeech: "Verb", definition: "Other", examples: [])],
                                 senses: [lead])
        }
        let made = DescribeSave.save(words, named: "words used in British slang", in: context)
        let all = try context.fetch(FetchDescriptor<Word>())
        #expect(made.name == "Words used in British slang")
        #expect(all.count == 3)
        #expect(made.words.count == 3)
        #expect(old.primaryDefinition == "My own meaning")
        #expect(DeckScope.collection(made).sort.apply(to: made.words, custom: made.wordOrder).map(\.key) == ["loo", "mate", "brolly"])
        let loo = try #require(all.first { $0.key == "loo" })
        #expect(loo.primaryDefinition == "About loo")
        #expect(loo.curated?.senses.count == 2)
        #expect(loo.curated?.examples.first?.text == "Use loo.")
        #expect(loo.details == nil)
    }

    @Test func longNamesEndAtAWord() {
        let name = DescribeSave.name(for: "words that a very old sailor would use to describe a storm at sea at night")
        #expect(name == "Words that a very old sailor would use to describe a storm")
    }
}

@MainActor
private func described(_ range: Range<Int>) -> [DescribedWord] {
    range.map { i in
        let lead = Sense(partOfSpeech: "Noun", definition: "Meaning \(i)", examples: [])
        return DescribedWord(text: "word\(i)", lead: lead, senses: [lead])
    }
}

@MainActor
@Suite struct DescribeGridTests {
    private func full(_ count: Int = 20, calm: Bool = true) -> DescribeGrid {
        let grid = DescribeGrid()
        grid.calm = calm
        grid.open = true
        grid.deal(described(0..<count), for: "words")
        for card in grid.cards { sit(card, in: grid) }
        return grid
    }

    private func home(_ id: Int, in grid: DescribeGrid) -> DescribePose? {
        for (c, column) in grid.shelf.columns.enumerated() {
            if let row = column.firstIndex(of: id) { return grid.layout.slot(column: c, row: row) }
        }
        return nil
    }

    private func sit(_ card: DescribeCard, in grid: DescribeGrid) {
        guard let home = home(card.id, in: grid) else { return }
        card.pose = home
        card.live = home
        card.alpha = 1
    }

    @Test func aRemovedCardMovesOnlyItsOwnColumn() {
        let grid = full()
        #expect(grid.shelf.columns[0] == [0, 2, 4, 6, 8, 10, 12, 14, 16, 18])
        grid.remove(4, toward: 1)
        #expect(grid.shelf.columns[0] == [0, 2, 6, 8, 10, 12, 14, 16, 18])
        #expect(grid.shelf.columns[1] == [1, 3, 5, 7, 9, 11, 13, 15, 17, 19])
        grid.remove(2, toward: 0)
        #expect(grid.shelf.columns[0].count == 9)
        #expect(grid.shelf.columns[1].count == 9)
    }

    @Test func undoBringsTheSameCardsBack() {
        let grid = full()
        let before = grid.shelf
        #expect(!grid.canUndo)
        for id in [0, 2, 4, 5] { grid.remove(id, toward: id == 5 ? 0 : -1) }
        #expect(grid.kept.count == 16)
        for _ in 0..<4 { grid.undo() }
        #expect(grid.shelf == before)
        #expect(!grid.canUndo)
    }

    @Test func undoInTheMiddleOfTheWaveLeavesNoCardBehind() async throws {
        let grid = full(calm: false)
        try await Task.sleep(for: .seconds(0.5))
        for wait in [5, 35, 55] {
            grid.remove(0, toward: 0)
            try await Task.sleep(for: .milliseconds(wait))
            grid.undo()
        }
        try await Task.sleep(for: .milliseconds(200))
        for card in grid.cards { #expect(card.pose == home(card.id, in: grid)) }
        #expect(grid.cards[0].alpha == 1)
    }

    @Test func manyFastRemovalsEndInOrder() async throws {
        let grid = full(calm: false)
        try await Task.sleep(for: .seconds(0.5))
        for id in [0, 1, 2, 3, 7, 9] {
            grid.remove(id, toward: id.isMultiple(of: 2) ? 1 : 0)
            try await Task.sleep(for: .milliseconds(20))
        }
        try await Task.sleep(for: .milliseconds(200))
        #expect(grid.kept.count == 14)
        for card in grid.kept { #expect(card.pose == home(card.id, in: grid)) }
    }

    @Test func theCrossRemovesAndTheRestOfTheCardDoesNot() throws {
        let grid = full()
        let card = grid.cards[0], size = grid.layout.card
        let corner = CGPoint(x: card.pose.x + size.width / 2 - 22, y: card.pose.y + size.height / 2 - 22)
        grid.touch(at: CGPoint(x: card.pose.x, y: card.pose.y))
        grid.release(by: .zero, velocity: .zero)
        #expect(grid.kept.count == 20)
        grid.touch(at: corner)
        #expect(card.crossed)
        grid.release(by: .zero, velocity: .zero)
        #expect(!card.crossed)
        #expect(grid.kept.count == 19)
        #expect(grid.shelf.thrown[0] == 0)
    }

    @Test(arguments: [(CGSize(width: 90, height: 5), CGFloat(0), true), (CGSize(width: 45, height: 5), 0, false),
                      (CGSize(width: 90, height: 0), -600, false)])
    func swipesFollowDistance(way: CGSize, speed: CGFloat, leaves: Bool) {
        let grid = full()
        let start = CGPoint(x: 100, y: 240)
        #expect(grid.hit(start)?.id == 0)
        grid.touch(at: start)
        for step in 1...10 { grid.move(by: CGSize(width: way.width * CGFloat(step) / 10, height: way.height * CGFloat(step) / 10)) }
        grid.release(by: way, velocity: CGSize(width: speed, height: 0))
        #expect(grid.kept.count == (leaves ? 19 : 20))
        if !leaves { #expect(grid.cards[0].pose == home(0, in: grid)) }
    }

    @Test func movingUpScrollsAndRemovesNothing() {
        let grid = full()
        grid.touch(at: CGPoint(x: 100, y: 400))
        for step in 1...20 { grid.move(by: CGSize(width: 0, height: CGFloat(step) * -10)) }
        #expect(grid.scroll.value > 150)
        grid.drop()
        #expect(grid.kept.count == 20)
        #expect(!grid.canUndo)
    }

    @Test func theHintNeverMovesACardAfterATouch() async throws {
        let grid = full(calm: false)
        try await Task.sleep(for: .seconds(0.8))
        let at = grid.cards[3].pose
        grid.pull()
        #expect(grid.cards[3].pose.x == at.x + 72)
        try await until { grid.cards[3].pose == at }
        grid.touch(at: CGPoint(x: 100, y: 240))
        grid.release(by: .zero, velocity: .zero)
        grid.pull()
        #expect(grid.cards[3].pose == at)
    }

    @Test func moreWordsGoToTheEndAndTheOldOnesAreKnown() {
        let grid = full()
        grid.remove(3, toward: 1)
        grid.add(described(20..<30))
        #expect(grid.kept.count == 29)
        #expect(grid.shelf.ids.suffix(10) == Array(20..<30)[...])
        #expect(grid.seen(for: "Words").count == 30)
        #expect(grid.seen(for: "other").isEmpty)
        grid.undo()
        grid.undo()
        #expect(grid.kept.count == 20)
    }

    @Test func undoBringsTheWordsOfTheFirstSentenceBack() async throws {
        let grid = full()
        grid.remove(3, toward: 1)
        let before = grid.shelf
        grid.deal(described(20..<40), for: "other words")
        #expect(grid.kept.first?.word.text == "word20")
        #expect(grid.run?.description == "other words")
        grid.undo()
        #expect(grid.shelf == before)
        #expect(grid.run?.description == "words")
        try await until { grid.kept.allSatisfy { $0.alpha == 1 } && grid.cards.suffix(20).allSatisfy(\.parked) }
        #expect(grid.kept.allSatisfy { $0.alpha == 1 && !$0.parked })
        #expect(grid.cards.suffix(20).allSatisfy { $0.alpha == 0 && $0.parked })
    }

    @Test func theFourNearestCardsLeadTheSavedOrder() {
        let grid = full()
        #expect(grid.picked().prefix(4).map(\.id) == [0, 1, 2, 3])
        #expect(grid.picked().count == 20)
        grid.scroll.jump(to: grid.furthest)
        #expect((grid.picked().first?.id ?? 0) > 8)
    }

    @Test func theSecondRowGrowsOnlyWhereItEndsAboveTheFade() {
        #expect(DescribeLayout().growing == 4)
        let short = DescribeLayout(size: CGSize(width: 375, height: 667), insets: EdgeInsets(top: 20, leading: 0, bottom: 0, trailing: 0))
        #expect(short.growing == 2)
    }
}

@MainActor
@Suite struct DescribeLineTests {
    private func store() throws -> UserDefaults {
        let name = "describe-\(UUID().uuidString)"
        let store = try #require(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        return store
    }

    @Test func eightVisitsShowEveryIdeaOnce() throws {
        let store = try store()
        var shown: [String] = []
        for _ in DescribeIdeas.visits {
            shown += DescribeIdeas.current(in: store)
            DescribeIdeas.passed(in: store)
        }
        #expect(Set(shown).count == 24)
        #expect(DescribeIdeas.current(in: store) == DescribeIdeas.visits[0])
        #expect(DescribeIdeas.visits.allSatisfy { $0.count == 3 })
    }

    @Test func theNextVisitStartsWithTheNextThree() async throws {
        let line = DescribeLine(store: try store())
        #expect(line.idea == "villains")
        line.leave()
        #expect(line.idea == "villains")
        let turning = Task { await line.turn() }
        try await Task.sleep(for: .milliseconds(30))
        turning.cancel()
        await turning.value
        line.leave()
        #expect(line.idea == "a ghost story")
    }

    @Test func theTapKeepsTheIdeaThatYouSee() {
        let line = DescribeLine(ideas: ["rain", "calm", "joy"])
        line.live = 0.7
        line.hold()
        line.settle()
        #expect(line.idea == "calm")
        line.live = 1.2
        line.settle()
        #expect(line.idea == "calm")
    }
}

@MainActor
@Suite struct DescribeWaitTests {
    private func run(_ light: inout DescribeLight, from: Double, to: Double, share: (Double) -> Double) {
        var t = from
        while t <= to {
            light.step(to: t, share: share(t))
            t += 1.0 / 60
        }
    }

    @Test func lettersBehindTheLightStayBright() {
        var light = DescribeLight()
        light.begin(at: 0)
        run(&light, from: 0, to: 1.2) { _ in 1 }
        #expect(light.tone(0.02) > 0.87)
        #expect(light.tone(0.98) < 0.56)
    }

    @Test func theLightNeverPassesTheWordsItHas() {
        var light = DescribeLight()
        light.begin(at: 0)
        run(&light, from: 0, to: 2.3) { _ in 0.4 }
        #expect(light.tone(0.2) > 0.87)
        #expect(light.tone(0.6) < 0.6)
        run(&light, from: 2.31, to: 4.7) { _ in 0.4 }
        #expect(light.tone(0.2) > 0.87)
    }

    @Test func theLastPassMakesEveryLetterBright() throws {
        var light = DescribeLight()
        light.begin(at: 0)
        run(&light, from: 0, to: 3) { _ in 0.5 }
        light.end(at: 3)
        let full = try #require(light.full)
        #expect(full - 3 <= DescribeLight.run + 0.001)
        run(&light, from: 3, to: full + 0.1) { _ in 1 }
        for f in stride(from: 0.0, through: 1, by: 0.1) { #expect(light.tone(f) >= 0.87) }
    }

    @Test func theCountRunsToTheTrueNumber() {
        let wait = DescribeWait()
        var calls = 0
        wait.full = { calls += 1 }
        wait.begin(at: 0)
        wait.stop()
        var counts: [Int] = []
        for i in 0...240 {
            let t = Double(i) / 60
            wait.hear(Int(t * 20))
            if i == 150 { wait.finish(18) }
            wait.step(to: t)
            counts.append(wait.shown)
        }
        #expect(counts == counts.sorted())
        #expect(counts[149] <= DescribeWait.early)
        #expect(counts.last == 18)
        #expect(calls == 1)
    }
}

@MainActor
@Suite struct DescribeSessionTests {
    private final class Answers {
        var next: [Result<[DescribedWord], Error>] = []
        var asked: [DescribeRequest] = []
        var said: [String] = []
        var closed = 0
    }

    private func open(_ answers: Answers) async throws -> DescribeSession {
        let session = DescribeSession(line: DescribeLine(ideas: ["rain", "calm", "joy"]), grid: DescribeGrid())
        session.find = { request, heard in
            answers.asked.append(request)
            let words = try answers.next.removeFirst().get()
            heard(words.count)
            return words
        }
        session.warn = { answers.said.append($0) }
        session.done = { answers.closed += 1 }
        session.begin(calm: true)
        try await until { session.opened == 1 }
        return session
    }

    private func arrive(_ session: DescribeSession, at step: DescribeSession.Step) async throws {
        for _ in 0..<600 where session.step != step {
            session.wait.step(to: CACurrentMediaTime())
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect(session.step == step)
    }

    @Test func anEmptyFieldUsesTheIdeaThatYouSee() async throws {
        let answers = Answers()
        answers.next = [.success(described(0..<20))]
        let session = try await open(answers)
        session.text = "  "
        session.send()
        #expect(answers.asked.isEmpty)
        try await arrive(session, at: .cards)
        #expect(answers.asked.map(\.description) == ["rain"])
        #expect(answers.asked.first?.count == 20)
        #expect(session.count == 20)
        #expect(session.grid.run?.description == "rain")
    }

    @Test func aFailedSearchKeepsYourWords() async throws {
        let answers = Answers()
        answers.next = [.failure(URLError(.notConnectedToInternet)), .success([]), .success(described(0..<12))]
        let session = try await open(answers)
        session.text = "a long walk"
        for message in ["No connection", DescribeWords.none] {
            session.send()
            #expect(session.step == .finding)
            try await arrive(session, at: .writing)
            #expect(answers.said.last == message)
            #expect(session.text == "a long walk")
            #expect(session.focus)
        }
        session.send()
        try await arrive(session, at: .cards)
        #expect(session.count == 12)
    }

    @Test func aNewSentenceCanBeStoppedAndTheCardsStay() async throws {
        let answers = Answers()
        answers.next = [.success(described(0..<20)), .success(described(20..<40))]
        let session = try await open(answers)
        session.text = "rain"
        session.send()
        try await arrive(session, at: .cards)
        session.edit()
        #expect(session.step == .writing)
        #expect(session.text == "rain")
        session.text = "snow"
        session.tapAway()
        #expect(session.step == .writing)
        session.send()
        session.close()
        #expect(session.step == .cards)
        #expect(session.grid.kept.count == 20)
        #expect(session.grid.run?.description == "rain")
        try await Task.sleep(for: .milliseconds(100))
        #expect(answers.closed == 0)
        session.close()
        try await until { answers.closed == 1 }
    }

    @Test func aTapOutsideClosesOnlyWhenNothingIsWritten() async throws {
        let answers = Answers()
        let session = try await open(answers)
        session.text = "rain"
        session.tapAway()
        #expect(session.step == .writing)
        session.text = ""
        session.tapAway()
        #expect(session.step == .leaving)
        try await until { answers.closed == 1 }
        #expect(!session.line.away)
    }

    @Test func moreOptionsAsksForTenNewWords() async throws {
        let answers = Answers()
        answers.next = [.success(described(0..<20)), .success(described(20..<28)), .success([])]
        let session = try await open(answers)
        session.send()
        try await arrive(session, at: .cards)
        session.findMore()
        #expect(session.more)
        try await until { !session.more }
        #expect(session.count == 28)
        #expect(answers.asked.last?.count == 10)
        #expect(answers.asked.last?.seen.count == 20)
        session.findMore()
        try await until { !session.more }
        #expect(answers.said.last == "No more words")
        #expect(!session.grid.canFindMore)
        #expect(session.count == 28)
    }
}

@MainActor
private func until(_ ready: () -> Bool) async throws {
    for _ in 0..<400 where !ready() { try await Task.sleep(for: .milliseconds(10)) }
    #expect(ready())
}
