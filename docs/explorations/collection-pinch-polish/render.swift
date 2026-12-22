import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let tmp = URL(fileURLWithPath: CommandLine.arguments[2])
let only = Set(CommandLine.arguments.dropFirst(3))
let vid = out.appendingPathComponent("vid")
let fps = 60.0
let length = 1.9

func g(_ w: CGFloat) -> Color { Color(white: w) }
let page = g(0.06), tray = g(0.105), stackNear = g(0.105), stackFar = g(0.085), control = g(0.18)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40)
let screen = CGSize(width: 375, height: 812)
let card = CGRect(x: 25, y: 150, width: 325, height: 457)
let cardShape = RoundedRectangle(cornerRadius: 28, style: .continuous)
let grain: NSImage = {
    let i = NSImage(contentsOf: out.appendingPathComponent("grain.png"))!
    i.size = NSSize(width: 128, height: 128)
    return i
}()

let miniW: CGFloat = 60, miniH = miniW * 457 / 325, step = miniW * 0.86, S = miniW / 325
let tileX: CGFloat = 24, tileW: CGFloat = 327, tileH = 72 + miniH + 34, gap: CGFloat = 10, top0: CGFloat = 130
let tilts: [[Double]] = [[-7, 3, -2, 6], [4, -5, 2, -3], [-3, 6, -4, 2], [5, -2, 4, -6]]
let drops: [[CGFloat]] = [[4, -1, 1, 3], [1, 3, -1, 2], [2, 0, 3, -1], [0, 2, -1, 4]]
let fanW = 3 * step + miniW

typealias Face = (word: String, line: String)
struct Row { let name: String; let count: Int; let color: CollectionColor; let fan: Int; let minis: [Face]; let top: Int }
let rows: [Row] = [
    Row(name: "Rhetoric", count: 9, color: .blue, fan: 1, minis: [("Anaphora", "Repeating a word at the start of lines."), ("Litotes", "Understatement by denying the opposite."), ("Zeugma", "One word applied to two others."), ("Chiasmus", "A reversal in the order of words.")], top: 0),
    Row(name: "Philosophy", count: 6, color: .violet, fan: 3, minis: [("Telos", "An ultimate aim or purpose."), ("Qualia", "How an experience feels from inside."), ("Aporia", "A state of puzzled doubt."), ("Praxis", "Practice, as distinct from theory.")], top: 0),
    Row(name: "Poetry", count: 12, color: .green, fan: 0, minis: [("Lilt", "A gentle rise and fall in the voice."), ("Plangent", "Loud, deep and mournful in sound."), ("Gossamer", "Very light, thin and delicate."), ("Susurrus", "A soft murmuring or rustling.")], top: 1),
    Row(name: "Travel", count: 4, color: .teal, fan: 2, minis: [("Peripatetic", "Travelling from place to place."), ("Sojourn", "A temporary stay."), ("Wanderlust", "A strong wish to travel."), ("Hiraeth", "Longing for a home you can't return to.")], top: 0),
    Row(name: "Science", count: 7, color: .orange, fan: 1, minis: [("Entropy", "A gradual decline into disorder."), ("Isotope", "A form of an element."), ("Albedo", "How much light a surface reflects."), ("Catalyst", "Something that speeds up change.")], top: 0),
]
let leadIndex = 2
func rowRect(_ i: Int) -> CGRect { CGRect(x: tileX, y: top0 + CGFloat(i) * (tileH + gap), width: tileW, height: tileH) }
let leadRect = rowRect(leadIndex)
let leadCenter = CGPoint(x: leadRect.midX, y: leadRect.midY)

func miniCenter(_ i: Int, _ row: Row, in r: CGRect) -> CGPoint {
    CGPoint(x: r.minX + (r.width - fanW) / 2 + CGFloat(i) * step + miniW / 2,
            y: r.minY + 72 + drops[row.fan][i] + miniH / 2)
}

