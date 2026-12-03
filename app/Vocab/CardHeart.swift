import CoreMotion
import SwiftUI

/// The squares heart on a favorited card (the Favorites motif, `SectionMotif.Kind.favorites`):
/// 44 pt, in ink. When the word has just been favorited (`arriving`), it arrives corner outward:
/// each square grows from half size at its own centre, top left out, as the heart sharpens
/// from a slight blur. Otherwise, as when the deck opens on a favorite, it is simply there:
/// the arrival marks favoriting, not the card appearing. It holds still once settled.
struct CardHeart: View {
    var size: CGFloat = 44
    let arriving: Bool

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown: Bool

    init(size: CGFloat = 44, arriving: Bool) {
        self.size = size
        self.arriving = arriving
        _shown = State(initialValue: !arriving)
    }

    private static let entrance = Animation.spring(duration: 0.55, bounce: 0)

    var body: some View {
        let ink = SectionMotif.inkHeart(dark: scheme == .dark)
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
            // Reduce Motion: the heart is there at once (the card's fade still shows it).
            var t = Transaction()
            t.disablesAnimations = reduceMotion
            withTransaction(t) { shown = true }
        }
    }
}

/// A broad wash of white light over a deck card, larger than the card, with no edge, and a
/// very faint glimmer on the stretch of the card's edge nearest it. It rests toward the top left
/// and slides away from whichever edge the phone tips toward you, as if it stayed put in the room
/// while the phone moved under it (the card counter-leans too: `CardTilt`). The gradient is drawn once, oversized, and only moved.
/// `live: false` (or Reduce Motion, Low Power Mode, no sensor) keeps it at rest: a card standing
/// in for a live one that rests (the fade-delete copy) matches it exactly.
struct CardLightPool: View {
    var live = true

    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.pageObscured) private var obscured
    @State private var following = false
    #if DEBUG
    /// `-lightLog`: each pool prints what it is drawing once a second, to compare cards.
    @State private var tag = String(UUID().uuidString.prefix(4))
    @State private var drawn: CGSize = .zero
    #endif

    /// Where the light sits with the phone level: toward the top left, the way the motifs'
    /// gradients are lit, so a held-still card still shows which side the light is on.
    private static let rest = (x: -0.3, y: -0.3)

    /// A smoothstep falloff, sampled: full at the centre, gone at the edge, no shoulder.
    private static let falloff: [(at: Double, strength: Double)] = stride(from: 0.0, through: 1.0, by: 0.125).map { t in
        let s = 1 - t
        return (t, s * s * (3 - 2 * s))
    }

    private var wanted: Bool { live && !reduceMotion && !obscured }

    var body: some View {
        let light = MotionLight.shared
        let x = following ? light.x : 0, y = following ? light.y : 0
        let dark = scheme == .dark
        // Barely off the card: a hint of light, never a patch of a different colour.
        let peak = dark ? 0.05 : 0.22
        // The light's centre, as a fraction of the card from its middle. It moves against the
        // tilt, half a card at full tip (docs/explorations/tilt-direction-picker.html).
        let cx = Self.rest.x - x * 0.5, cy = Self.rest.y - y * 0.5
        let stops = Self.falloff.map { Gradient.Stop(color: .white.opacity(peak * $0.strength), location: $0.at) }
        GeometryReader { g in
            let w = g.size.width, h = g.size.height, radius = 0.95 * hypot(w, h)
            // Wider than the card, with an eased falloff (no visible rim), so it reads as the
            // card catching light rather than a spot on it. Its centre can travel past the
            // edges, washing one side brighter than the other.
            RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: w / 2, y: h / 2)
                .offset(x: cx * w, y: cy * h)
        }
        // The glimmer: a hairline along the card's edge, brightest on the side the light is,
        // gone before the middle. Barely there; it only says the edge is catching the light too.
        .overlay {
            let len = max(hypot(cx, cy), 0.001)
            let from = UnitPoint(x: 0.5 + cx / len * 0.5, y: 0.5 + cy / len * 0.5)
            let to = UnitPoint(x: 0.5 - cx / len * 0.5, y: 0.5 - cy / len * 0.5)
            Theme.cardShape.strokeBorder(
                // About half its first strength (0.55 light, 0.16 dark), and gone a little
                // sooner, so it reads as the edge catching light, never as an outline.
                LinearGradient(stops: [.init(color: .white.opacity(dark ? 0.08 : 0.28), location: 0),
                                       .init(color: .white.opacity(0), location: 0.4)],
                               startPoint: from, endPoint: to),
                lineWidth: 1)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        #if DEBUG
        .onGeometryChange(for: CGSize.self) { $0.size } action: { drawn = $0 }
        .task {
            guard MotionLight.debug else { return }
            print("[light \(tag)] appear following=\(following) obscured=\(obscured) reduce=\(reduceMotion) dark=\(scheme == .dark)")
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(1))
                let l = MotionLight.shared
                print(String(format: "[light %@] size=%.0fx%.0f x=%.2f y=%.2f following=%d sensor=%@",
                             tag, drawn.width, drawn.height, l.x, l.y, following ? 1 : 0, l.status))
            }
        }
        .onDisappear { if MotionLight.debug { print("[light \(tag)] gone") } }
        #endif
        .onAppear { follow(wanted) }
        .onDisappear { follow(false) }
        // Covered (fog, a sheet, the word page) or Reduce Motion switched on: the light eases to
        // rest and the sensor is let go. Uncovered: it re-levels and eases back in from rest (the
        // sensor's own ease, `MotionLight.relevel`), so there is nothing to animate here.
        .onChange(of: wanted) { _, now in
            if now {
                MotionLight.shared.relevel()
                follow(true)
            } else {
                withAnimation(.smooth(duration: 0.35)) { follow(false) }
            }
        }
        // The sensor eases out while the app isn't in front (onDisappear doesn't run then).
        .onChange(of: scenePhase) { _, phase in light.setActive(phase == .active) }
    }

    private func follow(_ on: Bool) {
        #if DEBUG
        if MotionLight.debug { print("[light \(tag)] follow(\(on)) was=\(following) obscured=\(obscured)") }
        #endif
        guard on != following else { return }
        following = on
        if on { MotionLight.shared.retain() } else { MotionLight.shared.release() }
    }
}

