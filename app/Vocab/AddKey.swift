import SwiftUI

struct AddKey: View {
    let width: CGFloat
    let openWidth: CGFloat
    let room: CGFloat
    let ready: Bool
    let added: Bool
    let names: [String]
    @Binding var open: Bool
    let onAdd: (Int?) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pressed = false
    @State private var picking = false
    @State private var hot: Int?
    @State private var tracking = false
    @State private var shutting = false
    @State private var opens = 0
    @GestureState private var held = false

    static let height: CGFloat = 52
    static let rowHeight: CGFloat = 44
    private static let mostRows = 6.5
    private static let above: CGFloat = 12
    private static let below: CGFloat = 2
    private static let space = "addKey"

    static func toggle(_ open: Bool, reduceMotion: Bool) -> Animation {
        if reduceMotion { return .strongEaseOut(open ? 0.24 : 0.18) }
        return open ? .spring(duration: 0.3, bounce: 0.06) : .spring(duration: 0.22, bounce: 0)
    }

    static func listHeight(rows: Int, room: CGFloat) -> CGFloat {
        min(above + rowHeight * CGFloat(rows) + below, max(rowHeight * 2, min(rowHeight * mostRows, room)))
    }

    static func row(at point: CGPoint, width: CGFloat, list: CGFloat, rows: Int) -> Int? {
        let up = -point.y - below
        guard up >= 0, -point.y <= list, point.x >= 0, point.x <= width else { return nil }
        let i = Int(up / rowHeight)
        return i < rows ? i : nil
    }

    private var scrolls: Bool { Self.above + Self.rowHeight * CGFloat(names.count) + Self.below > list + 0.5 }
    private var list: CGFloat { Self.listHeight(rows: names.count, room: room) }

    var body: some View {
        AddKeyFace(open: open ? 1 : 0, done: added ? 1 : 0, reduceMotion: reduceMotion,
                   width: width, openWidth: openWidth, list: list, ready: ready,
                   chevrons: !names.isEmpty, picking: picking) {
            rows
        } add: { label in
            Button { onAdd(nil) } label: { label }
                .buttonStyle(PressReport(pressed: $pressed))
                .disabled(!ready || added)
                .accessibilityLabel(added ? "Added" : "Add")
        } choose: { key in
            key
                .contentShape(Rectangle())
                .gesture(slide(fromKey: true), isEnabled: ready && !added)
                .accessibilityElement()
                .accessibilityLabel("Choose a collection")
                .accessibilityValue(open ? "Open" : "")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { setOpen(!open) }
                .accessibilityHidden(!ready || added)
        }
        .coordinateSpace(.named(Self.space))
        .animation(pressed ? .spring(duration: 0.12, bounce: 0) : .spring(duration: 0.2, bounce: 0)) {
            $0.scaleEffect(pressed ? 0.97 : 1)
        }
        .sensoryFeedback(trigger: hot) { _, now in now != nil && open ? .selection : nil }
        .onChange(of: held) { _, now in
            guard !now, tracking else { return }
            tracking = false
            shutting = false
            picking = false
            hot = nil
        }
        .onChange(of: open) { _, now in
            guard now else { return }
            opens += 1
            if !tracking { hot = nil }
        }
    }

    @ViewBuilder private var rows: some View {
        let stack = VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(names.enumerated().reversed()), id: \.offset) { i, name in
                Group {
                    if scrolls {
                        Button { pick(i) } label: { Color.clear }
                            .buttonStyle(RowPress(name: name, lit: hot == i, faded: hot != nil && hot != i))
                    } else {
                        AddKeyRow(name: name, lit: hot == i, faded: hot != nil && hot != i)
                    }
                }
                .accessibilityElement()
                .accessibilityLabel("Add to \(name)")
                .accessibilityAddTraits(.isButton)
                .accessibilityAction { pick(i) }
            }
        }
        .padding(.top, Self.above)
        .padding(.bottom, Self.below)
        if scrolls {
            ScrollView { stack }
                .defaultScrollAnchor(.bottom)
                .scrollIndicators(.hidden)
                .id(opens)
        } else {
            stack
                .contentShape(Rectangle())
                .gesture(slide(fromKey: false), isEnabled: open && !added)
        }
    }

    private func slide(fromKey: Bool) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .updating($held) { _, on, _ in on = true }
            .onChanged { v in
                if !tracking {
                    tracking = true
                    shutting = fromKey && open
                    picking = fromKey
                    if fromKey, !open {
                        hot = nil
                        setOpen(true)
                    }
                }
                guard !shutting else { return }
                let now = Self.row(at: v.location, width: reduceMotion ? width : openWidth, list: list, rows: names.count)
                if now != hot { hot = now }
            }
            .onEnded { v in
                guard tracking else { return }
                let shut = shutting
                tracking = false
                shutting = false
                picking = false
                if shut { setOpen(false) } else if let hot { pick(hot) }
            }
    }

    private func setOpen(_ on: Bool) {
        withAnimation(Self.toggle(on, reduceMotion: reduceMotion)) { open = on }
    }

    private func pick(_ i: Int) {
        guard open, ready, !added, names.indices.contains(i) else { return }
        hot = i
        onAdd(i)
    }
}

