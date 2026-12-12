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
    var style = "grey"
}

struct RuneMark: View {
    let light: Bool; let t: Tweak
    var body: some View {
        let w = 250 * 0.085 * t.runeWidth
        let st = StrokeStyle(lineWidth: w, lineCap: .round)
        let p = lilac(light)
        let ink = Color(white: light ? 0.07 : 0.96)
        let sweep = { (a: Color, b: Color) in LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing) }
        ZStack {
            switch t.style {
            case "filled":
                Hagall().stroke(Color(white: light ? 0.62 : 0.36), style: StrokeStyle(lineWidth: w * 1.5, lineCap: .round))
            case "outline":
                Path(Hagall().path(in: CGRect(x: 0, y: 0, width: 250, height: 250)).cgPath.copy(strokingWithWidth: w * 1.5, lineCap: .round, lineJoin: .round, miterLimit: 4).normalized())
                    .stroke(ink.opacity(light ? 0.55 : 0.6), lineWidth: 7)
            case "pressed":
                Hagall().stroke(Color.white.opacity(light ? 0.6 : 0.16), style: st).offset(y: 2.5)
                Hagall().stroke(Color.black.opacity(light ? 0.16 : 0.55), style: st).offset(y: -1)
                Hagall().stroke(Color(white: light ? 0.86 : 0.085), style: st)
            case "raised":
                Hagall().stroke(Color.black.opacity(light ? 0.3 : 0.8), style: st).offset(y: 5).blur(radius: 4)
                Hagall().stroke(Color.white.opacity(light ? 1 : 0.32), style: st).offset(y: -2)
                Hagall().stroke(LinearGradient(colors: [Color(white: light ? 0.97 : 0.26), Color(white: light ? 0.88 : 0.18)], startPoint: .top, endPoint: .bottom), style: st)
            case "glow":
                Hagall().stroke(col(p.mid), style: StrokeStyle(lineWidth: w * 2.4, lineCap: .round)).blur(radius: 18).opacity(0.9)
                Hagall().stroke(col(light ? 0x6A5BA0 : 0xF0ECFA), style: st)
            case "white":
                Hagall().stroke(light ? Color(white: 0.07) : Color.white, style: st)
            case "gradient":
                Hagall().stroke(light ? sweep(Color(white: 0.55), Color(white: 0.1)) : sweep(.white, Color(white: 0.42)), style: st)
            case "lilac":
                Hagall().stroke(light ? sweep(col(0xA092C8), col(0x5E5390)) : sweep(col(0xE0DBF0), col(0x8677B4)), style: st)
            case "foil":
                Hagall().stroke(LinearGradient(stops: [.init(color: Color(white: 0.95), location: 0), .init(color: Color(white: 0.5), location: 0.35),
                                                       .init(color: Color(white: 0.9), location: 0.55), .init(color: Color(white: 0.4), location: 1)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), style: st)
            case "cut":
                EmptyView()
            default:
                Hagall().stroke(ink.opacity(t.runeAlpha), style: st)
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
                        .mask {
                            ZStack {
                                Rectangle()
                                if t.style == "cut" {
                                    Hagall().stroke(Color.black, style: StrokeStyle(lineWidth: 250 * 0.085 * t.runeWidth, lineCap: .round))
                                        .frame(width: 250, height: 250).scaleEffect(t.runeScale).blendMode(.destinationOut)
                                }
                            }
                            .compositingGroup()
                        }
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
    ("grey", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "grey")),
    ("filled", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "filled")),
    ("outline", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "outline")),
    ("pressed", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "pressed")),
    ("raised", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "raised")),
    ("glow", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "glow")),
    ("white", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "white")),
    ("gradient", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "gradient")),
    ("lilac", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "lilac")),
    ("foil", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "foil")),
    ("cut", Tweak(runeAlpha: 0.2, runeWidth: 1.6, lift: true, depth: true, grow: 1.08, style: "cut")),
]

let out = CommandLine.arguments[1]
MainActor.assumeIsolated {
    for light in [false, true] {
        for (k, t) in tweaks {
            let r = ImageRenderer(content: TunedIcon(light: light, t: t)); r.scale = 1; r.isOpaque = true
            try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!
                .write(to: URL(fileURLWithPath: "\(out)/rune-\(k)-\(light ? "light" : "dark").png"))
        }
    }
}
print("ok")
