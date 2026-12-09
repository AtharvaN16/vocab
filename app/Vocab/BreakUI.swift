#if DEBUG
import SwiftUI
import SwiftData

enum BreakUISet: String, CaseIterable, Identifiable {
    case demo, worst, empty, one, huge
    var id: Self { self }

    var title: String {
        switch self {
        case .demo: "Demo"
        case .worst: "Worst"
        case .empty: "Empty"
        case .one: "One"
        case .huge: "1,284"
        }
    }
}

@MainActor @Observable
final class BreakUI {
    static let shared = BreakUI()
    private static let key = "breakUISet"

    static var enabled: Bool {
        let args = ProcessInfo.processInfo.arguments
        return args.contains("-breakUI") || args.contains("-data")
    }

    var set: BreakUISet {
        didSet {
            UserDefaults.standard.set(set.rawValue, forKey: Self.key)
            container = Self.container(for: set)
        }
    }
    private(set) var container: ModelContainer?
    var hidden = false

    private init() {
        let args = ProcessInfo.processInfo.arguments
        let fromArgs = args.firstIndex(of: "-data").flatMap { args[safe: $0 + 1] }.flatMap(BreakUISet.init)
        let saved = UserDefaults.standard.string(forKey: Self.key).flatMap(BreakUISet.init)
        let start = fromArgs ?? saved ?? .demo
        set = start
        container = Self.container(for: start)
    }

    private static func container(for set: BreakUISet) -> ModelContainer? {
        guard set != .demo else { return nil }
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        guard let c = try? ModelContainer(for: Word.self, WordCollection.self, configurations: config) else { return nil }
        BreakUIFixture.seed(set, into: c.mainContext)
        return c
    }
}

struct BreakUIRoot<Content: View>: View {
    @State private var model = BreakUI.shared
    @ViewBuilder let content: () -> Content

    var body: some View {
        Group {
            if let c = model.container {
                content().modelContainer(c)
            } else {
                content()
            }
        }
        .id(model.set)
        .overlay(alignment: .bottom) {
            BreakUIToggle(model: model)
        }
    }
}

private struct BreakUIToggle: View {
    @Bindable var model: BreakUI

    var body: some View {
        Group {
            if model.hidden {
                Text(model.set.title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.black.opacity(0.7))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(Color(white: 0.88)))
                    .onTapGesture { model.hidden = false }
            } else {
                HStack(spacing: 2) {
                    ForEach(BreakUISet.allCases) { s in
                        Text(s.title)
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.black.opacity(s == model.set ? 0.9 : 0.55))
                            .frame(width: 46, height: 16)
                            .background(Capsule().fill(s == model.set ? Color.white : .clear))
                            .contentShape(Capsule())
                            .onTapGesture { model.set = s }
                    }
                }
                .padding(2)
                .background(Capsule().fill(Color(white: 0.85)))
                .onLongPressGesture { model.hidden = true }
            }
        }
        .offset(y: 30)
        .accessibilityIdentifier("breakUIToggle")
    }
}

enum BreakUIFixture {
    static func seed(_ set: BreakUISet, into context: ModelContext) {
        switch set {
        case .demo: return
        case .empty: seedEmpty(context)
        case .one: seedOne(context)
        case .worst: seedWorst(context)
        case .huge: seedHuge(context)
        }
        try? context.save()
    }

    private static func favorites(_ context: ModelContext) -> WordCollection {
        let f = WordCollection(name: "Favorites", createdAt: .distantPast, order: 0, isFavorites: true)
        context.insert(f)
        return f
    }

    private static func details(ipa: String? = nil, syllables: [String] = [], register: [String] = [],
                                synonyms: [String] = [], antonyms: [String] = [], family: [String] = [],
                                etymology: String? = nil, usage: String? = nil) -> WordDetails {
        var d = WordDetails()
        d.ipa = ipa
        d.ipaUS = ipa
        d.ipaUK = ipa
        d.pronunciationsChecked = true
        d.syllables = syllables
        d.register = register
        d.synonyms = synonyms
        d.antonyms = antonyms
        d.family = family
        d.etymology = etymology
        d.usage = usage
        d.senseTags = []
        return d
    }

    private static func seedEmpty(_ context: ModelContext) {
        _ = favorites(context)
    }

