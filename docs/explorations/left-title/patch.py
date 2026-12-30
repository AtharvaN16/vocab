import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(name, *pairs):
    p = D / name; s = p.read_text()
    for old, new in pairs:
        assert s.count(old) == 1, (name, s.count(old), old[:80]); s = s.replace(old, new)
    p.write_text(s)
for p in D.glob('*.swift'):
    s = p.read_text(); t = s.replace('ShaderLibrary.', 'ShaderLibrary.bundle(.module).')
    if s != t: p.write_text(t)
edit('VocabApp.swift', ('@main', ''))
edit('Theme.swift', ('Image(paper.rawValue)', 'Image(paper.rawValue, bundle: .module)'))
edit('IslandSearch.swift', ('Image("CardGrain")', 'Image("CardGrain", bundle: .module)'),
     ('        let m = WindowMetrics.shared\n        return (m.insets, m.size)', '        (EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0), CGSize(width: 375, height: 812))'))
edit('RootLanguage.swift', ('Image(tile.flag.asset)', 'Image(tile.flag.asset, bundle: .module)'))
edit('FlagMark.swift', ('Image(language.flag.asset)', 'Image(language.flag.asset, bundle: .module)'))
# today's header stays as it is in the app: only its name and the gear/back state come from the lab
edit('DeckView.swift',
     ('            topBar(count: count, i: i).transition(.blurReplace)', '            if LabHeader.kind == "today" { topBar(count: count, i: i) } else { LabBar() }'),
     ('            Text((scope ?? .all).title)\n                .font(.system(size: WordFanOverlay.titleSize', '            Text(LabHeader.name)\n                .font(.system(size: WordFanOverlay.titleSize'),
     ('DeckLeadGlyph(back: scope != nil)', 'DeckLeadGlyph(back: LabHeader.back)'))