func W(_ a: Double, _ b: Double, _ x: Double) -> Double { let t = min(1, max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t) }
func lerp(_ a: CGFloat, _ b: CGFloat, _ t: CGFloat) -> CGFloat { a + (b - a) * t }
func lerp(_ a: CGPoint, _ b: CGPoint, _ t: CGFloat) -> CGPoint { CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t)) }

func width(_ s: String, _ size: CGFloat, _ w: NSFont.Weight) -> CGFloat {
    (s as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: w)]).width
}
struct TitleLayout { let icon: CGPoint; let name: CGPoint; let count: CGPoint }
func titleLayout(_ row: Row, in r: CGRect) -> TitleLayout {
    let wn = width(row.name, 20, .semibold), wc = width("\(row.count)", 20, .semibold)
    let total = 24 + 8 + wn + 6 + wc
    let x0 = r.midX - total / 2, y = r.minY + 22 + 12
    return TitleLayout(icon: CGPoint(x: x0 + 12, y: y), name: CGPoint(x: x0 + 32 + wn / 2, y: y),
                       count: CGPoint(x: x0 + 32 + wn + 6 + wc / 2, y: y))
}
let deckTitleCenter = CGPoint(x: screen.width / 2, y: 74)

struct FaceText: View {
    let face: Face
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(face.word).font(.system(size: 44, weight: .heavy)).tracking(-1.1).foregroundStyle(ink)
                .lineLimit(1).minimumScaleFactor(32.0 / 44.0).padding(.bottom, 6)
            Text(face.line).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(32)
        .frame(width: 325, height: 457, alignment: .topLeading)
    }
}

struct LightPool: View {
    var peak = 0.05
    var center = UnitPoint(x: 0.2, y: 0.2)
    var reach: CGFloat = 0.95
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height, radius = reach * hypot(w, h)
            let stops = stride(from: 0.0, through: 1.0, by: 0.125).map { t -> Gradient.Stop in
                let s = 1 - t
                return Gradient.Stop(color: .white.opacity(peak * s * s * (3 - 2 * s)), location: t)
            }
            RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: radius)
                .frame(width: radius * 2, height: radius * 2)
                .position(x: center.x * w, y: center.y * h)
        }
    }
}

struct MiniCard: View {
    let face: Face
    var body: some View {
        ZStack(alignment: .topLeading) {
            Image(nsImage: grain).resizable(resizingMode: .tile)
            Color.white.opacity(0.09)
            FaceText(face: face)
        }
        .frame(width: 325, height: 457, alignment: .topLeading)
        .scaleEffect(S, anchor: .topLeading)
        .frame(width: miniW, height: miniH, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 28 * S, style: .continuous))
        .compositingGroup()
        .shadow(color: .black.opacity(0.35), radius: 1, y: 0.5)
        .shadow(color: .black.opacity(0.5), radius: 7, y: 4)
    }
}

struct TileView: View {
    let row: Row
    var body: some View {
        let r = CGRect(origin: .zero, size: CGSize(width: tileW, height: tileH))
        let t = titleLayout(row, in: r)
        ZStack(alignment: .topLeading) {
            cardShape.fill(tray)
            CollectionMark(color: row.color, size: 24).position(t.icon)
            Text(row.name).font(.system(size: 20, weight: .semibold)).foregroundStyle(ink).fixedSize().position(t.name)
            Text("\(row.count)").font(.system(size: 20, weight: .semibold)).monospacedDigit().foregroundStyle(ink4).fixedSize().position(t.count)
            ForEach(Array(row.minis.indices.reversed()), id: \.self) { i in
                MiniCard(face: row.minis[i])
                    .rotationEffect(.degrees(tilts[row.fan][i]))
                    .position(miniCenter(i, row, in: r))
                    .zIndex(i == row.top ? 10 : Double(3 - i))
            }
        }
        .frame(width: tileW, height: tileH, alignment: .topLeading)
    }
}

struct Key: View {
    let symbol: String
    var body: some View {
        Circle().fill(control).frame(width: 44, height: 44)
            .overlay(Image(systemName: symbol).font(.system(size: 17, weight: .heavy)).foregroundStyle(ink))
    }
}

