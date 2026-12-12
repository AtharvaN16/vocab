import SwiftUI
import AppKit

let grainDir = "/Users/atharvanayak/Developer/Vocab_Model/app/Vocab/Assets.xcassets/CardGrain.imageset"
func rgb(_ v: UInt32) -> (Double, Double, Double) { (Double(v >> 16 & 255) / 255, Double(v >> 8 & 255) / 255, Double(v & 255) / 255) }
func col(_ v: UInt32) -> Color { let c = rgb(v); return Color(red: c.0, green: c.1, blue: c.2) }
func lilac(_ light: Bool) -> (hi: UInt32, mid: UInt32, low: UInt32) { light ? (0xA092C8, 0x8677B4, 0x8677B4) : (0xE0DBF0, 0xA89ACC, 0x8677B4) }

func hash(_ x: Double, _ y: Double) -> Double {
    func fr(_ v: Double) -> Double { v - floor(v) }
    var q = (fr(x * 0.1031), fr(y * 0.1030), fr(x * 0.0973))
    let d = q.0 * (q.1 + 33.33) + q.1 * (q.2 + 33.33) + q.2 * (q.0 + 33.33)
    q = (q.0 + d, q.1 + d, q.2 + d)
    return fr((q.0 + q.1) * q.2)
}
func mix3(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
    (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
}
func ring(_ u0: Double, _ a: (Double, Double, Double), _ b: (Double, Double, Double), _ c: (Double, Double, Double)) -> (Double, Double, Double) {
    let u = u0 - floor(u0), f = u * 4, i = floor(f), k = f - i, s = k * k * (3 - 2 * k)
    let from = i < 1 ? a : (i < 2 ? b : (i < 3 ? c : b))
    let to = i < 1 ? b : (i < 2 ? c : (i < 3 ? b : a))
    return mix3(from, to, s)
}

func horizon(w: Int, h: Int, base: Double, height: Double, below: Double, alpha: Double, edge: Double, core: Double, scale: Double, light: Bool) -> CGImage {
    let p = lilac(light), deep = rgb(p.low), rose = rgb(p.mid), peach = rgb(p.hi), coreC = rgb(p.hi)
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let W = Double(w)
    for y in 0..<h { for x in 0..<w {
        let X = Double(x) + 0.5, Y = Double(y) + 0.5
        let xn = (X - W * 0.5) / (W * 0.5)
        let hgt = max(height * (1 - 0.2 * xn * xn), 1)
        let dy = base - Y
        let v = dy >= 0 ? dy / hgt : -dy / (hgt * below)
        let intensity = exp(-1.6 * v * v)
        var e = 0.0
        if edge > 0 { let span = 17 * scale * edge; let ve = dy >= 0 ? dy / span : -dy / (span * below); e = exp(-ve * ve) }
        var c = ring(X / W * 0.75, deep, rose, peach)
        c = mix3(c, coreC, min(max(e * 0.45 + core * 0.55, 0), 1))
        let px2 = floor(X * 2 / scale), py2 = floor(Y * 2 / scale)
        let h1 = hash(px2, py2), h2 = hash(px2 + 19.19, py2 + 19.19)
        let g = h1 >= 0.5 ? 1.0 : 0.0
        c = mix3(c, (g, g, g), 0.07 * (0.16 + 0.84 * h2))
        let a = min(max(intensity * 0.92 * alpha, 0), 1)
        let i = (y * w + x) * 4
        px[i] = UInt8(c.0 * a * 255); px[i + 1] = UInt8(c.1 * a * 255); px[i + 2] = UInt8(c.2 * a * 255); px[i + 3] = UInt8(a * 255)
    } }
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return ctx.makeImage()!
}

struct Hagall: Shape {
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 64, cx = r.midX, cy = r.midY
        var p = Path()
        p.move(to: CGPoint(x: cx, y: cy - 32 * s)); p.addLine(to: CGPoint(x: cx, y: cy + 32 * s))
        p.move(to: CGPoint(x: cx - 20 * s, y: cy - 20 * s)); p.addLine(to: CGPoint(x: cx + 20 * s, y: cy + 20 * s))
        p.move(to: CGPoint(x: cx + 20 * s, y: cy - 20 * s)); p.addLine(to: CGPoint(x: cx - 20 * s, y: cy + 20 * s))
        return p
    }
}

struct Card: View {
    let light: Bool; let w: CGFloat; let h: CGFloat
    var radius: CGFloat { 28 / 343 * w }
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        let grain = NSImage(contentsOfFile: "\(grainDir)/\(light ? "light" : "dark").png")!
        let peak = light ? 0.22 : 0.05
        let stops = stride(from: 0.0, through: 1.0, by: 0.125).map { t -> Gradient.Stop in
            let s = 1 - t; return .init(color: .white.opacity(peak * s * s * (3 - 2 * s)), location: t) }
        let rr = 0.95 * hypot(w, h)
        ZStack {
            Color(white: light ? 0.894 : 0.11)
            Image(nsImage: grain).resizable(resizingMode: .tile)
                .scaleEffect(w / 343 * 1, anchor: .topLeading)
                .frame(width: w, height: h, alignment: .topLeading)
            RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: rr)
                .frame(width: rr * 2, height: rr * 2)
                .offset(x: -0.3 * w, y: -0.3 * h)
                .frame(width: w, height: h)
        }
        .frame(width: w, height: h)
        .clipShape(shape)
        .overlay {
            shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(light ? 0.28 : 0.08), location: 0),
                                                      .init(color: .white.opacity(0), location: 0.4)],
                                              startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1 * w / 343 * 2)
        }
    }
}