private struct AddKeyRow: View {
    let name: String
    let lit: Bool
    let faded: Bool

    var body: some View {
        Text(name)
            .font(.system(size: 20, weight: .bold))
            .tracking(-0.3)
            .lineLimit(1)
            .foregroundStyle(lit ? Theme.page : Theme.keyInk2)
            .opacity(faded ? 0.55 : 1)
            .animation(.strongEaseOut(0.12), value: lit)
            .animation(.strongEaseOut(0.12), value: faded)
            .padding(.leading, 26)
            .padding(.trailing, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .frame(height: AddKey.rowHeight)
            .contentShape(Rectangle())
    }
}

private struct AddKeyFace<Rows: View, Add: View, Choose: View>: View, Animatable {
    var open: Double
    var done: Double
    let reduceMotion: Bool
    let width: CGFloat
    let openWidth: CGFloat
    let list: CGFloat
    let ready: Bool
    let chevrons: Bool
    let picking: Bool
    @ViewBuilder let rows: Rows
    @ViewBuilder let add: (AnyView) -> Add
    @ViewBuilder let choose: (AnyView) -> Choose

    var animatableData: AnimatablePair<Double, Double> {
        get { AnimatablePair(open, done) }
        set { open = newValue.first; done = newValue.second }
    }

    private static var well: CGFloat { 36 }
    private static var inset: CGFloat { 8 }
    private static var end: CGFloat { 50 }

    var body: some View {
        let grown = max(0, open)
        let wide = reduceMotion ? width : width + (openWidth - width) * grown
        let side = chevrons ? Self.well + Self.inset : 0
        ZStack(alignment: .bottom) {
            if open > 0.002 {
                rows
                    .frame(width: reduceMotion ? width : openWidth, height: list, alignment: .bottom)
                    .opacity(reduceMotion ? 1 : min(1, max(0, open * 2 - 0.7)))
                    .frame(width: wide, height: list * (reduceMotion ? 1 : grown), alignment: .bottomLeading)
                    .clipped()
                    .padding(.bottom, AddKey.height)
                    .background(Color.ink)
                    .clipShape(RoundedRectangle(cornerRadius: AddKey.height / 2))
                    .opacity(reduceMotion ? min(1, open) : 1)
                    .transition(.identity)
            }
            HStack(spacing: 0) {
                add(AnyView(label(side: side)
                    .frame(width: max(0, wide - (chevrons ? Self.end : 0)), height: AddKey.height, alignment: .leading)
                    .contentShape(Rectangle())))
                if chevrons {
                    choose(AnyView(well.frame(width: Self.end, height: AddKey.height)))
                }
            }
            .frame(width: wide, height: AddKey.height)
            .background(ready ? Color.ink : Theme.control, in: Capsule())
        }
        .frame(width: wide, height: AddKey.height, alignment: .bottom)
    }

    private func label(side: CGFloat) -> some View {
        ZStack {
            face("Add", symbol: "plus", shown: 1 - done * 1.6)
            face("Added", symbol: "checkmark", shown: done * 1.6 - 0.6)
        }
        .frame(width: width - side)
        .offset(x: side / 2 * (ready ? done : 1))
    }

    private func face(_ title: String, symbol: String, shown: Double) -> some View {
        let on = min(1, max(0, shown))
        return HStack(spacing: 8) {
            Image(systemName: symbol)
            Text(title)
        }
        .font(.headline)
        .foregroundStyle(ready ? Theme.page : .ink4)
        .fixedSize()
        .opacity(on)
        .blur(radius: reduceMotion || on == 0 ? 0 : 4 * (1 - on))
    }

    private var well: some View {
        Image(systemName: "chevron.up.chevron.down")
            .font(.system(size: 14, weight: Theme.glyphWeight))
            .foregroundStyle(Theme.keyInk2)
            .frame(width: Self.well, height: Self.well)
            .background(Theme.keyWell, in: Circle())
            .animation(picking ? .spring(duration: 0.12, bounce: 0) : .spring(duration: 0.2, bounce: 0)) {
                $0.scaleEffect(picking ? 0.9 : 1)
            }
            .opacity(ready ? 1 - min(1, max(0, done)) : 0)
            .padding(.trailing, Self.inset)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
}

private struct PressReport: ButtonStyle {
    @Binding var pressed: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .onChange(of: configuration.isPressed) { _, now in pressed = now }
    }
}

private struct RowPress: ButtonStyle {
    let name: String
    let lit: Bool
    let faded: Bool

    func makeBody(configuration: Configuration) -> some View {
        AddKeyRow(name: name, lit: lit || configuration.isPressed, faded: faded && !configuration.isPressed)
    }
}
