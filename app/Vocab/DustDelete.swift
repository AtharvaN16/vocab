import MetalKit
import SwiftData
import SwiftUI
import UIKit

/// The deleted card bursting into dust from the Delete button
/// (plans/001-blast-dust-delete.md, picked from docs/explorations/dust-delete-picker.html).
///
/// The card is captured from the screen while it sits lifted, before the hold ends, so
/// nothing heavy happens at the moment of delete. The burst itself is one Metal view:
/// the card that hasn't left yet is drawn at full resolution with its departed cells cut
/// out, and every departed cell is a point whose place is computed on the GPU from the
/// time alone (DustDelete.metal).
struct DustBurst: Identifiable {
    let id = UUID()
    let texture: MTLTexture
    /// The lifted card, in global (window) points.
    let cardRect: CGRect
    /// The Delete button's centre, in the card's own points.
    let center: CGPoint
    /// When the hold completed (`CACurrentMediaTime`). The burst keeps time from here,
    /// so it lands with the thud even if its first frame is a little late.
    let start: CFTimeInterval

    /// One grain's side, in points.
    static let cell: CGFloat = 1.5

    /// Until the last grain, the furthest from the button, has faded.
    var duration: Double { Double(farthest) / 1400 + 0.03 + 0.8 }

    var farthest: CGFloat {
        [CGPoint.zero, CGPoint(x: cardRect.width, y: 0), CGPoint(x: 0, y: cardRect.height),
         CGPoint(x: cardRect.width, y: cardRect.height)]
            .map { hypot($0.x - center.x, $0.y - center.y) }.max() ?? 1
    }
}

/// Holds the Metal state and the snapshot of the lifted card. Not observed: it never
/// drives a view update by itself.
final class DustEngine {
    static let shared = DustEngine()

    let device = MTLCreateSystemDefaultDevice()
    private(set) lazy var queue = device?.makeCommandQueue()
    private(set) var cardPipeline: MTLRenderPipelineState?
    private(set) var grainPipeline: MTLRenderPipelineState?
    private var warming = false

    /// The lifted card's pixels, keyed to the word they show.
    private var snapshot: (word: PersistentIdentifier, texture: MTLTexture)?

    var ready: Bool { cardPipeline != nil && grainPipeline != nil }

    /// Compiles both pipelines off the main thread. Safe to call repeatedly.
    func warmUp() {
        guard !warming, !ready, let device else { return }
        warming = true
        Task {
            let pipelines = await Task.detached { Self.makePipelines(device) }.value
            cardPipeline = pipelines?.card
            grainPipeline = pipelines?.grain
            warming = false
        }
    }

    nonisolated private static func makePipelines(_ device: MTLDevice)
        -> (card: MTLRenderPipelineState, grain: MTLRenderPipelineState)? {
        guard let library = device.makeDefaultLibrary(),
              let card = try? device.makeRenderPipelineState(
                  descriptor: pipeline(library, vertex: "dustCardVertex", fragment: "dustCardFragment")),
              let grain = try? device.makeRenderPipelineState(
                  descriptor: pipeline(library, vertex: "dustGrainVertex", fragment: "dustGrainFragment"))
        else { return nil }
        return (card, grain)
    }

    nonisolated private static func pipeline(_ library: MTLLibrary, vertex: String, fragment: String) -> MTLRenderPipelineDescriptor {
        let d = MTLRenderPipelineDescriptor()
        d.vertexFunction = library.makeFunction(name: vertex)
        d.fragmentFunction = library.makeFunction(name: fragment)
        let c = d.colorAttachments[0]!
        c.pixelFormat = .bgra8Unorm
        // Premultiplied "over".
        c.isBlendingEnabled = true
        c.sourceRGBBlendFactor = .one
        c.sourceAlphaBlendFactor = .one
        c.destinationRGBBlendFactor = .oneMinusSourceAlpha
        c.destinationAlphaBlendFactor = .oneMinusSourceAlpha
        return d
    }

