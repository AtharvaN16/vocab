import SwiftUI

nonisolated struct HeadPose: Equatable {
    var left: CGFloat
    var baseline: CGFloat
    var size: CGFloat

    static func mix(_ a: HeadPose, _ b: HeadPose, _ t: CGFloat) -> HeadPose {
        HeadPose(left: OpeningCurve.mix(a.left, b.left, t), baseline: OpeningCurve.mix(a.baseline, b.baseline, t),
                 size: OpeningCurve.mix(a.size, b.size, t))
    }
}

nonisolated struct HeadPlan: Equatable {
    let page: CGFloat
    let share: CGFloat
    let large: CGFloat
    let small: CGFloat

    static let size: CGFloat = 48
    static let docked: CGFloat = 24
    static let height: CGFloat = 88
    static let base: CGFloat = 40
    static let dock: CGFloat = -37.5
    static let line: CGFloat = 74
    static let lineDocked: CGFloat = -11
    static let way: CGFloat = 110
    static let side: CGFloat = 24
    static let besideKeys: CGFloat = 76
    static let clearOfKeys: CGFloat = 72
    static let middle: CGFloat = 0.3425
    static let gap: CGFloat = 0.3
    static let glyph: CGFloat = 28.5
    static let leastZoom: CGFloat = 0.7

    init(page: CGFloat, share: CGFloat) {
        self.page = page
        self.share = share
        large = min(Self.size, Self.fit(page - 2 * Self.side, share: share))
        small = min(large, Self.docked, Self.fit(page - 2 * Self.besideKeys, share: share))
    }

    private static func fit(_ width: CGFloat, share: CGFloat) -> CGFloat {
        let size = width / (share + gap + glyph / Theme.cardWordSize)
        return size >= leastZoom * Theme.cardWordSize ? size : (width - glyph * leastZoom) / (share + gap)
    }

    static func tracking(at size: CGFloat) -> CGFloat { Theme.wordTracking * size / Theme.cardWordSize }

    static func beside(_ size: CGFloat) -> (room: CGFloat, middle: CGFloat, zoom: CGFloat) {
        let zoom = max(leastZoom, size / Theme.cardWordSize)
        return (gap * size + glyph * zoom, gap * size + glyph * zoom / 2, zoom)
    }

    static func rise(scroll: CGFloat, lift: CGFloat) -> CGFloat {
        let u = min(1, max(0, scroll / way))
        return ((3 - 2 * u) * u * u + way / (base - dock) * u * (1 - u) * (1 - u)) * (1 - OpeningCurve.smooth(lift, 0, 0.8))
    }

    static func line(at rise: CGFloat) -> CGFloat { OpeningCurve.mix(line, lineDocked, rise) }

    func width(at size: CGFloat) -> CGFloat { share * size + Self.beside(size).room }

    func size(at rise: CGFloat) -> CGFloat {
        let wide = min(1, max(0, (width(at: large) - (page - 2 * Self.clearOfKeys)) / (2 * (Self.clearOfKeys - Self.side))))
        return OpeningCurve.mix(large, small, 1 - pow(max(0, 1 - rise), 1 + 0.7 * wide))
    }

    func pose(rise: CGFloat, over: CGFloat = 0) -> HeadPose {
        let size = size(at: rise)
        let pose = HeadPose(left: (page - width(at: size)) / 2, baseline: OpeningCurve.mix(Self.base, Self.dock, rise) + over, size: size)
        guard rise == 0, over == 0 else { return pose }
        return HeadPose(left: (3 * pose.left).rounded() / 3, baseline: pose.baseline, size: size)
    }

    func speaker(beside pose: HeadPose) -> CGPoint {
        CGPoint(x: pose.left + share * pose.size + Self.beside(pose.size).middle, y: pose.baseline - Self.middle * pose.size)
    }
}

extension HeadPlan {
    @MainActor private static let font = UIFont.systemFont(ofSize: size, weight: Theme.titleUIWeight)
    @MainActor static func ascent(at size: CGFloat) -> CGFloat { font.ascender * size / Self.size }

    @MainActor init(_ text: String, page: CGFloat) {
        let width = (text as NSString).size(withAttributes: [.font: Self.font, .kern: Self.tracking(at: Self.size)]).width
        self.init(page: page, share: width / Self.size)
    }
}

struct HeadText: View {
    let text: String
    let plan: HeadPlan

    var body: some View {
        Text(text)
            .font(.system(size: plan.large, weight: Theme.titleWeight))
            .tracking(HeadPlan.tracking(at: plan.large))
            .lineLimit(1)
            .fixedSize()
    }
}

struct HeadSpeaker: View {
    let plan: HeadPlan

    var body: some View {
        Image(systemName: "speaker.wave.2.fill")
            .font(.system(size: WordDetailView.speakerSize * HeadPlan.beside(plan.large).zoom, weight: .semibold))
            .foregroundStyle(.ink3)
    }
}

struct HeadPlaced: ViewModifier {
    let pose: HeadPose
    let plan: HeadPlan

    func body(content: Content) -> some View {
        content
            .scaleEffect(pose.size / plan.large, anchor: .topLeading)
            .offset(x: pose.left, y: pose.baseline - HeadPlan.ascent(at: pose.size))
    }
}

