import CoreMotion
import SwiftUI

struct CardHeart: View {
    var size: CGFloat = 44
    let arriving: Bool
    var pink = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool

    init(size: CGFloat = 44, arriving: Bool, pink: Bool = false) {
        self.size = size
        self.arriving = arriving
        self.pink = pink
        _shown = State(initialValue: !arriving)
    }

    private static let entrance = Animation.spring(duration: 0.55, bounce: 0)

    var body: some View {
        let ink = pink ? SectionMotif.pinkHeart : SectionMotif.inkHeart
        ZStack(alignment: .topLeading) {
            ForEach(HeartCell.cells, id: \.self) { cell in
                let (row, column) = (cell / 5, cell % 5)
                let centre = UnitPoint(x: HeartCell.centre(column) / 48, y: HeartCell.centre(row) / 48)
                HeartCell(row: row, column: column).fill([ink.deep, ink.middle, ink.light][(row + column) % 3])
                    .scaleEffect(shown ? 1 : 0.5, anchor: centre)
                    .opacity(shown ? 1 : 0)
                    .animation(Self.entrance.delay(Double(row + column) * 0.04), value: shown)
            }
        }
        .frame(width: 48, height: 48, alignment: .topLeading)
        .compositingGroup()
        .blur(radius: shown || reduceMotion ? 0 : 2)
        .animation(Self.entrance, value: shown)
        .scaleEffect(size / 48, anchor: .topLeading)
        .frame(width: size, height: size, alignment: .topLeading)
        .onAppear {
            guard !shown else { return }
            var t = Transaction()
            t.disablesAnimations = reduceMotion
            withTransaction(t) { shown = true }
        }
    }
}

struct CardLightPool: View {
    var live = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.pageObscured) private var obscurity
    @Environment(\.cardLightShown) private var shown
    @State private var following: Bool?
    #if DEBUG
    @State private var tag = String(UUID().uuidString.prefix(4))
    @State private var drawn: CGSize = .zero
    #endif

    private static let rest = (x: -0.3, y: -0.3)

    private static let falloff: [(at: Double, strength: Double)] = stride(from: 0.0, through: 1.0, by: 0.125).map { t in
        let s = 1 - t
        return (t, s * s * (3 - 2 * s))
    }

    private static let peak = 0.05

    private static let rim = Gradient(stops: [.init(color: .white.opacity(0.08), location: 0),
                                              .init(color: .white.opacity(0), location: 0.4)])

    private static let stops = falloff.map { Gradient.Stop(color: .white.opacity(peak * $0.strength), location: $0.at) }

    private var obscured: Bool { obscurity?.isOn ?? false }
    private var wanted: Bool { live && !reduceMotion && !obscured }

    var body: some View {
        let light = MotionLight.shared
        let lit = following ?? wanted
        let x = lit ? light.x : 0, y = lit ? light.y : 0
        let cx = Self.rest.x - x * 0.5, cy = Self.rest.y - y * 0.5
        let stops = Self.stops
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, radius = 0.95 * hypot(w, h)
            RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: w / 2, y: h / 2)
                .offset(x: cx * w, y: cy * h)
        }
        .overlay {
            let len = max(hypot(cx, cy), 0.001)
            let from = UnitPoint(x: 0.5 + cx / len * 0.5, y: 0.5 + cy / len * 0.5)
            let to = UnitPoint(x: 0.5 - cx / len * 0.5, y: 0.5 - cy / len * 0.5)
            Canvas(rendersAsynchronously: true) { ctx, size in
                ctx.stroke(Theme.cardShape.inset(by: 0.5).path(in: CGRect(origin: .zero, size: size)),
                           with: .linearGradient(Self.rim,
                                                 startPoint: CGPoint(x: from.x * size.width, y: from.y * size.height),
                                                 endPoint: CGPoint(x: to.x * size.width, y: to.y * size.height)),
                           lineWidth: 1)
            }
        }
        .opacity(shown)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        #if DEBUG
        .onGeometryChange(for: CGSize.self) { $0.size } action: { drawn = $0 }
        .task {
            guard MotionLight.debug else { return }
            print("[light \(tag)] appear following=\(following == true) obscured=\(obscured) reduce=\(reduceMotion)")
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let l = MotionLight.shared
                print(String(format: "[light %@] size=%.0fx%.0f x=%.2f y=%.2f following=%d sensor=%@",
                             tag, drawn.width, drawn.height, l.x, l.y, following == true ? 1 : 0, l.status))
            }
        }
        .onDisappear { if MotionLight.debug { print("[light \(tag)] gone") } }
        #endif
        .onAppear { follow(wanted) }
        .onDisappear { follow(false) }
        .onChange(of: wanted) { _, now in
            if now {
                MotionLight.shared.relevel()
                follow(true)
            } else {
                withAnimation(.smooth(duration: 0.35)) { follow(false) }
            }
        }
        .onChange(of: scenePhase) { _, phase in light.setActive(phase == .active) }
    }

    private func follow(_ on: Bool) {
        #if DEBUG
        if MotionLight.debug { print("[light \(tag)] follow(\(on)) was=\(following == true) obscured=\(obscured)") }
        #endif
        let was = following ?? false
        following = on
        guard on != was else { return }
        if on { MotionLight.shared.retain() } else { MotionLight.shared.release() }
    }
}