    /// Copies the card's pixels off the screen, clipped to the card's corners.
    func capture(word: PersistentIdentifier, rect: CGRect, cornerRadius: CGFloat) {
        guard let device, rect.width > 0, rect.height > 0,
              let window = UIApplication.shared.connectedScenes
                .compactMap({ $0 as? UIWindowScene }).flatMap(\.windows).first(where: \.isKeyWindow)
        else { return }
        let format = UIGraphicsImageRendererFormat()
        format.scale = window.screen.scale
        format.opaque = false
        // 8-bit sRGB. The default (.automatic) can hand back an extended-range image on a
        // wide-colour screen, which MTKTextureLoader rejects ("Image decoding failed"),
        // and then the delete silently falls back to the plain fade.
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: rect.size, format: format).image { _ in
            UIBezierPath(roundedRect: CGRect(origin: .zero, size: rect.size), cornerRadius: cornerRadius).addClip()
            window.drawHierarchy(in: CGRect(origin: CGPoint(x: -rect.minX, y: -rect.minY), size: window.bounds.size),
                                 afterScreenUpdates: false)
        }
        guard let cg = image.cgImage,
              let texture = try? MTKTextureLoader(device: device).newTexture(cgImage: cg, options: [
                  .SRGB: false,
                  .textureUsage: MTLTextureUsage.shaderRead.rawValue,
                  .textureStorageMode: MTLStorageMode.private.rawValue,
              ])
        else { return }
        snapshot = (word, texture)
    }

    /// The burst for `word`, if its card was captured and the pipelines are ready.
    func burst(word: PersistentIdentifier, rect: CGRect, center: CGPoint, start: CFTimeInterval) -> DustBurst? {
        defer { snapshot = nil }
        guard ready, let snapshot, snapshot.word == word else { return nil }
        return DustBurst(texture: snapshot.texture, cardRect: rect, center: center, start: start)
    }

    func forget() { snapshot = nil }
}

/// A transparent Metal layer across the whole page that plays one burst.
///
/// It is mounted while the card is lifted, before any burst, and sits empty. Each burst
/// is drawn by a `DustPlayer` on its own thread: at the moment of delete the main thread
/// spends 50–350 ms re-laying out the deck, and dust drawn from the main thread (an
/// MTKView) froze for all of it.
struct DustBurstView: UIViewRepresentable {
    let burst: DustBurst?
    /// Called once the first frame is on screen, so the card under it can go.
    let onStarted: () -> Void
    let onFinished: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> DustLayerView {
        let view = DustLayerView()
        view.coordinator = context.coordinator
        DustLayerView.mounted = view
        return view
    }

    func updateUIView(_ view: DustLayerView, context: Context) {
        let c = context.coordinator
        c.onStarted = onStarted
        c.onFinished = onFinished
        guard burst?.id != c.playing else { return }
        c.play(burst, in: view)
    }

    static func dismantleUIView(_ view: DustLayerView, coordinator: Coordinator) {
        coordinator.player?.stop()
        if DustLayerView.mounted === view { DustLayerView.mounted = nil }
    }

    final class Coordinator {
        var onStarted: () -> Void = {}
        var onFinished: () -> Void = {}
        private(set) var playing: UUID?
        private(set) var player: DustPlayer?
        private var started = false

