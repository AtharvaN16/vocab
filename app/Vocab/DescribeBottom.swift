import SwiftUI

struct DescribeBottom: View {
    let session: DescribeSession
    let save: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let layout = session.grid.layout, middle = layout.size.width / 2
        ZStack(alignment: .topLeading) {
            side(from: middle - 63.5, to: 54) {
                Button { session.grid.undo() } label: {
                    DescribeKeyFace {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 20, weight: .bold))
                            .opacity(session.grid.canUndo ? 1 : 0.3)
                    }
                }
                .disabled(!session.grid.canUndo)
                .accessibilityLabel("Undo")
            }
            side(from: middle + 63.5, to: layout.size.width - 54) {
                Button { withAnimation(.spring(duration: 0.34, bounce: 0)) { session.menu = true } } label: {
                    DescribeKeyFace { DescribeAgain(open: false, reduceMotion: reduceMotion) }
                }
                .accessibilityLabel("Change the words")
            }
            key(layout)
        }
        .opacity(session.foot)
    }

    private func side<Key: View>(from: CGFloat, to: CGFloat, @ViewBuilder _ key: () -> Key) -> some View {
        key()
            .buttonStyle(PressStyle(pressedScale: 0.95))
            .opacity(session.sidesIn)
            .allowsHitTesting(session.sidesIn == 1)
            .accessibilityHidden(session.sidesIn == 0)
            .offset(x: from + (to - from) * session.sides - DescribeLayout.key / 2,
                    y: session.grid.layout.keyY - DescribeLayout.key / 2)
    }

    private func key(_ layout: DescribeLayout) -> some View {
        let none = session.step == .cards && session.count == 0
        return Button(action: press) {
            DescribeKeyLook(white: session.white, slid: session.slid, said: session.said, counted: session.counted,
                            count: session.count, width: layout.keyWidth, none: none)
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .disabled(none || session.step == .finding || session.step == .leaving)
        .accessibilityLabel(session.step == .writing ? "Find words" : session.step == .finding ? "Finding words" : "Save \(session.count) words")
        .offset(x: (layout.size.width - layout.keyWidth) / 2, y: session.keyY - DescribeLayout.key / 2)
        .onChange(of: session.wait.shown > 0) { _, heard in if heard { session.heardFirst() } }
    }

    private func press() {
        switch session.step {
        case .writing: session.send()
        case .cards: save()
        case .finding, .leaving: return
        }
    }
}

private struct DescribeKeyLook: View, Animatable {
    var white: Double
    var slid: Double
    let said: [DescribeSession.Label: Double]
    let counted: Double
    let count: Int
    let width: CGFloat
    let none: Bool

    nonisolated var animatableData: AnimatablePair<Double, Double> {
        get { .init(white, slid) }
        set {
            white = newValue.first
            slid = newValue.second
        }
    }

    private static let plain = UIFont.systemFont(ofSize: 18, weight: .semibold)
    private static let digits = UIFont.monospacedDigitSystemFont(ofSize: 18, weight: .semibold)
    private static let found = DescribeType.width("Found ", plain)
    private static let save = DescribeType.width("Save ", plain)
    private static let widest = DescribeType.width("20", digits)

    var body: some View {
        let top = none ? 0.26 : 0.88, ink = none ? Theme.pageGrey : 0.62 + (0.043 - 0.62) * StackZoom.window(0.3, 0.7, white)
        let number = Self.widest + (DescribeType.width(count.formatted(), Self.digits) - Self.widest) * slid
        let early = (Self.found - Self.widest) / 2, late = (Self.save - number) / 2, x = early + (late - early) * slid
        ZStack(alignment: .leading) {
            Text("Find words")
                .frame(width: width)
                .opacity(said[.find] ?? 0)
            Text("Found")
                .opacity(said[.found] ?? 0)
                .offset(x: width / 2 + x - Self.found)
            Text("Save")
                .opacity(said[.save] ?? 0)
                .offset(x: width / 2 + x - Self.save)
            Text(count.formatted())
                .monospacedDigit()
                .opacity(counted)
                .offset(x: width / 2 + x)
        }
        .font(Theme.pillFont)
        .lineLimit(1)
        .foregroundStyle(Theme.grey(ink))
        .frame(width: width, height: DescribeLayout.key, alignment: .leading)
        .background(Theme.grey(Theme.tileGrey + (top - Theme.tileGrey) * white), in: Capsule())
        .contentShape(Capsule())
    }
}

