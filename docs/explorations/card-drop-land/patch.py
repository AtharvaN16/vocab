import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(name, *pairs):
    p = D / name; s = p.read_text()
    for old, new in pairs:
        assert old in s, (name, old[:80]); s = s.replace(old, new)
    p.write_text(s)
edit('DeckView.swift', ('.opacity(dustHidden == words[i].persistentModelID || searchCardOut ? 0 : 1)', '.opacity(PartsMode.bare || dustHidden == words[i].persistentModelID || searchCardOut ? 0 : 1)'),
     ('    private func pileLayers(_ words: [Word]) -> Int {', '    private func pileLayers(_ words: [Word]) -> Int { PartsMode.flat ? 0 : pileCount(words) }\n\n    private func pileCount(_ words: [Word]) -> Int {'))
edit('AddToCollectionView.swift', ('private struct CollectionRow<', 'struct CollectionRow<'))
edit('Toast.swift', ('private struct ToastView: View {', 'struct ToastView: View {'))
(D / 'PartsMode.swift').write_text('nonisolated enum PartsMode { nonisolated(unsafe) static var bare = false; nonisolated(unsafe) static var flat = false }\n')