struct Rune: View {
    let light: Bool; let size: CGFloat; var glow = true; var inkColor: Color? = nil
    var body: some View {
        let ink = inkColor ?? (light ? Color(white: 0.07) : Color(white: 0.96))
        let lw = size * 0.085
        ZStack {
            if glow {
                Hagall().stroke(col(lilac(light).mid), style: StrokeStyle(lineWidth: lw * 2.2, lineCap: .round))
                    .blur(radius: size * 0.09).opacity(light ? 0.7 : 0.9)
            }
            Hagall().stroke(ink, style: StrokeStyle(lineWidth: lw, lineCap: .round))
        }
        .frame(width: size, height: size).opacity(noRune ? 0 : 1)
    }
}

let noRune = ProcessInfo.processInfo.environment["NORUNE"] != nil
let N: CGFloat = 1024
let tile = RoundedRectangle(cornerRadius: N * 0.2237, style: .continuous)
func page(_ light: Bool) -> Color { light ? Color(white: 0.965) : .black }

struct HaloCard: View {
    let light: Bool
    var body: some View {
        let cw: CGFloat = 520, ch: CGFloat = 520 * 1.4
        let band = horizon(w: 1024, h: 1024, base: 1024 * 0.80, height: 1024 * 0.5, below: 0.6, alpha: 1, edge: 0, core: 0.25, scale: 2.4, light: light)
        ZStack {
            page(light)
            Image(decorative: band, scale: 1).resizable().frame(width: N, height: N)
            RoundedRectangle(cornerRadius: 60, style: .continuous).fill(col(lilac(light).mid))
                .frame(width: cw, height: ch).blur(radius: 70).opacity(light ? 0.55 : 0.6).offset(y: 40)
            Card(light: light, w: cw, h: ch).offset(y: 40)
            Rune(light: light, size: 250).offset(y: 40)
        }
        .frame(width: N, height: N).clipShape(tile)
    }
}

struct BandInCard: View {
    let light: Bool
    var body: some View {
        let cw: CGFloat = 600, ch: CGFloat = 600 * 1.4
        let band = horizon(w: Int(cw), h: Int(ch), base: Double(ch) * 1.0, height: Double(ch) * 0.62, below: 0.3, alpha: 1, edge: 0.9, core: 0.3, scale: 2.2, light: light)
        ZStack {
            page(light)
            ZStack {
                Card(light: light, w: cw, h: ch)
                Image(decorative: band, scale: 1).resizable().frame(width: cw, height: ch)
                    .clipShape(RoundedRectangle(cornerRadius: 28 / 343 * cw, style: .continuous))
                Rune(light: light, size: 260).offset(y: -40)
            }
            .offset(y: 30)
        }
        .frame(width: N, height: N).clipShape(tile)
    }
}

struct TileIsCard: View {
    let light: Bool
    var body: some View {
        let p = lilac(light)
        ZStack {
            Card(light: light, w: N, h: N)
            RadialGradient(stops: [.init(color: col(p.hi).opacity(light ? 0.85 : 0.95), location: 0),
                                   .init(color: col(p.mid).opacity(0.75), location: 0.35),
                                   .init(color: col(p.low).opacity(0.35), location: 0.65),
                                   .init(color: col(p.low).opacity(0), location: 1)],
                           center: .center, startRadius: 0, endRadius: 430)
                .blur(radius: 30)
                .blendMode(light ? .multiply : .screen)
            Rune(light: light, size: 380, glow: false, inkColor: light ? Color(white: 0.07) : .white)
        }
        .frame(width: N, height: N).clipShape(tile)
    }
}

struct AuraInCard: View {
    let light: Bool
    var body: some View {
        let cw: CGFloat = 560, ch: CGFloat = 560 * 1.4, p = lilac(light)
        let shape = RoundedRectangle(cornerRadius: 28 / 343 * cw, style: .continuous)
        ZStack {
            page(light)
            shape.fill(col(p.mid)).frame(width: cw, height: ch).blur(radius: 80).opacity(light ? 0.5 : 0.55)
            ZStack {
                Card(light: light, w: cw, h: ch)
                ZStack {
                    RadialGradient(stops: [.init(color: col(p.low).opacity(0), location: 0.55),
                                           .init(color: col(p.low).opacity(light ? 0.5 : 0.45), location: 1)],
                                   center: .center, startRadius: 0, endRadius: ch * 0.62)
                    RadialGradient(stops: [.init(color: col(p.hi), location: 0),
                                           .init(color: col(p.mid).opacity(0.85), location: 0.38),
                                           .init(color: col(p.low).opacity(0.4), location: 0.7),
                                           .init(color: col(p.low).opacity(0), location: 1)],
                                   center: .center, startRadius: 0, endRadius: cw * 0.62)
                        .blur(radius: 24)
                }
                .blendMode(light ? .multiply : .screen)
                .frame(width: cw, height: ch).clipShape(shape)
                Rune(light: light, size: 270, inkColor: light ? Color(white: 0.07) : .white)
            }
        }
        .frame(width: N, height: N).clipShape(tile)
    }
}

let out = CommandLine.arguments[1]
MainActor.assumeIsolated {
    @MainActor func save<V: View>(_ v: V, _ name: String) {
        let r = ImageRenderer(content: v); r.scale = 1
        let rep = NSBitmapImageRep(cgImage: r.cgImage!)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name)\(noRune ? "-norune" : "").png"))
    }
    for light in [false, true] {
        let t = light ? "light" : "dark"
        save(HaloCard(light: light), "aura-card-halo-\(t)")
        save(BandInCard(light: light), "aura-card-band-\(t)")
        save(TileIsCard(light: light), "aura-card-tile-\(t)")
        save(AuraInCard(light: light), "aura-card-inside-\(t)")
    }
}
print("ok")