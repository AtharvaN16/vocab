import Foundation
import SwiftData
import Testing
@testable import Vocab

@MainActor
@Suite struct GermanTests {
    private func sense(_ definition: String, pos: String = "Noun", formOf base: String? = nil) -> Sense {
        Sense(partOfSpeech: pos, definition: definition, examples: [],
              formOf: base.map { FormOf(kind: .inflection, targets: [$0]) })
    }

    @discardableResult
    private func make(_ text: String, article: String? = nil, _ definition: String, pos: String = "Noun",
                      in context: ModelContext) -> Word {
        let word = Word(text: text, senses: [sense(definition, pos: pos).marked(.german, article: article)],
                        createdAt: Date(timeIntervalSince1970: 1_760_000_000))
        context.insert(word)
        return word
    }

    @Test func germanIsOnTheList() {
        #expect(Language.foreign == [.french, .german, .korean, .spanish])
        #expect(Language(rawValue: "de") == .german)
        #expect(Language.german.region == "de-DE" && Language.german.usesLatin)
    }

    @Test(arguments: [
        ("Baum", "m,(e)s,^e", "der"), ("Nacht", "f,^e", "die"), ("Licht", "n,(e)s,er:e", "das"), ("Haus", "n", "das"),
        ("Stille", "f.sg", "die"), ("Eltern", "p", "die"), ("Menschen", "m-p", "die"),
        ("Joghurt", "m[Germany]:n[Austria, Switzerland]", "der"),
    ])
    func nounsGetTheirArticle(noun: String, gender: String, article: String) {
        #expect(Article.of(noun, gender: gender, in: .german) == article)
    }

    @Test(arguments: [("Angestellter", "m"), ("Fremder", "m"), ("Angestellter", "+"), ("Azubi", "mfbysense"), ("Haus", "")])
    func someNounsGetNoArticle(noun: String, gender: String) {
        #expect(Article.of(noun, gender: gender, in: .german) == nil)
    }

    @Test func aNounFromAnAdjectiveLosesTheArticleOfTheTable() throws {
        var details = WordDetails()
        details.gender = "+"
        let found = WordLookup(headword: "Prominenter", senses: [sense("celebrity")], details: details)
        let entry = try #require(ForeignEntry(found, word: "Prominenter", language: .german, article: "der", english: "celebrity"))
        #expect(entry.article == nil)
        #expect(entry.lead.article == nil)
    }

    @Test func typedArticlesAreDropped() {
        #expect(Article.strip("das Haus", in: .german) == "Haus")
        #expect(Article.strip("Eine Katze", in: .german) == "Katze")
        #expect(Article.strip("sich freuen", in: .german) == "freuen")
        #expect(Article.strip("die", in: .german) == "die")
    }

    @Test func translationTableGivesTheNounWithItsArticle() {
        let page = """
        ====Noun====
        {{trans-top|electromagnetic waves}}
        * German: {{t+|de|Licht|n}}
        *: Alemannic German: {{t|gsw|Liecht|n}}
        {{trans-bottom}}
        ====Verb====
        """
        #expect(TranslationTable.first(in: page, for: .german)?.title == "das Licht")
    }

    @Test func capitalsMakeTwoWords() throws {
        let context = try makeTestContext()
        make("essen", "to eat", pos: "Verb", in: context)
        make("Essen", article: "das", "food", in: context)
        #expect(WordMerge.mergeDuplicateWords(in: context) == 0)
        #expect(Word.find("Essen", language: .german, in: context)?.title == "das Essen")
        #expect(Word.find("essen", language: .german, in: context)?.title == "essen")
    }

    @Test func backupKeepsBothSpellings() throws {
        let context = try makeTestContext()
        let verb = make("essen", "to eat", pos: "Verb", in: context)
        let noun = make("Essen", article: "das", "food", in: context)
        let kitchen = WordCollection(name: "Kitchen", order: 1)
        context.insert(kitchen)
        noun.collections.append(kitchen)
        verb.linksOut.append(noun)
        try context.save()
        let data = try BackupCodec.encode(BackupCodec.snapshot(context, allWords: .init(sort: "newest", order: [])))
        let other = try makeTestContext()
        #expect(try BackupImporter.apply(BackupCodec.decode(data), to: other).added == 2)
        #expect(Word.find("Essen", language: .german, in: other)?.collections.map(\.name) == ["Kitchen"])
        #expect(Word.find("essen", language: .german, in: other)?.collections.isEmpty == true)
        #expect(Word.find("essen", language: .german, in: other)?.linksOut.map(\.text) == ["Essen"])
    }

    private func opened(_ typed: String, _ pages: [String: [Sense]], in language: Language = .german) async -> String? {
        try? await Wiktionary.page(typed, in: language) { title in
            pages[title].map { Wiktionary.Page(title: title, senses: $0, details: nil) }
        }.title
    }

    @Test func aNounTypedInSmallLettersIsFound() async {
        let house = ["haus": [sense("imperative of hausen", pos: "Verb", formOf: "hausen")], "Haus": [sense("house")]]
        #expect(await opened("haus", house) == "Haus")
        #expect(await opened("Haus", house) == "Haus")
        #expect(await opened("baum", ["Baum": [sense("tree")]]) == "Baum")
        #expect(await opened("kinder", ["Kinder": [sense("plural of Kind", formOf: "Kind")]]) == "Kinder")
        #expect(await opened("nichts da", [:]) == nil)
    }

    @Test func grammarLinesAreNotAMeaning() async {
        let forms = [sense("inflection of lieb: strong feminine singular weak nominative singular", pos: "Adjective", formOf: "lieb"),
                     sense("strong feminine singular", pos: "Adjective"), sense("weak nominative singular", pos: "Adjective")]
        #expect(await opened("liebe", ["liebe": forms, "Liebe": [sense("love")]]) == "Liebe")
    }

