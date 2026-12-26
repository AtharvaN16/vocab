import CoreGraphics
import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor @Suite struct CollectionShiftTests {
    static let frame = 1.0 / 120
    static let pitch = StackMetrics.browseHeight + StackMetrics.tileGap

    let context: ModelContext
    let slots = StackSlots()
    let shift: StackEditShift
    let tiles: [StackLead]

    init() throws {
        context = try makeTestContext()
        shift = StackEditShift(slots: slots)
        slots.page = CGRect(x: 0, y: 44, width: 375, height: 734)
        slots.scroll = StackScrollSpot(offset: 0, visible: 734)
        var list: [StackLead] = [.all]
        for i in 0..<7 {
            let c = WordCollection(name: "Own \(i)", order: i, color: .teal)
            context.insert(c)
            list.append(.collection(c.persistentModelID))
        }
        tiles = list + [.lessons]
    }

    var own: [PersistentIdentifier] {
        tiles.compactMap { if case .collection(let id) = $0 { id } else { nil } }
    }

    func run(_ seconds: Double, each: () -> Void = {}) {
        for _ in 0..<Int((seconds / Self.frame).rounded()) {
            shift.advance(Self.frame)
            each()
        }
    }

    func move(edit: Bool, from offset: CGFloat = 0) {
        slots.scroll.offset = offset
        shift.begin(edit: edit, tiles: tiles, calm: false)
        run(1.4)
    }

    @Test func springArrivesWithoutPassingTheGoal() {
        var spring = StackSpring(at: 0)
        spring.aim(at: 1, duration: 0.4)
        var most: CGFloat = 0
        for _ in 0..<200 { spring.step(Self.frame); most = max(most, spring.x) }
        #expect(spring.resting)
        #expect(most <= 1)
    }

    @Test func oneLongFrameEqualsManyShortOnes() {
        var long = StackSpring(at: 0), short = StackSpring(at: 0)
        long.aim(at: 1, duration: 0.4)
        short.aim(at: 1, duration: 0.4)
        long.step(0.12)
        for _ in 0..<12 { short.step(0.01) }
        #expect(abs(long.x - short.x) < 0.0001)
    }

    @Test func oneListIsAlwaysClearlyThere() {
        for mix in stride(from: CGFloat(0), through: 1, by: 0.01) {
            #expect(max(StackEditMove.tiles(mix), StackEditMove.rows(mix)) > 0.5)
        }
        #expect(StackEditMove.tiles(0) == 1 && StackEditMove.rows(0) == 0)
        #expect(StackEditMove.tiles(1) == 0 && StackEditMove.rows(1) == 1)
    }

    @Test func bothWaysSwapEquallySoon() {
        func swapped(edit: Bool) -> Int {
            shift.begin(edit: edit, tiles: tiles, calm: false)
            var frames = 0
            while (shift.mix < 0.5) == edit { shift.advance(Self.frame); frames += 1 }
            run(1.4)
            return frames
        }
        let opening = swapped(edit: true), closing = swapped(edit: false)
        #expect(opening == closing && opening <= 9)
    }

    @Test func editAndDoneEndAtRest() {
        shift.begin(edit: true, tiles: tiles, calm: false)
        #expect(shift.moving && shift.p == 0)
        run(1.4)
        #expect(!shift.moving && shift.p == 1 && shift.mix == 1)
        shift.begin(edit: false, tiles: tiles, calm: false)
        #expect(shift.moving && shift.p == 1)
        run(1.4)
        #expect(!shift.moving && shift.p == 0 && shift.mix == 0)
        #expect(shift.scroll.y == nil)
    }

    @Test(arguments: [0.02, 0.05, 0.09, 0.14, 0.22, 0.35, 0.6])
    func doneWhileOpeningTurnsBackWithoutAJump(after: Double) {
        func fastest(_ seconds: Double) -> CGFloat {
            var last = (shift.p, shift.mix), most: CGFloat = 0
            run(seconds) {
                most = max(most, abs(shift.p - last.0), abs(shift.mix - last.1))
                last = (shift.p, shift.mix)
            }
            return most
        }
        shift.begin(edit: false, tiles: tiles, calm: false)
        let closing = fastest(1.4)
        shift.begin(edit: true, tiles: tiles, calm: false)
        run(after)
        shift.begin(edit: false, tiles: tiles, calm: false)
        #expect(fastest(1.4) <= closing * 1.05)
        #expect(!shift.moving && shift.p == 0)
        #expect(shift.scroll.y == nil)
    }

    @Test func scrollMovesOnlyWhenTheListWasScrolled() {
        slots.scroll.offset = 460
        shift.begin(edit: true, tiles: tiles, calm: false)
        #expect(shift.seat?.locked == true)
        #expect(shift.seat?.browseTop == 0 && shift.seat?.editTop == 460)
        run(1.4)
        #expect(shift.scroll.y == 0)

        slots.scroll.offset = 0
        shift.begin(edit: false, tiles: tiles, calm: false)
        #expect(shift.seat?.locked == true)
        #expect(shift.seat?.browseTop == -460 && shift.seat?.editTop == 0)
        run(1.4)
        #expect(shift.scroll.y == 460)
    }

    @Test func theListStaysLongEnoughToHoldItsPlace() {
        var seat = StackEditSeat(editing: true, browseAt: 900, editAt: 0, heldAt: 900, reach: 734)
        #expect(seat.height(browse: 1800, edit: 500) == 1634)
        seat = StackEditSeat(editing: false, browseAt: 900, editAt: 0, heldAt: 0, reach: 734)
        #expect(seat.height(browse: 1800, edit: 500) == 900)
        seat = StackEditSeat(editing: true, reach: 734)
        #expect(seat.height(browse: 1800, edit: 500) == 500)
    }

    @Test func doneAfterDeletingStaysInsideTheShorterList() throws {
        move(edit: true, from: 1000)
        slots.scroll.offset = 0
        let left = Array(tiles.prefix(5))
        shift.begin(edit: false, tiles: left, calm: false)
        let content = StackMetrics.listTop + 5 * Self.pitch - StackMetrics.tileGap + StackMetrics.listBottom
        #expect(abs(try #require(shift.seat).browseAt - (content - 734)) < 0.01)
    }

    @Test(arguments: [CGFloat(0), 460, 900], [true, false])
    func onlyTilesOffTheScreenAreLeftOut(offset: CGFloat, edit: Bool) throws {
        if !edit { move(edit: true, from: offset) }
        slots.scroll.offset = edit ? offset : 0
        shift.begin(edit: edit, tiles: tiles, calm: false)
        let seat = try #require(shift.seat)
        #expect(!seat.unseen.isEmpty)
        for (i, lead) in tiles.enumerated() where seat.unseen.contains(lead) {
            let top = StackMetrics.listTop + CGFloat(i) * Self.pitch - seat.browseAt
            #expect(top + StackMetrics.browseHeight <= 0 || top - StackEditMove.rise >= slots.page.height)
        }
        shift.showAll()
        #expect(shift.seat?.unseen.isEmpty == true)
        shift.finish()
    }

    @Test func finishLeavesEveryFrameAtRest() throws {
        move(edit: true)
        shift.begin(edit: false, tiles: tiles, calm: false)
        run(0.1)
        #expect(shift.p > 0.05)
        for (i, lead) in tiles.enumerated() {
            slots.frames[lead] = CGRect(x: 24, y: 130 + CGFloat(i) * Self.pitch - StackEditMove.rise * shift.p, width: 327, height: 100)
        }
        shift.finish()
        #expect(!shift.moving && shift.p == 0)
        for (i, lead) in tiles.enumerated() {
            #expect(abs(try #require(slots.frames[lead]).minY - (130 + CGFloat(i) * Self.pitch)) < 0.01)
        }
    }

    @Test func rowsGetReadyOneByOneAndOnlyAtRest() async {
        await shift.prepare(Array(own.prefix(3)))
        #expect(shift.ready == Set(own.prefix(3)))
        shift.begin(edit: true, tiles: tiles, calm: false)
        await shift.prepare(Array(own.prefix(4)))
        #expect(shift.ready == Set(own.prefix(3)))
        shift.finish()
    }

    @Test func miniCardsFollowAChangedMeaning() {
        let memory = StackMiniMemory()
        let word = Word(text: "loam", senses: [Sense(partOfSpeech: "Noun", definition: "Soft, rich soil.", examples: [])])
        context.insert(word)
        #expect(memory.mini(word).meaning == word.primaryDefinition)
        word.sensesData = (try? JSONEncoder().encode([Sense(partOfSpeech: "Noun", definition: "Dark earth.", examples: [])])) ?? Data()
        #expect(memory.mini(word).meaning == "Dark earth.")
        #expect(memory.mini(word).meaning == word.primaryDefinition)
    }
}
