import pathlib, sys
D = pathlib.Path(sys.argv[1])
p = D / 'AddKey.swift'; s = p.read_text()
old = '.foregroundStyle(ready ? Theme.page : .ink4)'
assert s.count(old) == 1
p.write_text(s.replace(old, '.foregroundStyle(Color.clear)'))
p = D / 'IslandSearch.swift'; s = p.read_text()
for name in ['IslandFinish: View', 'IslandKey: View, Animatable']:
    assert s.count('private struct ' + name) == 1
    s = s.replace('private struct ' + name, 'struct ' + name)
p.write_text(s)
p = D / 'SearchView.swift'; s = p.read_text()
for name in ['fieldScroller', 'results']:
    old = f'private var {name}: some View {{'
    assert s.count(old) == 1
    s = s.replace(old, f'private var {name}: some View {{ Color.clear.frame(height: 66) }}\n    private var {name}Real: some View {{')
p.write_text(s)
(D / 'Layers.swift').write_text('''
import SwiftUI

enum Layer: String, CaseIterable {
    case search, prompt, typed, soft2, soft4, soft6, soft8, searching
    case sheet, shadow, surface, ghost, title, sentence, looking, meaning, status
    case key, lookup, cancel, ask, addoff, addon, add
}

struct LayerView: View {
    let layer: Layer
    private let card = CGSize(width: 327, height: 457.8)
    private let sheet = CGRect(x: 8, y: 248.384, width: 359, height: 555.616)
    private let half: CGFloat = 158.5

    var body: some View {
        ZStack(alignment: .topLeading) { Color.clear; part }.frame(width: 375, height: 812)
    }

    @ViewBuilder private var part: some View {
        switch layer {
        case .search: page(prompt: false)
        case .soft2: page(prompt: true, blur: 2)
        case .soft4: page(prompt: true, blur: 4)
        case .soft6: page(prompt: true, blur: 6)
        case .soft8: page(prompt: true, blur: 8)
        case .prompt: typing(SearchMode.search.prompt, .ink4)
        case .typed: typing("triade", .ink)
        case .searching: Text("Searching").font(.headline).foregroundStyle(.white).fixedSize().position(x: 187.5, y: sheet.minY + 52)
        case .sheet:
            RoundedRectangle(cornerRadius: 32, style: .continuous).fill(Theme.sheet)
                .overlay(alignment: .top) { Capsule().fill(.tertiary).frame(width: 36, height: 5).padding(.top, 9.5) }
                .frame(width: sheet.width, height: sheet.height).position(x: sheet.midX, y: sheet.midY)
        case .shadow:
            onCard { Theme.cardShape.fill(Theme.control)
                .shadow(color: .black.opacity(0.45), radius: 3.5, y: 2)
                .shadow(color: .black.opacity(0.35), radius: 28, y: 14) }
        case .surface:
            onCard { ZStack {
                ZStack { CardSurface(); Color.white.opacity((Theme.sheetCardGrey - Theme.cardGrey) / (1 - Theme.cardGrey)) }.clipShape(Theme.cardShape)
                Theme.cardShape.strokeBorder(.white.opacity(0.1), lineWidth: 1.5 / 0.72)
            } }
        case .ghost:
            onCard { ZStack {
                Theme.cardShape.fill(.white.opacity(0.045))
                Theme.cardShape.strokeBorder(.white.opacity(0.1), lineWidth: 1.5 / 0.72)
            } }
        case .title: onCard { CardFace(title: "triade", definition: nil, surface: false) }
        case .sentence: text("Word not found. Look up the definition.", .inkBody)
        case .looking: text("Looking up…", .white)
        case .meaning: text("A group of three related people or things.", .inkBody)
        case .status: Text("Looking up").font(.headline).foregroundStyle(.white).fixedSize().position(x: 187.5, y: sheet.minY + 52)
        case .key: Capsule().fill(Theme.control).frame(width: half, height: 52).position(x: 24 + half / 2, y: 752)
        case .lookup: left { Label { Text("Look up") } icon: { Image(systemName: "magnifyingglass").fontWeight(.bold) } }
        case .cancel: left { Text("Cancel") }
        case .ask: left { Label { Text("Ask AI") } icon: { AISparkle(size: 20) } }
        case .addoff: addKey(false)
        case .addon: addKey(true)
        case .add:
            HStack(spacing: 8) { Image(systemName: "plus"); Text("Add") }.font(.headline).foregroundStyle(.white).fixedSize()
                .position(x: 192.5 + half / 2, y: 752)
        }
    }

    private func typing(_ s: String, _ ink: Color) -> some View {
        Text(s).font(.system(size: 30, weight: .bold)).tracking(-0.2).foregroundStyle(ink).fixedSize()
            .padding(.leading, 34).padding(.top, 128)
    }
    private func page(prompt: Bool, blur: CGFloat = 0) -> some View {
        let g = IslandGeometry.make(size: CGSize(width: 375, height: 812), insets: EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
        return ZStack(alignment: .topLeading) {
            ZStack(alignment: .top) {
                g.openShape.fill(.black)
                IslandFinish(surface: .grain, shape: g.openShape, contentTop: g.contentTop, halves: HalfLayout(geometry: g, split: 0))
                SearchView(onClose: {}, pick: .constant(nil), question: .constant(nil), parked: .constant(false), askRequest: .constant(nil))
                    .environment(\\.islandGeometry, g).environment(Halves())
            }
            .frame(width: g.open.width, height: g.open.height)
            .clipShape(g.openShape)
            .position(x: g.open.midX, y: g.open.midY)
            IslandKey(progress: 1, park: 0, geometry: g, reduceMotion: false) {}
            if prompt { typing(SearchMode.search.prompt, .ink4) }
        }
        .frame(width: 375, height: 812)
        .blur(radius: blur)
        .background(Theme.page)
    }
    private func onCard(@ViewBuilder _ content: () -> some View) -> some View {
        content().frame(width: card.width, height: card.height).scaleEffect(0.72).position(x: 187.5, y: 503.192)
    }
    private func text(_ s: String, _ ink: Color) -> some View {
        onCard { CardFace(title: "triade", nameIn: 0, definition: s, surface: false, definitionInk: ink) }
    }
    private func left(@ViewBuilder _ label: () -> some View) -> some View {
        label().font(.headline).foregroundStyle(.ink).fixedSize().position(x: 24 + half / 2, y: 752)
    }
    private func addKey(_ ready: Bool) -> some View {
        AddKey(width: half, openWidth: 209, room: 400, ready: ready, added: false, names: ["Literary"], open: .constant(false)) { _ in }
            .position(x: 192.5 + half / 2, y: 752)
    }
}
''')
