import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(name, *pairs):
    p = D / name; s = p.read_text()
    for old, new in pairs:
        assert old in s, (name, old[:80]); s = s.replace(old, new, 1)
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
edit('WordDetailView.swift', ('@State private var pile = PileTrack(cards: CardTrack())', '@State private var pile = Lab.pile'))
edit('WordPile.swift', ('@State private var ready = false', '@State private var ready = true'))
edit('WordTile.swift',
     ('small: small ?? label, grown: grown, pairs: small != nil, fill: fill, kept: kept, fresh: fresh)',
      'small: small ?? label, grown: grown, pairs: small != nil, fill: Lab.it.tile(text)?.0 ?? fill, kept: Lab.it.tile(text)?.1 ?? kept, fresh: fresh)'),
     ('        .layoutValue(key: TileFit.self, value: pile == nil ? nil : PilePill.fit(text))',
      '        .layoutValue(key: TileFit.self, value: pile == nil ? nil : PilePill.fit(text))\n        .opacity(Lab.it.hide == text ? 0 : 1)'))
edit('WordTile.swift',
     ('static let plusRoom: CGFloat = 31', 'static let plusRoom: CGFloat = 44'),
     ('''                    TilePlus()
                        .scaleEffect(calm''', '''                    ZStack {
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(Theme.grey(0.267))
                            .opacity(1 - fill)
                        Lab.it.glyph(text)
                    }
                        .frame(width: 30, height: 30)
                        .scaleEffect(Lab.it.tile(text) == nil ? 1 : 1 - 0.12 * Lab.it.press)
                        .scaleEffect(calm'''),
     ('                        .offset(x: TilePlus.lead)', '                        .offset(x: 5)'))
edit('WordTile.swift', ('content(tone.ink(full ? 1 : kept * grown, fresh: fresh))', 'content(tone.ink(full ? 1 : max(kept, Lab.it.bright(text)) * grown, fresh: fresh))'))
edit('Toast.swift', ('private struct ToastView', 'struct ToastView'), ('private struct ToastPill', 'struct ToastPill'))
p = D / 'WordSheet.swift'; s = p.read_text(); a = s.index('struct SearchWordStage: View'); head, s = s[:a], s[a:]
for old, new in [(f'@State private var {n} = false', f'@State private var {n} = true') for n in ['settled', 'open', 'risen', 'landed', 'paper', 'split']] + \
    [(f'@State private var {n} = 0.0', f'@State private var {n} = 1.0') for n in ['meaningIn', 'footIn', 'askIn']] + [
    ('@State private var cancelIn = 1.0', '@State private var cancelIn = 0.0'),
    ('@State private var added = false', '@State private var added = Lab.it.added'),
    ('@State private var choices: [Sense] = []', '@State private var choices: [Sense] = Lab.found'),
    ('@State private var senses: [Sense] = []', '@State private var senses: [Sense] = Lab.found'),
    ('@State private var tilt = Bool.random() ? 7.0 : -7.0', '@State private var tilt = 7.0'),
    ('StandInFog()', 'Color.clear')]:
    assert old in s, old; s = s.replace(old, new, 1)
p.write_text(head + s)
