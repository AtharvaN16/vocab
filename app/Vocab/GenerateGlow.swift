import SwiftUI

struct GenerateGlowRun: Equatable {
    var started: Date
    var ended: Date?
    var failed = false
}

struct GenerateGlow: View {
    let run: GenerateGlowRun
    let anchor: CGRect

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme
    @State private var canvas: CGRect = .zero
    @State private var shown = false

    var body: some View {
        Group {
            if reduceMotion {
                HorizonGlowLayer { size in still(size: size) }
                    .opacity(shown ? 1 : 0)
            } else {
                TimelineView(.animation) { ctx in
                    HorizonGlowLayer { size in band(size: size, now: ctx.date) }
                }
            }
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { canvas = $0 }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await HorizonBand.precompile() }
        .onAppear { withAnimation(.strongEaseOut(0.3)) { shown = true } }
        .onChange(of: run.ended) { _, ended in
            if ended != nil { withAnimation(.strongEaseOut(0.25)) { shown = false } }
        }
    }

    private var card: CGRect {
        CGRect(x: anchor.minX - canvas.minX + 16, y: anchor.minY - canvas.minY,
               width: anchor.width - 40, height: anchor.height)
    }

    private var tones: HorizonTones { .askPurple(light: scheme == .light) }

    private func still(size: CGSize) -> HorizonBand {
        let k = size.width / 375
        return HorizonBand(base: card.maxY - 30, height: 210 * k, below: 1.45, alpha: 1, scale: k, tones: tones)
    }

    private func band(size: CGSize, now: Date) -> HorizonBand {
        let card = card
        let k = size.width / 375
        let t = now.timeIntervalSince(run.started)
        let x = clamp((t - 0.05) / 1.1)
        let entry = x * x * (3 - 2 * x)
        var band = HorizonBand(base: card.maxY - 30 + (1 - entry) * 90, height: 210 * k, below: 1.45,
                               sway: sin(t * 1.05) * 70 * k, alpha: entry, scale: k, tones: tones)
        guard let ended = run.ended else { return band }
        let s = now.timeIntervalSince(ended)
        if run.failed {
            let fade = pow(1 - clamp(s / 0.35), 1.4)
            let sink: Double = UnitCurve.strongEaseOut.value(at: clamp(s / 0.35)) * 60
            band.base += sink
            band.alpha = entry * fade
            return band
        }
        let kk = UnitCurve.strongEaseInOut.value(at: clamp(s / 0.55))
        band.base = Self.lerp(card.maxY - 30, card.minY - 60, kk)
        band.alpha = entry * pow(1 - clamp((s - 0.35) / 0.5), 1.4)
        band.sway *= 1 - kk
        band.height *= 1 + 0.3 * sin(.pi * clamp(s / 0.55))
        return band
    }

    private func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    private static func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }
}