enum Flag: String, CaseIterable { case bounce, past, follow, even, deal, title, light }

struct State {
    var p: Double
    var rows: [Double]
    var rowsV: [Double]
    var fan: Double
    var title: Double
    var settled: Bool
}

enum Script: String, CaseIterable { case out, past, back }

func finger(_ script: Script, _ t: Double) -> (raw: Double, down: Bool) {
    switch script {
    case .out:
        if t < 0.2 { return (0, false) }
        let u = min(1, (t - 0.2) / 0.3)
        return (0.62 * (1 - cos(u * .pi * 0.8)) / (1 - cos(.pi * 0.8)), t <= 0.5)
    case .past:
        if t < 0.2 { return (0, false) }
        let u = min(1, (t - 0.2) / 0.55)
        return (1.3 * u * u * (3 - 2 * u), t <= 0.85)
    case .back:
        if t < 0.2 { return (1, false) }
        let u = min(1, (t - 0.2) / 0.28)
        return (1 - 0.6 * (1 - cos(u * .pi * 0.8)) / (1 - cos(.pi * 0.8)), t <= 0.48)
    }
}

func rubber(_ x: Double) -> Double {
    if x > 1 { let o = x - 1; return 1 + 0.5 * o / (1 + 4 * o) }
    if x < 0 { let o = -x; return -0.5 * o / (1 + 4 * o) }
    return x
}

func simulate(_ script: Script, _ flags: Set<Flag>) -> [State] {
    let h = 1.0 / 960
    let start = script == .back ? 1.0 : 0.0
    let target = script == .back ? 0.0 : 1.0
    var p = start, v = 0.0, released = false, done = false
    var rows = [start, start, start], rowsV = [0.0, 0.0, 0.0]
    let rowT = [0.22, 0.25, 0.28]
    var fan = W(0.25, 0.75, start), fanV = 0.0
    var title = start, titleV = 0.0
    var history: [(Double, Double)] = []
    var frames: [State] = []
    let omega = 2 * Double.pi / 0.34
    let zeta = flags.contains(.bounce) ? 0.78 : 1.0
    let total = Int(length * 960)
    for n in 0...total {
        let t = Double(n) * h
        let f = finger(script, t)
        if f.down || t < 0.2 {
            p = rubber(f.raw)
            history.append((t, p))
            history.removeAll { t - $0.0 > 0.1 }
        } else if !released {
            released = true
            if let a = history.first, let b = history.last, b.0 - a.0 > 0.008 { v = (b.1 - a.1) / (b.0 - a.0) }
            v = max(-12, min(12, v))
            let remaining = target - p
            let limit = omega * 0.9 * abs(remaining)
            if remaining * v > 0 { v = max(-limit, min(limit, v)) }
        }
        if released && !done {
            let a = -omega * omega * (p - target) - 2 * zeta * omega * v
            v += a * h
            p += v * h
            if abs(p - target) < 0.0005 && abs(v) < 0.01 { p = target; v = 0; done = true }
        }
        for d in 0..<3 {
            if flags.contains(.follow) {
                let w = 2 * Double.pi / rowT[d]
                let a = -w * w * (rows[d] - p) - 2 * 0.75 * w * rowsV[d]
                rowsV[d] += a * h
                rows[d] += rowsV[d] * h
            } else {
                rowsV[d] = (p - rows[d]) / h
                rows[d] = p
            }
        }
        let fw = 2 * Double.pi / 0.30
        let fa = -fw * fw * (fan - W(0.25, 0.75, min(1, max(0, p)))) - 2 * 0.62 * fw * fanV
        fanV += fa * h
        fan += fanV * h
        let tw = 2 * Double.pi / 0.30
        let ta = -tw * tw * (title - min(1, max(0, p))) - 2 * 0.9 * tw * titleV
        titleV += ta * h
        title += titleV * h
        if n % 16 == 0 {
            frames.append(State(p: p, rows: rows, rowsV: rowsV, fan: fan, title: title, settled: done))
        }
    }
    return frames
}

