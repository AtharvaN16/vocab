import SwiftUI

enum Half: Hashable { case upper, lower }

enum Keep: Hashable { case empty, ready, added, saved }

@Observable @MainActor
final class Halves {
    private static let splitKey = "searchHalves", languageKey = "searchLanguage"

    var split = UserDefaults.standard.bool(forKey: Halves.splitKey) {
        didSet { UserDefaults.standard.set(split, forKey: Self.splitKey) }
    }
    var language = UserDefaults.standard.string(forKey: Halves.languageKey).flatMap(Language.init) ?? .spanish {
        didSet { UserDefaults.standard.set(language.rawValue, forKey: Self.languageKey) }
    }
    var asking = false
    var listing = false
    var keep: Keep = .empty
    @ObservationIgnored var add: () -> Void = {}

    var apart: Bool { split && !asking }

    func list(_ on: Bool, reduceMotion: Bool) {
        guard on != listing else { return }
        withAnimation(reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: on ? 0.34 : 0.3, bounce: 0)) { listing = on }
    }

    static func motion(apart: Bool, reduceMotion: Bool) -> Animation {
        reduceMotion ? .easeOut(duration: 0.2) : .spring(duration: 0.34, bounce: apart ? 0.14 : 0)
    }
}

struct HalfLayout {
    static let gap: CGFloat = 8
    static let corner: CGFloat = 24
    static let labelRow: CGFloat = 56
    static let textTop: CGFloat = 54
    static let keyGap: CGFloat = 12
    static let key: CGFloat = 44

    let geometry: IslandGeometry
    var split: CGFloat
    var list: CGFloat = 0

    var top: CGFloat { geometry.boxTop }
    var height: CGFloat { geometry.open.height - IslandGeometry.boxInset - top - geometry.splitDrop * split }
    var half: CGFloat { (height - Self.gap * split) / 2 }
    var lowerTop: CGFloat { top + (half + Self.gap * split) * (1 - list) }
    var lowerHeight: CGFloat { top + height - lowerTop }
    var seamRadius: CGFloat { Self.corner * min(1, max(0, split * 1.6)) }
    var lowerRadius: CGFloat { seamRadius + (Self.corner - seamRadius) * min(1, max(0, list)) }

    static func keyDrop(_ g: IslandGeometry) -> CGFloat { keyInset + key + keyGap - g.splitDrop }
    static let keyInset: CGFloat = 20
}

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

struct LowerPlace: ViewModifier, Animatable {
    let geometry: IslandGeometry
    var split: CGFloat
    var list: CGFloat
    let stepped: Bool

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(split, list) }
        set { split = newValue.first; list = newValue.second }
    }

    func body(content: Content) -> some View {
        content.offset(y: HalfLayout(geometry: geometry, split: stepped ? split.rounded() : split,
                                     list: stepped ? list.rounded() : list).lowerTop)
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
        let layout = HalfLayout(geometry: geometry, split: reduceMotion ? split.rounded() : split, list: l)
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
        let label = ramp(0.4, 1, split), others = ramp(0.25, 0.9, list)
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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 128

    private var fill: Color {
        switch halves.keep {
        case .empty: Theme.control
        case .ready, .added: .ink
        case .saved: .ink.opacity(0.16)
        }
    }

    var body: some View {
        let keep = halves.keep
        Button { halves.add() } label: {
            ZStack {
                face("Add", symbol: "plus", ink: keep == .empty ? .ink4 : Theme.page, on: keep == .empty || keep == .ready)
                face("Added", symbol: "checkmark", ink: Theme.page, on: keep == .added)
                face("Saved", symbol: "checkmark", ink: .ink3, on: keep == .saved)
            }
            .frame(width: Self.width, height: HalfLayout.key)
            .background(fill, in: Capsule())
            .animation(.easeOut(duration: 0.15), value: keep)
            .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .allowsHitTesting(keep == .empty || keep == .ready)
        .accessibilityLabel(keep == .added ? "Added" : keep == .saved ? "Saved" : "Add")
    }

    private func face(_ title: String, symbol: String, ink: Color, on: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: symbol)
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
