import SwiftUI

struct DescribeCards<Fades: View>: View {
    let grid: DescribeGrid
    @ViewBuilder let fades: Fades

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(grid.cards) { card in
                DescribeSlot(card: card, grid: grid)
                    .zIndex(grid.depth(of: card))
            }
            fades
                .zIndex(DescribeGrid.overFades - 1)
            DescribeBand(grid: grid)
        }
        .frame(width: grid.layout.size.width, height: grid.layout.size.height, alignment: .topLeading)
    }
}

private struct DescribeBand: View {
    let grid: DescribeGrid

    var body: some View {
        let half = grid.layout.step / 2
        Color.clear
            .frame(width: 0, height: 0)
            .onChange(of: Int((grid.scroll.value / half).rounded(.down)), initial: true) { _, band in grid.band = band }
            .accessibilityHidden(true)
    }
}

private struct DescribeSlot: View {
    let card: DescribeCard
    let grid: DescribeGrid

    var body: some View {
        if grid.isNear(card) {
            DescribeCardView(card: card, grid: grid)
                .transition(.identity)
        }
    }
}

private struct DescribeCardView: View {
    let card: DescribeCard
    let grid: DescribeGrid

    var body: some View {
        let layout = grid.layout, lands = grid.landing.contains(card.id)
        DescribeCardLook(pose: card.pose, lift: card.lift, press: card.pressed ? 0.97 : 1, card: card, layout: layout, lands: lands)
            .opacity(card.alpha)
            .modifier(DescribeScrolled(grid: grid))
            .allowsHitTesting(false)
            .accessibilityElement(children: .ignore)
            .accessibilityHidden(card.alpha == 0)
            .accessibilityLabel("\(card.word.text), \(card.word.lead.definition)")
            .accessibilityAction(named: "Remove") { grid.remove(card.id, toward: 0) }
            .accessibilityScrollAction { edge in grid.roll(by: (edge == .top ? -1 : 1) * grid.layout.step) }
    }
}

private struct DescribeCardLook: View, Animatable {
    var pose: DescribePose
    var lift: Double
    var press: CGFloat
    let card: DescribeCard
    let layout: DescribeLayout
    let lands: Bool

    nonisolated var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<AnimatablePair<Double, CGFloat>, AnimatablePair<Double, CGFloat>>> {
        get { .init(.init(pose.x, pose.y), .init(.init(pose.lean, pose.scale), .init(lift, press))) }
        set {
            pose = DescribePose(x: newValue.first.first, y: newValue.first.second, lean: newValue.second.first.first,
                                scale: newValue.second.first.second)
            lift = newValue.second.second.first
            press = newValue.second.second.second
        }
    }

