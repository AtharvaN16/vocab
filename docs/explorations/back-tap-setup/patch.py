import sys, pathlib
p = pathlib.Path(sys.argv[1]) / 'MenuView.swift'; s = p.read_text()
old = '            .buttonStyle(PressStyle(pressedScale: 0.97))\n\n            section("Pronunciation")'
assert s.count(old) == 1
s = s.replace(old, '''            .buttonStyle(PressStyle(pressedScale: 0.97))
            MenuRow(systemImage: "hand.tap.fill", title: "Double tap to search") { chevron }
                .background(Theme.row, in: Self.rowShape)
                .padding(.top, -20)

            section("Pronunciation")''')
# a picture draws no scroll view, so the page stands without one
a, end = s.index('        ScrollView {\n            VStack(alignment: .leading, spacing: spacing) { content() }'), '        .sheetEdgeFade(header: header)\n    }'
b = s.index(end)
s = s[:a] + '''        VStack(spacing: 0) {
            header()
            VStack(alignment: .leading, spacing: spacing) { content() }
                .padding(.horizontal, 16).padding(.top, 8)
        }
    }''' + s[b + len(end):]
s = s.replace('#if DEBUG\n            section("Word page")', '#if NEVER\n            section("Word page")')
s = s.replace('SecureField("\\(provider.title) API key", text: $key)', 'Text("\\(provider.title) API key")')
a = s.index('            .overlay {\n                Menu {'); b = s.index('            .accessibilityLabel("Provider,')
s = s[:a] + s[b:]
p.write_text(s)
