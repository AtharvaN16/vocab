# Switches that let PartsShots.swift take the two real screens apart. Runs after card-entry/source/patch.py. app/ is not changed.
import pathlib, sys
D = pathlib.Path(sys.argv[1])
def edit(p, *pairs):
    s = p.read_text()
    for old, new in pairs:
        assert s.count(old) == 1, (p.name, s.count(old), old[:80]); s = s.replace(old, new)
    p.write_text(s)
(D / 'LabParts.swift').write_text('''import SwiftUI

@MainActor enum LabParts {
    static var card = true, pile = true, white = false
    static var copies: [Int: AnyView] = [:]
    static var plan: PilePlan?
}
''')
edit(D / 'PageOpening.swift',
  ('content.opacity(opening.deckCardGone && (card || !LabMode.new) ? 0 : 1)', 'content.opacity(opening.deckCardGone && (card || !LabMode.new) || card && !LabParts.card ? 0 : 1)'),
  ('            .offset(y: LabMode.new ? 0 : opening.rise * opening.chrome)', '            .offset(y: LabMode.new ? 0 : opening.rise * opening.chrome)\n            .opacity(LabParts.pile ? 1 : 0)'))
edit(D / 'WordPile.swift',
  ('                pile(plan, above: above, screen: screen)\n', '                let _ = LabParts.plan = plan\n                pile(plan, above: above, screen: screen).opacity(LabParts.pile ? 1 : 0)\n                if LabParts.white { Color.white.frame(width: 375, height: screen).offset(y: -above) }\n'),
  ('        let page = cards[i].pages[0], last = i == cards.count - 1\n', '        let page = cards[i].pages[0], last = i == cards.count - 1\n        let _ = LabParts.copies[i] = AnyView(PileCopy(page: page, last: last, height: plan.box.height) { _ in }.frame(width: plan.box.width, height: plan.box.height).environment(\\.onPile, true).environment(\\.cardRoom, plan.box.height))\n'))
