struct Look {
    var cardW: CGFloat = 520
    var cardY: CGFloat = 40
    var lean: Double = 0
    var glowBase: Double = 0.80
    var glowHeight: Double = 0.5
    var glowBelow: Double = 0.6
    var glowAlpha: Double = 1
    var shadow: Double = 1
    var pal: (hi: UInt32, mid: UInt32, low: UInt32)? = nil
    var flip = false
    var halo = false
    var deck = false
    var rim = false
}

func neutral(_ light: Bool) -> (hi: UInt32, mid: UInt32, low: UInt32) { light ? (0xA9A6B2, 0x8E8B98, 0x8E8B98) : (0xE6E4EC, 0xB4B0BE, 0x8A8696) }
func motifHint(_ light: Bool) -> (hi: UInt32, mid: UInt32, low: UInt32) { light ? (0xC9A57A, 0xB88AA6, 0x7F8FC9) : (0xF0D9B8, 0xD9A9C6, 0x9AA8E6) }

struct CardOnGlow: View {
    let light: Bool; let look: Look
    var body: some View {
        let cw = look.cardW, ch = cw * 1.4
        let pal = look.pal ?? lilac(light)
        let band = horizon(w: 1024, h: 1024, base: 1024 * look.glowBase, height: 1024 * look.glowHeight, below: look.glowBelow,
                           alpha: look.glowAlpha, edge: 0, core: 0.25, scale: 2.4, light: light, pal: look.pal)
        let shape = RoundedRectangle(cornerRadius: 28 / 343 * cw, style: .continuous)
        ZStack {
            page(light)
            if look.halo {
                shape.fill(RadialGradient(colors: [col(pal.hi), col(pal.mid), col(pal.low)], center: .center, startRadius: 0, endRadius: ch * 0.6))
                    .frame(width: cw * 1.32, height: ch * 1.24).blur(radius: 70).opacity(light ? 0.75 : 0.85).offset(y: look.cardY)
            } else {
                Image(decorative: band, scale: 1).resizable().frame(width: N, height: N)
                    .scaleEffect(x: 1, y: look.flip ? -1 : 1)
            }
            shape.fill(col(pal.mid)).frame(width: cw, height: ch).blur(radius: 70)
                .opacity((light ? 0.55 : 0.6) * look.shadow).offset(y: look.cardY)
            if look.deck {
                Card(light: light, w: cw, h: ch)
                    .overlay(shape.fill(Color.black.opacity(light ? 0.05 : 0.12)))
                    .rotationEffect(.degrees(7), anchor: .bottom).offset(x: 10, y: look.cardY - 18)
            }
            Card(light: light, w: cw, h: ch)
                .overlay {
                    if look.rim {
                        LinearGradient(stops: [.init(color: col(pal.hi).opacity(0), location: 0.55),
                                               .init(color: col(pal.hi).opacity(light ? 0.35 : 0.28), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .blendMode(light ? .multiply : .screen).clipShape(shape)
                    }
                }
                .rotationEffect(.degrees(look.lean)).offset(y: look.cardY)
        }
        .frame(width: N, height: N).clipShape(tile)
    }
}

let looks: [(String, Look)] = [
    ("today", Look()),
    ("lean", Look(lean: -4)),
    ("deck", Look(cardW: 490, cardY: 58, deck: true)),
    ("low", Look(cardW: 480, cardY: -10, glowBase: 0.95, glowHeight: 0.62, glowBelow: 0.4)),
    ("halo", Look(cardY: 0, shadow: 0.4, halo: true)),
    ("top", Look(cardY: -40, flip: true)),
    ("big", Look(cardW: 600, cardY: 30, glowHeight: 0.42)),
    ("rim", Look(rim: true)),
    ("neutral", Look(pal: nil)),
    ("colours", Look(pal: nil)),
]

let out = CommandLine.arguments[1]
MainActor.assumeIsolated {
    @MainActor func save<V: View>(_ v: V, _ name: String) {
        let r = ImageRenderer(content: v); r.scale = 1
        let rep = NSBitmapImageRep(cgImage: r.cgImage!)
        try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(out)/\(name).png"))
    }
    for light in [false, true] {
        let t = light ? "light" : "dark"
        for (k, l0) in looks {
            var l = l0
            if k == "neutral" { l.pal = neutral(light) }
            if k == "colours" { l.pal = motifHint(light) }
            save(CardOnGlow(light: light, look: l), "icon-card-\(k)-\(t)")
        }
    }
}
print("ok")
