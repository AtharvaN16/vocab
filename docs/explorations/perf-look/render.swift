import SwiftUI
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let tmp = URL(fileURLWithPath: CommandLine.arguments[2])
let only = Set(CommandLine.arguments.dropFirst(3))
let vid = out.appendingPathComponent("vid")
let fps = 60.0

func g(_ w: CGFloat) -> Color { Color(white: w) }
let page = g(0.06), ink = g(0.88), ink3 = g(0.56)
let screen = CGSize(width: 375, height: 812)
let card = CGRect(x: 25, y: 150, width: 325, height: 457)
let grain: NSImage = {
    let i = NSImage(contentsOf: out.appendingPathComponent("grain-dark.png"))!
    i.size = NSSize(width: 128, height: 128)
    return i
}()

func smooth(_ x: Double) -> Double { let t = min(1, max(0, x)); return t * t * (3 - 2 * t) }
func flat(_ t: Double, _ d: Double) -> Double {
    guard t > 0 else { return 0 }
    let w = 2 * Double.pi / d
    return 1 - (1 + w * t) * exp(-w * t)
}
func bezier(_ x1: Double, _ y1: Double, _ x2: Double, _ y2: Double, _ x: Double) -> Double {
    let x = min(1, max(0, x))
    func cx(_ t: Double) -> Double { 3 * (1 - t) * (1 - t) * t * x1 + 3 * (1 - t) * t * t * x2 + t * t * t }
    func cy(_ t: Double) -> Double { 3 * (1 - t) * (1 - t) * t * y1 + 3 * (1 - t) * t * t * y2 + t * t * t }
    var lo = 0.0, hi = 1.0
    for _ in 0..<40 { let m = (lo + hi) / 2; if cx(m) < x { lo = m } else { hi = m } }
    return cy((lo + hi) / 2)
}
func strongOut(_ x: Double) -> Double { bezier(0.23, 1, 0.32, 1, x) }

@MainActor func png(_ view: some View, _ size: CGSize) -> CGImage {
    let r = ImageRenderer(content: view.frame(width: size.width, height: size.height).environment(\.colorScheme, .dark))
    r.scale = 2
    return r.cgImage!
}

func save(_ cg: CGImage, _ url: URL) {
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

@MainActor func film(_ name: String, _ variant: String, size: CGSize, duration: Double, still: Double,
                     _ frame: @escaping (Double) -> AnyView) {
    let dir = tmp.appendingPathComponent("\(name)-\(variant)")
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let n = Int((duration * fps).rounded())
    for i in 0...n {
        let t = Double(i) / fps
        save(png(frame(t), size), dir.appendingPathComponent(String(format: "f%04d.png", i)))
    }
    save(png(frame(still), size), vid.appendingPathComponent("\(name)-\(variant).png"))
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
    p.arguments = ["-y", "-loglevel", "error", "-framerate", "60", "-i", dir.appendingPathComponent("f%04d.png").path,
                   "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "12", "-preset", "slow", "-movflags", "+faststart",
                   vid.appendingPathComponent("\(name)-\(variant).mp4").path]
    try! p.run(); p.waitUntilExit()
    try? FileManager.default.removeItem(at: dir)
    print("filmed \(name)-\(variant) \(n + 1) frames")
}

struct Grain: View {
    var body: some View { Image(nsImage: grain).resizable(resizingMode: .tile) }
}

struct LightPool: View {
    var body: some View {
        let cx = -0.3, cy = -0.3
        let falloff: [(Double, Double)] = stride(from: 0.0, through: 1.0, by: 0.125).map { t in
            let s = 1 - t
            return (t, s * s * (3 - 2 * s))
        }
        let stops = falloff.map { Gradient.Stop(color: .white.opacity(0.05 * $0.1), location: $0.0) }
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, radius = 0.95 * hypot(w, h)
            RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: w / 2, y: h / 2)
                .offset(x: cx * w, y: cy * h)
        }
        .overlay {
            let len = max(hypot(cx, cy), 0.001)
            let from = UnitPoint(x: 0.5 + cx / len * 0.5, y: 0.5 + cy / len * 0.5)
            let to = UnitPoint(x: 0.5 - cx / len * 0.5, y: 0.5 - cy / len * 0.5)
            RoundedRectangle(cornerRadius: 28, style: .continuous).strokeBorder(
                LinearGradient(stops: [.init(color: .white.opacity(0.08), location: 0),
                                       .init(color: .white.opacity(0), location: 0.4)],
                               startPoint: from, endPoint: to),
                lineWidth: 1)
        }
    }
}

