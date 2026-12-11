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
    var tones = HorizonTones.ai(light: false)

    func shader(size: CGSize) -> Shader {
        ShaderLibrary.horizonGlow(
            .float2(size), .float(base), .float(height), .float(below),
            .float(flow), .float(sway), .float(alpha),
            .float(edge), .float(core), .float(scale),
            .color(tones.deep), .color(tones.rose), .color(tones.peach), .color(tones.core))
    }

    static func precompile() async {
        let band = HorizonBand(base: 0, height: 1, below: 1, alpha: 0, scale: 1)
        _ = try? await band.shader(size: CGSize(width: 1, height: 1)).compile(as: .colorEffect)
    }
}

nonisolated struct HorizonTones: Sendable {
    let deep: Color
    let rose: Color
    let peach: Color
    let core: Color

    static func ai(light: Bool) -> HorizonTones {
        let p = Theme.aiGlow(light: light)
        return HorizonTones(deep: p.low, rose: p.mid, peach: p.hi, core: p.hi)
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
