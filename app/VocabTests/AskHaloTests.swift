import SwiftUI
import Testing
@testable import Vocab

@MainActor
struct AskHaloTests {
    private let size = CGSize(width: 375, height: 812)
    private let span: ClosedRange<CGFloat> = 24...351

    private func halo(edge: CGFloat) throws -> [UInt8] {
        let glow = Theme.aiGlowHex
        let tone = { (hex: UInt32) in
            Shader.Argument.float3(Double(hex >> 16 & 0xFF) / 255, Double(hex >> 8 & 0xFF) / 255, Double(hex & 0xFF) / 255)
        }
        let view = Rectangle().fill(.white).frame(width: size.width, height: size.height)
            .colorEffect(ShaderLibrary.askHalo(
                .float2((span.lowerBound + span.upperBound) / 2, (span.upperBound - span.lowerBound) / 2),
                .float(edge), .float(300), .float(28), .float(1), tone(glow.hi), tone(glow.mid), tone(glow.low),
                .float(0), .float(size.width), .float(1), .float2(size.width / 2, 15), .float(1400)))
        let image = try #require(ImageRenderer(content: view).cgImage)
        var out = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let context = CGContext(data: &out, width: image.width, height: image.height, bitsPerComponent: 8,
                                bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        context?.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return out
    }

    @Test(arguments: [CGFloat(120), 300, 558, 700])
    func theLightHasNoLineAtTheSidesOfTheCard(edge: CGFloat) throws {
        let pixels = try halo(edge: edge)
        #expect(pixels.contains { $0 > 100 })
        for y in stride(from: 0, to: Int(edge) - 30, by: 10) {
            for side in [Int(span.lowerBound), Int(span.upperBound)] {
                for channel in 0..<4 {
                    let at = { (x: Int) in Int(pixels[(y * Int(size.width) + x) * 4 + channel]) }
                    let step = abs(at(side) - at(side - 1))
                    #expect(step <= 2, "y \(y), x \(side), channel \(channel)")
                }
            }
        }
    }
}