    @Test func swissSpellingOpensTheUsualWord() async {
        var swiss = sense("Switzerland and Liechtenstein standard spelling of groß", pos: "Adjective")
        swiss.formOf = FormOf(kind: .variant, targets: ["groß"])
        #expect(await opened("gross", ["gross": [swiss], "Gross": [sense("majority")]]) == "gross")
        #expect(Wiktionary.headword(of: "groß", from: "gross", kind: .variant, in: .german) == "groß")
        #expect(Wiktionary.headword(of: "Straße", from: "Strasse", kind: .variant, in: .german) == "Straße")
        #expect(Wiktionary.headword(of: "gehen", from: "ging", kind: .inflection, in: .german) == "gehen")
        #expect(Wiktionary.headword(of: "color", from: "colour", kind: .variant, in: .english) == "colour")
    }

    @Test func aSmallWordWithItsOwnMeaningStays() async {
        #expect(await opened("essen", ["essen": [sense("to eat", pos: "Verb")], "Essen": [sense("food")]]) == "essen")
        #expect(await opened("ging", ["ging": [sense("past of gehen", pos: "Verb", formOf: "gehen")]]) == "ging")
        #expect(await opened("luces", ["luces": [sense("plural of luz", formOf: "luz")], "Luces": [sense("a town")]], in: .spanish) == "luces")
    }

    @Test(arguments: [
        ("Haus", "Die Häuser sind alt.", "Häuser"), ("Haus", "Er kam aus dem Hause.", "Hause"), ("Haus", "Die Haustür ist zu.", nil),
        ("Weg", "Er ist schon weg.", nil), ("Weg", "Die Wege sind lang.", "Wege"), ("Apfel", "Zwei Äpfel, bitte.", "Äpfel"),
        ("Straße", "Die Straßen sind leer.", "Straßen"), ("Museum", "Alle Museen sind zu.", "Museen"),
        ("Freundin", "Meine Freundinnen lachen.", "Freundinnen"), ("Fremder", "Ein Kind sprach mit einem Fremden.", "Fremden"),
        ("machen", "Was hast du gemacht?", "gemacht"), ("leben", "Wir lebten am Meer.", "lebten"), ("leben", "Wir lieben das Meer.", nil),
        ("schreiben", "Sie schrieb einen Brief.", "schrieb"), ("sprechen", "Er spricht leise.", "spricht"),
        ("gehen", "Wir gingen nach Hause.", "gingen"), ("verstehen", "Ich habe nichts verstanden.", "verstanden"),
        ("sein", "Wir waren müde.", "waren"), ("sammeln", "Ich sammle Münzen.", "sammle"), ("warten", "Er wartete lange.", "wartete"),
        ("fahren", "Er fährt nach Berlin.", "fährt"), ("fliegen", "Der Vogel flog weg.", "flog"), ("essen", "Wer hat das gegessen?", "gegessen"),
        ("vergessen", "Er vergisst alles.", "vergisst"), ("aufstehen", "Ich stehe um sechs auf.", "stehe"),
        ("aufstehen", "Er ist früh aufgestanden.", "aufgestanden"), ("aufstehen", "Es ist Zeit aufzustehen.", "aufzustehen"),
        ("aufstehen", "Ich stehe im Regen.", nil), ("sich freuen", "Ich freue mich auf dich.", "freue"),
        ("schön", "Ein schöner Tag.", "schöner"), ("schön", "Das ist schon alt.", nil), ("schon", "Sie ist schön.", nil),
        ("alt", "Mein älterer Bruder.", "älterer"), ("groß", "Die größte Stadt.", "größte"), ("dunkel", "Eine dunkle Nacht.", "dunkle"),
        ("still", "Stille Nacht.", "Stille"), ("offen", "Die Tür ist offen.", "offen"), ("gestern", "Gestern war es kalt.", "Gestern"),
    ])
    func wordFormsAreFound(word: String, sentence: String, form: String?) throws {
        let regex = try #require(WordForms.regex(for: word, in: .german))
        let hit = regex.firstMatch(in: sentence, range: NSRange(sentence.startIndex..., in: sentence))
        #expect(hit.flatMap { Range($0.range, in: sentence) }.map { String(sentence[$0]) } == form)
    }

    @Test func quizKeepsTheCapitalsOfNouns() throws {
        let context = try makeTestContext()
        let target = make("Haus", article: "das", "House", in: context)
        let pool = [target] + [("Brot", "Bread"), ("Baum", "Tree"), ("Regen", "Rain"), ("Tür", "Door")].map { make($0.0, $0.1, in: context) }
        let quiz = try #require(QuizMaker.target(for: target, pool: pool))
        #expect(quiz.word == "Haus")
        #expect(Set(quiz.others.map(\.word)).isSubset(of: ["Brot", "Baum", "Regen", "Tür"]))
        #expect(QuizPrompt.verdicts(in: "Haus: YES\n- brot: NO", options: ["Haus", "Brot"]) == ["Haus": true, "Brot": false])
        let sentence = "Das alte Haus steht seit vielen Jahren leer, denn niemand will in dem \(QuizQuestion.blank) wohnen."
        #expect(!QuizPrompt.passesRules(sentence, options: ["Haus", "Brot"], language: .german))
    }

    @Test func aiIsToldToKeepTheCapitals() {
        #expect(RelatedPrompt.instructions(for: .german).contains("nouns with a capital letter"))
        #expect(!RelatedPrompt.instructions(for: .german).contains("lowercase unless"))
        #expect(RelatedPrompt.instructions(for: .french).contains("lowercase unless"))
    }
}
