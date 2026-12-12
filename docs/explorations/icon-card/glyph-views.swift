let glyphName = ProcessInfo.processInfo.environment["GLYPH"] ?? "hagall"

struct Raido: Shape {
    func path(in r: CGRect) -> Path {
        let s = min(r.width, r.height) / 64, cx = r.midX, cy = r.midY
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: cx + x * s, y: cy + y * s) }
        var p = Path()
        p.move(to: pt(-13, 32)); p.addLine(to: pt(-13, -32)); p.addLine(to: pt(13, -13.5)); p.addLine(to: pt(-5.5, -0.5)); p.addLine(to: pt(11.5, 17))
        return p
    }
}

struct Glyph: Shape {
    func path(in r: CGRect) -> Path { glyphName == "raido" ? Raido().path(in: r) : Hagall().path(in: r) }
}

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
        let st = StrokeStyle(lineWidth: w, lineCap: .round, lineJoin: .round)
        let p = lilac(light)
        let ink = Color(white: light ? 0.07 : 0.96)
        let sweep = { (a: Color, b: Color) in LinearGradient(colors: [a, b], startPoint: .topLeading, endPoint: .bottomTrailing) }
        ZStack {
            switch t.style {
            case "filled":
                Glyph().stroke(Color(white: light ? 0.62 : 0.36), style: StrokeStyle(lineWidth: w * 1.5, lineCap: .round))
            case "outline":
                Path(Glyph().path(in: CGRect(x: 0, y: 0, width: 250, height: 250)).cgPath.copy(strokingWithWidth: w * 1.5, lineCap: .round, lineJoin: .round, miterLimit: 4).normalized())
                    .stroke(ink.opacity(light ? 0.55 : 0.6), lineWidth: 7)
            case "pressed":
                Glyph().stroke(Color.white.opacity(light ? 0.6 : 0.16), style: st).offset(y: 2.5)
                Glyph().stroke(Color.black.opacity(light ? 0.16 : 0.55), style: st).offset(y: -1)
                Glyph().stroke(Color(white: light ? 0.86 : 0.085), style: st)
            case "raised":
                Glyph().stroke(Color.black.opacity(light ? 0.3 : 0.8), style: st).offset(y: 5).blur(radius: 4)
                Glyph().stroke(Color.white.opacity(light ? 1 : 0.32), style: st).offset(y: -2)
                Glyph().stroke(LinearGradient(colors: [Color(white: light ? 0.97 : 0.26), Color(white: light ? 0.88 : 0.18)], startPoint: .top, endPoint: .bottom), style: st)
            case "glow":
                Glyph().stroke(col(p.mid), style: StrokeStyle(lineWidth: w * 2.4, lineCap: .round)).blur(radius: 18).opacity(0.9)
                Glyph().stroke(col(light ? 0x6A5BA0 : 0xF0ECFA), style: st)
            case "white":
                Glyph().stroke(light ? Color(white: 0.07) : Color.white, style: st)
            case "gradient":
                Glyph().stroke(light ? sweep(Color(white: 0.55), Color(white: 0.1)) : sweep(.white, Color(white: 0.42)), style: st)
            case "lilac":
                Glyph().stroke(light ? sweep(col(0xA092C8), col(0x5E5390)) : sweep(col(0xE0DBF0), col(0x8677B4)), style: st)
            case "foil":
                Glyph().stroke(LinearGradient(stops: [.init(color: Color(white: 0.95), location: 0), .init(color: Color(white: 0.5), location: 0.35),
                                                       .init(color: Color(white: 0.9), location: 0.55), .init(color: Color(white: 0.4), location: 1)],
                                               startPoint: .topLeading, endPoint: .bottomTrailing), style: st)
            case "cut":
                EmptyView()
            default:
                Glyph().stroke(ink.opacity(t.runeAlpha), style: st)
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
                                    Glyph().stroke(Color.black, style: StrokeStyle(lineWidth: 250 * 0.085 * t.runeWidth, lineCap: .round))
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

