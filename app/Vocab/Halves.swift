import SwiftUI

enum Half: Hashable { case upper, lower }

enum Keep: Hashable { case empty, ready, added, saved, ask }

@Observable @MainActor
final class Halves {
    private static let languageKey = "searchLanguage"

    var split = false
    var language = UserDefaults.standard.string(forKey: Halves.languageKey).flatMap(Language.init) ?? .spanish {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey) }
    }
    var asking = false
    var listing = false
    private(set) var heal: CGFloat = 0
    private(set) var joining = false
    @ObservationIgnored private var moves = 0
    var keep: Keep = .empty
    @ObservationIgnored var add: () -> Void = {}

    var apart: Bool { split && !asking }

    func open(in home: Language?) {
        split = home != nil
        if let home { language = home }
    }

    func list(_ on: Bool, reduceMotion: Bool) {
        guard on != listing else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: on ? 0.34 : 0.3, bounce: 0)) { listing = on }
    }

    func move(apart on: Bool, reduceMotion: Bool, _ change: () -> Void) {
        moves += 1
        let run = moves
        let motion: Animation = reduceMotion ? .easeOut(duration: 0.2) : on ? .islandOpen : .spring(duration: 0.34, bounce: 0)
        withAnimation(motion, completionCriteria: .logicallyComplete) {
            change()
            joining = !on && !reduceMotion
        } completion: {
            guard !on, run == self.moves else { return }
            self.heal = 0
            self.joining = false
        }
    }

    func fillSeams() {
        if joining {
            withAnimation(.smoothStep(0.11)) { heal = 1 }
        } else if heal != 0 {
            withAnimation(.strongEaseOut(0.14)) { heal = 0 }
        }
    }
}

struct HalfLayout {
    static let gap: CGFloat = 8
    static let corner: CGFloat = 24
    static let labelRow: CGFloat = 56
    static let textTop: CGFloat = 54
    static let keyGap: CGFloat = 12
    static let key: CGFloat = 44

    static let keyInset: CGFloat = 20
    static let whole: CGFloat = 0.001
    private static let seamStart: CGFloat = 0.16
    private static let rowStart: CGFloat = 0.06

    let geometry: IslandGeometry
    var split: CGFloat
    var list: CGFloat = 0
    var heal: CGFloat = 0

    var top: CGFloat { geometry.boxTop }
    var apart: Bool { split > Self.whole }
    var keyTop: CGFloat { restKeyTop + Self.keyDrop(geometry) * split }
    var seam: CGFloat { gap(from: Self.seamStart, stretch: 46) }
    var rowSeam: CGFloat { gap(from: Self.rowStart, stretch: 40) }
    var bottom: CGFloat { keyTop - Self.keyGap - rowSeam }
    var panel: CGFloat { apart ? bottom + IslandGeometry.boxInset : geometry.open.height }
    var half: CGFloat { middle - seam / 2 - top }
    var lowerTop: CGFloat { top + (middle + seam / 2 - top) * (1 - list) }
    var lowerHeight: CGFloat { bottom - lowerTop }
    var seamRadius: CGFloat { Self.corner * ramp(Self.seamStart * 0.3, Self.seamStart + 0.24, split) }
    var rowRadius: CGFloat { Self.corner * ramp(0, 0.24, split) }
    var lowerRadius: CGFloat { seamRadius + (Self.corner - seamRadius) * min(1, max(0, list)) }

    var gather: CGFloat { healed(ramp(0.22, 0.92, split), ramp(0.5, 1, split)) }
    var rowWidth: CGFloat { between(geometry.open.width - 2 * IslandGeometry.boxInset, AddPill.width, gather) }
    var rowHeight: CGFloat { between(Self.key + 2 * Self.keyGap, Self.key, gather) }
    var rowTop: CGFloat { keyTop + (Self.key - rowHeight) / 2 }
    var rowTopRadius: CGFloat { between(rowRadius, Self.key / 2, gather) }
    var rowBottomRadius: CGFloat { between(Self.corner, Self.key / 2, gather) }
    var addShown: CGFloat { healed(ramp(0.52, 0.92, split), ramp(0.7, 1, split)) }
    var rowHeal: CGFloat { heal * (1 - ramp(0, 0.3, gather)) }

    static func overlap(_ gap: CGFloat) -> CGFloat { gap < 1 ? 1 + max(0, gap) : 0 }
    static func keyDrop(_ g: IslandGeometry) -> CGFloat { keyInset + key + keyGap - g.splitDrop }

    private var restKeyTop: CGFloat { geometry.open.height - Self.keyInset - Self.key }
    private var middle: CGFloat {
        let joined = (top + restKeyTop - Self.keyGap) / 2
        let open = (top + geometry.open.height - IslandGeometry.boxInset - geometry.splitDrop) / 2
        return between(joined, open, split)
    }

    private func gap(from start: CGFloat, stretch: CGFloat) -> CGFloat {
        let u = max(0, (split - start) / (1 - start))
        return healed(Self.gap * u + stretch * max(0, u * (1 - u)), Self.gap * split)
    }

    private func healed(_ opening: CGFloat, _ closing: CGFloat) -> CGFloat { between(opening, closing, heal) }
}