    private static func seedOne(_ context: ModelContext) {
        let fav = favorites(context)
        let literary = WordCollection(name: "Literary", order: 1, color: .peach)
        context.insert(literary)
        let w = Word(text: "lambent", senses: [
            Sense(partOfSpeech: "Adjective", definition: "Flickering lightly over a surface.",
                  examples: ["The lambent flames of the candles."]),
        ])
        w.details = details(ipa: "/ˈlæm.bənt/", syllables: ["lam", "bent"], synonyms: ["flickering"],
                            etymology: "From Latin lambēns, present participle of lambō (\u{201C}to lick\u{201D}).")
        w.reps = 1
        w.lastReview = .now.addingTimeInterval(-86_400)
        w.due = .now.addingTimeInterval(86_400)
        context.insert(w)
        w.collections = [fav, literary]
        w.quiz = [QuizQuestion(sentence: "In the dim chapel, the ____ glow of a single candle played across the old stone.",
                               answer: "lambent", options: ["lambent", "turgid", "fulsome", "jejune"])]
    }

    private static func seedHuge(_ context: ModelContext) {
        let fav = favorites(context)
        let big = WordCollection(name: "Everything from Middlemarch", order: 1, color: .sky)
        let mid = WordCollection(name: "GRE", order: 2, color: .lime)
        context.insert(big)
        context.insert(mid)
        let pool = [
            ("Adjective", "Characterised by or showing a marked degree of the quality in question."),
            ("Noun", "The act or process of bringing something into a particular state, especially gradually and over a long period."),
            ("Verb", "To make something less severe or intense."),
            ("Noun", "A person who holds this view."),
            ("Adverb", "In a manner that suggests a lack of care or attention, particularly where care would normally be expected."),
        ]
        let base = Date.now
        for (n, text) in BreakUIWords.huge.enumerated() {
            let p = pool[n % pool.count]
            let w = Word(text: text, senses: [Sense(partOfSpeech: p.0, definition: p.1, examples: [])],
                         createdAt: base.addingTimeInterval(Double(-n * 60)))
            w.details = details()
            if n % 3 == 0 {
                w.reps = n % 11
                w.due = base.addingTimeInterval(Double((n % 7) - 3) * 86_400)
            }
            context.insert(w)
            var cs: [WordCollection] = []
            if n < 1_000 { cs.append(big) }
            if n % 6 == 0 { cs.append(fav) }
            if n % 4 == 0 { cs.append(mid) }
            w.collections = cs
        }
    }

