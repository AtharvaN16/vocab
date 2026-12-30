import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(name, *pairs):
    p = D / name; s = p.read_text()
    for old, new in pairs:
        assert s.count(old) >= 1, (name, old[:70]); s = s.replace(old, new, 1)
    p.write_text(s)
# the search box with no live text field
edit('IslandSearch.swift', ('private struct IslandFinish: View', 'struct IslandFinish: View'), ('private struct IslandKey: View, Animatable', 'struct IslandKey: View, Animatable'))
edit('SearchView.swift', *[(f'private var {n}: some View {{', f'private var {n}: some View {{ Color.clear.frame(height: 66) }}\n    private var {n}Real: some View {{') for n in ('fieldScroller', 'results')])
# the search card, already open
p = D / 'WordSheet.swift'; s = p.read_text(); i = s.index('struct SearchWordStage: View'); head, s = s[:i], s[i:]
def sub(old, new):
    global s
    assert old in s, old; s = s.replace(old, new, 1)
for n in ('settled', 'open', 'risen', 'landed', 'paper', 'split'): sub(f'@State private var {n} = false', f'@State private var {n} = true')
sub('@State private var meaningIn = 0.0', '@State private var meaningIn = Shot.found ? 1.0 : 0.0'); sub('@State private var footIn = 0.0', '@State private var footIn = Shot.found ? 1.0 : 0.0')
sub('@State private var cancelIn = 1.0', '@State private var cancelIn = Shot.found ? 0.0 : 1.0'); sub('@State private var askIn = 0.0', '@State private var askIn = Shot.found ? 1.0 : 0.0')
sub('@State private var added = false', '@State private var added = Shot.added')
sub('@State private var choices: [Sense] = []', '@State private var choices: [Sense] = Shot.found ? Shot.senses : []'); sub('@State private var senses: [Sense] = []', '@State private var senses: [Sense] = Shot.found ? Shot.senses : []')
sub('StandInFog()', 'Color.clear')
p.write_text(head + s)
edit('Toast.swift', ('private struct ToastView: View', 'struct ToastView: View'))