/// A deck card leans against the phone's tip: up to 4° on each axis, so it stays nearer level
/// than the phone and seems to float behind the glass (picked in
/// docs/explorations/tilt-direction-picker.html: against the tip, 4°). It reads the same tilt
/// that moves its light (`MotionLight`), so the card and its light move as one thing. Every
/// copy of the card on the deck (the top card, the one under it, a thrown copy) wears it, so a
/// swipe hands the pose on rather than snapping between tilted and flat. When it stops applying
/// (`on` false: Ask parked, delete armed; covered; Reduce Motion) it eases flat; when it applies
/// again the sensor re-levels and eases in from flat, so nothing jumps.
struct CardTilt: ViewModifier {
    let on: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.pageObscured) private var obscured
    /// Follows `wanted` on its own curve going flat; nil until the first change (a card that
    /// appears mid-tilt takes the live pose at once, matching the copy it replaces).
    @State private var engaged: Bool?

    static let maxDegrees = 4.0

    private var wanted: Bool { on && !reduceMotion && !obscured }

    func body(content: Content) -> some View {
        let light = MotionLight.shared
        let live = engaged ?? wanted
        let x = live ? light.x : 0, y = live ? light.y : 0
        content
            // Counter-leaning: the edge the phone tips toward you falls back, the other comes up.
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

/// How far the phone is tipped from level, as −1…1 on each axis: the card and its light follow
/// it directly, the way an object in the hand would. Read as angles from gravity: the left-right
/// lean, and the forward-back angle measured around the phone's width, so tipping forward or back
/// counts the same at any angle the phone is held (a raw gravity component loses most of its
/// change near upright, where people read). About 20° reaches the edge.
///
/// "Level" is how the phone is being held: it drifts after the phone slowly (6 s), too slowly to
/// cancel ordinary tilting, and settles over 0.8 s once the phone has been held within about 4°
/// for 2 s (leaning back, lying down), so the card rests flat and the light never sticks to an
/// edge. Each start or re-level takes a fresh level and eases the tilt in from flat over about
/// half a second, so a card coming back (sensor restarted, deck uncovered) never jumps to a lean.
/// Going inactive (Control Center, a notification) or into Low Power Mode, the tilt eases out
/// over 0.3 s before the sensor stops. x is positive when the right edge tips up, y when the
/// bottom edge does: the light goes toward the raised edge. Only changes big enough to see are
/// published, so a phone held still stops redrawing the cards. Runs at 60 Hz, only while a light
/// pool is on screen and the app is active, and not in Low Power Mode.
@Observable
final class MotionLight {
    static let shared = MotionLight()
    #if DEBUG
    static let debug = ProcessInfo.processInfo.arguments.contains("-lightLog")
    @ObservationIgnored private var samples = 0
    @ObservationIgnored private var raw = (x: 0.0, y: 0.0)
    /// Sensor state, the samples since the last call (≈ per second), angles and level (degrees).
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
    /// The level, as (lean, forward-back) angles in radians.
    @ObservationIgnored private var rest: (x: Double, y: Double)?
    /// The angle the phone has been held near, and since when (for re-levelling).
    @ObservationIgnored private var still: (x: Double, y: Double, since: TimeInterval)?
    @ObservationIgnored private var last: TimeInterval?
    @ObservationIgnored private var stopToken = 0
    /// The smoothed tilt, every sample. `x` and `y` only take it when it has moved enough to
    /// see, so a phone held still (or lying on a table) stops re-rendering the card.
    @ObservationIgnored private var smoothX = 0.0
    @ObservationIgnored private var smoothY = 0.0
    /// Smallest change worth publishing: about 0.5 pt of light, 0.02° of tilt.
    private static let step = 0.002
    /// 0…1: how much of the tilt is let through. Rises over 0.45 s after a start or re-level;
    /// falls over 0.3 s while fading out.
    @ObservationIgnored private var engage = 0.0
    @ObservationIgnored private var fading = false

    init() {
        // Low Power Mode switched on mid-use lets the sensor go (easing out); off, it resumes.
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

    /// Stops a moment after the last user goes, so swiping from one card to the next
    /// (one leaves as the other arrives, or a plain card passes between) keeps the sensor and
    /// its sense of level, instead of starting each card flat.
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
            // Back in front: whatever the phone is doing now is level, eased in.
            relevel(snap: false)
            start()
        } else {
            fadeOut()
        }
    }

    /// Takes the phone's current angle as level and eases the tilt back in from flat. `snap`
    /// (a card switching from flat to following) zeroes the published tilt at once, so the card
    /// starts exactly flat; otherwise it glides there.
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
            // Still running, perhaps easing out: carry on instead.
            fading = false
            return
        }
        // A fresh level every run: after a gap the phone is rarely held as it was.
        relevel()
        last = nil
        manager.deviceMotionUpdateInterval = 1.0 / 60
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            MainActor.assumeIsolated { self?.update(motion.gravity, at: motion.timestamp) }
        }
    }

    /// Eases the tilt out, then stops the sensor (visible cases: inactive, Low Power Mode).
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
        // The lean (right edge down positive) and the forward-back angle around the phone's
        // width (0 lying face up, 90° upright), steady at any angle.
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
        // The pitch difference wraps (face down, the angle passes ±180°).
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
        // About 20° (0.35 rad) reaches the edge. Right edge up: the lean falls, so x flips.
        // Bottom edge up: the phone lies flatter, the forward-back angle falls, so y flips too.
        let e = engage * engage * (3 - 2 * engage)
        let tx = clamp(-delta(lean, r.x) / 0.35) * e, ty = clamp(-delta(pitch, r.y) / 0.35) * e
        // A light smoothing (time constant 0.08 s) takes the sensor's jitter out, not the motion.
        let glide = 1 - exp(-dt / 0.08)
        smoothX += (tx - smoothX) * glide
        smoothY += (ty - smoothY) * glide
        if abs(smoothX - x) > Self.step || abs(smoothY - y) > Self.step {
            x = smoothX
            y = smoothY
        }
    }
}
