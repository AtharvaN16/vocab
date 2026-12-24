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

    @Test(arguments: [
        ("light, gleam, glow", nil, "light, gleam"),
        ("to hurry; to rush", nil, "to hurry, to rush"),
        ("home, dwelling, house", "house", "home, house"),
        ("to run, to ride (a horse, etc.)", nil, "to run, to ride (a horse, etc.)"),
        ("bank (financial institution)", "bank", "bank (financial institution)"),
        ("glad [with de]", nil, "glad"),
        ("water, a liquid that is transparent, colorless and tasteless in its pure form", nil, "water"),
        ("a way, (on) the way; a route/course (e.g. an airway or sea route)", nil, "a way, (on) the way"),
        ("a small bird with a long tail, found near rivers", nil, "a small bird with a long tail, found near rivers"),
    ] as [(String, String?, String)])
    func wordListsGetShort(definition: String, asked: String?, shown: String) {
        #expect(Gloss.tidy(definition, keeping: asked) == shown)
    }

    @Test func meaningsLeaveGrammarNotesOut() {
        let senses = [("Noun", "house"), ("Verb", "third-person singular present indicative"),
                      ("Verb", "second-person singular imperative")]
            .map { Sense(partOfSpeech: $0.0, definition: $0.1, examples: []).marked(.spanish, article: "la") }
        #expect(Gloss.meanings(senses, tags: nil).map(\.definition) == ["house"])
    }

    @Test func savedMeaningLeadsAndIsNotRepeated() throws {
        let context = try makeTestContext()
        let senses = ["home, dwelling, house", "sheath, case"]
            .map { Sense(partOfSpeech: "Noun", definition: $0, examples: []) }
        let found = WordLookup(headword: "집", senses: senses, details: nil, searched: nil, article: nil)
        let entry = try #require(ForeignEntry(found, word: "집", language: .korean, article: nil, english: "house"))
        let word = try #require(Word.save(entry.headword, senses: entry.senses, details: nil, leading: entry.lead, in: context))
        #expect(word.shownSenses(tags: nil).map(\.definition) == ["home, house", "sheath, case"])
        #expect(Word.save(entry.headword, senses: entry.senses, details: nil, leading: entry.lead, in: context) == nil)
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
}
