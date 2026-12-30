# Second version of the small card opening, on top of card-entry/source/new.py. LabMode.two turns it on; first version and today stay as they were.
import pathlib, sys
D = pathlib.Path(sys.argv[1]); T = pathlib.Path(sys.argv[2])
def edit(p, *pairs):
    s = p.read_text()
    for old, new in pairs:
        assert s.count(old) == 1, (p.name, s.count(old), old[:80]); s = s.replace(old, new)
    p.write_text(s)
edit(T, ('LabMode.new = bits.contains("new")', 'LabMode.two = bits.contains("two"); LabMode.new = LabMode.two || bits.contains("new")'))
edit(D / 'Lab.swift', ('nonisolated(unsafe) static var new = false }', 'nonisolated(unsafe) static var new = false; nonisolated(unsafe) static var two = false }'))
(D / 'LabTwo.swift').write_text('''import SwiftUI

nonisolated enum LabTwo {
    static let fade: CGFloat = 0.2
    static let reach: CGFloat = 56
    static func gone(_ wall: CGFloat) -> CGFloat { OpeningCurve.smooth(wall, 0, 0.85) }
    static func wall(pull: CGFloat) -> CGFloat { 1 - OpeningCurve.smooth(pull, 10, 80) }
    static func out(_ p: CGFloat, pull: CGFloat) -> CGFloat {
        let u = min(1, max(0, (p - 0.2) / 0.8))
        return reach * max((1 - u) * (1 - u), OpeningCurve.smooth(pull, 0, 60))
    }
}
''')
edit(D / 'PileTrack.swift',
  # fix 1: the other cards have a fade of their own, shorter than the growing card
  ('    let pull = Glide(grain: 0.2)\n    let cards', '    let pull = Glide(grain: 0.2)\n    let wall = Glide(grain: 0.001)\n    let cards'),
  ('PileMove(gone: LabEntry.wallGone(', 'LabMode.two ? PileMove(gone: LabTwo.gone(wall.value)).plus(left(of: index), 1) : PileMove(gone: LabEntry.wallGone('),
  ('        lift.go(to: 1, response: Self.opening, push: 4)\n', '        lift.go(to: 1, response: Self.opening, push: 4)\n        wall.go(to: 1, response: LabTwo.fade)\n'),
  ('        lift.go(to: 0, response: Self.closing, push: 4)\n', '        lift.go(to: 0, response: Self.closing, push: 4)\n        wall.go(to: 0, response: LabTwo.fade)\n'),
  ('        lift.go(to: 1, response: 0.3)\n', '        lift.go(to: 1, response: 0.3)\n        wall.go(to: 1, response: LabTwo.fade)\n'),
  ('        let up = 1 - PilePose.tug(pull.value)\n', '        let up = 1 - PilePose.tug(pull.value), back = LabTwo.wall(pull: pull.value)\n        if wall.value < back - 0.002 { wall.go(to: back, response: LabTwo.fade) } else { wall.set(back) }\n'),
  # fix 2: the next and the previous card slide in from outside the screen
  ('pose.shown = OpeningCurve.smooth(p, 0.86, 1)', 'pose.shown = LabMode.two ? 1 : OpeningCurve.smooth(p, 0.86, 1)'))
edit(D / 'WordPile.swift',
  ('            .offset(x: pose.middle.x - plan.box.width / 2, y: pose.middle.y - plan.box.height / 2)\n            .opacity(pose.shown)',
   '''            .offset(x: pose.middle.x - plan.box.width / 2 + (LabMode.two && !reduceMotion && index != chosen ? (index < chosen ? -1 : 1) * LabTwo.out(p, pull: track.pull.value) : 0),
                    y: pose.middle.y - plan.box.height / 2)
            .opacity(pose.shown)'''))
