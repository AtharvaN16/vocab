import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(name, *pairs):
    p = D / name; s = p.read_text()
    for old, new in pairs:
        assert s.count(old) >= 1, (name, old[:80]); s = s.replace(old, new)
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
edit('DeckView.swift', ('        let words = self.words\n        let i = min(index, max(words.count - 1, 0))\n        AskStage(',
 '''        let words = self.words
        let i = min(index, max(words.count - 1, 0))
        let _ = {
            LabHook.start = { startStudy(.all, all: true, mode: .quiz, animated: false) }
            LabHook.open = { startStudy(.all, all: true, mode: .quiz) }
            LabHook.next = { advanceQuiz() }
            LabHook.stop = { endStudy() }
            LabHook.tap = { tapQuiz() }
            LabHook.state = { study.map { "\($0.question)/\($0.total) left \($0.queue.count) picked \(quizPicked ?? "-")" } ?? "deck" }
            LabHook.answer = { right in
                guard let s = study, !s.queue.isEmpty else { return }
                let w = s.queue[min(index, s.queue.count - 1)]
                guard let q = quizFeed.question(for: w) else { return }
                answerQuiz(right ? q.answer : q.options.first { $0 != q.answer }!, word: w)
            }
        }()
        AskStage('''))
(D / 'LabHook.swift').write_text('@MainActor enum LabHook {\n    static var start: () -> Void = {}\n    static var next: () -> Void = {}\n    static var open: () -> Void = {}\n    static var stop: () -> Void = {}\n    static var tap: () -> Void = {}\n    static var state: () -> String = { "" }\n    static var answer: (Bool) -> Void = { _ in }\n}\n')
