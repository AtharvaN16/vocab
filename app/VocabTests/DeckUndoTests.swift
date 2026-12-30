import SwiftData
import SwiftUI
import Testing
@testable import Vocab

@MainActor
struct DeckUndoTests {
    private func ids(_ count: Int) throws -> [PersistentIdentifier] {
        let context = try makeTestContext()
        let words = (0..<count).map { makeWord("word\($0)", in: context) }
        try context.save()
        return words.map(\.persistentModelID)
    }

    private func until(_ done: () -> Bool) async throws {
        for _ in 0..<200 where !done() { try await Task.sleep(for: .milliseconds(20)) }
        #expect(done())
    }

    @Test func theTimeRunsOut() async throws {
        let undo = DeckUndo(), word = try ids(1)[0]
        var overs = 0
        undo.offer(word, for: .milliseconds(60)) { overs += 1 }
        #expect(undo.shown && undo.word == word && overs == 0)
        try await until { !undo.shown }
        #expect(undo.word == word && overs == 0 && !undo.taken)
        try await until { overs == 1 }
        #expect(undo.word == nil && undo.take() == nil && !undo.resting)
    }

    @Test func takingItBackStopsTheClock() async throws {
        let undo = DeckUndo(), word = try ids(1)[0]
        var overs = 0
        undo.offer(word, for: .milliseconds(60)) { overs += 1 }
        #expect(undo.take() == word)
        #expect(!undo.shown && undo.word == nil && undo.resting && undo.taken)
        try await Task.sleep(for: .milliseconds(500))
        #expect(overs == 0 && !undo.resting)
        undo.offer(word) {}
        #expect(undo.shown && !undo.taken)
        undo.end()
    }

    @Test func aSecondDeleteReplacesTheFirst() async throws {
        let undo = DeckUndo(), words = try ids(2)
        var overs: [Int] = []
        undo.offer(words[0], for: .milliseconds(60)) { overs.append(0) }
        undo.offer(words[1], for: .milliseconds(60)) { overs.append(1) }
        #expect(undo.word == words[1])
        try await until { !overs.isEmpty }
        try await Task.sleep(for: .milliseconds(100))
        #expect(overs == [1])
    }

    @Test func leavingTheDeckEndsIt() async throws {
        let undo = DeckUndo(), word = try ids(1)[0]
        var overs = 0
        undo.offer(word, for: .milliseconds(60)) { overs += 1 }
        undo.end()
        #expect(!undo.shown && undo.word == nil && !undo.resting)
        try await Task.sleep(for: .milliseconds(500))
        #expect(overs == 0)
    }

    @Test func theTwoWordsAreNeverSeenTogether() {
        for step in 0...100 {
            let t = CGFloat(step) / 100
            #expect(min(UndoSwap.opacity(t, arrives: true), UndoSwap.opacity(t, arrives: false)) == 0)
        }
        #expect(UndoSwap.opacity(0, arrives: false) == 1 && UndoSwap.opacity(1, arrives: true) == 1)
        #expect(UndoSwap.blur(0, arrives: false) == 0 && UndoSwap.blur(1, arrives: true) == 0)
    }

    @Test func aTapIsFasterThanTheTimeRunningOut() {
        #expect(Animation.undoSwap(on: false, taken: true) == .strongEaseOut(0.2))
        #expect(Animation.undoSwap(on: false, taken: false) == .spring(duration: 0.32, bounce: 0))
        #expect(Animation.undoSwap(on: true, taken: true) == Animation.undoSwap(on: true, taken: false))
    }

    @Test func theSideKeysGoStraightFromTheHoldToQuiet() {
        for step in 0...100 {
            #expect(UndoQuiet.opacity(quiet: true, lift: Double(step) / 100) == 1 - Backdrop.fog)
        }
        #expect(UndoQuiet.opacity(quiet: false, lift: 1) == 1 - Backdrop.fog)
        #expect(UndoQuiet.opacity(quiet: false, lift: 0) == 1)
    }
}
