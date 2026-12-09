import SwiftUI

extension EnvironmentValues {
    @Entry var motifSkipEntrance = false
    @Entry var motifStandIn = false
}

struct SectionMotif: View {
    enum Kind { case definitions, examples, synonyms, antonyms, origin, allWords, favorites, collections }

    let kind: Kind
    var size: CGFloat = 34
    var grey = false

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = false
    @State private var played = false
    @State private var building = false
    @State private var idle = false
    @State private var idleSince = Date.now
    @State private var pausedAt: Double = 0
    @State private var visible = false
    @State private var idleStart: Task<Void, Never>?
    @Environment(\.pageObscured) private var obscured
    @Environment(\.motifSkipEntrance) private var skipEntrance
    @Environment(\.motifStandIn) private var standIn

    private var mayLoop: Bool { visible && !obscured && !grey && !reduceMotion && !standIn }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Ghost(kind: kind)
                .fill(Color.ink)
                .opacity(shown ? 0 : Self.ghostOpacity)
                .animation(colourIn(), value: shown)
            shapes
                .frame(width: 48, height: 48, alignment: .topLeading)
                .compositingGroup()
                .blur(radius: played ? 0 : 3)
                .animation(poseIn(), value: played)
                .opacity(grey ? 0 : 1)
            Ghost(kind: kind)
                .fill(Color.ink5)
                .opacity(grey ? 1 : 0)
        }
        .frame(width: 48, height: 48, alignment: .topLeading)
        .scaleEffect(size / 48, anchor: .topLeading)
        .frame(width: size, height: size, alignment: .topLeading)
        .geometryGroup()
            .onScrollVisibilityChange(threshold: 0.6) { isVisible in
                visible = isVisible
                if isVisible { appear() } else if shown { stopIdle() }
            }
            .onChange(of: mayLoop) { _, may in
                if may { startIdle() } else { stopIdle() }
            }
            .onDisappear {
                visible = false
                stopIdle()
            }
            .accessibilityHidden(true)
    }

    private static let buildIn = Animation.spring(duration: 0.6, bounce: 0)
    private static let fade = Animation.spring(duration: 0.2, bounce: 0)
    private static let ghostOpacity = 0.1
    private static let driftLeg = 3.2
    private static let spinSpeed = 360.0 / 30

    private static func sway(_ t: Double, delay: Double = 0) -> Double {
        let legs = max(0, t - delay) / driftLeg
        let along = legs.truncatingRemainder(dividingBy: 2)
        return (1 - cos(.pi * min(along, 2 - along))) / 2
    }

    private func colourIn(_ delay: Double = 0) -> Animation {
        building ? Self.buildIn.delay(delay) : Self.fade
    }

    private func poseIn(_ delay: Double = 0) -> Animation? {
        building ? Self.buildIn.delay(delay) : nil
    }

    private func appear() {
        if !shown {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { pausedAt = 0 }
        }
        building = !played && !standIn && !skipEntrance && !reduceMotion
        if skipEntrance {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) {
                shown = true
                played = true
            }
        } else {
            shown = true
            played = true
        }
        startIdle()
    }

    private func startIdle() {
        guard shown, mayLoop, !idle else { return }
        idleStart?.cancel()
        let settle = building ? 0.9 : 0.25
        idleStart = Task { @MainActor in
            try? await Task.sleep(for: .seconds(settle))
            guard !Task.isCancelled, mayLoop else { return }
            idleSince = .now.addingTimeInterval(-pausedAt)
            idle = true
        }
    }

    private func stopIdle() {
        idleStart?.cancel()
        idleStart = nil
        guard idle else { return }
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            pausedAt = max(0, Date.now.timeIntervalSince(idleSince))
            idle = false
        }
    }

    private func enter(_ v: some View, from: CGSize, delay: Double = 0, drift: CGSize = .zero, driftDelay: Double = 0, at t: Double) -> some View {
        let sway = Self.sway(t, delay: driftDelay)
        return v.offset(x: played ? 0 : from.width, y: played ? 0 : from.height)
            .animation(poseIn(delay), value: played)
            .opacity(shown ? 1 : 0)
            .animation(colourIn(delay), value: shown)
            .offset(x: drift.width * sway, y: drift.height * sway)
    }

    private func ticking<V: View>(@ViewBuilder _ content: @escaping (Double) -> V) -> some View {
        TimelineView(.animation(paused: !idle)) { context in
            ZStack(alignment: .topLeading) {
                content(idle ? max(0, context.date.timeIntervalSince(idleSince)) : pausedAt)
            }
        }
    }

    @ViewBuilder private var shapes: some View {
        let c = palette
        switch kind {
        case .definitions:
            ticking { t in
                Starburst().fill(c.deep)
                    .rotationEffect(.degrees((t * Self.spinSpeed).truncatingRemainder(dividingBy: 360)))
                    .rotationEffect(.degrees(played ? 0 : -120))
                    .scaleEffect(played ? 1 : 0.4)
                    .animation(building ? Self.buildIn.speed(0.75) : nil, value: played)
                    .opacity(shown ? 1 : 0)
                    .animation(building ? Self.buildIn.speed(0.75) : Self.fade, value: shown)
            }
        case .examples:
            ticking { t in
                ForEach(0..<2, id: \.self) { k in
                    enter(QuoteMark(x: k == 0 ? 7 : 26).fill(k == 0 ? c.deep : c.middle),
                          from: CGSize(width: -10, height: 0), delay: Double(k) * 0.09,
                          drift: CGSize(width: 0, height: -1.6), driftDelay: Double(k) * 0.3, at: t)
                }
            }
        case .synonyms:
            ticking { t in
                enter(Diamond(x: 4).fill(c.deep), from: .zero, drift: CGSize(width: -1.6, height: 0), at: t)
                enter(Diamond(x: 20).fill(c.middle).blendMode(scheme == .dark ? .screen : .multiply),
                      from: CGSize(width: -12, height: 0), delay: 0.12, drift: CGSize(width: 1.6, height: 0), at: t)
            }
        case .antonyms:
            ticking { t in
                enter(HalfDisc(left: true).fill(c.deep), from: CGSize(width: 4, height: 0), drift: CGSize(width: -1.6, height: 0), at: t)
                enter(HalfDisc(left: false).fill(c.light), from: CGSize(width: -4, height: 0), drift: CGSize(width: 1.6, height: 0), at: t)
            }
        case .origin:
            ticking { t in
                enter(Dot.parent.fill(c.deep), from: CGSize(width: 0, height: -8), at: t)
                ForEach(0..<2, id: \.self) { k in
                    let dot = Dot.children[k]
                    let delay = 0.1 + Double(k) * 0.04
                    dot.fill(c.middle)
                        .scaleEffect(played ? 1 : 0.2, anchor: dot.anchor)
                        .animation(poseIn(delay), value: played)
                        .opacity(shown ? 1 : 0)
                        .animation(colourIn(delay), value: shown)
                        .offset(y: k == 1 ? -Self.sway(t) : 0)
                }
            }
        case .allWords:
            ticking { t in
                ForEach(0..<9, id: \.self) { k in
                    let row = k / 3, column = k % 3
                    let centre = UnitPoint(x: GridSquare.centre(column) / 48, y: GridSquare.centre(row) / 48)
                    let delay = Double(row + column) * 0.05
                    GridSquare(row: row, column: column).fill([c.deep, c.middle, c.light][(row + column) % 3])
                        .scaleEffect(played ? 1 : 0.5, anchor: centre)
                        .animation(poseIn(delay), value: played)
                        .opacity(shown ? 1 : 0)
                        .animation(colourIn(delay), value: shown)
                        .scaleEffect(k == 8 ? 1 - 0.2 * Self.sway(t) : 1, anchor: centre)
                }
            }
        case .favorites:
            ticking { t in
                ForEach(HeartCell.cells, id: \.self) { cell in
                    let (row, column) = (cell / 5, cell % 5)
                    let centre = UnitPoint(x: HeartCell.centre(column) / 48, y: HeartCell.centre(row) / 48)
                    let delay = Double(row + column) * 0.04
                    HeartCell(row: row, column: column).fill([c.deep, c.middle, c.light][(row + column) % 3])
                        .scaleEffect(played ? 1 : 0.5, anchor: centre)
                        .animation(poseIn(delay), value: played)
                        .opacity(shown ? 1 : 0)
                        .animation(colourIn(delay), value: shown)
                        .scaleEffect(row == 4 ? 1 - 0.2 * Self.sway(t) : 1, anchor: centre)
                }
            }
        case .collections:
            ticking { t in
                enter(MotifSquare(origin: 9).fill(c.light), from: .zero, at: t)
                enter(MotifSquare(origin: 19).fill(c.deep).blendMode(scheme == .dark ? .screen : .multiply),
                      from: CGSize(width: -10, height: -10), delay: 0.08, drift: CGSize(width: 1.2, height: 1.2), at: t)
            }
        }
    }

    private struct Fills { let deep, middle, light: LinearGradient }

    private var darkTones: (UInt32, UInt32, UInt32) {
        switch kind {
        case .definitions: (0xA9C6FF, 0x6F8DF5, 0x3A4ED2)
        case .examples: (0xFFDDA0, 0xF2B04F, 0xD9801A)
        case .synonyms: (0xBDEED2, 0x6CC99D, 0x2A9068)
        case .antonyms: (0xFFC2C6, 0xEE5A66, 0xB71C33)
        case .origin: (0xFFD6C2, 0xE2906A, 0xB0582F)
        case .allWords: (0xFFE6A3, 0xF1C449, 0xC99312)
        case .favorites: (0xFFC8D8, 0xF47E9E, 0xC83E69)
        case .collections: (0x7A7A7A, 0xB9B9B9, 0xF5F5F5)
        }
    }

    private var lightTones: (UInt32, UInt32, UInt32) {
        switch kind {
        case .definitions: (0x7D98F6, 0x4466E6, 0x2C3BC0)
        case .examples: (0xF0A23A, 0xD9801A, 0xA85A0C)
        case .synonyms: (0x4FB888, 0x2A9068, 0x16674A)
        case .antonyms: (0xF07580, 0xD3313F, 0x99142A)
        case .origin: (0xE49A76, 0xBC643A, 0x86401C)
        case .allWords: (0xEDC046, 0xC99512, 0x8F6500)
        case .favorites: (0xF28AA8, 0xDA4F78, 0xA62653)
        case .collections: (0x858585, 0x4A4A4A, 0x121212)
        }
    }

    private var palette: Fills { fills(dark: scheme == .dark) }

    static func pinkHeart(dark: Bool) -> (deep: LinearGradient, middle: LinearGradient, light: LinearGradient) {
        let f = SectionMotif(kind: .favorites).fills(dark: dark)
        return (f.deep, f.middle, f.light)
    }

    private func fills(dark: Bool) -> Fills {
        if kind == .collections {
            let ink = Self.inkHeart(dark: dark)
            return Fills(deep: ink.deep, middle: ink.middle, light: ink.light)
        }
        func sweep(_ from: Color, _ to: Color) -> LinearGradient {
            LinearGradient(colors: [from, to], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        if dark {
            let (a, m, b) = darkTones
            let light = Self.color(a, lift: 0.15)
            let middle = Self.color(m, lift: 0.12)
            let deep = Self.color(b, lift: 0.25)
            return Fills(deep: sweep(light, deep), middle: sweep(light, middle), light: sweep(.white, light))
        }
        let (a, m, b) = lightTones
        let light = Self.color(a, lift: 0), middle = Self.color(m, lift: 0), deep = Self.color(b, lift: 0)
        let pale = Self.color(a, lift: 0.45)
        return Fills(deep: sweep(light, deep), middle: sweep(light, middle), light: sweep(pale, light))
    }

    static func tone(_ kind: Kind) -> Color {
        let m = SectionMotif(kind: kind)
        let light = m.lightTones.2, dark = m.darkTones.1
        func ui(_ v: UInt32) -> UIColor {
            UIColor(red: CGFloat(v >> 16 & 0xFF) / 255, green: CGFloat(v >> 8 & 0xFF) / 255,
                    blue: CGFloat(v & 0xFF) / 255, alpha: 1)
        }
        return Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
    }

    static func inkHeart(dark: Bool) -> (deep: LinearGradient, middle: LinearGradient, light: LinearGradient) {
        func sweep(_ from: UInt32, _ to: UInt32) -> LinearGradient {
            LinearGradient(colors: [color(from, lift: 0), color(to, lift: 0)], startPoint: .topLeading, endPoint: .bottomTrailing)
        }
        return dark
            ? (sweep(0x7A7A7A, 0xF5F5F5), sweep(0x7A7A7A, 0xB9B9B9), sweep(0x5C5C5C, 0x7A7A7A))
            : (sweep(0x858585, 0x121212), sweep(0x858585, 0x4A4A4A), sweep(0xA3A3A3, 0x858585))
    }

    private static func color(_ v: UInt32, lift: Double) -> Color {
        func ch(_ s: UInt32) -> Double {
            let x = Double(v >> s & 0xFF) / 255
            return x + (1 - x) * lift
        }
        return Color(red: ch(16), green: ch(8), blue: ch(0))
    }
}

nonisolated private struct Ghost: Shape {
    let kind: SectionMotif.Kind
    func path(in r: CGRect) -> Path {
        var p = Path()
        switch kind {
        case .definitions: p.addPath(Starburst().path(in: r))
        case .examples: [7, 26].forEach { p.addPath(QuoteMark(x: $0).path(in: r)) }
        case .synonyms: [4, 20].forEach { p.addPath(Diamond(x: $0).path(in: r)) }
        case .antonyms: [true, false].forEach { p.addPath(HalfDisc(left: $0).path(in: r)) }
        case .origin: ([Dot.parent] + Dot.children).forEach { p.addPath($0.path(in: r)) }
        case .allWords: (0..<9).forEach { p.addPath(GridSquare(row: $0 / 3, column: $0 % 3).path(in: r)) }
        case .favorites: HeartCell.cells.forEach { p.addPath(HeartCell(row: $0 / 5, column: $0 % 5).path(in: r)) }
        case .collections: [9, 19].forEach { p.addPath(MotifSquare(origin: $0).path(in: r)) }
        }
        return p
    }
}

nonisolated private struct Starburst: Shape {
    func path(in _: CGRect) -> Path {
        Path { p in
            for k in 0..<16 {
                let a = Double.pi * Double(k) / 8 - .pi / 2
                let r: Double = k.isMultiple(of: 2) ? 21 : 13.5
                let pt = CGPoint(x: 24 + cos(a) * r, y: 24 + sin(a) * r)
                if k == 0 { p.move(to: pt) } else { p.addLine(to: pt) }
            }
            p.closeSubpath()
        }
    }
}

nonisolated private struct QuoteMark: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 23))
            p.addArc(center: CGPoint(x: x + 15, y: 23), radius: 15,
                     startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false)
            p.addLine(to: CGPoint(x: x + 15, y: 40))
            p.addLine(to: CGPoint(x: x, y: 40))
            p.closeSubpath()
        }
    }
}

