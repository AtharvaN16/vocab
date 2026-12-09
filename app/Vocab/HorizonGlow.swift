import SwiftUI

nonisolated struct HorizonBand: Sendable {
    var base: Double
    var height: Double
    var below: Double
    var flow = 0.0
    var sway = 0.0
    var alpha: Double
    var edge = 0.0
    var core = 0.0
    var scale: Double

    static let deep = Color(red: 0x6c / 255, green: 0x34 / 255, blue: 0xae / 255)
    static let rose = Color(red: 0xdd / 255, green: 0x89 / 255, blue: 0xbc / 255)
    static let peach = Color(red: 0xe6 / 255, green: 0xa9 / 255, blue: 0x89 / 255)
    static let core = Color(red: 0xfb / 255, green: 0xe3 / 255, blue: 0xee / 255)

    func shader(size: CGSize) -> Shader {
        ShaderLibrary.horizonGlow(
            .float2(size), .float(base), .float(height), .float(below),
            .float(flow), .float(sway), .float(alpha),
            .float(edge), .float(core), .float(scale),
            .color(Self.deep), .color(Self.rose), .color(Self.peach), .color(Self.core))
    }

    static func precompile() async {
        let band = HorizonBand(base: 0, height: 1, below: 1, alpha: 0, scale: 1)
        _ = try? await band.shader(size: CGSize(width: 1, height: 1)).compile(as: .colorEffect)
    }
}

struct HorizonGlowLayer: View {
    let band: (CGSize) -> HorizonBand

    var body: some View {
        GeometryReader { geo in
            let band = band(geo.size)
            Rectangle()
                .visualEffect { content, proxy in
                    content.colorEffect(band.shader(size: proxy.size))
                }
        }
        .allowsHitTesting(false)
    }
}