nonisolated func between(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }

nonisolated func ramp(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
    let u = min(1, max(0, (x - a) / (b - a)))
    return u * u * (3 - 2 * u)
}

struct Ramp: ViewModifier, Animatable {
    var t: CGFloat
    let from: CGFloat
    let to: CGFloat
    var falling = false
    var blur: CGFloat = 0

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        let s = ramp(from, to, t), shown = falling ? 1 - s : s
        content.opacity(Double(shown)).blur(radius: blur * (1 - shown))
    }
}

struct Healed<Content: View>: View {
    let halves: Halves
    @ViewBuilder let content: (CGFloat) -> Content

    var body: some View { HealedPhase(heal: halves.heal, content: content) }
}

private struct HealedPhase<Content: View>: View, Animatable {
    var heal: CGFloat
    let content: (CGFloat) -> Content

    var animatableData: CGFloat {
        get { heal }
        set { heal = newValue }
    }

    var body: some View { content(heal) }
}

struct HealedModifier<Inner: ViewModifier>: ViewModifier {
    let halves: Halves
    let inner: (CGFloat) -> Inner

    func body(content: Content) -> some View {
        content.modifier(HealedPhaseModifier(heal: halves.heal, inner: inner))
    }
}

private struct HealedPhaseModifier<Inner: ViewModifier>: ViewModifier, Animatable {
    var heal: CGFloat
    let inner: (CGFloat) -> Inner

    var animatableData: CGFloat {
        get { heal }
        set { heal = newValue }
    }

    func body(content: Content) -> some View { content.modifier(inner(heal)) }
}

struct SplitFade: ViewModifier, Animatable {
    var split: CGFloat
    let heal: CGFloat
    var blur: CGFloat = 0

    var animatableData: CGFloat {
        get { split }
        set { split = newValue }
    }

    static func shown(split: CGFloat, heal: CGFloat) -> CGFloat {
        between(ramp(0.5, 0.95, split), ramp(0.72, 1, split), heal)
    }

    func body(content: Content) -> some View {
        let shown = Self.shown(split: split, heal: heal)
        content.opacity(Double(shown)).blur(radius: blur * (1 - shown))
    }
}

struct UpperArrival: ViewModifier {
    let halves: Halves
    let split: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.modifier(HealedModifier(halves: halves) {
            SplitFade(split: split, heal: $0, blur: reduceMotion ? 0 : 4)
        })
    }
}

struct UpperPlace: ViewModifier, Animatable {
    var split: CGFloat
    let shift: CGFloat
    let stepped: Bool

    var animatableData: CGFloat {
        get { split }
        set { split = newValue }
    }

    func body(content: Content) -> some View {
        content
            .offset(y: shift * (stepped ? split.rounded() : split))
            .opacity(stepped ? Double(abs(2 * min(1, max(0, split)) - 1)) : 1)
    }
}

struct LowerPlace: ViewModifier, Animatable {
    let geometry: IslandGeometry
    var split: CGFloat
    var list: CGFloat
    let heal: CGFloat
    let stepped: Bool

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(split, list) }
        set { split = newValue.first; list = newValue.second }
    }

    func body(content: Content) -> some View {
        content.offset(y: HalfLayout(geometry: geometry, split: stepped ? split.rounded() : split,
                                     list: stepped ? list.rounded() : list, heal: heal).lowerTop)
    }
}

struct HalfLabel: View {
    let language: Language
    var chevron: Double = 0

    var body: some View {
        HStack(spacing: 10) {
            FlagMark(language: language, size: 26)
            Text(language.name)
                .font(.system(size: 17, weight: .semibold))
                .tracking(-0.2)
                .lineLimit(1)
            if chevron > 0 {
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 13, weight: Theme.glyphWeight))
                    .foregroundStyle(.ink4)
                    .padding(.leading, -4)
                    .opacity(chevron)
            }
        }
        .frame(height: HalfLayout.labelRow)
    }
}

struct LanguageList: View, Animatable {
    let halves: Halves
    let geometry: IslandGeometry
    var split: CGFloat
    var list: CGFloat
    let heal: CGFloat
    let reduceMotion: Bool
    let pick: (Language) -> Void

    @State private var scrolled: CGFloat = 0
    @State private var held = false

