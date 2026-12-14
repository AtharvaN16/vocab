import SwiftUI

enum BigPill {
    static let height: CGFloat = 44
    static let font = Font.system(size: 17, weight: .semibold)
    static let wordFont = Font.system(size: 15, weight: .semibold)
    static let padding: CGFloat = 18
    static let iconLead: CGFloat = 14
    static let icon: CGFloat = 12
    static let stroke: CGFloat = 1.5
}

struct HoldStyle {
    let height: CGFloat
    let button: CGFloat
    let font: Font
    let padding: CGFloat
    let fill: Color
    let filledFill: Color

    static let big = HoldStyle(height: BigPill.height, button: 28, font: BigPill.wordFont, padding: BigPill.padding,
                               fill: Theme.quietControl, filledFill: Theme.quietControl)
    static let inline = HoldStyle(height: 36, button: 26, font: .system(size: 17, weight: .semibold), padding: 14,
                                  fill: Theme.quietControl, filledFill: Theme.control)
}

struct HoldToAdd: View {
    let text: String
    let added: Bool
    var style = HoldStyle.big
    var addedText: String? = nil
    var spoken: String? = nil
    var hint = "Hold to add to your words"
    let onAdd: () -> Void
    let onFolded: () -> Void
    let onTap: () -> Void

    @State private var progress: CGFloat = 0
    @State private var pressing = false
    @State private var holding = false
    @State private var holdStart: Task<Void, Never>?
    @State private var completed = false
    @State private var pressStart = Date.distantPast
    @State private var ticking = false
    @State private var buttonFaded = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let hold = 1.0
    private static let tapGrace = 0.15
    private static let tickFor = 0.6
    private static let fold = Animation.spring(duration: 0.3, bounce: 0)
    private static let tickIn = Animation.spring(duration: 0.35, bounce: 0.2)

    private var filled: Bool { added && !ticking }
    private var mark: AddMark { completed ? .tick : holding && !added ? .gone : .plus }

    var body: some View {
        let showButton = !filled
        HStack(spacing: showButton ? 8 : 0) {
            addButton
                .frame(width: showButton ? style.button : 0, alignment: .leading)
                .scaleEffect(showButton || reduceMotion ? 1 : 0.4)
                .opacity(showButton && !buttonFaded ? 1 : 0)
                .blur(radius: showButton || reduceMotion ? 0 : 2)
            Text(filled ? addedText ?? text : text).lineLimit(1).minimumScaleFactor(0.7)
        }
        .font(style.font)
        .foregroundStyle(filled || buttonFaded ? Color.ink : Color.ink3)
        .padding(.leading, showButton ? (style.height - style.button) / 2 : style.padding)
        .padding(.trailing, style.padding)
        .frame(height: style.height)
        .background(filled ? style.filledFill : style.fill, in: Capsule())
        .contentShape(Capsule())
        .scaleEffect(pressing ? 0.97 : 1, anchor: .leading)
        .animation(pressing ? .spring(duration: 0.12, bounce: 0) : .spring(duration: 0.2, bounce: 0), value: pressing)
        .onTapGesture {
            guard !added, !completed else { return }
            onTap()
        }
        .onLongPressGesture(minimumDuration: Self.hold, maximumDistance: 12) {
            guard !added, !completed else { return }
            complete()
        } onPressingChanged: { isDown in
            guard !added, !completed else { pressing = false; return }
            pressing = isDown
            if isDown {
                pressStart = .now
                holdStart?.cancel()
                holdStart = Task {
                    try? await Task.sleep(for: .seconds(Self.tapGrace))
                    guard !Task.isCancelled, pressing, !completed else { return }
                    holding = true
                    withAnimation(.linear(duration: Self.hold - Self.tapGrace)) { progress = 1 }
                    FillHaptics.shared.start(duration: Self.hold - Self.tapGrace)
                }
            } else {
                holdStart?.cancel()
                holding = false
                FillHaptics.shared.stop()
                if Date.now.timeIntervalSince(pressStart) >= Self.hold - 0.05 {
                    complete()
                } else {
                    withAnimation(.strongEaseOut(0.2)) { progress = 0 }
                }
            }
        }
        .onChange(of: added) { _, now in
            guard !now else { return }
            withAnimation(.strongEaseOut(0.2)) {
                completed = false
                ticking = false
                buttonFaded = false
                progress = 0
            }
        }
        .onDisappear {
            holdStart?.cancel()
            if pressing { FillHaptics.shared.stop() }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(added ? "\(spoken ?? text), added" : "\(spoken ?? text), not added")
        .accessibilityHint(added ? "" : hint)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(named: "Add to your words") { if !added && !completed { complete() } }
    }

    private func complete() {
        guard !completed else { return }
        completed = true
        ticking = true
        pressing = false
        holding = false
        holdStart?.cancel()
        progress = 1
        onAdd()
        Task {
            try? await Task.sleep(for: .seconds(Self.tickFor))
            guard completed else { return }
            if reduceMotion {
                withAnimation(.strongEaseOut(0.2)) { buttonFaded = true } completion: {
                    var still = Transaction()
                    still.disablesAnimations = true
                    withTransaction(still) { ticking = false }
                    onFolded()
                }
            } else {
                withAnimation(Self.fold) { ticking = false } completion: { onFolded() }
            }
        }
    }

    private var morphed: Bool { (holding && !added) || completed }
    private var glyphInk: Color { completed ? Theme.addTick : Color.ink }


    private var addButton: some View {
        ZStack {
            RaisedFace(shape: Circle(), down: pressing)
                .opacity(morphed ? 0 : 1)
                .scaleEffect(morphed && !reduceMotion ? 0.9 : 1)
            RaisedRing(progress: progress)
                .opacity(morphed && !completed ? 1 : 0)
            RaisedKey(fill: Theme.addKey)
                .opacity(completed ? 1 : 0)
                .scaleEffect(completed || reduceMotion ? 1 : 0.6)
                .animation(reduceMotion ? .strongEaseOut(0.2) : Self.tickIn, value: completed)
            glyph
                .frame(width: completed ? 13 : 11, height: completed ? 13 : 11)
        }
        .animation(.strongEaseOut(0.2), value: morphed)
        .animation(.strongEaseOut(0.15), value: completed)
        .frame(width: style.button, height: style.button)
    }

    @ViewBuilder
    private var glyph: some View {
        let style = StrokeStyle(lineWidth: completed ? 2.8 : 2.2, lineCap: .round, lineJoin: .round)
        if reduceMotion {
            ZStack {
                MorphGlyph(lines: AddMark.plus.lines).stroke(glyphInk, style: style).opacity(mark == .plus ? 1 : 0)
                MorphGlyph(lines: AddMark.tick.lines).stroke(glyphInk, style: style).opacity(mark == .tick ? 1 : 0)
            }
            .animation(.strongEaseOut(0.2), value: mark)
        } else {
            MorphGlyph(lines: mark.lines)
                .stroke(glyphInk, style: style)
                .animation(mark == .tick ? Self.tickIn : .strongEaseOut(0.2), value: mark)
                .opacity(mark == .gone ? 0 : 1)
                .animation(.strongEaseOut(0.15), value: mark)
        }
    }
}

struct RaisedRing: View {
    var progress: CGFloat