        func play(_ burst: DustBurst?, in view: DustLayerView) {
            player?.stop()
            player = nil
            playing = burst?.id
            started = false
            let engine = DustEngine.shared
            guard let burst, let queue = engine.queue, let card = engine.cardPipeline,
                  let grain = engine.grainPipeline, let window = view.window
            else { view.clear(); return }
            let scale = window.screen.scale
            // The card, in this view's points, snapped to the pixel grid so it lands exactly on the original.
            let origin = view.convert(burst.cardRect.origin, from: nil)
            let cols = Int((burst.cardRect.width / DustBurst.cell).rounded(.up))
            let rows = Int((burst.cardRect.height / DustBurst.cell).rounded(.up))
            let u = DustUniforms(
                viewSize: SIMD2(Float(view.bounds.width), Float(view.bounds.height)),
                cardOrigin: SIMD2(Float((origin.x * scale).rounded() / scale), Float((origin.y * scale).rounded() / scale)),
                cardSize: SIMD2(Float(burst.cardRect.width), Float(burst.cardRect.height)),
                center: SIMD2(Float(burst.center.x), Float(burst.center.y)),
                scale: Float(scale), cell: Float(DustBurst.cell), t: 0, dmax: Float(burst.farthest),
                cols: UInt32(cols), rows: UInt32(rows))
            let id = burst.id
            let player = DustPlayer(layer: view.metalLayer, queue: queue, card: card, grain: grain,
                                    texture: burst.texture, uniforms: u, start: burst.start,
                                    duration: burst.duration,
                onPresented: { [weak self] in
                    guard let self, self.playing == id, !self.started else { return }
                    self.started = true
                    self.onStarted()
                },
                onFinished: { [weak self] in
                    guard let self, self.playing == id else { return }
                    if !self.started { self.started = true; self.onStarted() }
                    self.player = nil
                    self.onFinished()
                })
            self.player = player
            player.start()
        }
    }
}

/// The page-sized view the dust is drawn into.
final class DustLayerView: UIView {
    override class var layerClass: AnyClass { CAMetalLayer.self }
    var metalLayer: CAMetalLayer { layer as! CAMetalLayer }
    /// The one on the page, if any (it is mounted while the card is lifted).
    static weak var mounted: DustLayerView?
    fileprivate weak var coordinator: DustBurstView.Coordinator?

    /// Starts `burst` on the mounted view straight away, without a SwiftUI update: setting
    /// state re-evaluates the whole deck (≈25 ms) before the first frame could start.
    /// The view's `burst` must be set to the same burst afterwards; it won't restart it.
    static func play(_ burst: DustBurst) -> Bool {
        guard let view = mounted, view.window != nil, let c = view.coordinator else { return false }
        c.play(burst, in: view)
        return c.player != nil
    }

    init() {
        super.init(frame: .zero)
        isOpaque = false
        backgroundColor = .clear
        isUserInteractionEnabled = false
        metalLayer.device = DustEngine.shared.device
        metalLayer.pixelFormat = .bgra8Unorm
        metalLayer.framebufferOnly = true
        metalLayer.isOpaque = false
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        let scale = window?.screen.scale ?? traitCollection.displayScale
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        guard size.width > 0, size.height > 0, metalLayer.drawableSize != size else { return }
        metalLayer.contentsScale = scale
        metalLayer.drawableSize = size
        // One clear frame now, so the layer and a drawable are ready before the first burst.
        clear()
    }

    /// Presents an empty frame.
    func clear() {
        guard metalLayer.drawableSize.width > 0, let queue = DustEngine.shared.queue,
              let drawable = metalLayer.nextDrawable(), let buffer = queue.makeCommandBuffer()
        else { return }
        buffer.makeRenderCommandEncoder(descriptor: DustPlayer.pass(drawable))?.endEncoding()
        buffer.present(drawable)
        buffer.commit()
    }
}

