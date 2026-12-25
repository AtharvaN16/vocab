import SwiftUI
import AVFoundation

struct GesturesPage: View {
    var onBack: () -> Void

    @State private var current: DeckGesture? = LessonPlan.order.first
    @State private var paused = !UIAccessibility.isVideoAutoplayEnabled
    @Environment(\.scenePhase) private var scenePhase

    private var index: Int { LessonPlan.order.firstIndex(of: current ?? .next) ?? 0 }

    var body: some View {
        VStack(spacing: 0) {
            SheetHeader(leading: .back, title: DeckScope.lessons.title, onLeading: onBack)

            ScrollView(.horizontal) {
                LazyHStack(spacing: 0) {
                    ForEach(LessonPlan.order, id: \.self) { g in
                        GesturePane(gesture: g,
                                    active: g == current && scenePhase == .active,
                                    paused: paused,
                                    onTap: { paused.toggle() })
                            .containerRelativeFrame(.horizontal)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $current)
            .scrollIndicators(.hidden)
            .frame(maxHeight: .infinity)

            SectionDots(titles: LessonPlan.order.map(\.title), current: index) { i in
                withAnimation(.snappy(duration: 0.32)) { current = LessonPlan.order[i] }
            }
            .padding(.top, 12)
            .padding(.bottom, 4)
        }
        .onChange(of: current) { paused = !UIAccessibility.isVideoAutoplayEnabled }
    }
}

private struct GesturePane: View {
    let gesture: DeckGesture
    let active: Bool
    let paused: Bool
    var onTap: () -> Void

    private static let aspect: CGFloat = 720 / 1500

    var body: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let size = Self.fit(proxy.size)
                LoopingClip(name: "gesture-\(gesture.rawValue)", active: active, paused: paused)
                    .frame(width: size.width, height: size.height)
                    .clipShape(RoundedRectangle(cornerRadius: size.width * 0.17, style: .continuous))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .contentShape(Rectangle())
                    .onTapGesture(perform: onTap)
            }

            VStack(spacing: 6) {
                Text(gesture.title)
                    .font(.title.bold())
                    .foregroundStyle(.ink)
                Text(gesture.line)
                    .font(.body)
                    .foregroundStyle(.ink3)
            }
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .minimumScaleFactor(0.8)
            .padding(.top, 20)
        }
        .padding(.horizontal, 24)
        .padding(.top, 8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(gesture.title). \(gesture.line)")
    }

    private static func fit(_ box: CGSize) -> CGSize {
        let width = min(box.width, box.height * aspect)
        return CGSize(width: width, height: width / aspect)
    }
}

private struct LoopingClip: UIViewRepresentable {
    let name: String
    let active: Bool
    let paused: Bool

    func makeUIView(context: Context) -> ClipView {
        ClipView(url: Bundle.main.url(forResource: name, withExtension: "mp4"))
    }

    func updateUIView(_ view: ClipView, context: Context) {
        view.update(active: active, paused: paused)
    }

    static func dismantleUIView(_ view: ClipView, coordinator: ()) {
        view.stop()
    }
}

private final class ClipView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }

    private let player = AVQueuePlayer()
    private var looper: AVPlayerLooper?
    private var ready: NSKeyValueObservation?
    private var isActive = false

    private var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }

    init(url: URL?) {
        super.init(frame: .zero)
        isUserInteractionEnabled = false
        backgroundColor = UIColor(Theme.sheet)
        player.isMuted = true
        player.preventsDisplaySleepDuringVideoPlayback = false
        playerLayer.player = player
        playerLayer.videoGravity = .resizeAspect
        playerLayer.opacity = 0
        if let url {
            looper = AVPlayerLooper(player: player, templateItem: AVPlayerItem(url: url))
        }
        ready = playerLayer.observe(\.isReadyForDisplay, options: [.initial, .new]) { [weak self] layer, _ in
            guard layer.isReadyForDisplay else { return }
            Task { @MainActor in self?.reveal() }
        }
    }

    required init?(coder: NSCoder) { nil }

    private func reveal() {
        guard playerLayer.opacity == 0 else { return }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0
        fade.toValue = 1
        fade.duration = 0.25
        fade.timingFunction = CAMediaTimingFunction(controlPoints: 0.23, 1, 0.32, 1)
        playerLayer.opacity = 1
        playerLayer.add(fade, forKey: "reveal")
    }

    func update(active: Bool, paused: Bool) {
        if active != isActive {
            isActive = active
            if !active { player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) }
        }
        if active && !paused { player.play() } else { player.pause() }
    }

    func stop() {
        player.pause()
        looper?.disableLooping()
        ready = nil
    }
}
