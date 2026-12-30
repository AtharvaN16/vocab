# the pin's entry effect, switched by LabMode.new; with it off every line below runs the code as it is in the app
edit('PileTrack.swift',
  ('        PileMove.aside(index, from: cards.section, lift: lift.value, lean: lean).plus(left(of: index), 1)',
   '''        if LabMode.new {
            return index == cards.section ? .still : PileMove(gone: LabEntry.wallGone(lift.value) * (1 - OpeningCurve.smooth(pull.value, 0, 90))).plus(left(of: index), 1)
        }
        return PileMove.aside(index, from: cards.section, lift: lift.value, lean: lean).plus(left(of: index), 1)'''),
  ('        let rest = plan.rest(index), home = rest.middle.y - scroll\n        pose.shown = 1',
   '''        if LabMode.new, !on {
            pose.shown = OpeningCurve.smooth(p, 0.86, 1)
            return pose
        }
        let rest = plan.rest(index), home = rest.middle.y - scroll
        pose.shown = 1'''),
  ('        p > 0 && !calm && isNear(index, chosen) ? 0 : 1',
   '        LabMode.new ? (index == chosen && p > 0 ? 0 : 1) : p > 0 && !calm && isNear(index, chosen) ? 0 : 1'))
edit('WordPile.swift',
  ('.zIndex(reduceMotion ? Double(cards.count) : Double(track.cards.section) + 0.5)', '.zIndex(reduceMotion || LabMode.new ? Double(cards.count) : Double(track.cards.section) + 0.5)'),
  ('''                    .zIndex(reduceMotion || LabMode.new ?''', '''                    .zIndex(reduceMotion || LabMode.new ?'''),
  ('''            }
            .compositingGroup()
            .modifier(PileArrives(open: opening?.calm == false && !track.isOpen ? opening?.open ?? 1 : 1))
        }''', '''                if LabMode.new {
                    ForEach(cards.indices.dropFirst(), id: \\.self) { i in small(i, plan).modifier(LabOver(track: track, index: i)).zIndex(Double(cards.count + 1 + i)) }
                }
            }
            .compositingGroup()
            .modifier(PileArrives(open: opening?.calm == false && !track.isOpen && !LabMode.new ? opening?.open ?? 1 : 1))
        }
        .compositingGroup()
        .modifier(PileArrives(open: opening?.calm == false && !track.isOpen && LabMode.new ? opening?.open ?? 1 : 1))'''),
  ('.opacity(index == 0 ? back : 1)', '.opacity(index == 0 && !LabMode.new ? back : 1)'),
  ('let carried = i == 0 && !track.isOpen, live', 'let carried = i == 0 && !track.isOpen && !LabMode.new, live'))
edit('PageOpening.swift',
  ('''        content
            .compositingGroup()
            .modifier(OpeningFade(open: opening.chrome, from: 0, to: until, out: true))''',
   '''        content
            .compositingGroup()
            .modifier(OpeningFade(open: LabMode.new ? 0 : opening.chrome, from: 0, to: until, out: true))'''),
  ('''struct DeckCardLent: ViewModifier {
    let opening: PageOpening
''', '''struct DeckCardLent: ViewModifier {
    let opening: PageOpening
    var card = false
'''),
  ('content.opacity(opening.deckCardGone ? 0 : 1)', 'content.opacity(opening.deckCardGone && (card || !LabMode.new) ? 0 : 1)'),
  ('''            .modifier(OpeningFade(open: opening.chrome, from: 0.7, to: 0.85, out: true))
            .modifier(NearCard(away: opening.away))
            .offset(y: opening.rise * opening.chrome)''',
   '''            .modifier(OpeningFade(open: LabMode.new ? 0 : opening.chrome, from: 0.7, to: 0.85, out: true))
            .modifier(NearCard(away: LabMode.new ? 0 : opening.away))
            .offset(y: LabMode.new ? 0 : opening.rise * opening.chrome)'''),
  ('Theme.grey(opening.style.pageGrey).opacity(opening.chrome)', 'Theme.grey(opening.style.pageGrey).opacity(LabMode.new ? 0 : opening.chrome)'),
  ('''        if opening.inFlight {
            Plate(''', '''        if opening.inFlight, LabMode.new {
            LabPlate(opening: opening, word: word)
        } else if opening.inFlight {
            Plate('''),
  ('            let top = rise * (open + grip * (1 - open))', '            let rise = LabMode.new ? 0 : self.rise\n            let top = rise * (open + grip * (1 - open))'),
  ('            .modifier(KeyPose(open: opening.map { $0.calm ? 1 : $0.open } ?? 1, from: from))',
   '''            .modifier(KeyPose(open: LabMode.new ? 1 : opening.map { $0.calm ? 1 : $0.open } ?? 1, from: from))
            .opacity(LabMode.new ? OpeningCurve.smooth(opening?.open ?? 1, 0.45, 0.95) : 1)'''),
  ('        Swap(open: opening.map { $0.calm ? 1 : $0.open } ?? 1, ink: ink, inked: inked, film: film,\n             swaps: opening != nil,',
   '        Swap(open: LabMode.new ? 1 : opening.map { $0.calm ? 1 : $0.open } ?? 1, ink: ink, inked: inked, film: film,\n             swaps: opening != nil && !LabMode.new,'))
p = D / 'DeckView.swift'; s = p.read_text(); a = '                        .modifier(DeckCardLent(opening: opening))\n                        .modifier(LiftHidden('
assert s.count(a) == 1; p.write_text(s.replace(a, a.replace('opening: opening)', 'opening: opening, card: true)')))
p = D / 'WordDetailView.swift'; s = p.read_text(); a = '        .modifier(OpeningPage(opening: opening))\n'
assert s.count(a) == 1; p.write_text(s.replace(a, '        .modifier(LabWindow(opening: opening))\n' + a))