    var body: some View {
        card.live = pose
        let size = layout.card, shape = RoundedRectangle(cornerRadius: layout.corner, style: .continuous)
        let mini = lands ? min(1, max(0, (1 - pose.scale) / (1 - MiniFan.width / size.width))) : 0
        let deck = StackZoom.window(0.86, 0.97, mini)
        return ZStack(alignment: .topLeading) {
            shape.fill(.clear)
                .background {
                    CardSurface()
                        .frame(width: layout.cardWidth, height: layout.cardWidth * size.height / size.width)
                        .scaleEffect(size.width / layout.cardWidth)
                        .frame(width: size.width, height: size.height)
                }
                .overlay { Color.white.opacity(MiniFan.lift * lift) }
                .clipShape(shape)
            DescribeFace(word: card.word, size: size)
                .equatable()
                .scaleEffect(1 - 0.13 * mini, anchor: .topLeading)
                .opacity(1 - deck)
            DescribeCross(card: card, size: size)
                .opacity(1 - StackZoom.window(0.02, 0.18, mini))
            if lands {
                DescribeDeckFace(word: card.word, width: layout.cardWidth, size: size)
                    .equatable()
                    .opacity(deck)
                    .transition(.identity)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .background { DescribeShadow(size: size, corner: layout.corner) }
        .scaleEffect(max(0.001, pose.scale * press))
        .rotationEffect(.degrees(pose.lean))
        .offset(x: pose.x - size.width / 2, y: pose.y - size.height / 2)
    }
}

private struct DescribeFace: View, Equatable {
    let word: DescribedWord
    let size: CGSize

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(word.text.capitalizedFirst)
                .font(Theme.pileTitleFont)
                .tracking(-0.4)
                .foregroundStyle(Color.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(height: 24)
            Text(word.lead.definition.capitalizedFirst)
                .font(.system(size: 15, weight: .medium))
                .tracking(-0.1)
                .lineSpacing(2.1)
                .foregroundStyle(Theme.smallMeaning)
                .lineLimit(6)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 16)
        .padding(.top, 15.5)
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

private struct DescribeDeckFace: View, Equatable {
    let word: DescribedWord
    let width: CGFloat
    let size: CGSize

    var body: some View {
        CardFace(title: word.text.capitalizedFirst, definition: word.lead.definition, surface: false)
            .frame(width: width, height: width * size.height / size.width, alignment: .topLeading)
            .scaleEffect(size.width / width, anchor: .topLeading)
            .frame(width: size.width, height: size.height, alignment: .topLeading)
    }
}

private struct DescribeCross: View {
    let card: DescribeCard
    let size: CGSize

    var body: some View {
        ZStack {
            Circle()
                .fill(Theme.cardControl)
                .frame(width: 32, height: 32)
                .opacity(card.crossed ? 1 : 0)
            Image(systemName: "xmark")
                .font(.system(size: 12, weight: Theme.glyphWeight))
                .foregroundStyle(card.crossed ? Color.ink : Theme.smallMeaning)
        }
        .opacity(card.cross)
        .position(x: size.width - DescribeLayout.cross, y: size.height - DescribeLayout.cross)
        .accessibilityHidden(true)
    }
}

private struct DescribeScrolled: ViewModifier {
    let grid: DescribeGrid

    func body(content: Content) -> some View {
        content.offset(y: -grid.scroll.value)
    }
}

private struct DescribeShadow: View {
    let size: CGSize
    let corner: CGFloat

    private static let room: CGFloat = 34
    private static let scale: CGFloat = 2
    private static var kept: [CGSize: UIImage] = [:]

    var body: some View {
        Image(uiImage: Self.picture(size, corner))
            .resizable()
            .frame(width: size.width + 2 * Self.room, height: size.height + 2 * Self.room)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private static func picture(_ size: CGSize, _ corner: CGFloat) -> UIImage {
        if let image = kept[size] { return image }
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let up = size.width / 186
        let box = CGRect(x: room, y: room, width: size.width, height: size.height)
        let path = UIBezierPath(roundedRect: box, cornerRadius: corner)
        let canvas = CGSize(width: size.width + 2 * room, height: size.height + 2 * room)
        let image = UIGraphicsImageRenderer(size: canvas, format: format).image { renderer in
            let g = renderer.cgContext
            for (y, blur, ink) in [(1.0, 2.0, 0.35), (7.0, 22.0, 0.5)] {
                g.setShadow(offset: CGSize(width: 0, height: y * up), blur: blur * up,
                            color: UIColor.black.withAlphaComponent(ink).cgColor)
                UIColor.black.setFill()
                path.fill()
            }
            g.setShadow(offset: .zero, blur: 0, color: nil)
            g.setBlendMode(.clear)
            g.addPath(UIBezierPath(roundedRect: box.insetBy(dx: 1, dy: 1), cornerRadius: corner - 1).cgPath)
            g.fillPath()
        }
        kept[size] = image
        return image
    }
}

struct DescribeTouch: View {
    let grid: DescribeGrid
    @GestureState private var down = false
    @State private var begun = false
    @State private var turn = 0

    var body: some View {
        Color.clear
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0, coordinateSpace: .global)
                .updating($down) { _, on, _ in on = true }
                .onChanged { value in
                    if !begun {
                        begun = true
                        grid.touch(at: value.startLocation)
                    }
                    grid.move(by: value.translation)
                }
                .onEnded { value in
                    turn += 1
                    begun = false
                    grid.release(by: value.translation, velocity: value.velocity)
                })
            .onChange(of: down) { _, on in
                guard !on else { return }
                let now = turn
                DispatchQueue.main.async {
                    guard now == turn else { return }
                    begun = false
                    grid.drop()
                }
            }
            .accessibilityHidden(true)
    }
}
