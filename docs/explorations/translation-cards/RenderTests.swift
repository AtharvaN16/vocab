import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Suite(.serialized) struct RenderTests {
    static let out = ProcessInfo.processInfo.environment["SHOT_OUT"]! + "/"

    static func shoot(_ name: String, _ view: some View, in container: ModelContainer, size: CGSize = CGSize(width: 375, height: 812)) {
        let renderer = ImageRenderer(content: ZStack {
            Color.black
            view.safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
        }.frame(width: size.width, height: size.height).modelContainer(container).environment(\.colorScheme, .dark))
        renderer.scale = 2
        try? renderer.uiImage?.pngData()?.write(to: URL(fileURLWithPath: out + name + ".png"))
    }

    static func english(_ c: ModelContext) -> Word {
        let defs = ["Cheerfully hopeful, even when things look bad.", "Of a deep blood red."]
        let ex = [["She stayed sanguine all through the trial.", "He took a sanguine view of his debts."], ["A sanguine light filled the hall at dusk."]]
        let w = Word(text: "sanguine", senses: zip(defs, ex).map { Sense(partOfSpeech: "Adjective", definition: $0, examples: $1) })
        var cu = Curated()
        for (d, e) in zip(defs, ex) {
            let s = CuratedSense(partOfSpeech: "Adjective", definition: d)
            cu.senses.append(s); cu.examples += e.map { CuratedExample(text: $0, senseID: s.id) }
        }
        w.curated = cu
        var d = WordDetails(); d.senseTags = []
        d.ipa = "/ˈsæŋɡwɪn/"
        d.synonyms = ["hopeful", "buoyant", "optimistic", "assured"]; d.antonyms = ["despondent", "gloomy"]
        w.details = d
        w.origin = WordOrigin(text: "From Old French *sanguin*, from Latin *sanguis*, blood, once thought to make people cheerful.", relatives: ["sangfroid", "sangria"])
        c.insert(w); try? c.save(); return w
    }

    static func foreign(_ c: ModelContext, _ text: String, _ l: Language, _ english: String, _ article: String?, _ ex: [(String, ExampleLines)], _ syn: [String], _ ant: [String] = [], pos: String = "Noun") throws -> Word {
        var d = WordDetails(); d.senseTags = []; d.synonyms = syn; d.antonyms = ant
        let s = Sense(partOfSpeech: pos, definition: english, examples: ex.map(\.0), language: l, article: article, lines: Dictionary(uniqueKeysWithValues: ex))
        let look = WordLookup(headword: text, senses: [s], details: d, searched: nil, article: article)
        let e = try #require(ForeignEntry(look, word: text, language: l, article: article, english: english))
        let w = try #require(Word.keep(e, in: c)).word
        var dd = w.details ?? d; dd.senseTags = []; dd.synonyms = syn; dd.antonyms = ant; w.details = dd
        try? c.save(); return w
    }
    static func haus(_ c: ModelContext) throws -> Word {
        try foreign(c, "Haus", .german, "house", "das", [("In dem Haus haben wir mal gewohnt.", ExampleLines(english: "We used to live in that house.")),
            ("Mein Großvater starb in dem Haus, wo ich geboren wurde.", ExampleLines(english: "My grandfather died in the house where I was born."))], ["Gebäude", "Heim"])
    }
    static func bit(_ c: ModelContext) throws -> Word {
        try foreign(c, "빛", .korean, "light", nil, [("빛이 있어라.", ExampleLines(latin: "Bich-i isseora.", english: "Let there be light."))], ["광"], ["어둠"])
    }
    static func madrugada(_ c: ModelContext) throws -> Word { try foreign(c, "madrugada", .spanish, "dawn", "la", [], ["alba", "amanecer"]) }
    static func bada(_ c: ModelContext) throws -> Word {
        try foreign(c, "바다", .korean, "sea", nil, [("바다와 하늘 모두 얼마나 푸르렀는지, 수평선 따위는 누군가 지어낸 이야기일 뿐이라고 나는 확신했다.", ExampleLines(latin: "Bada-wa haneul modu eolmana pureureonneunji, supyeongseon ttawi-neun nugunga jieonaen iyagi-il ppun-irago na-neun hwaksin-haetda.", english: "The sea and the sky were both so blue that I was certain that the horizon was but a story someone had made up."))], [])
    }

    static func nun(_ c: ModelContext) throws -> Word {
        _ = try foreign(c, "눈", .korean, "eye", nil, [("눈을 감아요.", ExampleLines(latin: "Nun-eul gamayo.", english: "I close my eyes."))], ["안구"])
        return try foreign(c, "눈", .korean, "snow", nil, [("눈이 와요.", ExampleLines(latin: "Nun-i wayo.", english: "It is snowing."))], ["안구"])
    }

    @Test func concepts() throws {
        let words: [(String, Int, @MainActor (ModelContext) throws -> Word)] = [
            ("haus", 2, Self.haus), ("bit", 1, Self.bit), ("nun", 2, Self.nun), ("madrugada", 1, Self.madrugada), ("bada", 1, Self.bada)]
        for (name, pages, make) in words {
            for concept in 0...3 {
                for page in 0..<(name == "nun" || concept == 3 ? pages : 1) {
                    let container = try VocabStore.inMemory()
                    let w = try make(container.mainContext)
                    DemoArgs.concept = concept
                    DemoArgs.section = "meaning"
                    DemoArgs.track = CardTrack()
                    DemoArgs.track.fit(count: 3, pages: name == "nun" || concept == 3 ? pages : 1)
                    DemoArgs.track.down.jump(to: CGFloat(page))
                    DemoArgs.track.fit(count: 3, pages: name == "nun" || concept == 3 ? pages : 1)
                    Self.shoot("\(name)-\(concept)-\(page)", WordDetailView(word: w), in: container)
                }
            }
        }
        let container = try VocabStore.inMemory()
        DemoArgs.track = CardTrack()
        DemoArgs.track.fit(count: 4, pages: 2)
        Self.shoot("regular", WordDetailView(word: Self.english(container.mainContext)), in: container)
    }
}