    private static let rowInset: CGFloat = 8
    private static let row: CGFloat = 56

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(split, list) }
        set { split = newValue.first; list = newValue.second }
    }

    var body: some View {
        let l = reduceMotion ? list.rounded() : list
        let layout = HalfLayout(geometry: geometry, split: reduceMotion ? split.rounded() : split, list: l, heal: heal)
        let now = Language.foreign.firstIndex(of: halves.language) ?? 0
        ZStack(alignment: .topLeading) {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(Array(Language.foreign.enumerated()), id: \.element) { i, language in
                        row(language, current: i == now)
                            .offset(y: (1 - l) * (CGFloat(i - now) * 18 + scrolled - Self.rowInset - Self.row * CGFloat(i)))
                    }
                }
                .padding(Self.rowInset)
            }
            .scrollIndicators(.hidden)
            .scrollBounceBehavior(.basedOnSize)
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y } action: { _, y in scrolled = y }
            .frame(height: HalfLayout(geometry: geometry, split: 1, list: 1).lowerHeight)
            .frame(height: max(0, layout.lowerHeight), alignment: .top)
            .clipShape(RoundedRectangle(cornerRadius: HalfLayout.corner, style: .continuous))
            .allowsHitTesting(halves.listing)
            .accessibilityHidden(!halves.listing)

            if halves.apart, !halves.listing {
                Button { halves.list(true, reduceMotion: reduceMotion) } label: {
                    HalfLabel(language: halves.language, chevron: 1)
                        .padding(.horizontal, 18)
                        .hidden()
                        .contentShape(Rectangle())
                }
                .buttonStyle(HeldReport(held: $held))
                .accessibilityLabel("Language, \(halves.language.name)")
            }
        }
        .padding(.horizontal, IslandGeometry.boxInset)
        .offset(y: layout.lowerTop)
    }

    private func row(_ language: Language, current: Bool) -> some View {
        let label = SplitFade.shown(split: split, heal: heal), others = ramp(0.25, 0.9, list)
        let dip = reduceMotion ? abs(2 * min(1, max(0, list)) - 1) : 1
        let shown = current ? label : others
        let chosen = current ? ramp(0.35, 1, list) : 0
        return Button { pick(language) } label: {
            HalfLabel(language: language, chevron: current ? 1 - ramp(0, 0.4, list) : 0)
                .foregroundStyle(current ? Color.ink3.mix(with: .ink, by: ramp(0, 0.6, list)) : .ink2)
                .scaleEffect(1 + 0.16 * (reduceMotion ? list.rounded() : list), anchor: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(alignment: .trailing) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(.ink)
                        .padding(.trailing, 4)
                        .opacity(chosen)
                }
                .padding(.horizontal, 10)
                .background(Theme.control.opacity(chosen),
                            in: RoundedRectangle(cornerRadius: HalfLayout.corner - Self.rowInset, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle(held: current && held, pressedScale: 0.97))
        .opacity(shown * dip)
        .blur(radius: reduceMotion ? 0 : 4 * (1 - shown))
        .accessibilityAddTraits(current ? .isSelected : [])
    }
}

private struct HeldReport: ButtonStyle {
    @Binding var held: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label.onChange(of: configuration.isPressed) { _, on in held = on }
    }
}

struct AddPill: View {
    let halves: Halves
    let layout: HalfLayout
    let paper: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 128

    var body: some View {
        let keep = halves.keep, lit = keep == .ready || keep == .added
        Button { halves.add() } label: {
            ZStack {
                face("Add", ink: keep == .empty ? .ink4 : Theme.page, on: keep == .empty || keep == .ready) { Image(systemName: "plus") }
                face("Added", ink: Theme.page, on: keep == .added) { Image(systemName: "checkmark") }
                face("Saved", ink: .ink3, on: keep == .saved) { Image(systemName: "checkmark") }
                face("Ask AI", ink: Theme.aiKeyInk, on: keep == .ask) { AISparkle(size: 18, tint: Theme.aiKeyInk) }
            }
            .animation(.easeOut(duration: 0.15), value: keep)
            .opacity(Double(layout.addShown))
            .frame(width: Self.width, height: HalfLayout.key)
            .background {
                ZStack {
                    shape.fill(paper.mix(with: keep == .saved ? .ink.opacity(0.16) : Theme.control,
                                         by: Double(layout.gather), in: .device))
                    light(.ink, on: lit)
                    light(Theme.aiKey, on: keep == .ask)
                }
                .frame(width: layout.rowWidth, height: layout.rowHeight)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .allowsHitTesting(keep != .added)
        .accessibilityLabel(label)
        .accessibilityHint(keep == .saved ? "Opens the word" : keep == .ask ? "Finds the closest word" : "")
    }

    private var label: String {
        switch halves.keep {
        case .empty, .ready: "Add"
        case .added: "Added"
        case .saved: "Saved"
        case .ask: "Ask AI"
        }
    }

    private func light(_ color: Color, on: Bool) -> some View {
        shape.fill(color)
            .animation(.easeOut(duration: 0.15)) { $0.opacity(on ? 1 : 0) }
            .opacity(Double(layout.addShown))
    }

    private var shape: UnevenRoundedRectangle {
        UnevenRoundedRectangle(topLeadingRadius: layout.rowTopRadius, bottomLeadingRadius: layout.rowBottomRadius,
                               bottomTrailingRadius: layout.rowBottomRadius, topTrailingRadius: layout.rowTopRadius,
                               style: .continuous)
    }

    private func face(_ title: String, ink: Color, on: Bool, @ViewBuilder icon: () -> some View) -> some View {
        HStack(spacing: 8) {
            icon()
            Text(title)
        }
        .font(.headline)
        .foregroundStyle(ink)
        .fixedSize()
        .opacity(on ? 1 : 0)
        .blur(radius: on || reduceMotion ? 0 : 4)
        .animation(on ? .strongEaseOut(0.2).delay(0.08) : .strongEaseOut(0.1), value: on)
    }
}
