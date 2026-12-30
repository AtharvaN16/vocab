# Fourth round, on top of the other three: the user's two picks together. LabMode.slim: the definition stays on the deck card, and 5 pt of the next card show instead of 12.
# The small card opens and goes back with the app's own code; only the gap beside the open card is wider (19 pt, not 12).
import pathlib, sys
D = pathlib.Path(sys.argv[1]); T = pathlib.Path(sys.argv[2])
def edit(p, *pairs):
    s = p.read_text()
    for old, new in pairs:
        assert s.count(old) == 1, (p.name, s.count(old), old[:80]); s = s.replace(old, new)
    p.write_text(s)
edit(D / 'Lab.swift', ('nonisolated(unsafe) static var edge = 0;', 'nonisolated(unsafe) static var edge = 0; nonisolated(unsafe) static var slim = false;'))
edit(D / 'PileTrack.swift', ('static let between: CGFloat = 12', 'static var between: CGFloat { LabMode.slim ? 19 : 12 }'))
edit(T, ('LabMode.text = bits.contains("text");', 'LabMode.slim = bits.contains("pick"); LabMode.text = LabMode.slim || bits.contains("text");'),
  ('            case "deck": try film(w, 3.0)', '''            case "deckall": try film(w, 6.1) { s, t in
                let k = LabStage.pile
                if t < 1.2 { Self.finger(t, 0.5, CGPoint(x: 190, y: 420)) } else if t < 2.4 { Self.finger(t, 1.6, CGPoint(x: 128, y: 560)) } else if t > 4.7 { Self.finger(t, 4.96, CGPoint(x: 42, y: 74)) }
                s.once("open", t, 0.62) {
                    LabStage.openTop()
                    for _ in 0..<40 where LabStage.opening.stage != .flying { _ = s.draw(); RunLoop.main.run(until: Date().addingTimeInterval(0.02)) }
                }
                s.once("card", t, 1.72) { k.open(2) }
                s.once("grab", t, 2.75) { k.cards.grab(.across) }
                if t > 2.4, t < 3.5 { Self.swipe(s, t, 2.75, 0.3, CGPoint(x: 292, y: 470), -176) { k.cards.drag($0) } end: { k.cards.letGo(-420) } }
                if t > 3.5, t < 4.7 { Self.drag(s, t, 3.75, 0.42, CGPoint(x: 188, y: 330), CGPoint(x: 194, y: 330 + 165)) { k.dragBack(max(0, $0 - 12)) } end: { k.letBack(120) } }
                s.once("close", t, 5.08) { LabStage.opening.close { LabStage.it.word = nil } }
            }
            case "deck": try film(w, 3.0)'''))