struct DeckCard: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            Grain()
            LightPool()
            VStack(alignment: .leading, spacing: 14) {
                Text("Ephemeral").font(.system(size: 44, weight: .heavy)).tracking(-1.1).foregroundStyle(ink)
                    .padding(.bottom, 6)
                Text("Lasting for a very short time.").font(.system(size: 30, weight: .semibold)).tracking(-0.3)
                    .foregroundStyle(ink3)
            }
            .padding(32)
        }
        .frame(width: card.width, height: card.height, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }
}

struct DeckPage: View {
    var body: some View {
        ZStack(alignment: .topLeading) {
            page
            DeckCard().offset(x: card.minX, y: card.minY)
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }
}

let answer = "Ephemeral describes something that lasts a very short time, like a soap bubble, a summer shower or a mood that passes before you can name it."

struct WordLayers: TextRenderer {
    var elapsed: Double
    var words: [Int]
    var blur = true
    var displayPadding: EdgeInsets { EdgeInsets(top: 6, leading: 0, bottom: 12, trailing: 0) }

    func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
        var groups: [(word: Int, first: Int, glyphs: [Text.Layout.RunSlice])] = []
        var index = 0
        for line in layout {
            for run in line {
                for glyph in run {
                    let w = words.isEmpty ? 0 : words[min(index, words.count - 1)]
                    if let last = groups.last, last.word == w { groups[groups.count - 1].glyphs.append(glyph) }
                    else { groups.append((w, index, [glyph])) }
                    index += 1
                }
            }
        }
        for group in groups {
            let p = progress(group.first)
            guard p > 0 else { continue }
            var c = ctx
            if p < 1 {
                c.opacity = p
                c.translateBy(x: 0, y: (1 - p) * 6)
                if blur {
                    c.addFilter(.blur(radius: (1 - p) * 5))
                    c.drawLayer { l in for glyph in group.glyphs { l.draw(glyph) } }
                    continue
                }
            }
            for glyph in group.glyphs { c.draw(glyph) }
        }
    }

    private func progress(_ i: Int) -> Double {
        let word = words.isEmpty ? 0 : words[min(i, words.count - 1)]
        let t = min(max((elapsed - Double(word) * WordHighlight.step) / WordHighlight.duration, 0), 1)
        return 1 - pow(1 - t, 3)
    }
}

