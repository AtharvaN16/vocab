# Third round, on top of card-entry/source/new.py and card-entry-2/source/two.py. Every change is behind a switch; with all off the app's own code runs.
# LabMode.text: the definition stays on the deck card all the way. LabMode.edge: 1 = thinner side cards, 2 = side cards show themselves once, then hide.
import pathlib, sys
D = pathlib.Path(sys.argv[1]); T = pathlib.Path(sys.argv[2])
def edit(p, *pairs):
    s = p.read_text()
    for old, new in pairs:
        assert s.count(old) == 1, (p.name, s.count(old), old[:80]); s = s.replace(old, new)
    p.write_text(s)
edit(T, ('LabMode.two = bits.contains("two");', 'LabMode.edge = bits.contains("thin") ? 1 : bits.contains("hint") ? 2 : 0; LabMode.text = bits.contains("text"); LabMode.two = LabMode.edge > 0 || bits.contains("two");'),
  ('            case "deck": try film(w, 3.0)', '''            case "side": try film(w, 4.4) { s, t in
                let k = LabStage.pile
                Self.finger(t, 0.5, CGPoint(x: 262, y: 425))
                s.once("open", t, 0.62) { k.open(1) }
                s.once("grab", t, 2.1) { k.cards.grab(.across) }
                if t < 2.8 { Self.swipe(s, t, 2.1, 0.3, CGPoint(x: 292, y: 470), -176) { k.cards.drag($0) } end: { k.cards.letGo(-420) } }
                else { Self.drag(s, t, 3.15, 0.42, CGPoint(x: 188, y: 330), CGPoint(x: 194, y: 330 + 165)) { k.dragBack(max(0, $0 - 12)) } end: { k.letBack(120) } }
            }
            case "deck": try film(w, 3.0)'''),
  ('    func film(_ name: String', '''    static func swipe(_ s: Script, _ t: Double, _ at: Double, _ long: Double, _ a: CGPoint, _ dx: CGFloat, move: (CGFloat) -> Void, end: () -> Void) {
        let d = t - at
        guard d > -0.12, d < long + 0.24 else { return }
        let k = ease(CGFloat(d / long))
        LabStage.it.at = CGPoint(x: a.x + dx * k, y: a.y)
        LabStage.it.down = d < 0 ? ease(CGFloat(d + 0.12) / 0.1) : d <= long ? 1 : 1 - ease(CGFloat(d - long) / 0.2)
        if d >= 0, d <= long { move(dx * k) } else if d > long { s.once("swiped", t, at + long, end) }
    }
    func film(_ name: String'''))
edit(D / 'Lab.swift',
  ('nonisolated(unsafe) static var two = false }', 'nonisolated(unsafe) static var two = false; nonisolated(unsafe) static var edge = 0; nonisolated(unsafe) static var text = false }'),
  ('        now += dt\n', '        now += dt\n        let due = later.filter { $0.0 <= now }; later.removeAll { $0.0 <= now }; due.forEach { $0.1() }\n'),
  ('    static var now: Double = 1000\n', '    static var now: Double = 1000\n    static var later: [(Double, () -> Void)] = []\n'))
(D / 'LabThree.swift').write_text('''import SwiftUI

nonisolated enum LabThree {
    static let thin: CGFloat = 7
    static let hidden: CGFloat = 26
    static let stay: Double = 0.55
    static let slip: CGFloat = 0.5
    @MainActor static var label: CGFloat { CardPose.label + CardPose.titleGap }
    static func out(_ index: Int, at: CGFloat, step: CGFloat, lift: CGFloat, pull: CGFloat, peek: CGFloat) -> CGFloat {
        let moving = OpeningCurve.smooth(abs(at - at.rounded()) * step, 0, 44)
        let rest = LabMode.edge == 1 ? thin : LabMode.edge == 2 ? hidden * (1 - peek) : 0
        return max(LabTwo.out(lift, pull: pull), rest * (1 - moving))
    }
}

struct LabLabelOnly: ViewModifier {
    let on: Bool
    func body(content: Content) -> some View {
        if LabMode.text {
            content.mask(alignment: .top) { Rectangle().padding(.horizontal, -80).frame(height: on ? WordCards.meaningPad + LabThree.label - 8 : 1400) }
        } else { content }
    }
}
''')
edit(D / 'PileTrack.swift',
  ('    let wall = Glide(grain: 0.001)\n', '    let wall = Glide(grain: 0.001)\n    let peek = Glide(grain: 0.001)\n'),
  ('        lift.go(to: 1, response: Self.opening, push: 4)\n', '''        lift.go(to: 1, response: Self.opening, push: 4)
        peek.jump(to: 1)
        LabClock.later.append((LabClock.now + LabThree.stay, { [weak self] in self?.peek.go(to: 0, response: LabThree.slip) }))
'''))
edit(D / 'WordPile.swift',
  ('LabTwo.out(p, pull: track.pull.value)', 'LabThree.out(index, at: track.cards.at, step: plan.step, lift: p, pull: track.pull.value, peek: track.peek.value)'),
  ('        content\n            .blur(radius: carried && back < 0.99', '        content\n            .modifier(LabLabelOnly(on: carried && open < 1))\n            .blur(radius: !LabMode.text && carried && back < 0.99'))
edit(D / 'PageOpening.swift',
  ('                    .blur(radius: out < 0.99 && out > 0 ? 3 * (1 - out) : 0)\n                    .opacity(out)\n                CardFace(',
   '                    .blur(radius: !LabMode.text && out < 0.99 && out > 0 ? 3 * (1 - out) : 0)\n                    .opacity(LabMode.text ? 1 : out)\n                CardFace('),
  ('.modifier(OpeningFade(open: LabMode.new ? 0 : opening.chrome, from: 0.7, to: 0.85, out: true))', '.modifier(OpeningFade(open: LabMode.new ? 0 : opening.chrome, from: LabMode.text ? 0 : 0.7, to: LabMode.text ? 0.35 : 0.85, out: true))'),
  # the text lands exactly on the small card's text: below its label, and with that text's line spacing
  ('                    .environment(\\.cardFacePart, flies ? .meaning : .text)\n                    .scaleEffect(', '                    .environment(\\.cardFacePart, flies ? .meaning : .text)\n                    .lineSpacing(LabMode.text ? (Theme.sheetMeaningSpacing + 0.6) / lands.scale * open : 0)\n                    .scaleEffect('),
  ('height: WordCards.meaningPad - CardTitle.definitionTop)', 'height: WordCards.meaningPad - CardTitle.definitionTop + (LabMode.text ? LabThree.label + 2 : 0))'))
