let CW: CGFloat = 520, CH: CGFloat = 728

struct GlowBand: View {
    let light: Bool; let pal: (hi: UInt32, mid: UInt32, low: UInt32)?
    var body: some View {
        let band = horizon(w: 1024, h: 1024, base: 1024 * 0.80, height: 1024 * 0.5, below: 0.6, alpha: 1, edge: 0, core: 0.25, scale: 2.4, light: light, pal: pal)
        Image(decorative: band, scale: 1).resizable().frame(width: N, height: N)
    }
}

struct GlowAround: View {
    let light: Bool; let pal: (hi: UInt32, mid: UInt32, low: UInt32)
    var body: some View {
        RoundedRectangle(cornerRadius: 28 / 343 * CW, style: .continuous)
            .fill(RadialGradient(colors: [col(pal.hi), col(pal.mid), col(pal.low)], center: .center, startRadius: 0, endRadius: CH * 0.6))
            .frame(width: CW * 1.32, height: CH * 1.24).blur(radius: 70).opacity(light ? 0.75 : 0.85)
            .frame(width: N, height: N)
    }
}

struct Shadow: View {
    let light: Bool; let pal: (hi: UInt32, mid: UInt32, low: UInt32)
    var body: some View {
        RoundedRectangle(cornerRadius: 60, style: .continuous).fill(col(pal.mid))
            .frame(width: CW, height: CH).blur(radius: 70).opacity(light ? 0.55 : 0.6)
            .frame(width: N, height: N)
    }
}

struct Motifs: View {
    let light: Bool; let layout: String
    var body: some View {
        let ink = Color(white: light ? 0.07 : 0.96)
        func m(_ k: Kind, _ size: CGFloat) -> some View {
            Ghost(kind: k).fill(ink).frame(width: 48, height: 48).scaleEffect(size / 48).frame(width: size, height: size)
        }
        return ZStack {
            switch layout {
            case "corner":
                m(.favorites, 70).position(x: CW - 34 - 35, y: CH - 34 - 35)
            case "row":
                HStack(spacing: 34) { m(.definitions, 62); m(.examples, 62); m(.synonyms, 62); m(.antonyms, 62) }
                    .position(x: CW / 2, y: CH - 92)
            case "grid":
                VStack(spacing: 40) {
                    HStack(spacing: 40) { m(.definitions, 120); m(.examples, 120) }
                    HStack(spacing: 40) { m(.synonyms, 120); m(.antonyms, 120) }
                }
                .position(x: CW / 2, y: CH / 2)
            case "rune":
                Hagall().stroke(ink, style: StrokeStyle(lineWidth: 250 * 0.085, lineCap: .round))
                    .frame(width: 250, height: 250).position(x: CW / 2, y: CH / 2)
            default:
                m(.definitions, 230).position(x: CW / 2, y: CH / 2)
            }
        }
        .frame(width: CW, height: CH)
    }
}

func neutral(_ light: Bool) -> (hi: UInt32, mid: UInt32, low: UInt32) { light ? (0xA9A6B2, 0x8E8B98, 0x8E8B98) : (0xE6E4EC, 0xB4B0BE, 0x8A8696) }

let out = CommandLine.arguments[1]
MainActor.assumeIsolated {
    @MainActor func save<V: View>(_ v: V, _ name: String) {
        let r = ImageRenderer(content: v); r.scale = 1; r.isOpaque = false
        let rep = NSBitmapImageRep(cgImage: r.cgImage!)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
    }
    for light in [false, true] {
        let t = light ? "light" : "dark"
        for (pn, pal) in [("lilac", lilac(light)), ("neutral", neutral(light))] {
            save(GlowBand(light: light, pal: pal), "glow-band-\(pn)-\(t)")
            save(GlowAround(light: light, pal: pal), "glow-around-\(pn)-\(t)")
            save(Shadow(light: light, pal: pal), "shadow-\(pn)-\(t)")
        }
        save(Card(light: light, w: CW, h: CH), "card-\(t)")
        for l in ["corner", "row", "grid", "centre", "rune"] { save(Motifs(light: light, layout: l), "motifs-\(l)-\(t)") }
    }
}
print("ok")