struct DescribeKeyFace<Glyph: View>: View {
    @ViewBuilder var glyph: () -> Glyph

    var body: some View {
        glyph()
            .foregroundStyle(Color.ink)
            .frame(width: DescribeLayout.key, height: DescribeLayout.key)
            .background(Theme.tile, in: Circle())
            .contentShape(Circle())
    }
}

private struct DescribeAgain: View {
    let open: Bool
    let reduceMotion: Bool

    var body: some View {
        ZStack {
            Image(systemName: "arrow.clockwise")
                .font(.system(size: 20, weight: .bold))
                .offset(y: -1)
                .modifier(GlyphSwap(on: !open, reduce: reduceMotion))
            PlusCloseGlyph(morph: 1)
                .modifier(GlyphSwap(on: open, reduce: reduceMotion))
        }
    }
}

struct DescribeMenu: View {
    enum Choice: Int { case edit, more }

    let layout: DescribeLayout
    let more: Bool
    let reduceMotion: Bool
    let choose: (Choice) -> Void
    let dismiss: () -> Void

    @State private var shown = false

    var body: some View {
        ZStack(alignment: .bottomTrailing) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: leave)
                .accessibilityHidden(true)
            VStack(spacing: 12) {
                if more { pill("More options", .more) }
                pill("Edit prompt", .edit)
                Color.clear.frame(height: DescribeLayout.key)
            }
            .fixedSize()
            Button(action: leave) {
                DescribeKeyFace { DescribeAgain(open: shown, reduceMotion: reduceMotion) }
            }
            .buttonStyle(PressStyle(pressedScale: 0.95))
            .accessibilityLabel("Close")
        }
        .padding(.trailing, 26)
        .padding(.bottom, layout.size.height - layout.keyY - DescribeLayout.key / 2)
        .frame(width: layout.size.width, height: layout.size.height, alignment: .bottomTrailing)
        .onAppear { shown = true }
        .animation(.strongEaseOut(0.2), value: shown)
    }

    private func leave() {
        shown = false
        dismiss()
    }

    private func pill(_ title: String, _ choice: Choice) -> some View {
        Button { choose(choice) } label: {
            Text(title)
                .font(Theme.pillFont)
                .foregroundStyle(Color.ink)
                .padding(.horizontal, 26)
                .frame(maxWidth: .infinity)
                .frame(height: DescribeLayout.key)
                .background(Theme.tile, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.97))
        .modifier(DescribePop(shown: shown, row: choice.rawValue, reduceMotion: reduceMotion))
    }
}

private struct DescribePop: ViewModifier {
    let shown: Bool
    let row: Int
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        let away = !shown && !reduceMotion, drop = CGFloat(row + 1) * 68
        content
            .animation(shown ? .strongEaseOut(0.2).delay(0.03 + 0.04 * Double(row)) : .strongEaseOut(0.16)) {
                $0.opacity(shown ? 1 : 0)
            }
            .visualEffect { [away, drop] view, proxy in
                view.scaleEffect(away ? 0.8 : 1)
                    .offset(x: away ? proxy.size.width / 2 - DescribeLayout.key / 2 : 0, y: away ? drop : 0)
            }
            .animation(shown ? .spring(duration: 0.34, bounce: 0.18).delay(0.04 * Double(row)) : .strongEaseOut(0.16), value: shown)
    }
}
