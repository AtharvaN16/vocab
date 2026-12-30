import pathlib, sys
D=pathlib.Path(sys.argv[1])
p=D/'WordDetailView.swift'; s=p.read_text()
def sub(a,b,n=1):
    global s
    assert s.count(a)>=1,(s.count(a),a[:80]); s=s.replace(a,b,n)
sub('''            pages = defs.enumerated().map { i, d in
                WordCard.Page(top: AnyView(sheetMeaning(d)),''','''            pages = translated && DemoArgs.concept == 3 ? sentencePages(examples) : defs.enumerated().map { i, d in
                WordCard.Page(top: AnyView(sheetMeaning(d)),''')
sub('''                translation(text, font: Theme.sheetMeaningFont)
            } else {''','''                switch DemoArgs.concept {
                case 1: Text(text.capitalizedFirst).font(Theme.sheetMeaningFont).tracking(Theme.definitionTracking).foregroundStyle(.ink2)
                case 2: LanguageLine(language: word.language, meaning: text)
                default: translation(text, font: Theme.sheetMeaningFont)
                }
            } else {''')
sub('VStack(alignment: .leading, spacing: 20) {\n            if examples.isEmpty','VStack(alignment: .leading, spacing: translated && DemoArgs.concept > 0 ? 28 : 20) {\n            if examples.isEmpty')
sub('.foregroundStyle(example.lines == nil ? Color.ink3 : Color.ink2)','.foregroundStyle(example.lines == nil || DemoArgs.concept > 0 ? Color.ink3 : Color.ink2)')
a=s.index('    private func sheetExample(_ example: Example)'); b=s.index('    private func sameRoot(')
part=s[a:b].replace('.padding(.top, 8)','.padding(.top, DemoArgs.concept > 0 ? 5 : 8)').replace('.padding(.top, 10)','.padding(.top, DemoArgs.concept > 0 ? 6 : 10)')
new='''    private func sentencePages(_ examples: [Example]) -> [WordCard.Page] {
        if examples.isEmpty {
            return [WordCard.Page(top: AnyView(emptyReadingSection("No examples yet", target: .usage, sense: 0).padding(.trailing, WordCards.textTrail)),
                                  padTop: WordCards.notePad)]
        }
        return examples.map { ex in
            WordCard.Page(top: AnyView(Self.highlighting(word.text, in: ex.text.capitalizedFirst, language: word.language, marked: false)
                                .font(Theme.sheetMeaningFont).tracking(Theme.definitionTracking).foregroundStyle(.ink2)
                                .lineSpacing(Theme.sheetMeaningSpacing).fixedSize(horizontal: false, vertical: true)
                                .padding(.trailing, WordCards.textTrail)),
                          foot: AnyView(VStack(alignment: .leading, spacing: 6) {
                              if let latin = ex.lines?.latin?.capitalizedFirst {
                                  Text(latin).font(Theme.exampleLatinFont).foregroundStyle(.ink4)
                              }
                              if let english = ex.lines?.english?.capitalizedFirst {
                                  Self.highlighting(word.translations.senses[safe: ex.index ?? 0]?.definition ?? "", in: english, marked: false)
                                      .font(Theme.detailDefinitionFont.italic()).foregroundStyle(.ink3)
                              }
                          }.tracking(Theme.definitionTracking).fixedSize(horizontal: false, vertical: true).padding(.trailing, WordCards.textTrail)),
                          padTop: WordCards.meaningPad, padBottom: WordCards.notePad)
        }
    }

'''
s=s[:a]+new+part+s[b:]
sub('''            } else {
                Text(" ")
                    .font(.system(size: PronunciationLine.fontSize, weight: .medium))''','''            } else if translated, DemoArgs.concept == 3 {
                Text(word.primaryDefinition?.capitalizedFirst ?? "")
                    .font(.system(size: PronunciationLine.fontSize, weight: .medium)).foregroundStyle(.ink3)
            } else {
                Text(" ")
                    .font(.system(size: PronunciationLine.fontSize, weight: .medium))''')
p.write_text(s)
r=D/'RootLanguage.swift'
r.write_text(r.read_text()+'''
struct LanguageLine: View {
    let language: Language
    let meaning: String

    var body: some View {
        let tile = RootTile(name: language.name, flag: language.flag)
        let room = Text(Image(size: CGSize(width: tile.width, height: 1), label: Text(tile.name)) { _ in }).customAttribute(tile)
        Text("\\(room) for \\(Text(verbatim: meaning).foregroundStyle(.ink)).")
            .font(Theme.sheetMeaningFont).tracking(Theme.definitionTracking).lineSpacing(Theme.sheetOriginSpacing)
            .foregroundStyle(.ink2).textRenderer(RootTiles()).fixedSize(horizontal: false, vertical: true)
    }
}
''')
d=D/'DemoArgs.swift'; d.write_text(d.read_text().replace('static var list',"static var concept = 0; nonisolated(unsafe) static var list",1).replace('nonisolated(unsafe) static var concept','nonisolated(unsafe) static var concept'))
