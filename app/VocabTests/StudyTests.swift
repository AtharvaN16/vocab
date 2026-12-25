import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct StudyTests {
    let now = Date(timeIntervalSince1970: 1_766_570_400)
    let store: UserDefaults

    init() throws {
        store = try #require(UserDefaults(suiteName: "study-tests-\(UUID().uuidString)"))
    }

    func english(_ text: String, _ definition: String, pos: String = "Noun", examples: [String] = [],
                 age: Double = 0, in context: ModelContext) -> Word {
        let w = Word(text: text, senses: [Sense(partOfSpeech: pos, definition: definition, examples: examples)],
                     createdAt: now.addingTimeInterval(-age))
        context.insert(w)
        return w
    }

    func reviewed(_ word: Word, dueIn: Double) -> Word {
        word.reps = 1
        word.due = now.addingTimeInterval(dueIn)
        return word
    }

    @Test func reviewsComeFirstThenTheNewestTenNewWords() throws {
        let context = try makeTestContext()
        let fresh = (0..<14).map { english("new\($0)", "Meaning \($0)", age: Double($0), in: context) }
        let late = reviewed(english("late", "Late", in: context), dueIn: -10)
        let later = reviewed(english("later", "Later", in: context), dueIn: -5)
        let notYet = reviewed(english("notyet", "Not yet", in: context), dueIn: 500)
        let words = fresh + [later, notYet, late]
        let queue = StudyPlan.queue(from: words, all: false, now: now, store: store)
        #expect(queue.map(\.text) == ["late", "later"] + (0..<10).map { "new\($0)" })
        #expect(StudyPlan.held(from: words, now: now, store: store) == 4)
        #expect(StudyPlan.queue(from: words, all: true, now: now, store: store).count == 17)
    }

    @Test func startedWordsUseUpTheDayPerLanguage() throws {
        let context = try makeTestContext()
        let words = (0..<12).map { english("new\($0)", "Meaning \($0)", in: context) }
        let luz = Word(text: "luz", senses: [Sense(partOfSpeech: "Noun", definition: "Light", examples: []).marked(.spanish, article: "la")], createdAt: now)
        context.insert(luz)
        for _ in 0..<11 { StudyPlan.started(.english, now: now, store: store) }
        #expect(StudyPlan.queue(from: words + [luz], all: false, now: now, store: store).map(\.text) == ["luz"])
        let tomorrow = now.addingTimeInterval(86_400)
        #expect(StudyPlan.queue(from: words, all: false, now: tomorrow, store: store).count == 10)
    }

    func pool(in context: ModelContext) -> [Word] {
        [english("anchor", "A heavy object that holds a ship in place", in: context),
         english("orchard", "Land planted with fruit trees", in: context),
         english("ledger", "A book of financial accounts", in: context),
         english("gale", "A very strong wind", in: context)]
    }

    @Test func meaningQuestionUsesTheUsersOwnWords() throws {
        let context = try makeTestContext()
        let word = english("candor", "Openness and honesty in speech", examples: ["She spoke with candor."], in: context)
        let twin = english("frankness", "Honesty and openness in speech", in: context)
        let mine = pool(in: context)
        for _ in 0..<20 {
            let q = try #require(MeaningQuiz(pool: mine + [word, twin]).question(for: word))
            #expect(q.answer == "candor")
            #expect(q.options.count == 4 && Set(q.options).count == 4)
            #expect(q.options.contains("candor") && !q.options.contains("frankness"))
            #expect(q.sentence == "Openness and honesty in speech")
            #expect(q.example == "She spoke with candor.")
        }
    }

    @Test func meaningQuestionNeedsAWrongAnswer() throws {
        let context = try makeTestContext()
        let word = english("candor", "Openness and honesty in speech", in: context)
        #expect(MeaningQuiz(pool: [word]).question(for: word) == nil)
        let two = MeaningQuiz(pool: [word, pool(in: context)[0]]).question(for: word)
        #expect(two?.options.count == 2)
    }

    @Test func theMeaningNeverShowsTheAnswer() throws {
        let context = try makeTestContext()
        let word = english("candor", "x", in: context)
        #expect(MeaningQuiz.masked("the state of candor", word: word) == "The state of ____")
        #expect(MeaningQuiz.masked("candor, or full candor", word: word) == "____, or full …")
        #expect(MeaningQuiz.masked("plain honesty", word: word) == "Plain honesty")
    }

    @Test func quizWithoutAIAsksEveryWord() async throws {
        let context = try makeTestContext()
        let words = pool(in: context)
        let feed = QuizFeed()
        feed.start(queue: words, pool: words, explainer: nil) {}
        #expect(feed.question(for: words[0]) != nil)
        for _ in 0..<100 where words.contains(where: { feed.question(for: $0) == nil }) {
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(words.allSatisfy { feed.question(for: $0)?.asksMeaning == true })
        #expect(feed.failed.isEmpty)
    }

    @Test func rowsStayOneHighWithoutANote() {
        let options = ["a", "b", "c", "d"]
        for answer in options {
            for picked in options {
                let plan = QuizRowPlan(options: options, answer: answer, picked: picked, grows: false)
                let shown = plan.places.filter(\.shown)
                #expect(shown.count == (answer == picked ? 1 : 2))
                #expect(shown.allSatisfy { $0.span == 1 && $0.slot < 3 })
                #expect(Set(shown.map(\.slot)).count == shown.count)
            }
        }
    }
}
