import Foundation

nonisolated enum GermanForms {
    static func pattern(_ word: String) -> String {
        guard word.first?.isUppercase == true else {
            return "(?:" + ((verbs(word) + [plain(word)]).joined(separator: "|")) + ")"
        }
        return noun(word)
    }

    private static func noun(_ word: String) -> String {
        func open(_ stem: String) -> String {
            let first = stem.prefix(1), wide = umlauts[first.lowercased()].map { "[\(first)\($0.uppercased())]" } ?? String(first)
            let rest = stem.dropFirst().map { c in umlauts[String(c)].map { "[\(c)\($0)]" } ?? escaped(String(c)) }
            return "(?-i:\(wide))" + rest.joined()
        }
        var out = [open(word) + "(?:e?s|e|er|ern|en|n|ens|nen|se|sen|ses)?"]
        if word.count > 4, let end = ["um", "us", "is", "a", "o"].first(where: word.hasSuffix) {
            out.append(open(String(word.dropLast(end.count))) + "en")
        }
        if Article.fromAdjective.contains(word) { out.append(open(String(word.dropLast())) + "[mns]?") }
        return "(?:" + out.joined(separator: "|") + ")"
    }

    private static func plain(_ word: String) -> String {
        var out = [escaped(word) + "(?:\(adjective)|er(?:\(adjective))?|(?:e?s)?t(?:\(adjective))?)?"]
        if word.count > 4, ["el", "er", "en"].contains(where: word.hasSuffix) {
            out.append(escaped(String(word.dropLast(2)) + word.suffix(1)) + "(?:\(adjective))")
        }
        if word.count <= 5, !word.contains("au"), let at = word.firstIndex(where: { umlauts[String($0)] != nil }) {
            let raised = word.replacingCharacters(in: at...at, with: umlauts[String(word[at])]!)
            out.append(escaped(raised) + "(?:er|e?st|t)(?:\(adjective))?")
        }
        if let others = compared[word] { out += others.map { escaped($0) + "(?:\(adjective)|er(?:\(adjective))?|s?te[mnrs]?|t)?" } }
        return out.joined(separator: "|")
    }

    private static func verbs(_ word: String) -> [String] {
        if word == "sein" { return [toBe] }
        guard isVerb(word) else { return [] }
        var out = ["(?:ge)?" + forms(word)]
        if let front = separable.first(where: { word.hasPrefix($0) && isVerb(String(word.dropFirst($0.count))) }) {
            let rest = forms(String(word.dropFirst(front.count)))
            out.append(front + "(?:ge|zu)?" + rest)
            out.append(rest + "(?=[^.!?;]*(?<!\\p{L})\(front)(?!\\p{L}))")
        }
        return out
    }

    private static func isVerb(_ word: String) -> Bool {
        word == "tun" || (word.count >= 4 && ["en", "eln", "ern"].contains(where: word.hasSuffix))
    }

    private static func forms(_ verb: String) -> String {
        var stems = [String(verb.dropLast(verb.hasSuffix("en") ? 2 : 1))]
        if verb.hasSuffix("eln") || verb.hasSuffix("ern") { stems.append(String(verb.dropLast(3)) + verb.suffix(2).prefix(1)) }
        if let base = strongest.first(where: verb.hasSuffix) {
            stems += strong[base]!.map { verb.dropLast(base.count) + $0 }
        }
        return "(?:" + stems.map(escaped).joined(separator: "|") + ")" + verbEnding
    }

    private static func escaped(_ text: String) -> String { text.replacingOccurrences(of: "ß", with: "(?:ß|ss)") }

    private static let umlauts = ["a": "ä", "o": "ö", "u": "ü"]
    private static let adjective = "e[mnrs]?"
    private static let verbEnding = "(?:e|n|e?st|e?te|e?ten|e?test|e?tet|(?:e?t|en|e?nd)(?:e[mnrs]?)?)?"
    private static let toBe = "(?:bin|bist|ist|sind|seid|sei(?:e|en|est|et|n|end)?|war(?:en|st|t)?|wär(?:e|en|e?st|e?t)|gewesen)"

    private static let compared = [
        "gut": ["besser", "best"], "viel": ["mehr", "meist"], "hoch": ["hoh", "höh", "höch"], "nah": ["näh", "näch"],
        "gern": ["lieber", "liebst"],
    ]

    private static let separable = [
        "zusammen", "zurück", "herunter", "hinunter", "heraus", "herein", "hinaus", "hinein", "vorbei", "weiter", "wieder",
        "nieder", "unter", "herum", "durch", "statt", "teil", "über", "fern", "fest", "fort", "frei", "nach", "auf", "aus",
        "bei", "ein", "her", "hin", "los", "mit", "vor", "weg", "ab", "an", "um", "zu",
    ]

    private static let strongest = strong.keys.sorted { $0.count > $1.count }
    private static let strong: [String: [String]] = Dictionary(uniqueKeysWithValues: """
    befehlen:befiehl,befahl,befohl beginnen:begann,begonn beißen:biss bergen:birg,barg,borg betrügen:betrog biegen:bog \
    bieten:bot binden:band,bund bitten:bat,bät,gebet blasen:bläs,blies bleiben:blieb braten:brät,briet brennen:brannt \
    bringen:bracht,brächt denken:dacht,dächt dürfen:darf,durf empfehlen:empfiehl,empfahl,empfohl erlöschen:erlisch,erlosch \
    erschrecken:erschrick,erschrak,erschrock essen:iss,aß,äß,gegess fahren:fähr,fuhr fallen:fäll,fiel fangen:fäng,fing \
    finden:fand,fänd,fund fliegen:flog,flög fliehen:floh fließen:floss frieren:fror geben:gib,gab,gäb gebären:gebar,gebor \
    gehen:ging,gang gelingen:gelang,gelung gelten:gilt,galt,golt genießen:genoss geschehen:geschieh,geschah \
    gewinnen:gewann,gewonn gießen:goss gleichen:glich gleiten:glitt graben:gräb,grub greifen:griff haben:ha,hatt,hätt \
    halten:hält,hielt hängen:hing,hang heben:hob heißen:hieß helfen:hilf,half,holf kennen:kannt klingen:klang,klung \
    kommen:kam,käm können:kann,konnt,könnt laden:läd,lud lassen:läss,ließ laufen:läuf,lief leiden:litt leihen:lieh \
    lesen:lies,las liegen:lag,läg,geleg lügen:log meiden:mied mögen:mag,möcht,mocht müssen:muss,musst nehmen:nimm,nahm,nähm,nomm \
    nennen:nannt pfeifen:pfiff raten:rät,riet rechen:rich,rach,räch,roch reiben:rieb reißen:riss reiten:ritt rennen:rannt \
    riechen:roch ringen:rang,rung rufen:rief schaffen:schuf scheiden:schied scheinen:schien schieben:schob schießen:schoss \
    schlafen:schläf,schlief schlagen:schläg,schlug schließen:schloss schmeißen:schmiss schmelzen:schmilz,schmolz \
    schneiden:schnitt schreien:schrie schweigen:schwieg schwimmen:schwamm,schwomm schwinden:schwand,schwund schwören:schwor \
    sehen:sieh,sah,säh senden:sandt singen:sang,sung sinken:sank,sunk sitzen:saß,säß,sess stechen:stich,stach,stoch \
    stehen:stand,ständ,stünd stehlen:stiehl,stahl,stohl steigen:stieg sterben:stirb,starb,storb stoßen:stöß,stieß \
    streichen:strich tragen:träg,trug treffen:triff,traf,träf,troff treten:tritt,trat,trät trinken:trank,trunk tun:tat,tät,tan \
    verderben:verdirb,verdarb,verdorb verlieren:verlor verzeihen:verzieh wachsen:wächs,wuchs waschen:wäsch,wusch \
    weichen:wich weisen:wies wenden:wandt werben:wirb,warb,worb werden:wird,wirst,wurd,würd,word werfen:wirf,warf,worf,würf \
    wiegen:wog winden:wand,wund wissen:weiß,wuss,wüss ziehen:zog,zög zwingen:zwang,zwung
    """.split(separator: " ").map { entry in
        let parts = entry.split(separator: ":")
        return (String(parts[0]), parts[1].split(separator: ",").map(String.init))
    })
}