    private static func seedWorst(_ context: ModelContext) {
        let fav = favorites(context)
        let names: [(String, CollectionColor)] = [
            ("Words I keep misusing in client emails and meeting notes", .peach),
            ("GRE", .butter),
            ("Shakespeare \u{2014} Hamlet, Act III (Folger edition)", .lime),
            ("📚 Reading list 2026", .mint),
            ("To sort later", .aqua),
            ("#wordoftheday-archive-2025", .sky),
            ("Latin roots", .periwinkle),
            ("Legal", .lavender),
            ("Poetry", .peach),
            ("Philosophy", .butter),
            ("Kids' words", .lime),
            ("Podcasts", .mint),
            ("Work", .aqua),
        ]
        let cols = names.enumerated().map { i, n -> WordCollection in
            let c = WordCollection(name: n.0, createdAt: .now.addingTimeInterval(Double(-i)), order: i + 1, color: n.1)
            context.insert(c)
            return c
        }
        let misusing = cols[0], gre = cols[1], hamlet = cols[2], reading = cols[3]
        let latin = cols[6], legal = cols[7], poetry = cols[8], philosophy = cols[9]

        var made: [Word] = []
        let base = Date.now
        func add(_ text: String, _ senses: [Sense], _ d: WordDetails?, _ cs: [WordCollection]) -> Word {
            let w = Word(text: text, senses: senses, createdAt: base.addingTimeInterval(Double(-made.count * 600)))
            w.details = d
            context.insert(w)
            w.collections = cs
            made.append(w)
            return w
        }

        let pneumo = add("pneumonoultramicroscopicsilicovolcanoconiosis", [
            Sense(partOfSpeech: "Noun",
                  definition: "A lung disease caused by inhaling very fine silicate or quartz dust, coined as a deliberately long word.",
                  examples: ["The word pneumonoultramicroscopicsilicovolcanoconiosis was invented in 1935 to be the longest in the dictionary."]),
        ], details(ipa: "/ˌnjuː.məʊˌʌl.trəˌmaɪ.krəˌskɒp.ɪkˌsɪl.ɪ.kəʊ.vɒlˌkeɪ.nəʊ.kəʊ.niˈəʊ.sɪs/",
                   syllables: ["pneu", "mo", "no", "ul", "tra", "mi", "cro", "scop", "ic", "sil", "i", "co",
                               "vol", "ca", "no", "co", "ni", "o", "sis"],
                   register: ["rare", "humorous"],
                   synonyms: ["silicosis"],
                   etymology: "Coined by Everett M. Smith, president of the National Puzzlers' League, in 1935, from pneumono- + ultra- + microscopic + silico- + volcano + -coniosis."),
        [misusing, gre, hamlet, reading, latin])
        pneumo.reps = 37
        pneumo.lapses = 19
        pneumo.due = base.addingTimeInterval(-412 * 86_400)
        pneumo.lastReview = base.addingTimeInterval(-430 * 86_400)
        pneumo.quiz = [QuizQuestion(
            sentence: "After decades of quarrying without masks, the old miner was finally diagnosed with ____, a word his grandchildren could never quite pronounce at dinner.",
            answer: "pneumonoultramicroscopicsilicovolcanoconiosis",
            options: ["pneumonoultramicroscopicsilicovolcanoconiosis", "floccinaucinihilipilification",
                      "antidisestablishmentarianism", "ox"])]

        _ = add("floccinaucinihilipilification", [
            Sense(partOfSpeech: "Noun", definition: "The act or habit of describing or regarding something as unimportant or worthless.",
                  examples: ["His floccinaucinihilipilification of the whole project annoyed everyone who had worked on it."]),
        ], details(register: ["humorous", "rare"], synonyms: ["dismissal", "disparagement"]), [misusing, latin])

        let jns = add("je ne sais quoi", [
            Sense(partOfSpeech: "Noun", definition: "A pleasant quality that is hard to describe.",
                  examples: ["She had a certain je ne sais quoi that made strangers trust her."]),
        ], details(ipa: "/ˌʒə nə seɪ ˈkwɑː/", register: ["French"], synonyms: ["charm", "allure", "charisma"]),
        [misusing, reading])
        jns.mnemonic = "Literally \u{201C}I don't know what\u{201D} \u{2014} the thing you can't name 🤷‍♀️\nSay it like \u{201C}zhuh nuh say kwah\u{201D}."

        let ox = add("ox", [
            Sense(partOfSpeech: "Noun", definition: "An adult castrated bull.", examples: []),
        ], details(ipa: "/ɒks/", syllables: ["ox"]), [fav])

        let sesq = add("sesquipedalian", [
            Sense(partOfSpeech: "Adjective",
                  definition: "Of a word or words: having many syllables and so long as to be unwieldy, especially when chosen to impress rather than to inform, as in academic, legal or bureaucratic writing where plainer words would serve.",
                  examples: ["The committee's report, sesquipedalian and hedged at every turn, managed forty pages without once saying what the council should actually do about the bridge, the budget or the flooding in the lower town."]),
            Sense(partOfSpeech: "Adjective",
                  definition: "Of a person or their style: given to using long words, particularly in speech, often to the point that listeners lose the thread of what is being said.",
                  examples: ["Our sesquipedalian professor could turn a request to close the window into a three-minute meditation on ventilation, thermodynamics and the moral duties of the back row."]),
            Sense(partOfSpeech: "Noun",
                  definition: "A long word, especially one of many syllables used where a short one would do; also, by extension, a person who habitually uses such words in conversation or writing.",
                  examples: ["He collected sesquipedalians the way other people collect stamps, and deployed them at dinner parties with the same pride."]),
        ], details(ipa: "/ˌsɛs.kwɪ.pɪˈdeɪ.li.ən/",
                   syllables: ["ses", "qui", "pe", "da", "li", "an"],
                   register: ["formal", "literary", "chiefly humorous", "sometimes derogatory", "uncommon"],
                   synonyms: ["polysyllabic", "long-winded", "verbose", "grandiloquent", "magniloquent", "bombastic",
                              "pleonastic", "turgid", "orotund", "pompous", "periphrastic", "circumlocutory", "prolix",
                              "inflated", "high-flown", "overblown"],
                   antonyms: ["concise", "succinct", "terse", "pithy", "laconic", "plain-spoken", "monosyllabic", "brief"],
                   family: ["sesquipedalianism", "sesquipedality", "sesquipedalianly", "sesquipedalism"],
                   etymology: "From Latin sēsquipedālis (\u{201C}a foot and a half long\u{201D}), from sēsqui- (\u{201C}one and a half\u{201D}) + pēs (\u{201C}foot\u{201D}) + -ālis. Popularised by Horace's Ars Poetica, line 97, in the phrase sesquipedalia verba (\u{201C}words a foot and a half long\u{201D}), which he used to mock playwrights who reached for grand words when plain grief would have moved an audience more. The English adjective is first recorded in the early 17th century; the noun sense followed in the 19th, chiefly in humorous writing.",
                   usage: "Most often used with gentle irony, and frequently self-referentially, since the word is itself an example of what it describes. In formal writing it can read as a criticism of style; in speech it is usually playful. Compare polysyllabic, which is neutral and simply counts syllables, and grandiloquent, which stresses pomposity rather than length."),
        [misusing, gre, poetry, philosophy, legal, latin, hamlet])
        sesq.mnemonic = "SESQUI = one and a half (like a sesquicentennial, 150 years) + PED = foot (pedal, pedestrian). So: a word a foot and a half long. Horace was being sarcastic about tragedians in Ars Poetica, and the joke stuck for two thousand years, which is honestly impressive for a pun about rulers. Remember the picture of a ruler that's too long to fit in your pencil case and keeps poking out."

        let welt = add("Weltanschauung", [], details(ipa: "/ˈvɛlt.ʔan.ʃaʊ.ʊŋ/", register: ["German"]),
                       [philosophy, latin])
        var c = Curated()
        let s1 = CuratedSense(partOfSpeech: "", definition: "Basically your whole philosophy of life \u{2014} how you see the world.")
        let s2 = CuratedSense(partOfSpeech: "", definition: "worldview")
        c.senses = [s1, s2]
        c.examples = [
            CuratedExample(text: "Her Weltanschauung changed after two years working in hospice care.", senseID: s1.id),
            CuratedExample(text: "Line one of a note I pasted\nand line two of it", senseID: s1.id),
            CuratedExample(text: "His Weltanschauung was basically \u{201C}it'll be fine\u{201D}.", senseID: nil),
            CuratedExample(text: "&amp; <b>tags</b> **left in** from a copy-paste", senseID: nil),
        ]
        welt.curated = c

        _ = add("naïveté", [], nil, [reading])

        _ = add("ne'er-do-well", [
            Sense(partOfSpeech: "Noun", definition: "A person who is lazy & irresponsible; a good-for-nothing.",
                  examples: ["Her ne'er-do-well brother turned up again, wanting money."]),
        ], details(ipa: "/ˈnɛə.duːˌwɛl/", register: ["informal"]), [misusing])

        _ = add("affect", [
            Sense(partOfSpeech: "Verb", definition: "To have an influence on; to make a difference to.",
                  examples: ["The weather affects my mood."]),
        ], details(ipa: "/əˈfɛkt/", synonyms: ["influence"], family: ["affected", "affecting"]), [misusing, gre])

        _ = add("effect", [
            Sense(partOfSpeech: "Noun", definition: "The result or outcome of a cause.",
                  examples: ["The effect of the weather on my mood."]),
        ], details(ipa: "/ɪˈfɛkt/", synonyms: ["result"], family: ["effective", "effectual"]), [misusing, gre])

        let plain: [(String, String, String)] = [
            ("lambent", "Adjective", "Flickering lightly over a surface."),
            ("tacit", "Adjective", "Implied, but not made explicit."),
            ("belie", "Verb", "To give a false impression of."),
            ("susurrus", "Noun", "A soft whispering or rustling sound."),
            ("crepuscular", "Adjective", "Of, relating to, or like twilight."),
            ("laconic", "Adjective", "Using as few words as possible."),
        ]
        for (i, p) in plain.enumerated() {
            _ = add(p.0, [Sense(partOfSpeech: p.1, definition: p.2, examples: [])], details(), i < 3 ? [poetry] : [])
        }

        sesq.linksOut = made.filter { $0 !== sesq }
        sesq.origin = WordOrigin(
            text: "From Latin *sēsquipedālis*, \u{201C}a foot and a half long\u{201D}, built from *sēsqui-*, \u{201C}one and a half\u{201D}, and *pēs*, \u{201C}foot\u{201D}; Horace used *sēsquipedālia verba* to mock playwrights who chose grand words over plain grief.",
            relatives: ["pedestrian", "pedal", "pedestal", "biped", "centipede", "expedite", "impede", "sesquicentennial",
                        "pedicure", "quadruped"])
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-demoWord"), let text = args[safe: i + 1],
           let first = made.first(where: { $0.text == text }) {
            first.createdAt = base.addingTimeInterval(60)
        }
    }
}
#endif
