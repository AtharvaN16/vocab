import Foundation

@main struct RespellingCheck {
    static var failed = false
    static func check<T: Equatable>(_ name: String, _ got: T, _ want: T) {
        if got != want { print("FAIL \(name): got \(got), want \(want)"); failed = true }
    }
    static func main() {
        check("loq us", Pronunciation.respell("/loʊˈkweɪʃəs/", accent: .american)?.text, "loh-KWAY-shuhs")
        check("loq uk", Pronunciation.respell("/ləʊˈkweɪʃəs/", accent: .british)?.text, "loh-KWAY-shuhs")
        check("water us", Pronunciation.respell("/ˈwɔtəɹ/", accent: .american)?.text, "WAW-ter")
        check("water uk", Pronunciation.respell("/ˈwɔːtə/", accent: .british)?.text, "WAW-tuh")
        check("garrulous stress", Pronunciation.respell("/ˈɡæɹələs/", accent: .american)?.stressed, 0)
        check("optional", Pronunciation.respell("/ˈɪntɹ(ə)stɪŋ/", accent: .american)?.syllables.count, 3)
        check("empty", Pronunciation.respell("", accent: .american), nil)
        check("garbage", Pronunciation.respell("/!!/", accent: .american), nil)
        let none = Pronunciation.ipas(inSection: "* {{audio|en|x.ogg}}")
        check("noIPA us", none.us, nil); check("noIPA uk", none.uk, nil)
        let section = """
        * {{IPA|en|/ləʊˈkweɪʃəs/|a=RP}}
        * {{enPR|lō-kwāʹshəs|a=US}}, {{IPA|en|/loʊˈkweɪʃəs/}}
        * {{audio|en|en-us-loquacious.ogg|a=US}}
        * {{rhymes|en|eɪʃəs|s=3}}
        """
        let r = Pronunciation.ipas(inSection: section)
        check("loq section us", r.us, "/loʊˈkweɪʃəs/")
        check("loq section uk", r.uk, "/ləʊˈkweɪʃəs/")
        let one = Pronunciation.ipas(inSection: "* {{IPA|en|/ˈfɒks/}}")
        check("plain us", one.us, "/ˈfɒks/"); check("plain uk", one.uk, "/ˈfɒks/")
        // water: the accent sits on its own line and the IPA lines under it carry variant labels.
        let water = """
        * {{a|en|UK}}
        ** {{IPA|en|/ˈwɔː.tə/|[ˈwo̞ː.tʰə]|a=RP}}
        *** {{audio|en|En-uk-water.ogg|a=RP}}
        ** {{a|en|Northern England}}
        *** {{IPA|en|/ˈwa.tɐ/|a=Northumbria}}
        * {{a|en|GA}}
        ** {{IPA|en|/ˈwɔ.tɚ/|[ˈwɔ.ɾɚ]|a=non-cot-caught}}
        *** {{audio|en|LL-Q1860 (eng)-Nail123Real-water.wav|a=US,non-cot-caught}}
        ** {{IPA|en|/ˈwɑ.tɚ/|[ˈwɑ.ɾɚ]|/ˈwɒ-/|[ˈwɒ-]|a=cot-caught}}
        * {{IPA|en|/ˈwoː.tə/|[ˈwoː.ɾə]|a=AU,NZ}}
        * {{rhymes|en|ɔːtə(ɹ)|s=2}}
        """
        let w = Pronunciation.ipas(inSection: water)
        check("water section us", w.us, "/ˈwɔ.tɚ/")
        check("water section uk", w.uk, "/ˈwɔː.tə/")
        check("water section respell", w.us.flatMap { Pronunciation.respell($0, accent: .american)?.text }, "WAW-ter")
        // read: GA in a combined label; the UK label sits on the enPR template.
        let read = """
        * {{enPR|rēd|a=UK,AU,NZ}}, {{IPA|en|/ɹiːd/}}
        * {{IPA|en|/ɹid/|a=GA,CA}}
        * {{IPA|en|/rɛːd/|/riːd/|a=Early Modern}}
        """
        let rd = Pronunciation.ipas(inSection: read)
        check("read us", rd.us, "/ɹid/"); check("read uk", rd.uk, "/ɹiːd/")
        // obdurate: a bare GA label.
        let obd = Pronunciation.ipas(inSection: """
        * {{IPA|en|/ˈɒbdʒʊɹɪt/|/ˈɒbdjʊɹɪt/|a=RP}}
        * {{IPA|en|/ˈɑbd(j)ʊɹɪt/|/ˈɑbd(j)əɹɪt/|a=GA}}
        """)
        check("obdurate us", obd.us, "/ˈɑbd(j)ʊɹɪt/"); check("obdurate uk", obd.uk, "/ˈɒbdʒʊɹɪt/")
        // red: one line labelled for both accents.
        let red = Pronunciation.ipas(inSection: "* {{enPR|rĕd|a=RP,GA,CA}}, {{IPA|en|/ɹɛd/}}\n* {{IPA|en|/ɹed/|a=AU,NZ}}")
        check("red us", red.us, "/ɹɛd/"); check("red uk", red.uk, "/ɹɛd/")
        // Whole tokens: Australia and Scouse are not American.
        let aus = Pronunciation.ipas(inSection: "* {{IPA|en|/ˈwoːtə/|a=Australia}}\n* {{IPA|en|/x/|a=Scouse}}")
        check("australia us", aus.us, nil); check("australia uk", aus.uk, nil)
        // An accent template on the same line as the IPA.
        let inline = Pronunciation.ipas(inSection: "* {{a|en|GA}} {{IPA|en|/ˈfɑks/}}\n* {{a|en|RP}} {{IPA|en|/ˈfɒks/}}")
        check("inline us", inline.us, "/ˈfɑks/"); check("inline uk", inline.uk, "/ˈfɒks/")
        // Intervocalic r stays an onset.
        check("spirit us", Pronunciation.respell("/ˈspɪɹɪt/", accent: .american)?.text, "SPI-rit")
        check("very us", Pronunciation.respell("/ˈvɛɹi/", accent: .american)?.text, "VE-ree")
        check("near us", Pronunciation.respell("/nɪɹ/", accent: .american)?.text, "neer")
        if failed { exit(1) }
        print("PASS")
    }
}