struct Writing: View {
    let elapsed: Double
    let variant: String
    var body: some View {
        let words = WordHighlight.wordMap(answer)
        let text = Text(answer).font(.system(size: 22, weight: .medium)).tracking(-0.3)
        ZStack(alignment: .topLeading) {
            page
            Group {
                switch variant {
                case "today": text.textRenderer(WordHighlight(fill: .clear, elapsed: elapsed, words: words))
                case "proposal": text.textRenderer(WordLayers(elapsed: elapsed, words: words))
                default: text.textRenderer(WordLayers(elapsed: elapsed, words: words, blur: false))
                }
            }
            .lineSpacing(2)
            .foregroundStyle(ink)
            .frame(width: 327, alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .offset(x: 24, y: 28)
        }
    }
}

struct Fog: View {
    let p: Double
    let radius: Double
    var body: some View {
        ZStack(alignment: .topLeading) {
            DeckPage().blur(radius: radius)
            page.opacity(0.7 * p)
        }
        .background(page)
        .clipped()
    }
}

func fogP(_ t: Double) -> (p: Double, held: Bool, released: Double?) {
    let grab = 0.25, let1 = 0.95, release = 1.2
    if t < grab { return (1, false, nil) }
    if t < let1 { return (1 - 0.75 * smooth((t - grab) / (let1 - grab)), true, nil) }
    if t < release { return (0.25, true, nil) }
    return (0.25 * (1 - flat(t - release, 0.3)), false, (t - release))
}

struct RimToday: View {
    let reach: Double
    var body: some View { RimLayer(reach: reach, analytic: nil) }
}

let rimH: CGFloat = 812
let rimPalette = (hi: (0xE0, 0xDB, 0xF0), mid: (0xA8, 0x9A, 0xCC), low: (0x86, 0x77, 0xB4))
func tone(_ c: (Int, Int, Int)) -> (Double, Double, Double) { (Double(c.0) / 255, Double(c.1) / 255, Double(c.2) / 255) }
func mixT(_ a: (Double, Double, Double), _ b: (Double, Double, Double), _ t: Double) -> (Double, Double, Double) {
    (a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
}
func color(_ c: (Double, Double, Double)) -> Color { Color(red: c.0, green: c.1, blue: c.2) }

struct RimLayer: View {
    let reach: Double
    let analytic: CGImage?
    var body: some View {
        let radius: CGFloat = 39, drop: CGFloat = 170, top = 1.0, side = 1.0
        let h = rimH
        let at = { (y: CGFloat) in Double(min(1, max(0, y / h))) }
        let fade: [Gradient.Stop] = [
            (0, top), (radius * 0.9, (top + side) / 2), (radius + drop * 0.3, side),
            (radius + drop * 0.55, 0.6 * side), (radius + drop * 0.8, 0.18 * side), (radius + drop, 0)
        ].map { .init(color: .black.opacity($0.1), location: at($0.0)) }
        let ring = 70 + 490 * reach
        let path = RimPath(radius: radius, drop: drop)
        let hi = tone(rimPalette.hi), mid = tone(rimPalette.mid), low = tone(rimPalette.low)
        ZStack(alignment: .top) {
            page
            ZStack(alignment: .top) {
                Rectangle()
                    .fill(LinearGradient(stops: (0...10).map { i in
                        let t = Double(i) / 10
                        let shade = t < 0.4 ? mixT(hi, mid, t / 0.4) : mixT(mid, low, (t - 0.4) / 0.6)
                        return .init(color: color(shade).opacity(0.5 * (1 - smooth(t))), location: t)
                    }, startPoint: .top, endPoint: .bottom))
                    .frame(height: 120)
                if let analytic {
                    Image(decorative: analytic, scale: 2).resizable().frame(width: screen.width, height: rimH)
                } else {
                    path.stroke(color(low).opacity(0.3), lineWidth: 64).blur(radius: 30)
                    path.stroke(color(mid).opacity(0.28), lineWidth: 34).blur(radius: 16)
                    path.stroke(color(hi).opacity(0.2), lineWidth: 14).blur(radius: 8)
                }
            }
            .frame(width: screen.width, height: rimH, alignment: .top)
            .mask {
                LinearGradient(stops: fade, startPoint: .top, endPoint: .bottom)
                    .mask {
                        RadialGradient(stops: [.init(color: .black, location: 0),
                                               .init(color: .black, location: max(0, (ring - 140) / ring)),
                                               .init(color: .clear, location: 1)],
                                       center: UnitPoint(x: 0.5, y: 15 / h), startRadius: 0, endRadius: ring)
                    }
            }
            .drawingGroup()
        }
        .frame(width: screen.width, height: 360, alignment: .top)
        .clipped()
    }
}

func erf(_ x: Double) -> Double { Foundation.erf(x) }

func rimGlow(sigmaK: Double) -> CGImage {
    let W = Int(screen.width * 2), H = Int(rimH * 2)
    var px = [UInt8](repeating: 0, count: W * H * 4)
    let r = 39.0, drop = 170.0, e = 1.5, w = Double(screen.width)
    let strokes: [(c: (Double, Double, Double), op: Double, width: Double, blur: Double)] = [
        (tone(rimPalette.low), 0.3, 64, 30), (tone(rimPalette.mid), 0.28, 34, 16), (tone(rimPalette.hi), 0.2, 14, 8)
    ]
    let end = r + drop
    for j in 0..<H {
        let y = (Double(j) + 0.5) / 2
        if y > end + 120 { continue }
        for i in 0..<W {
            let x = (Double(i) + 0.5) / 2
            var d = Double.infinity, onSide = false
            if y >= r { d = min(d, abs(x - e)); d = min(d, abs(x - (w - e))); onSide = true }
            if x >= r && x <= w - r { let dt = abs(y - e); if dt < d { d = dt; onSide = false } }
            for c in [r, w - r] {
                let dx = x - c, dy = y - r
                let inQuad = dy <= 0 && (c == r ? dx <= 0 : dx >= 0)
                if inQuad { let da = abs(hypot(dx, dy) - (r - e)); if da < d { d = da; onSide = false } }
            }
            if y < r && x < r && !(x - r <= 0 && y - r <= 0) { }
            var R = 0.0, G = 0.0, B = 0.0, A = 0.0
            for s in strokes {
                let sg = max(0.5, sigmaK * s.blur)
                let hw = s.width / 2
                var I = 0.5 * (erf((hw - d) / (sg * 2.0.squareRoot())) + erf((hw + d) / (sg * 2.0.squareRoot())))
                if onSide { I *= 0.5 * (1 + erf((end - y) / (sg * 2.0.squareRoot()))) }
                let a = s.op * I
                R = s.c.0 * a + R * (1 - a); G = s.c.1 * a + G * (1 - a); B = s.c.2 * a + B * (1 - a); A = a + A * (1 - a)
            }
            let k = (j * W + i) * 4
            px[k] = UInt8(min(255, R * 255).rounded()); px[k + 1] = UInt8(min(255, G * 255).rounded())
            px[k + 2] = UInt8(min(255, B * 255).rounded()); px[k + 3] = UInt8(min(255, A * 255).rounded())
        }
    }
    let ctx = CGContext(data: &px, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    return ctx.makeImage()!
}

@MainActor func fitSigma() -> Double {
    func profile(_ v: some View) -> [Double] {
        let cg = png(ZStack { Color.black; v }, CGSize(width: 200, height: 40))
        let rep = NSBitmapImageRep(cgImage: cg)
        return (0..<400).map { Double(rep.colorAt(x: $0, y: 40)?.usingColorSpace(.sRGB)?.redComponent ?? 0) }
    }
    let ref = profile(Rectangle().fill(.white).frame(width: 34, height: 400).blur(radius: 16))
    var best = (k: 0.5, err: Double.infinity)
    for k in stride(from: 0.3, through: 2.0, by: 0.01) {
        let sg = 16 * k
        var err = 0.0
        for i in 0..<400 {
            let x = (Double(i) + 0.5) / 2 - 100
            let I = 0.5 * (erf((17 - x) / (sg * 2.0.squareRoot())) + erf((17 + x) / (sg * 2.0.squareRoot())))
            err += pow(I - ref[i], 2)
        }
        if err < best.err { best = (k, err) }
    }
    print("blur sigma = \(best.k) × radius, err \(best.err)")
    return best.k
}

struct IslandScene: View {
    let p: Double
    let shadow: Double
    var body: some View {
        let rest = CGRect(x: 127.5, y: 3, width: 120, height: 24)
        let open = CGRect(x: 8, y: 42, width: 359, height: 396.4)
        let w = rest.width + (open.width - rest.width) * p
        let h = rest.height + (open.height - rest.height) * p
        let midX = rest.midX + (open.midX - rest.midX) * p
        let top = rest.minY + (open.minY - rest.minY) * p
        let topR = min(12 + (32 - 12) * p, h / 2)
        let botR = min(12 + (32 - 12) * p, h / 2)
        let shape = UnevenRoundedRectangle(topLeadingRadius: topR, bottomLeadingRadius: botR,
                                           bottomTrailingRadius: botR, topTrailingRadius: topR, style: .continuous)
        ZStack(alignment: .topLeading) {
            DeckPage()
            shape.fill(.black)
                .frame(width: w, height: h)
                .background {
                    shape.fill(.black).shadow(color: .black.opacity(shadow), radius: 24, y: 8)
                }
                .compositingGroup()
                .position(x: midX, y: top + h / 2)
        }
        .frame(width: screen.width, height: 520, alignment: .topLeading)
        .clipped()
    }
}

let askLines = "Ephemeral comes from the Greek ephēmeros, “lasting only a day”. It suits things whose shortness is part of their beauty: a mayfly, a frost pattern, a chance meeting."

struct AskContent: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Where does it come from?").font(.system(size: 15, weight: .semibold)).foregroundStyle(ink3)
            Text(askLines).font(.system(size: 22, weight: .medium)).tracking(-0.3).lineSpacing(2).foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: 327, alignment: .leading)
        .padding(.horizontal, 24).padding(.top, 32)
    }
}