nonisolated private struct Diamond: Shape {
    let x: CGFloat
    func path(in _: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: x, y: 24))
            p.addLine(to: CGPoint(x: x + 12, y: 9))
            p.addLine(to: CGPoint(x: x + 24, y: 24))
            p.addLine(to: CGPoint(x: x + 12, y: 39))
            p.closeSubpath()
        }
    }
}

nonisolated private struct HalfDisc: Shape {
    let left: Bool
    func path(in _: CGRect) -> Path {
        Path { p in
            let cx: CGFloat = left ? 22.5 : 25.5
            p.move(to: CGPoint(x: cx, y: 9))
            p.addArc(center: CGPoint(x: cx, y: 24), radius: 15,
                     startAngle: .degrees(270), endAngle: .degrees(90), clockwise: left)
            p.closeSubpath()
        }
    }
}

nonisolated private struct GridSquare: Shape {
    let row: Int, column: Int
    static func centre(_ i: Int) -> CGFloat { 11 + CGFloat(i) * 13 }
    func path(in _: CGRect) -> Path {
        Path(CGRect(x: Self.centre(column) - 5.5, y: Self.centre(row) - 5.5, width: 11, height: 11))
    }
}

nonisolated private struct MotifSquare: Shape {
    let origin: CGFloat
    func path(in _: CGRect) -> Path {
        Path(CGRect(x: origin, y: origin, width: 20, height: 20))
    }
}

nonisolated struct HeartCell: Shape {
    let row: Int, column: Int
    static let cells = [1, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 18, 22]
    static func centre(_ i: Int) -> CGFloat { 7.8 + CGFloat(i) * 8.4 }
    func path(in _: CGRect) -> Path {
        Path(CGRect(x: Self.centre(column) - 3.6, y: Self.centre(row) - 3.6, width: 7.2, height: 7.2))
    }
}

nonisolated private struct Dot: Shape {
    let x: CGFloat, y: CGFloat
    static let parent = Dot(x: 24, y: 15.75)
    static let children = [Dot(x: 14.75, y: 32.25), Dot(x: 33.25, y: 32.25)]
    var anchor: UnitPoint { UnitPoint(x: x / 48, y: y / 48) }
    func path(in _: CGRect) -> Path {
        Path(ellipseIn: CGRect(x: x - 8.5, y: y - 8.5, width: 17, height: 17))
    }
}