struct Scene: View {
    let s: State
    let flags: Set<Flag>
    let script: Script

    var body: some View {
        let has = { (f: Flag) in flags.contains(f) }
        let p = s.p
        let pc = min(1, max(0, p))
        let squeeze = { (x: Double) -> CGFloat in has(.past) ? CGFloat(1 - 0.06 * min(max(x - 1, 0) / 0.07, 1.25)) : 1 }
        let leadScale = squeeze(p)
        let lead = rows[leadIndex]
        let leadR = leadRect
        let scaleAboutLead = { (c: CGPoint, k: CGFloat) -> CGPoint in
            CGPoint(x: leadCenter.x + (c.x - leadCenter.x) * k, y: leadCenter.y + (c.y - leadCenter.y) * k)
        }
        let tl = titleLayout(lead, in: leadR)
        let chromeAway = W(0, 0.35, pc)
        let trayIn = W(0.05, 0.5, pc)
        let titleIn = W(0.35, 0.7, pc)
        let lift = W(0, 0.4, pc)
        let tuck = W(0, 0.3, pc)
        let q = 1 - pow(1 - pc, 2.2)
        let topSlot = miniCenter(lead.top, lead, in: leadR)
        let target = scaleAboutLead(topSlot, leadScale)
        let home = CGPoint(x: card.midX, y: card.midY)
        let center = lerp(home, target, CGFloat(q))
        let k = (1 + (S - 1) * CGFloat(q)) * leadScale
        let over = has(.past) ? max(0, p - 1) / 0.07 : 0
        let angle = tilts[lead.fan][lead.top] * (q + 0.12 * min(over, 1.25))
        let grow = p < 0 ? 1 - p * 0.3 : 1
        let dealt = s.fan
        let z = q
        let barX = has(.follow) ? s.rows[0] : p
        let bar = W(0.55, 1, min(1, max(0, barX)))
        let lightOn = has(.light) ? W(0.15, 0.75, pc) : 0
        let cardPool = has(.light) ? 1 - lightOn : (s.settled && script != .back ? 0 : 1)

        return ZStack(alignment: .topLeading) {
            page

            Group {
                Key(symbol: "chevron.left").position(x: 40, y: 74)
                Text("12").font(.system(size: 34, weight: .bold)).monospacedDigit().foregroundStyle(ink4).position(x: 48, y: 752)
                Capsule().fill(control).frame(width: 96, height: 48)
                    .overlay(Text("Study").font(.system(size: 17, weight: .semibold)).foregroundStyle(ink))
                    .position(x: 375 - 24 - 48, y: 752)
                if !has(.title) {
                    Text(lead.name).font(.system(size: 24, weight: .bold)).foregroundStyle(ink).position(deckTitleCenter)
                }
            }
            .opacity(1 - chromeAway)
            .blur(radius: chromeAway > 0.01 && chromeAway < 0.999 ? 8 * chromeAway : 0)

            ZStack(alignment: .topLeading) {
                cardShape.fill(tray)
                if has(.light) {
                    LightPool(peak: 0.09, center: UnitPoint(x: (topSlot.x - leadR.minX) / leadR.width, y: (topSlot.y - leadR.minY) / leadR.height), reach: 0.75)
                        .opacity(lightOn)
                        .clipShape(cardShape)
                }
            }
            .frame(width: leadR.width, height: leadR.height)
            .compositingGroup()
            .scaleEffect(leadScale)
            .opacity(trayIn)
            .blur(radius: trayIn > 0.001 && trayIn < 0.999 ? 8 * (1 - trayIn) : 0)
            .position(leadCenter)

            let localTitle = titleLayout(lead, in: CGRect(origin: .zero, size: leadR.size))
            ZStack(alignment: .topLeading) {
                CollectionMark(color: lead.color, size: 24).position(localTitle.icon)
                    .opacity(has(.title) ? W(0.6, 1, z) : 1)
                Text("\(lead.count)").font(.system(size: 20, weight: .semibold)).monospacedDigit().foregroundStyle(ink4).fixedSize().position(localTitle.count)
                    .opacity(has(.title) ? W(0.6, 1, z) : 1)
                if !has(.title) {
                    Text(lead.name).font(.system(size: 20, weight: .semibold)).foregroundStyle(ink).fixedSize().position(localTitle.name)
                }
            }
            .frame(width: leadR.width, height: leadR.height)
            .compositingGroup()
            .opacity(has(.title) ? 1 : titleIn)
            .blur(radius: !has(.title) && titleIn > 0.001 && titleIn < 0.999 ? 8 * (1 - titleIn) : 0)
            .scaleEffect(leadScale)
            .position(leadCenter)

            if has(.title) {
                let end = scaleAboutLead(tl.name, leadScale)
                let qq = CGFloat(q)
                let top = center.y - card.height / 2 * k * grow
                let gap0 = card.minY - deckTitleCenter.y
                let gap1 = (target.y - card.height / 2 * S * leadScale) - end.y
                let c = CGPoint(x: lerp(deckTitleCenter.x, end.x, qq), y: top - lerp(gap0, gap1, qq))
                let sc = lerp(1, 20.0 / 24.0 * leadScale, qq) * grow
                let swap = W(0.8, 1, q)
                ZStack {
                    Text(lead.name).font(.system(size: 24, weight: .bold)).foregroundStyle(ink).fixedSize()
                        .opacity(1 - swap)
                    Text(lead.name).font(.system(size: 20, weight: .semibold)).foregroundStyle(ink).fixedSize()
                        .scaleEffect(24.0 / 20.0)
                        .opacity(swap)
                }
                .scaleEffect(sc)
                .position(c)
            }

            ForEach([0, 1, 3, 4], id: \.self) { i in
                let d = abs(i - leadIndex) - 1
                let x = s.rows[min(d, 2)]
                let xc = min(1, max(0, x))
                let fade = W(0.05, 0.5, pc)
                let base = CGPoint(x: rowRect(i).midX, y: rowRect(i).midY)
                let dir: CGFloat = i < leadIndex ? -1 : 1
                let spread: CGFloat = has(.even)
                    ? (base.y - leadCenter.y) * 0.7 * CGFloat(pow(1 - xc, 1.4))
                    : dir * 140 * CGFloat(pow(1 - xc, 1.4))
                let k = squeeze(x)
                let c = scaleAboutLead(CGPoint(x: base.x, y: base.y + spread), k)
                TileView(row: rows[i])
                    .compositingGroup()
                    .scaleEffect(k)
                    .opacity(fade)
                    .blur(radius: fade > 0.001 && fade < 0.999 ? 8 * (1 - fade) : 0)
                    .position(c)
            }

            ForEach(Array((0..<lead.minis.count).reversed()), id: \.self) { i in
                if i != lead.top {
                    let own = scaleAboutLead(miniCenter(i, lead, in: leadR), leadScale)
                    if has(.deal) {
                        let c = lerp(target, own, CGFloat(dealt))
                        let a = tilts[lead.fan][lead.top] + (tilts[lead.fan][i] - tilts[lead.fan][lead.top]) * dealt
                        MiniCard(face: lead.minis[i])
                            .rotationEffect(.degrees(a))
                            .scaleEffect(leadScale)
                            .opacity(W(0, 0.25, dealt))
                            .position(c)
                    } else {
                        MiniCard(face: lead.minis[i])
                            .rotationEffect(.degrees(tilts[lead.fan][i]))
                            .compositingGroup()
                            .scaleEffect(leadScale)
                            .opacity(titleIn)
                            .blur(radius: titleIn > 0.001 && titleIn < 0.999 ? 8 * (1 - titleIn) : 0)
                            .position(own)
                    }
                }
            }

            ZStack {
                cardShape.fill(stackFar).frame(width: card.width - 72, height: card.height)
                    .offset(y: 22 * (1 - tuck)).opacity(1 - tuck)
                cardShape.fill(stackNear).frame(width: card.width - 36, height: card.height)
                    .offset(y: 11 * (1 - tuck)).opacity(1 - tuck)
                ZStack(alignment: .topLeading) {
                    Image(nsImage: grain).resizable(resizingMode: .tile)
                    LightPool().opacity(cardPool)
                    Color.white.opacity(0.09 * lift)
                    FaceText(face: lead.minis[lead.top])
                }
                .frame(width: card.width, height: card.height)
                .clipShape(cardShape)
                .compositingGroup()
                .scaleEffect(k)
                .shadow(color: .black.opacity(0.35 * lift), radius: 1, y: 0.5)
                .shadow(color: .black.opacity(0.5 * lift), radius: 7, y: 4)
            }
            .frame(width: card.width, height: card.height)
            .rotationEffect(.degrees(angle))
            .scaleEffect(grow)
            .position(center)

            Rectangle().fill(page)
                .mask(LinearGradient(stops: (0...8).map { i -> Gradient.Stop in
                    let t = Double(i) / 8; let s = 1 - t
                    return Gradient.Stop(color: .black.opacity(s * s * (3 - 2 * s)), location: t)
                }, startPoint: .top, endPoint: .bottom))
                .frame(width: 375, height: 130)
                .opacity(W(0.05, 0.5, pc))
                .position(x: 187.5, y: 65)

            Group {
                Key(symbol: "xmark").position(x: 40, y: 74)
                Key(symbol: "pencil").position(x: 335, y: 74)
                Text("Collections").font(.system(size: 24, weight: .bold)).foregroundStyle(ink).position(deckTitleCenter)
            }
            .opacity(bar)
            .blur(radius: bar > 0.001 && bar < 0.999 ? 8 * (1 - bar) : 0)
        }
        .frame(width: screen.width, height: screen.height)
        .clipped()
    }
}