    private static let width: CGFloat = 4

    var body: some View {
        let ring = Circle().inset(by: Self.width / 2)
        ZStack {
            ring.stroke(LinearGradient(colors: [Theme.raisedTop, Theme.raisedBottom],
                                       startPoint: .top, endPoint: .bottom),
                        lineWidth: Self.width)
            ring.rotation(.degrees(-90))
                .trim(from: 0, to: progress)
                .stroke(Theme.holdRing.gradient, style: StrokeStyle(lineWidth: Self.width, lineCap: .round))
            Circle().strokeBorder(Color.white.opacity(0.07), lineWidth: 0.5)
            Circle().inset(by: Self.width)
                .stroke(Color.white.opacity(0.07), lineWidth: 0.5)
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 0.5, y: 1)
        .shadow(color: .black.opacity(0.28), radius: 1.5, y: 2)
    }
}

struct RaisedKey: View {
    let fill: Color

    var body: some View {
        Circle().fill(fill.gradient)
            .overlay {
                Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.25), .clear, .black.opacity(0.18)],
                                                     startPoint: .top, endPoint: .bottom),
                                      lineWidth: 1)
            }
            .overlay { Circle().strokeBorder(.black.opacity(0.3), lineWidth: 0.5) }
            .shadow(color: .black.opacity(0.4), radius: 0.5, y: 1)
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 2)
    }
}

enum AddMark: Equatable {
    case plus, gone, tick
    var lines: GlyphLines {
        switch self {
        case .plus: .plus
        case .gone: .centre
        case .tick: .tick
        }
    }
}

nonisolated struct MorphGlyph: Shape {
    var lines: GlyphLines
    var animatableData: GlyphLines {
        get { lines }
        set { lines = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let v = lines.v
        func p(_ x: Double, _ y: Double) -> CGPoint {
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        var path = Path()
        path.move(to: p(v[0], v[1])); path.addLine(to: p(v[2], v[3]))
        path.move(to: p(v[4], v[5])); path.addLine(to: p(v[6], v[7]))
        return path
    }
}

nonisolated struct GlyphLines: VectorArithmetic {
    var v: SIMD8<Double>

    static let plus = GlyphLines(v: [0.5, 0, 0.5, 1, 0, 0.5, 1, 0.5])
    static let centre = GlyphLines(v: SIMD8(repeating: 0.5))
    static let tick = GlyphLines(v: [0.02, 0.55, 0.36, 0.88, 0.36, 0.88, 1, 0.14])

    static var zero: GlyphLines { GlyphLines(v: .zero) }
    static func + (a: GlyphLines, b: GlyphLines) -> GlyphLines { GlyphLines(v: a.v + b.v) }
    static func - (a: GlyphLines, b: GlyphLines) -> GlyphLines { GlyphLines(v: a.v - b.v) }
    mutating func scale(by rhs: Double) { v *= rhs }
    var magnitudeSquared: Double { (v * v).sum() }
}