struct Keyboard: View {
    let q: Double
    let variant: String
    var body: some View {
        ZStack(alignment: .topLeading) {
            page
            if variant == "today" {
                AskContent().opacity(1 - 0.7 * q).blur(radius: 8 * q)
            } else {
                ZStack(alignment: .topLeading) {
                    AskContent().opacity(1 - q)
                    AskContent().blur(radius: 8).opacity(q)
                }
                .opacity(1 - 0.7 * q)
            }
        }
        .frame(width: screen.width, height: 300, alignment: .topLeading)
        .clipped()
    }
}

struct Ghost: View {
    let p: Double
    let variant: String
    var body: some View {
        let x = card.minX * p, y = card.minY * p
        let w = screen.width + (card.width - screen.width) * p
        let h = screen.height + (card.height - screen.height) * p
        let radius = 40 + (28 - 40) * p
        ZStack(alignment: .topLeading) {
            page
            Group {
                if variant == "today" {
                    ZStack(alignment: .topLeading) {
                        Grain()
                        LightPool().opacity(p)
                    }
                    .frame(width: w, height: h)
                } else {
                    ZStack(alignment: .topLeading) {
                        Grain().frame(width: screen.width, height: screen.height)
                        LightPool().frame(width: card.width, height: card.height)
                            .scaleEffect(w / card.width, anchor: .topLeading)
                            .opacity(p)
                    }
                    .frame(width: w, height: h, alignment: .topLeading)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: radius, style: .continuous))
            .offset(x: x, y: y)
        }
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
        .clipped()
    }
}

