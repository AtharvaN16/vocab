import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

/* Draws the cards of the word page from the app's own code, one picture for each step of a card on its way from the pile to the open page. */
@MainActor @Suite(.serialized) struct RenderTests {
    static let out = ProcessInfo.processInfo.environment["WOW_OUT"]! + "/"
    static let box = CGSize(width: 327, height: 470)

    static func word(_ c: ModelContext, _ text: String, _ defs: [String], ex: [[String]], syn: [String], ant: [String], origin: String, roots: [String], saved: [String]) -> Word {
        let w = Word(text: text, senses: defs.enumerated().map { Sense(partOfSpeech: "Noun", definition: $0.element, examples: ex.indices.contains($0.offset) ? ex[$0.offset] : []) })
        var k = Curated()
        for (i, d) in defs.enumerated() {
            let s = CuratedSense(partOfSpeech: "Noun", definition: d)
            k.senses.append(s)
            if ex.indices.contains(i) { k.examples += ex[i].map { CuratedExample(text: $0, senseID: s.id) } }
        }
        w.curated = k
        var d = WordDetails(); d.senseTags = []; d.synonyms = syn; d.antonyms = ant
        w.details = d
        w.origin = WordOrigin(text: origin, relatives: roots)
        c.insert(w)
        for t in saved { c.insert(Word(text: t, senses: [Sense(partOfSpeech: "Noun", definition: "Saved.", examples: [])])) }
        try? c.save()
        return w
    }
    static func make(_ name: String, _ c: ModelContext) -> Word {
        name == "s"
            ? word(c, "sanguine", ["Cheerfully hopeful, even when things look bad.", "Of a deep blood red."],
                   ex: [["She stayed sanguine all through the trial.", "He took a sanguine view of his debts."], ["A sanguine light filled the hall at dusk."]],
                   syn: ["hopeful", "buoyant", "optimistic", "assured", "ruddy", "florid", "rosy", "confident"], ant: ["despondent", "gloomy", "pallid", "wan"],
                   origin: "From Latin *sanguis*, blood, which was once thought to make people cheerful.", roots: ["sangfroid", "sangria", "consanguinity"], saved: ["hopeful", "ruddy", "confident", "sangfroid"])
            : word(c, "circumlocution", ["The use of many words where a few would do.", "A roundabout expression."],
                   ex: [["His answer was a masterpiece of circumlocution."], ["She smiled at the polite circumlocution."]],
                   syn: ["periphrasis", "wordiness", "indirectness", "evasion"], ant: ["brevity", "directness"],
                   origin: "From Latin *circumlocutio*, from circum, around, and loqui, to speak.", roots: ["eloquent", "loquacious", "soliloquy"], saved: ["eloquent", "brevity"])
    }
    static func settle(_ r: ImageRenderer<AnyView>, _ n: Int) { for _ in 0..<n { _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.02)) } }
    static func save(_ name: String, _ r: ImageRenderer<AnyView>) throws { try #require(r.uiImage?.pngData()).write(to: URL(fileURLWithPath: out + name + ".png")) }
    static func still(_ name: String, _ view: some View, scale: CGFloat = 4) throws {
        let r = ImageRenderer(content: AnyView(view.environment(\.colorScheme, .dark))); r.scale = scale
        settle(r, 2); try save(name, r)
    }

    @Test(arguments: ["s", "c"]) func cards(_ name: String) throws {
        let track = PileTrack(cards: CardTrack()); track.cards.step = 351
        Lab.pile = track
        let container = try VocabStore.inMemory(), item = Self.make(name, container.mainContext)
        let page = ImageRenderer(content: AnyView(ZStack {
            Color.black
            WordDetailView(word: item).safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
        }.frame(width: 375, height: 812).modelContainer(container).environment(\.colorScheme, .dark)))
        page.scale = 2
        Self.settle(page, 14); try Self.save("page-\(name)", page)
        let cards = Lab.cards, last = cards.count - 1
        var tall: [Int: Double] = [:]
        for i in cards.indices { tall[i] = Double(track.texts[i] ?? 0) }
        track.scroll.jump(to: track.reach); Self.settle(page, 3); try Self.save("page-\(name)-end", page)
        track.scroll.jump(to: 0)
        for i in cards.indices {
            track.open(i)
            let steps = name == "s" && i > 1 ? 14 : 7
            track.lift.jump(to: 1); Self.settle(page, 3)
            if name == "s", i == 2 { try Self.save("page-s-open", page) }
            let one = ImageRenderer(content: AnyView(
                CardPage(page: cards[i].pages[0], roll: CardTrack.Roll(section: i, page: 0), track: track.cards, height: Self.box.height, pose: nil, pile: i < last ? track : nil)
                    .frame(width: Self.box.width, height: Self.box.height)
                    .background { Theme.cardShape.fill(Theme.tabCard).overlay { CardSurface(paper: .pile) } }
                    .clipShape(Theme.cardShape)
                    .environment(\.onPile, true).environment(\.cardRoom, Self.box.height)
                    .modelContainer(container).environment(\.colorScheme, .dark)))
            one.scale = 2
            for k in 0...steps {
                track.lift.jump(to: CGFloat(k) / CGFloat(steps)); Self.settle(page, 1); Self.settle(one, k == 0 ? 8 : 3)
                try Self.save("\(name)-\(i)-\(k)", one)
            }
            track.close(); track.lift.jump(to: 0); Self.settle(page, 2)
        }
        let text = "{" + tall.keys.sorted().map { "\"\($0)\":\(tall[$0]!)" }.joined(separator: ",") + "}"
        try text.write(toFile: Self.out + "\(name)-size.json", atomically: true, encoding: .utf8)
        print("CARDS", name, cards.count, text, "reach", track.reach)
        try Self.still("deck-\(name)", CardFace(word: item, surface: false).frame(width: 325, height: 457).background { CardSurface() }.clipShape(Theme.cardShape).environment(\.cardTitleHint, 261).modelContainer(container), scale: 2)
        try Self.still("face-\(name)", CardFace(word: item, surface: false).environment(\.cardFacePart, .meaning).frame(width: 325, height: 457).environment(\.cardTitleHint, 261).modelContainer(container), scale: 2)
    }

    @Test func glyphs() throws {
        let box = Theme.headerButton
        try Self.still("g-x", Image(systemName: "xmark").font(.system(size: 17, weight: Theme.glyphWeight)).foregroundStyle(Color.ink).frame(width: box, height: box))
        try Self.still("g-ask", AISparkle(size: 22, tint: .ink).frame(width: box, height: box))
        try Self.still("g-save", FilledIcon(glyph: BookmarkIcon(), lineWidth: 2).frame(width: 19, height: 19).foregroundStyle(.ink).frame(width: box, height: box))
        try Self.still("g-edit", FilledIcon(glyph: EditIcon(), lineWidth: 2).frame(width: 19, height: 19).foregroundStyle(.ink).frame(width: box, height: box))
        try Self.still("g-say", Image(systemName: "speaker.wave.2.fill").font(.system(size: 24, weight: .semibold)).foregroundStyle(.ink).frame(width: box, height: box))
        for k in 0...3 { try Self.still("g-say-\(k)", Image(systemName: "speaker.wave.2.fill", variableValue: Double(k) / 3).font(.system(size: 24, weight: .semibold)).foregroundStyle(.ink).frame(width: box, height: box)) }
        try Self.still("g-gear", DeckLeadGlyph(back: false).foregroundStyle(Color.ink).frame(width: 56, height: 56))
        try Self.still("g-plus", PlusCloseGlyph(morph: 0).foregroundStyle(Color.ink).frame(width: 56, height: 56))
        try Self.still("g-cards", CardsCrossGlyph(cross: 0).foregroundStyle(Color.ink).frame(width: 56, height: 56))
        try Self.still("g-shuffle", ShuffleGlyph().foregroundStyle(Color.ink).frame(width: 56, height: 56))
        try Self.still("g-quiz", PracticeKey().foregroundStyle(Color.ink).frame(width: 56, height: 56))
        for size in [40.0, 64.0] { try Self.still("t-\(Int(size))", Text("Sanguine").font(.system(size: size, weight: Theme.titleWeight)).tracking(Theme.wordTracking * size / 40).foregroundStyle(.ink)) }
    }
}
