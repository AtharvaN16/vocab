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
    func burst(word: PersistentIdentifier, rect: CGRect, center: CGPoint) -> DustBurst? {
        defer { snapshot = nil }
        guard ready, let snapshot, snapshot.word == word else { return nil }
        return DustBurst(texture: snapshot.texture, cardRect: rect, center: center)
    }

    func forget() { snapshot = nil }
}

/// A transparent Metal view across the whole page that plays one burst.
struct DustBurstView: UIViewRepresentable {
    let burst: DustBurst
    /// Called once the first frame is on screen, so the still copy under it can go.
    let onStarted: () -> Void
    let onFinished: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: DustEngine.shared.device)
        view.colorPixelFormat = .bgra8Unorm
        view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
        view.isOpaque = false
        view.layer.isOpaque = false
        view.backgroundColor = .clear
        view.isUserInteractionEnabled = false
        view.framebufferOnly = true
        view.enableSetNeedsDisplay = false
        view.preferredFramesPerSecond = 120
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {
        context.coordinator.burst = burst
        context.coordinator.onStarted = onStarted
        context.coordinator.onFinished = onFinished
    }

    static func dismantleUIView(_ view: MTKView, coordinator: Coordinator) {
        view.isPaused = true
        view.delegate = nil
    }

    final class Coordinator: NSObject, MTKViewDelegate {
        var burst: DustBurst?
        var onStarted: () -> Void = {}
        var onFinished: () -> Void = {}
        private var start: CFTimeInterval?
        private var frames = 0
        private var finished = false

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            let engine = DustEngine.shared
            guard let burst, !finished, let queue = engine.queue,
                  let cardPipeline = engine.cardPipeline, let grainPipeline = engine.grainPipeline,
                  let window = view.window, let pass = view.currentRenderPassDescriptor,
                  let drawable = view.currentDrawable, let buffer = queue.makeCommandBuffer(),
                  let encoder = buffer.makeRenderCommandEncoder(descriptor: pass)
            else { return }
            let now = CACurrentMediaTime()
            if start == nil { start = now }
            let t = now - start!

            let scale = window.screen.scale
            // The card, in this view's points, snapped to the pixel grid so it lands exactly on the original.
            let origin = view.convert(burst.cardRect.origin, from: nil)
            let cols = Int((burst.cardRect.width / DustBurst.cell).rounded(.up))
            let rows = Int((burst.cardRect.height / DustBurst.cell).rounded(.up))
            var u = DustUniforms(
                viewSize: SIMD2(Float(view.bounds.width), Float(view.bounds.height)),
                cardOrigin: SIMD2(Float((origin.x * scale).rounded() / scale), Float((origin.y * scale).rounded() / scale)),
                cardSize: SIMD2(Float(burst.cardRect.width), Float(burst.cardRect.height)),
                center: SIMD2(Float(burst.center.x), Float(burst.center.y)),
                scale: Float(scale), cell: Float(DustBurst.cell), t: Float(t), dmax: Float(burst.farthest),
                cols: UInt32(cols), rows: UInt32(rows))
            let size = MemoryLayout<DustUniforms>.stride

            encoder.setRenderPipelineState(cardPipeline)
            encoder.setVertexBytes(&u, length: size, index: 0)
            encoder.setFragmentBytes(&u, length: size, index: 0)
            encoder.setFragmentTexture(burst.texture, index: 0)
            encoder.drawPrimitives(type: .triangleStrip, vertexStart: 0, vertexCount: 4)

            encoder.setRenderPipelineState(grainPipeline)
            encoder.setVertexBytes(&u, length: size, index: 0)
            encoder.setVertexTexture(burst.texture, index: 0)
            encoder.drawPrimitives(type: .point, vertexStart: 0, vertexCount: cols * rows)
            encoder.endEncoding()
            buffer.present(drawable)
            buffer.commit()

            frames += 1
            // The second frame: by then the first is surely on screen over the still copy.
            if frames == 2 { onStarted() }
            if t > burst.duration {
                finished = true
                view.isPaused = true
                onFinished()
            }
        }
    }
}

/// Matches `DustUniforms` in DustDelete.metal field for field (56 bytes).
private struct DustUniforms {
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