struct CardTilt: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageObscured) private var obscurity
    @State private var engaged: Bool?

    static let maxDegrees = 4.0

    private var wanted: Bool { on && !reduceMotion && !(obscurity?.isOn ?? false) }

    func body(content: Content) -> some View {
        let light = MotionLight.shared
        let live = engaged ?? wanted
        let x = live ? light.x : 0, y = live ? light.y : 0
        content
            .rotation3DEffect(.degrees(-x * Self.maxDegrees), axis: (x: 0, y: 1, z: 0), perspective: 0.5)
            .rotation3DEffect(.degrees(-y * Self.maxDegrees), axis: (x: 1, y: 0, z: 0), perspective: 0.5)
            .onChange(of: wanted) { _, now in
                if now {
                    MotionLight.shared.relevel()
                    engaged = true
                } else {
                    withAnimation(.smooth(duration: 0.35)) { engaged = false }
                }
            }
    }
}

@Observable
final class MotionLight {
    static let shared = MotionLight()
    #if DEBUG
    static let debug = ProcessInfo.processInfo.arguments.contains("-lightLog")
    @ObservationIgnored private var samples = 0
    @ObservationIgnored private var raw = (x: 0.0, y: 0.0)
    var status: String {
        defer { samples = 0 }
        return String(format: "%@ users=%d active=%d lowPower=%d rate=%d angle=(%.0f, %.0f) level=(%.0f, %.0f) engage=%.2f",
                      manager.isDeviceMotionActive ? "on" : "off", users, active ? 1 : 0,
                      ProcessInfo.processInfo.isLowPowerModeEnabled ? 1 : 0, samples,
                      raw.x * 180 / .pi, raw.y * 180 / .pi,
                      (rest?.x ?? 0) * 180 / .pi, (rest?.y ?? 0) * 180 / .pi, engage)
    }
    #endif

    private(set) var x = 0.0
    private(set) var y = 0.0

    @ObservationIgnored private let manager = CMMotionManager()
    @ObservationIgnored private var users = 0
    @ObservationIgnored private var active = true
    @ObservationIgnored private var rest: (x: Double, y: Double)?
    @ObservationIgnored private var still: (x: Double, y: Double, since: TimeInterval)?
    @ObservationIgnored private var last: TimeInterval?
    @ObservationIgnored private var stopToken = 0
    @ObservationIgnored private var smoothX = 0.0
    @ObservationIgnored private var smoothY = 0.0
    private static let step = 0.002
    @ObservationIgnored private var engage = 0.0
    @ObservationIgnored private var fading = false

    init() {
        NotificationCenter.default.addObserver(forName: .NSProcessInfoPowerStateDidChange, object: nil,
                                               queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.powerChanged() }
        }
    }

    private func powerChanged() {
        if ProcessInfo.processInfo.isLowPowerModeEnabled { fadeOut() } else { start() }
    }

    func retain() {
        users += 1
        stopToken += 1
        start()
    }

    func release() {
        users = max(0, users - 1)
        guard users == 0 else { return }
        stopToken += 1
        let token = stopToken
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(3))
            if token == self.stopToken, self.users == 0 { self.stop() }
        }
    }

    func setActive(_ isActive: Bool) {
        guard isActive != active else { return }
        active = isActive
        if isActive {
            relevel(snap: false)
            start()
        } else {
            fadeOut()
        }
    }

    func relevel(snap: Bool = true) {
        rest = nil
        still = nil
        engage = 0
        guard snap else { return }
        smoothX = 0
        smoothY = 0
        x = 0
        y = 0
    }

    private func start() {
        guard users > 0, active, manager.isDeviceMotionAvailable,
              !ProcessInfo.processInfo.isLowPowerModeEnabled else { return }
        if manager.isDeviceMotionActive {
            fading = false
            return
        }
        relevel()
        last = nil
        manager.deviceMotionUpdateInterval = 1.0 / 60
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated { self?.update(motion.gravity, at: motion.timestamp) }
        }
    }

    private func fadeOut() {
        if manager.isDeviceMotionActive { fading = true } else { stop() }
    }

    private func stop() {
        if manager.isDeviceMotionActive { manager.stopDeviceMotionUpdates() }
        fading = false
        engage = 0
        smoothX = 0
        smoothY = 0
        x = 0
        y = 0
    }

    private func update(_ g: CMAcceleration, at time: TimeInterval) {
        let dt = last.map { min(0.1, max(0, time - $0)) } ?? 0
        last = time
        let lean = atan2(g.x, (g.y * g.y + g.z * g.z).squareRoot())
        let pitch = atan2(-g.y, -g.z)
        #if DEBUG
        samples += 1
        raw = (lean, pitch)
        #endif
        if fading {
            engage = max(0, engage - dt / 0.3)
            if engage == 0 { stop(); return }
        } else {
            engage = min(1, engage + dt / 0.45)
        }
        guard var r = rest else {
            rest = (lean, pitch)
            still = (lean, pitch, time)
            return
        }
        func delta(_ a: Double, _ b: Double) -> Double { remainder(a - b, 2 * .pi) }
        var settle = 1 - exp(-dt / 6)
        if let s = still, abs(delta(lean, s.x)) < 0.07, abs(delta(pitch, s.y)) < 0.07 {
            if time - s.since > 2 { settle = 1 - exp(-dt / 0.8) }
        } else {
            still = (lean, pitch, time)
        }
        r.x += delta(lean, r.x) * settle
        r.y += delta(pitch, r.y) * settle
        rest = r
        func clamp(_ v: Double) -> Double { min(1, max(-1, v)) }
        let e = engage * engage * (3 - 2 * engage)
        let tx = clamp(-delta(lean, r.x) / 0.35) * e, ty = clamp(-delta(pitch, r.y) / 0.35) * e
        let glide = 1 - exp(-dt / 0.08)
        smoothX += (tx - smoothX) * glide
        smoothY += (ty - smoothY) * glide
        if abs(smoothX - x) > Self.step || abs(smoothY - y) > Self.step {
            x = smoothX
            y = smoothY
        }
    }
}
