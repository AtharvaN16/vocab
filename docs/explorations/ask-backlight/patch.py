import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(name, old, new): p = D / name; s = p.read_text(); assert old in s, (name, old); p.write_text(s.replace(old, new))
for p in D.glob('*.swift'): p.write_text(p.read_text().replace('ShaderLibrary.', 'ShaderLibrary.bundle(.module).'))
edit('VocabApp.swift', '@main', '')
edit('Theme.swift', 'Image(paper.rawValue)', 'Image(paper.rawValue, bundle: .module)')
edit('AskView.swift', 'private static let fieldSizes', 'static let fieldSizes')
