import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct LanguageTests {
    @discardableResult
    func make(_ text: String, _ language: Language, article: String? = nil, definition: String = "Bread",
              in context: ModelContext) -> Word {
        let sense = Sense(partOfSpeech: "Noun", definition: definition, examples: []).marked(language, article: article)
        let word = Word(text: text, senses: [sense], createdAt: Date(timeIntervalSince1970: 1_760_000_000))
        context.insert(word)
        return word
    }

    @Test(arguments: [
        ("luz", "f", Language.spanish, "la"), ("sol", "m", .spanish, "el"), ("agua", "f", .spanish, "el"),
        ("alba", "f", .spanish, "el"), ("gafas", "f-p", .spanish, "las"), ("lumière", "f", .french, "la"),
        ("eau", "f", .french, "l’"), ("école", "f", .french, "l’"), ("homme", "m", .french, "l’"),
        ("héros", "m", .french, "le"), ("héroïne", "f", .french, "l’"), ("œil", "m", .french, "l’"), ("gens", "m-p", .french, "les"),
    ])
    func nounsGetTheirArticle(noun: String, gender: String, language: Language, article: String) {
        #expect(Article.of(noun, gender: gender, in: language) == article)
    }

    @Test func unclearGenderGetsNoArticle() {
        #expect(Article.of("artista", gender: "mfbysense", in: .spanish) == nil)
        #expect(Article.of("빛", gender: "", in: .korean) == nil)
    }

    @Test func articlesJoinAndStrip() {
        #expect(Article.join("l’", "eau") == "l’eau")
        #expect(Article.join("la", "luz") == "la luz")
        #expect(Article.join(nil, "correr") == "correr")
        #expect(Article.strip("l'eau", in: .french) == "eau")
        #expect(Article.strip("La luz", in: .spanish) == "luz")
        #expect(Article.strip("to run", in: .english) == "run")
        #expect(Article.strip("la", in: .spanish) == "la")
    }

    @Test func sameSpellingStaysTwoWords() throws {
        let context = try makeTestContext()
        make("pan", .english, definition: "A cooking vessel", in: context)
        make("pan", .spanish, article: "el", in: context)
        #expect(WordMerge.mergeDuplicateWords(in: context) == 0)
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 2)
        #expect(Word.find("pan", in: context)?.title == "pan")
        #expect(Word.find("Pan", language: .spanish, in: context)?.title == "el pan")
        #expect(Word.find("pan", language: .french, in: context) == nil)
    }

    @Test func sameWordInOneLanguageMerges() throws {
        let context = try makeTestContext()
        make("luz", .spanish, article: "la", in: context)
        make("Luz", .spanish, article: "la", in: context)
        #expect(WordMerge.mergeDuplicateWords(in: context) == 1)
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 1)
    }

    @Test func savingFindsTheWordOfThatLanguage() throws {
        let context = try makeTestContext()
        make("pan", .english, in: context)
        let sense = Sense(partOfSpeech: "Noun", definition: "Bread", examples: []).marked(.spanish, article: "el")
        let first = Word.findOrInsert("pan", senses: [sense], in: context)
        #expect(first.inserted)
        let again = Word.findOrInsert("pan", senses: [sense], in: context)
        #expect(!again.inserted)
        #expect(again.word === first.word)
        #expect(again.word.language == .spanish)
    }

    @Test func englishDataIsWrittenAsBefore() throws {
        let sense = Sense(partOfSpeech: "Noun", definition: "Says \"language\":\"fr\" aloud", examples: [])
            .marked(.english, article: nil)
        let data = try JSONEncoder().encode([sense])
        let object = try #require(JSONSerialization.jsonObject(with: data) as? [[String: Any]])
        #expect(object[0]["language"] == nil)
        #expect(object[0]["article"] == nil)
        #expect(WordKey.language(in: data) == .english)
    }

    @Test func backupKeepsLanguages() throws {
        let context = try makeTestContext()
        let english = make("pan", .english, definition: "A cooking vessel", in: context)
        let spanish = make("pan", .spanish, article: "el", in: context)
        let french = make("eau", .french, article: "l’", definition: "Water", in: context)
        let food = WordCollection(name: "Food", order: 1)
        context.insert(food)
        spanish.collections.append(food)
        french.collections.append(food)
        food.wordOrder = [french.token, spanish.token]
        spanish.linksOut.append(french)
        try context.save()

        let data = try BackupCodec.encode(BackupCodec.snapshot(context, allWords: .init(sort: "newest", order: [])))
        let other = try makeTestContext()
        let result = try BackupImporter.apply(BackupCodec.decode(data), to: other)
        #expect(result.added == 3)
        let back = try #require(Word.find("pan", language: .spanish, in: other))
        #expect(back.title == "el pan")
        #expect(back.collections.map(\.name) == ["Food"])
        #expect(back.linksOut.map(\.title) == ["l’eau"])
        #expect(Word.find("pan", in: other)?.collections.isEmpty == true)
        let restored = try #require(try other.fetch(FetchDescriptor<WordCollection>()).first)
        #expect(restored.wordOrder == ["fr:eau", "es:pan"])
        #expect(english.language == .english)
    }

    @Test func translationTableGivesOneMainAnswer() {
        let page = """
        ===Etymology 1===
        ====Noun====
        # Visible radiation.
        =====Translations=====
        {{trans-top|electromagnetic waves}}
        * French: {{t+|fr|lumière|f}}
        * Korean: {{t+|ko|빛}}
        * Spanish: {{t+|es|luz|f}}
        {{trans-bottom}}
        {{trans-top|source of illumination}}
        * Spanish: {{t+|es|lámpara|f}}
        {{trans-bottom}}
        {{checktrans-top}}
        * Spanish: {{t-check|es|lumbre|f}}
        {{trans-bottom}}
        """
        #expect(TranslationTable.first(in: page, for: .spanish)?.title == "la luz")
        #expect(TranslationTable.first(in: page, for: .french)?.title == "la lumière")
        #expect(TranslationTable.first(in: page, for: .korean)?.title == "빛")
    }

    @Test func wordsWithAnEntryComeFirst() {
        let page = """
        ====Verb====
        {{trans-top|to recall}}
        * Korean: {{t|ko|친구(親舊)}}, {{t+|ko|벗}}
        * Spanish: {{t|es|[[acordarse]]\u{200B}/\u{200B}[[alcordarse]] [[de]]}}, {{t|es|[[con]] [[velocidad]]}}, {{t+|es|recordar}}
        * French: {{t|fr|se [[souvenir]]}}
        {{trans-bottom}}
        """
        #expect(TranslationTable.first(in: page, for: .spanish)?.title == "recordar")
        #expect(TranslationTable.first(in: page, for: .french)?.title == "se souvenir")
    }

    @Test func koreanDropsTheHanja() {
        let page = "====Noun====\n{{trans-top|x}}\n* Korean: {{t+|ko|시간(時間)}}, {{t+|ko|때}}"
        #expect(TranslationTable.first(in: page, for: .korean)?.title == "시간")
    }

    @Test func missingTranslationIsNil() {
        #expect(TranslationTable.first(in: "====Noun====\n{{trans-top|x}}\n* German: {{t|de|Licht|n}}", for: .french) == nil)
    }

    @Test func glossTakesTheMeaningThatWasAsked() {
        let senses = [Sense(partOfSpeech: "Adjective", definition: "Agile, quick", examples: []),
                      Sense(partOfSpeech: "Adjective", definition: "Light, not heavy", examples: [])]
        #expect(Gloss.pick(senses, meaning: "light", tags: nil)?.definition == "Light, not heavy")
        #expect(Gloss.pick(senses, meaning: "", tags: nil)?.definition == "Agile, quick")
        #expect(Gloss.pick(senses, meaning: "bank", tags: nil) == nil)
        #expect(Gloss.short("Light, not heavy") == "light")
        #expect(Gloss.short("To run (move fast); to flow") == "to run")
    }

    @Test func foreignWordKeepsOnlyTheWordThatWasTyped() throws {
        let context = try makeTestContext()
        let word = try #require(Word.keep(try entry("house"), in: context)).word
        #expect(word.shownSenses(tags: nil).map(\.definition) == ["house"])
        #expect(word.primaryDefinition == "house")
        #expect(word.curated?.examples.map(\.text) == ["집에 가요.", "우리 집이에요."])
        #expect(word.curated?.examples.first?.lines == ExampleLines(latin: "Jib-e gayo.", english: "I am going home."))
        #expect(word.senses.count == 2)
    }

    @Test func aSecondLookUpAddsItsMeaning() throws {
        let context = try makeTestContext()
        let word = try #require(Word.keep(try entry("house"), in: context)).word
        #expect(Word.keep(try entry("a house"), in: context) == nil)
        let second = try #require(Word.keep(try entry("sheath"), in: context))
        #expect(second.word === word)
        #expect(word.primaryDefinition == "house, sheath")
        #expect(word.means("case") == false)
        second.undo()
        #expect(word.primaryDefinition == "house")
        #expect(try context.fetchCount(FetchDescriptor<Word>()) == 1)
    }

    private func entry(_ english: String) throws -> ForeignEntry {
        let lines = ["집에 가요.": ExampleLines(latin: "Jib-e gayo.", english: "I am going home."),
                     "우리 집이에요.": ExampleLines(latin: "Uri jib-ieyo.", english: "This is our house.")]
        let senses = [Sense(partOfSpeech: "Noun", definition: "home, dwelling, house",
                            examples: ["집", "집에 가요.", "우리 집이에요."], lines: lines),
                      Sense(partOfSpeech: "Noun", definition: "sheath, case", examples: [])]
        let found = WordLookup(headword: "집", senses: senses, details: nil, searched: nil, article: nil)
        return try #require(ForeignEntry(found, word: "집", language: .korean, article: nil, english: english))
    }

    @Test func earlierForeignWordsShowOneMeaning() throws {
        let context = try makeTestContext()
        let word = make("빛", .korean, definition: "light, gleam, glow", in: context)
        #expect(word.primaryDefinition == "light")
        var old = Curated()
        old.senses = [CuratedSense(partOfSpeech: "Noun", definition: "light, gleam"),
                      CuratedSense(partOfSpeech: "", definition: "my own note")]
        old.addExample("내 문장이에요.", to: old.senses[1].id)
        word.curated = old
        #expect(word.shownSenses(tags: nil).map(\.definition) == ["light", "my own note"])
        #expect(word.translations.examples.map(\.text) == ["내 문장이에요."])
        #expect(word.translations.translated == false)
    }

    @Test func exampleLinesComeFromTheDictionary() {
        let parsed: [[String: Any]] = [
            ["example": "<b>빛</b>이 있어라.", "transliteration": "<b>Bich</b>-i isseora.", "translation": "Let there be <b>light</b>."],
            ["example": "빛과 그림자"],
        ]
        #expect(Wiktionary.lines(parsed) == ["빛이 있어라.": ExampleLines(latin: "Bich-i isseora.", english: "Let there be light.")])
        #expect(Wiktionary.lines(nil) == nil)
    }

    @Test func relatedWordsBelongToTheirMeaning() throws {
        let page = """
        ===Noun===
        # [[light]], [[gleam]]
        #: {{syn|ko|광(光)}}
        # [[color]], [[hue]]
        #: {{syn|ko|색(色)|색깔}}
        #: {{ant|ko|무색(無色)}}
        """
        let details = WikitextEntry(page, language: .korean).structured
        #expect(details.synonyms == ["광", "색", "색깔"])
        let senses = ["light, gleam", "color, hue"].map { Sense(partOfSpeech: "Noun", definition: $0, examples: []) }
        let found = WordLookup(headword: "빛", senses: senses, details: details)
        let light = try #require(ForeignEntry(found, word: "빛", language: .korean, article: nil, english: "light"))
        #expect(light.details?.synonyms == ["광"])
        #expect(light.details?.antonyms == [])
        let color = try #require(ForeignEntry(found, word: "빛", language: .korean, article: nil, english: "color"))
        #expect(color.details?.synonyms == ["색", "색깔"])
        #expect(light.details?.joined(with: color.details).synonyms == ["광", "색", "색깔"])
        #expect(WikitextEntry(page.replacingOccurrences(of: "ko|", with: "en|")).structured.senseTags?.contains { $0.synonyms != nil } == false)
    }

    @Test func aRelatedWordOpensInTheSameMeaning() throws {
        let senses = ["storeroom", "light, ray", "a source of light"].map { Sense(partOfSpeech: "Noun", definition: $0, examples: []) }
        func shown(_ senses: [Sense], _ hint: String?) -> String? {
            ForeignEntry(WordLookup(headword: "광", senses: senses, details: nil), word: "광", language: .korean, article: nil,
                         english: nil, hint: hint)?.lead.definition
        }
        #expect(shown(senses, "light") == "light")
        #expect(shown(senses, nil) == "storeroom")
        #expect(shown(senses, "gloss") == "storeroom")
        #expect(shown([senses[2]], "light") == "a source of light")
    }

    @Test func writtenExamplesBringTheirLines() {
        let korean = ExamplePrompt.parse("1. 빛이 밝아요. | Bichi balgayo. | “The light is bright.”\nHere you go:", word: "빛",
                                         existing: [], count: 2, language: .korean)
        #expect(korean.map(\.text) == ["빛이 밝아요."])
        #expect(korean.first?.lines == ExampleLines(latin: "Bichi balgayo.", english: "The light is bright."))
        let french = ExamplePrompt.parse("La lumière entre par la fenêtre. | Light comes in through the window.", word: "lumière",
                                         existing: [], count: 1, language: .french)
        #expect(french.first?.lines == ExampleLines(english: "Light comes in through the window."))
        #expect(ExamplePrompt.parse("빛이 밝아요.", word: "빛", existing: [], count: 1, language: .korean).first?.lines == nil)
        #expect(ExamplePrompt.parse("The light | dark contrast is strong.", word: "light", existing: [], count: 1).map(\.text)
            == ["The light | dark contrast is strong."])
        let spoken = WrittenExample(spoken: "빛이 밝아요. (The light is bright.)", language: .korean)
        #expect(spoken.text == "빛이 밝아요." && spoken.lines?.english == "The light is bright.")
        #expect(WrittenExample(spoken: "He left (early).", language: .english).text == "He left (early).")
    }

    @Test func englishExamplesAreWrittenAsBefore() throws {
        var c = Curated()
        c.addExample("A light rain fell.", to: nil)
        let text = try #require(String(data: JSONEncoder().encode(c), encoding: .utf8))
        #expect(!text.contains("lines") && !text.contains("translated"))
    }

    @Test func wordWithoutAnEntryKeepsTheEnglishWord() throws {
        let entry = try #require(ForeignEntry(nil, word: "luz", language: .spanish, article: "la", english: "light"))
        #expect(entry.lead.definition == "light")
        #expect(entry.senses.first?.language == .spanish)
        #expect(ForeignEntry(nil, word: "luz", language: .spanish, article: nil, english: nil) == nil)
    }

    @Test func regionalMeaningStillWinsWhenAsked() {
        let senses = [Sense(partOfSpeech: "Noun", definition: "potato", examples: []),
                      Sense(partOfSpeech: "Noun", definition: "piece of rubbish", examples: [])]
        let tags = [SenseTag(words: ["potato"], labels: ["philippines"]), SenseTag(words: ["piece", "rubbish"], labels: ["colloquial"])]
        #expect(!SenseRanker.isOwnMeaning(senses[0], tags: tags))
        #expect(Gloss.pick(senses, meaning: "potato", tags: tags)?.definition == "potato")
        #expect(Gloss.pick(senses, meaning: "", tags: tags)?.definition == "piece of rubbish")
    }

    @Test(arguments: [
        ("correr", Language.spanish, "Corrió hasta la puerta.", true), ("dormir", .spanish, "El niño duerme.", true),
        ("luz", .spanish, "Las luces se apagan.", true), ("luz", .spanish, "Un andaluz canta.", false),
        ("cheval", .french, "Les chevaux courent.", true), ("먹다", .korean, "밥을 먹었어요.", true),
        ("가다", .korean, "학교에 갔어요.", true), ("light", .english, "A light rain fell.", true),
    ])
    func wordFormsAreFound(word: String, language: Language, sentence: String, found: Bool) throws {
        let regex = try #require(WordForms.regex(for: word, in: language))
        let hit = regex.firstMatch(in: sentence, range: NSRange(sentence.startIndex..., in: sentence)) != nil
        #expect(hit == found)
    }

    @Test func quizMixesOnlyOneLanguage() throws {
        let context = try makeTestContext()
        let target = make("luz", .spanish, article: "la", definition: "Light", in: context)
        var pool = [target]
        for (w, d) in [("agua", "Water"), ("puerta", "Door"), ("silla", "Chair"), ("mesa", "Table")] {
            pool.append(make(w, .spanish, article: "la", definition: d, in: context))
        }
        for (w, d) in [("lucid", "Easy to follow"), ("ardent", "Full of heat"), ("placid", "Calm"), ("terse", "Short")] {
            pool.append(make(w, .english, definition: d, in: context))
        }
        let quiz = try #require(QuizMaker.target(for: target, pool: pool))
        #expect(Set(quiz.others.map(\.word)).isSubset(of: ["agua", "puerta", "silla", "mesa"]))
    }

    @Test func eachLanguageHasItsOwnDeck() throws {
        let context = try makeTestContext()
        make("lucid", .english, in: context)
        make("luz", .spanish, article: "la", in: context)
        make("lumière", .french, article: "la", in: context)
        let words = try context.fetch(FetchDescriptor<Word>())
        #expect(DeckScope.all.words(from: words).map(\.token) == ["lucid"])
        #expect(DeckScope.language(.spanish).words(from: words).map(\.token) == ["es:luz"])
        #expect(DeckScope.language(.french).words(from: words).map(\.token) == ["fr:lumière"])
        #expect(DeckScope.language(.korean).words(from: words).isEmpty)
    }

    @Test func aForeignWordCanAlsoSitInACollection() throws {
        let context = try makeTestContext()
        let favorites = WordCollection(name: "Favorites", isFavorites: true)
        context.insert(favorites)
        make("luz", .spanish, article: "la", in: context).collections.append(favorites)
        let words = try context.fetch(FetchDescriptor<Word>())
        #expect(DeckScope.collection(favorites).words(from: words).count == 1)
        #expect(DeckScope.language(.spanish).words(from: words).count == 1)
        #expect(DeckScope.all.words(from: words).isEmpty)
    }

    @Test func eachLanguageKeepsItsOwnOrder() {
        let spanish = AllWordsOrder.of(.spanish).backup, all = AllWordsOrder.shared.backup
        defer { AllWordsOrder.of(.spanish).backup = spanish }
        DeckScope.language(.spanish).setCustomOrder(["es:sol", "es:luz"])
        #expect(DeckScope.language(.spanish).sort == .custom)
        #expect(DeckScope.language(.spanish).customOrder == ["es:sol", "es:luz"])
        #expect(AllWordsOrder.shared.backup == all)
        #expect(AllWordsOrder.of(.french).order != ["es:sol", "es:luz"])
    }

    @Test func backupCarriesTheOrderOfEachLanguage() throws {
        let context = try makeTestContext()
        make("luz", .spanish, article: "la", in: context)
        let order = AllWordsBackup(sort: "custom", order: ["es:luz"])
        let data = try BackupCodec.encode(BackupCodec.snapshot(context, allWords: .init(sort: "newest", order: []),
                                                               languages: ["es": order]))
        let result = try BackupImporter.apply(BackupCodec.decode(data), to: makeTestContext())
        #expect(result.languages == ["es": order])
    }

    @Test func searchOpensInTheLanguageOfTheDeck() {
        let halves = Halves(), before = halves.language
        defer { halves.language = before }
        halves.open(in: .korean)
        #expect(halves.split && halves.language == .korean)
        halves.open(in: nil)
        #expect(!halves.split && halves.language == .korean)
    }
}