@MainActor func run() {
    try? FileManager.default.createDirectory(at: vid, withIntermediateDirectories: true)
    func want(_ s: String) -> Bool { only.isEmpty || only.contains(s) }

    if want("letters") {
        let words = WordHighlight.wordMap(answer)
        let total = Double(words.last ?? 0) * WordHighlight.step + WordHighlight.duration
        let size = CGSize(width: 375, height: 230)
        for v in ["today", "proposal", "noblur"] {
            film("letters", v, size: size, duration: total + 0.5, still: 0.62) { t in
                AnyView(Writing(elapsed: min(total, max(0, (t - 0.2))), variant: v))
            }
        }
    }
    if want("fog") {
        for v in ["today", "proposal"] {
            film("fog", v, size: screen, duration: 1.8, still: 0.8) { t in
                let s = fogP(t)
                let radius: Double
                if v == "today" { radius = 8 * s.p }
                else if let r = s.released { radius = 8 * (1 - flat(r, 0.3)) }
                else { radius = 8 }
                return AnyView(Fog(p: s.p, radius: radius))
            }
        }
    }
    if want("rim") {
        let k = fitSigma()
        let glow = rimGlow(sigmaK: k)
        for v in ["today", "proposal"] {
            film("rim", v, size: CGSize(width: 375, height: 360), duration: 1.0, still: 0.9) { t in
                let reach = 1 - pow(1 - min(1, max(0, (t - 0.1) / 0.6)), 3)
                return AnyView(RimLayer(reach: reach, analytic: v == "today" ? nil : glow))
            }
        }
    }
    if want("island") {
        for v in ["today", "proposal"] {
            film("island", v, size: CGSize(width: 375, height: 520), duration: 1.1, still: 0.25) { t in
                let p = flat(t - 0.1, 0.4)
                let shadow: Double
                if v == "today" { shadow = 0.18 * p }
                else {
                    let landAt = 0.1 + 0.4 * 0.62
                    shadow = 0.18 * strongOut((t - landAt) / 0.2)
                }
                return AnyView(IslandScene(p: p, shadow: shadow))
            }
        }
    }
    if want("keyboard") {
        for v in ["today", "proposal"] {
            film("keyboard", v, size: CGSize(width: 375, height: 300), duration: 0.9, still: 0.2) { t in
                AnyView(Keyboard(q: flat(t - 0.1, 0.35), variant: v))
            }
        }
    }
    if want("close") {
        for v in ["today", "proposal"] {
            film("close", v, size: screen, duration: 0.9, still: 0.25) { t in
                AnyView(Ghost(p: flat(t - 0.1, 0.4), variant: v))
            }
        }
    }
}

@main struct Main {
    static func main() { MainActor.assumeIsolated { run() } }
}