struct SpeakerZoomed: ViewModifier {
    let size: CGFloat
    let plan: HeadPlan

    func body(content: Content) -> some View {
        content.scaleEffect(HeadPlan.beside(size).zoom / HeadPlan.beside(plan.large).zoom)
    }
}

struct SpeakerPlaced: ViewModifier {
    let pose: HeadPose
    let plan: HeadPlan

    static let touch: CGFloat = 44

    func body(content: Content) -> some View {
        let place = plan.speaker(beside: pose)
        content
            .frame(width: Self.touch, height: Self.touch)
            .offset(x: place.x - Self.touch / 2, y: place.y - Self.touch / 2)
    }
}

struct WordHead: View {
    let text: String
    let spoken: String
    let plan: HeadPlan
    let track: PileTrack
    let opening: PageOpening?
    let respelling: Respelling?
    let sayShown: Bool
    let playing: Bool
    let onSay: () -> Void

    @Environment(\.accessibilityReduceMotion) private var calm

    var body: some View {
        ZStack(alignment: .topLeading) {
            if let respelling {
                PronunciationLine(respelling: respelling, shown: sayShown, playing: playing)
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, HeadPlan.side)
                    .modifier(LineRides(track: track, calm: calm))
                    .modifier(OpeningHeaderText(opening: opening))
                    .allowsHitTesting(false)
                    .transition(.identity)
            }
            HeadText(text: text, plan: plan)
                .foregroundStyle(.ink)
                .modifier(WordRides(track: track, plan: plan, calm: calm))
                .modifier(OpeningHeaderText(opening: opening, isWord: true))
                .allowsHitTesting(false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spoken)
                .accessibilityAddTraits(.isHeader)
            Button(action: onSay) {
                HeadSpeaker(plan: plan)
                    .symbolEffect(.variableColor.iterative.dimInactiveLayers.nonReversing, options: .repeating, isActive: playing)
                    .modifier(SpeakerShrinks(track: track, plan: plan, calm: calm))
                    .frame(width: SpeakerPlaced.touch, height: SpeakerPlaced.touch)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressStyle())
            .modifier(SpeakerRides(track: track, plan: plan, calm: calm))
            .modifier(OpeningHeaderText(opening: opening, isWord: true))
            .accessibilityLabel("Pronounce \(spoken)")
        }
        .frame(maxWidth: .infinity, minHeight: HeadPlan.height, maxHeight: HeadPlan.height, alignment: .topLeading)
        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { top in
            track.head = plan
            track.headTop = top
            if let head = track.headPose { opening?.settle(head: head) }
        }
        .onChange(of: plan, initial: true) { _, plan in
            track.head = plan
            if track.headTop != nil, let head = track.headPose { opening?.settle(head: head) }
        }
        .onChange(of: sayShown) { _, on in track.say(on, calm: calm) }
    }
}

private struct WordRides: ViewModifier {
    let track: PileTrack
    let plan: HeadPlan
    let calm: Bool

    func body(content: Content) -> some View {
        content
            .modifier(HeadPlaced(pose: plan.pose(rise: track.rise(calm: calm), over: track.over), plan: plan))
            .opacity(track.headShown(calm: calm))
    }
}

private struct SpeakerRides: ViewModifier {
    let track: PileTrack
    let plan: HeadPlan
    let calm: Bool

    func body(content: Content) -> some View {
        content
            .modifier(SpeakerPlaced(pose: plan.pose(rise: track.rise(calm: calm), over: track.over), plan: plan))
            .opacity(track.headShown(calm: calm))
    }
}

private struct SpeakerShrinks: ViewModifier {
    let track: PileTrack
    let plan: HeadPlan
    let calm: Bool

    func body(content: Content) -> some View {
        content.modifier(SpeakerZoomed(size: plan.size(at: track.rise(calm: calm)), plan: plan))
    }
}

private struct LineRides: ViewModifier {
    let track: PileTrack
    let calm: Bool

    private static let ascent = UIFont.systemFont(ofSize: PronunciationLine.fontSize, weight: .medium).ascender

    func body(content: Content) -> some View {
        content
            .offset(y: HeadPlan.line(at: track.rise(calm: calm)) + track.over - Self.ascent)
            .opacity(track.headShown(calm: calm))
    }
}

struct WordLight: View {
    var body: some View {
        Image("WordLight")
            .resizable()
            .frame(maxWidth: .infinity)
            .frame(height: Self.up + Self.down)
            .offset(y: KeyWindow.metrics.insets.top + Self.middle - Self.up)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    static let middle: CGFloat = 60
    static let up: CGFloat = 130
    static let down: CGFloat = 330
}

struct WordLamp: View {
    let opening: PageOpening?
    let shown: Bool
    @State private var on = false

    var body: some View {
        WordLight()
            .opacity(on ? 1 : 0)
            .onChange(of: lit, initial: true) { _, now in
                withAnimation(now ? .timingCurve(0.65, 0, 0.35, 1, duration: 0.9).delay(0.08) : .strongEaseOut(0.22)) { on = now }
            }
    }

    private var lit: Bool {
        guard let opening else { return shown }
        return shown && opening.open > 0 && opening.stage != .deck && !opening.leaving
    }
}
