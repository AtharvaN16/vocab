struct Tweak {
    var lean: Double = 7
    var runeScale: CGFloat = 1.4
    var runeAlpha: Double = 0.14
    var runeWidth: CGFloat = 1
    var deboss = false
    var rim = false
    var lift = false
    var depth = false
    var grow: CGFloat = 1
}

struct RuneMark: View {
    let light: Bool; let t: Tweak
    var body: some View {
        let w = 250 * 0.085 * t.runeWidth
        let st = StrokeStyle(lineWidth: w, lineCap: .round)
        ZStack {
            if t.deboss {
                Hagall().stroke(Color.white.opacity(light ? 0.6 : 0.16), style: st).offset(y: 2.5)
                Hagall().stroke(Color.black.opacity(light ? 0.16 : 0.55), style: st).offset(y: -1)
                Hagall().stroke(Color(white: light ? 0.86 : 0.085), style: st)
            } else {
                Hagall().stroke(Color(white: light ? 0.07 : 0.96).opacity(t.runeAlpha), style: st)
            }
        }
        .frame(width: 250, height: 250)
        .scaleEffect(t.runeScale)
    }
}

struct TunedIcon: View {
    let light: Bool; let t: Tweak
    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 28 / 343 * CW, style: .continuous)
        let p = lilac(light)
        ZStack {
            page(light)
            if t.lift {
                LinearGradient(stops: [.init(color: col(light ? 0xE9E6F2 : 0x15111F), location: 0), .init(color: page(light), location: 0.6)],
                               startPoint: .top, endPoint: .bottom)
            }
            GlowBand(light: light, pal: p)
            ZStack {
                if t.depth {
                    shape.fill(Color.black.opacity(light ? 0.25 : 0.7)).frame(width: CW, height: CH)
                        .blur(radius: 26).offset(x: 10, y: 26)
                }
                Shadow(light: light, pal: p)
                ZStack {
                    Card(light: light, w: CW, h: CH)
                    RuneMark(light: light, t: t).frame(width: CW, height: CH).clipShape(shape)
                    if t.rim {
                        LinearGradient(stops: [.init(color: col(p.hi).opacity(0), location: 0.62), .init(color: col(p.hi).opacity(light ? 0.22 : 0.2), location: 1)],
                                       startPoint: .top, endPoint: .bottom)
                            .blendMode(light ? .multiply : .screen).clipShape(shape)
                        shape.strokeBorder(LinearGradient(stops: [.init(color: col(p.hi).opacity(0), location: 0.7), .init(color: col(p.hi).opacity(light ? 0.3 : 0.38), location: 1)],
                                                          startPoint: .top, endPoint: .bottom), lineWidth: 3.5)
                    }
                }
                .frame(width: CW, height: CH)
            }
            .frame(width: N, height: N)
            .rotationEffect(.degrees(t.lean))
            .scaleEffect(t.grow)
            .offset(y: 40 * t.grow - (t.grow - 1) * 60)
        }
        .frame(width: N, height: N)
    }
}

let tweaks: [(String, Tweak)] = [
    ("base", Tweak()),
    ("bold", Tweak(runeAlpha: 0.2, runeWidth: 1.6)),
    ("deboss", Tweak(runeWidth: 1.3, deboss: true)),
    ("rim", Tweak(rim: true)),
    ("lift", Tweak(lift: true)),
    ("depth", Tweak(depth: true)),
    ("grow", Tweak(grow: 1.14)),
    ("all", Tweak(runeAlpha: 0.2, runeWidth: 1.6, rim: true, lift: true, depth: true, grow: 1.08)),
]

let out = CommandLine.arguments[1]
MainActor.assumeIsolated {
    for light in [false, true] {
        for (k, t) in tweaks {
            let r = ImageRenderer(content: TunedIcon(light: light, t: t)); r.scale = 1; r.isOpaque = true
            try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
                .write(to: URL(fileURLWithPath: "\(out)/improve-\(k)-\(light ? "light" : "dark").png"))
        }
    }
}
print("ok")
