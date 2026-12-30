import pathlib, re, sys
D = pathlib.Path(sys.argv[1])
def edit(name, *pairs):
    p = D / name; s = p.read_text()
    for old, new in pairs:
        assert old in s, (name, old[:80]); s = s.replace(old, new)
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
edit('WordDetailView.swift', ('@State private var pile = PileTrack(cards: CardTrack())', '@State private var pile = LabStage.pile'))
edit('WordPile.swift', ('@State private var ready = false', '@State private var ready = true'))
# one clock, moved by hand
p = D / 'Glide.swift'; s = p.read_text(); s = s.replace('CACurrentMediaTime()', 'LabClock.now')
i = s.index('    func start() {\n        guard link == nil'); j = s.index('@MainActor @Observable\nfinal class Glide')
s = s[:i] + '''    func start() { LabClock.links[ObjectIdentifier(self)] = self }
    func stop() { LabClock.links[ObjectIdentifier(self)] = nil }
    func beat(_ t: CFTimeInterval) { if !tick(t) { stop() } }
}

''' + s[j:]
p.write_text(s)
p = D / 'PageOpening.swift'; s = p.read_text()
s = s.replace('private(set) var', 'var').replace('CACurrentMediaTime()', 'LabClock.now')
for a, b in [('static let opening = Animation.interpolatingSpring(duration: 0.3, bounce: 0, initialVelocity: 12)', 'static let opening = LabSpring(d: 0.3, v: 12)'),
             ('static let closing = Animation.interpolatingSpring(duration: 0.28, bounce: 0, initialVelocity: 12)', 'static let closing = LabSpring(d: 0.28, v: 12)'),
             ('static let fade = Animation.strongEaseOut(0.16)', 'static let fade = LabSpring(d: 0.16, v: 0)'),
             ('_ animation: Animation)', '_ animation: LabSpring)'), ('in duration: Double) -> Animation {', 'in duration: Double) -> LabSpring {'),
             ('return .interpolatingSpring(duration: duration, bounce: 0, initialVelocity: rel)', 'return LabSpring(d: duration, v: rel)'),
             ('''        withAnimation(animation, completionCriteria: .removed) {
            open = target
            grip = 0
            pull = 0
        } completion: { [weak self] in
            self?.arrive(token)
        }''', '''        flight.go(self, to: target, animation) { [weak self] in self?.arrive(token) }'''),
             ('    @ObservationIgnored private var run = 0', '    @ObservationIgnored private var run = 0\n    @ObservationIgnored private let flight = LabFlight()')]:
    assert a in s, a[:60]; s = s.replace(a, b)
p.write_text(s)
edit('DeckView.swift', ('@State private var opening = PageOpening()', '@State private var opening = LabStage.opening'),
     ('    private func openDetail(_ word: Word) {\n        guard !LessonCards.contains(word), detailWord == nil else { return }',
      '    private func openDetail(_ word: Word) {\n        guard !LessonCards.contains(word), !LabStage.it.up else { return }'),
     ('withTransaction(still) { detailWord = word }\n    }\n\n    private func showsOnDeck', 'withTransaction(still) { LabStage.it.word = word }\n    }\n\n    private func showsOnDeck'),
     ('        let words = self.words\n        let i = min(index, max(words.count - 1, 0))\n        AskStage(', '        let words = self.words\n        let i = min(index, max(words.count - 1, 0))\n        let _ = { LabStage.openTop = { openDetail(words[i]) }; LabStage.count = words.count }()\n        AskStage('))
exec((pathlib.Path(__file__).parent / 'new.py').read_text())