/// Draws one burst into a CAMetalLayer from a dedicated thread, paced by a display link
/// on that thread. Each frame depends only on the time since the hold completed, so a
/// late frame lands where it should be, not behind.
nonisolated final class DustPlayer: NSObject, @unchecked Sendable {
    private let layer: CAMetalLayer
    private let queue: MTLCommandQueue
    private let card: MTLRenderPipelineState
    private let grain: MTLRenderPipelineState
    private let texture: MTLTexture
    private var uniforms: DustUniforms
    private let startTime: CFTimeInterval
    private let duration: Double
    private let onPresented: @MainActor () -> Void
    private let onFinished: @MainActor () -> Void
    private let lock = NSLock()
    private var stopped = false
    private var announced = false

    init(layer: CAMetalLayer, queue: MTLCommandQueue, card: MTLRenderPipelineState,
         grain: MTLRenderPipelineState, texture: MTLTexture, uniforms: DustUniforms,
         start: CFTimeInterval, duration: Double,
         onPresented: @escaping @MainActor () -> Void, onFinished: @escaping @MainActor () -> Void) {
        self.layer = layer
        self.queue = queue
        self.card = card
        self.grain = grain
        self.texture = texture
        self.uniforms = uniforms
        startTime = start
        self.duration = duration
        self.onPresented = onPresented
        self.onFinished = onFinished
    }

    /// One thread for all bursts, running its run loop forever.
    nonisolated(unsafe) private static let thread: Thread = {
        let t = Thread {
            RunLoop.current.add(NSMachPort(), forMode: .default)
            while true { RunLoop.current.run() }
        }
        t.name = "DustPlayer"
        t.qualityOfService = .userInteractive
        t.start()
        return t
    }()

    func start() {
        perform(#selector(attach), on: Self.thread, with: nil, waitUntilDone: false)
    }

    /// Safe from any thread; the player stops at its next frame.
    func stop() {
        lock.withLock { stopped = true }
    }

    @objc private func attach() {
        let link = CADisplayLink(target: self, selector: #selector(step))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        link.add(to: .current, forMode: .default)
        step(link)  // the first frame right away, not at the next tick
    }

    @objc private func step(_ link: CADisplayLink) {
        if lock.withLock({ stopped }) { link.invalidate(); return }
        let t = max(0, CACurrentMediaTime() - startTime)
        guard let drawable = layer.nextDrawable(), let buffer = queue.makeCommandBuffer(),
              let encoder = buffer.makeRenderCommandEncoder(descriptor: Self.pass(drawable))
        else { return }
        uniforms.t = Float(t)
        var u = uniforms
        let size = MemoryLayout<DustUniforms>.stride
        encoder.setRenderPipelineState(card)
        encoder.setVertexBytes(&u, length: size, index: 0)
        encoder.setFragmentBytes(&u, length: size, index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)
        encoder.setRenderPipelineState(grain)
        encoder.setVertexBytes(&u, length: size, index: 0)
        encoder.setVertexTexture(texture, index: 0)
        encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: Int(u.cols * u.rows))
        encoder.endEncoding()
        // The card under the dust goes once a dust frame has actually reached the screen;
        // a dropped one reports a presented time of zero.
        #if targetEnvironment(simulator)
        // The simulator's drawables have no presented handler: hand over once the first frame
        // is queued, so simulator builds compile and the dust still replaces the card.
        let first = lock.withLock { () -> Bool in
            defer { announced = true }
            return !announced
        }
        if first { DispatchQueue.main.async { self.onPresented() } }
        #else
        drawable.addPresentedHandler { [self] d in
            guard d.presentedTime > 0 else { return }
            let first = lock.withLock { () -> Bool in
                defer { announced = true }
                return !announced
            }
            if first { DispatchQueue.main.async { self.onPresented() } }
        }
        #endif
        buffer.present(drawable)
        buffer.commit()
        if t > duration {
            link.invalidate()
            DispatchQueue.main.async { self.onFinished() }
        }
    }

    static func pass(_ drawable: CAMetalDrawable) -> MTLRenderPassDescriptor {
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        return pass
    }
}

/// Matches `DustUniforms` in DustDelete.metal field for field (56 bytes).
nonisolated struct DustUniforms {
    var viewSize: SIMD2<Float>
    var cardOrigin: SIMD2<Float>
    var cardSize: SIMD2<Float>
    var center: SIMD2<Float>
    var scale: Float
    var cell: Float
    var t: Float
    var dmax: Float
    var cols: UInt32
    var rows: UInt32
}