@MainActor func png(_ view: some View) -> CGImage {
    let r = ImageRenderer(content: view.frame(width: screen.width, height: screen.height).environment(\.colorScheme, .dark))
    r.scale = 2
    return r.cgImage!
}

func save(_ cg: CGImage, _ url: URL) {
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: url)
}

@MainActor func film(_ name: String, _ script: Script, _ flags: Set<Flag>) {
    let dir = tmp.appendingPathComponent(name)
    try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let states = simulate(script, flags)
    for (i, s) in states.enumerated() {
        save(png(Scene(s: s, flags: flags, script: script)), dir.appendingPathComponent(String(format: "f%04d.png", i)))
    }
    let p = Process()
    p.executableURL = URL(fileURLWithPath: "/opt/homebrew/bin/ffmpeg")
    p.arguments = ["-y", "-loglevel", "error", "-framerate", "60", "-i", dir.appendingPathComponent("f%04d.png").path,
                   "-vf", "scale=750:-2", "-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "16", "-preset", "slow",
                   "-movflags", "+faststart", vid.appendingPathComponent("\(name).mp4").path]
    try! p.run()
    p.waitUntilExit()
    let curve = states.map { String(format: "%.4f", $0.p) }.joined(separator: ",")
    try! "[\(curve)]".write(to: vid.appendingPathComponent("\(name).json"), atomically: true, encoding: .utf8)
    print(name, states.count)
}

@main struct Main {
    @MainActor static func main() {
        try? FileManager.default.createDirectory(at: vid, withIntermediateDirectories: true)
        let all = Set(Flag.allCases)
        var jobs: [(String, Script, Set<Flag>)] = []
        for s in Script.allCases {
            jobs.append(("\(s.rawValue)-today", s, []))
            jobs.append(("\(s.rawValue)-proposal", s, all.subtracting([.title, .bounce])))
            for f in Flag.allCases { jobs.append(("\(s.rawValue)-\(f.rawValue)", s, [f])) }
        }
        for j in jobs where only.isEmpty || only.contains(j.0) { film(j.0, j.1, j.2) }
    }
}
