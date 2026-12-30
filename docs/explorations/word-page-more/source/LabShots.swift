import SwiftUI
import SwiftData
import UIKit
import Testing
@testable import Vocab

@MainActor @Observable final class Hand { static let it = Hand(); var at = CGPoint.zero; var down: CGFloat = 0; var keys: CGFloat = 0; var hot = "" }

struct HandView: View {
    var body: some View {
        let h = Hand.it
        Circle().fill(.white.opacity(0.30)).overlay(Circle().strokeBorder(.white.opacity(0.35), lineWidth: 1)).frame(width: 44, height: 44)
            .scaleEffect(1.25 - 0.25 * h.down).opacity(h.down).position(h.at).allowsHitTesting(false)
    }
}

struct Board: View {
    private let rows = ["QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"]
    var body: some View {
        VStack(spacing: 11) {
            ForEach(0..<3, id: \.self) { r in
                HStack(spacing: 6) {
                    if r == 2 { key("shift", 42, dim: true); Spacer(minLength: 0) }
                    ForEach(rows[r].map(String.init), id: \.self) { k in key(k, 31.5) }
                    if r == 2 { Spacer(minLength: 0); key("delete.left", 42, dim: true) }
                }
            }
            HStack(spacing: 6) { key("123", 88, dim: true); key("space", 175); key("return", 88, dim: true) }
            Spacer(minLength: 0)
        }
        .padding(.top, 14).padding(.horizontal, 3).frame(width: 375, height: 291)
        .background(Color(white: 0.145))
        .offset(y: 291 * (1 - Hand.it.keys))
    }
    private func key(_ k: String, _ w: CGFloat, dim: Bool = false) -> some View {
        let hot = Hand.it.hot.uppercased() == k
        return RoundedRectangle(cornerRadius: 5.5, style: .continuous).fill(Color(white: dim ? 0.24 : hot ? 0.55 : 0.36)).frame(width: w, height: 42)
            .overlay {
                if ["shift", "delete.left"].contains(k) { Image(systemName: k).font(.system(size: 17)) }
                else { Text(k.count == 1 ? k.lowercased() : k).font(.system(size: k.count == 1 ? 24 : 16)) }
            }.foregroundStyle(.white)
    }
}

func spring(_ t: CGFloat, _ response: CGFloat, _ push: CGFloat = 0) -> CGFloat {
    guard t > 0 else { return 0 }
    let w = 2 * CGFloat.pi / response
    return 1 + (-1 + (push - w) * t) * exp(-w * t)
}

@MainActor @Suite(.serialized) struct LabShots {
    static let out = "/private/tmp/claude-501/-Users-atharvanayak-Developer-Vocab-Model/21af27c8-ffd8-4b19-a050-86d52e2b7f4d/scratchpad/lab/"

    static func temper(_ c: ModelContext) -> Word {
        PageShots.word(c, "temper", ["State of mind; mood.", "A tendency to become angry.", "To moderate or control."],
             ex: [["He came home in a good temper."], ["Mind his temper before lunch."], ["She tempered her praise with one small doubt."]],
             syn: ["mood", "disposition", "humour", "moderate", "soften"], ant: ["calm", "composure"],
             origin: "From Latin *temperare*, to mix in due proportion.", roots: ["temperate", "temperament", "distemper"], saved: ["disposition", "temperate"])
    }
    static func page(_ mode: String, _ make: (ModelContext) -> Word, _ body: (PileTrack, (String) throws -> Void) throws -> Void) throws {
        let track = PileTrack(cards: CardTrack()); track.cards.step = PilePlan(page: CGSize(width: 375, height: 558), box: CGSize(width: 327, height: 470), texts: []).step
        DemoArgs.pile = track; Lab.it.reset(); Lab.it.mode = mode; Lab.from = 0; Lab.to = 0
        Hand.it.down = 0; Hand.it.keys = 0
        let container = try VocabStore.inMemory()
        let word = make(container.mainContext)
        let r = ImageRenderer(content: AnyView(ZStack(alignment: .bottom) {
            Color.black
            WordDetailView(word: word).safeAreaPadding(EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0))
            Board()
            HandView()
        }.frame(width: 375, height: 812).clipped().modelContainer(container).environment(\.colorScheme, .dark)))
        r.scale = 2
        PageShots.settle(r, 14)
        try body(track) { name in
            RunLoop.main.run(until: Date().addingTimeInterval(0.004)); _ = r.cgImage; RunLoop.main.run(until: Date().addingTimeInterval(0.002))
            guard let image = r.uiImage else { return }
            let data = name.hasSuffix(".png") ? image.pngData() : image.jpegData(compressionQuality: 0.96)
            try data?.write(to: URL(fileURLWithPath: out + name))
        }
        Lab.it.reset()
    }


    static func mix(_ a: CGFloat, _ b: CGFloat, _ k: CGFloat) -> CGFloat { a + (b - a) * min(1, max(0, k)) }
    static func ease(_ k: CGFloat) -> CGFloat { let k = min(1, max(0, k)); return k * k * (3 - 2 * k) }

    final class Script {
        var events: [(Double, String)] = []
        var fired: Set<String> = []
        var from = CGPoint.zero, last: CGFloat = 0
        func once(_ key: String, _ t: Double, _ at: Double, _ run: () -> Void) { if t >= at - 0.001, !fired.contains(key) { fired.insert(key); run() } }
    }

    static func tap(_ t: Double, _ at: Double, _ p: CGPoint) { let d = t - at; if d > -0.16 && d < 0.26 { Hand.it.at = p; Hand.it.down = d < 0 ? ease(CGFloat(d + 0.16) / 0.1) : 1 - ease(CGFloat(d) / 0.2) } }

    static func drag(_ s: Script, _ key: String, _ t: Double, _ at: Double, _ long: Double, _ a: CGPoint, _ b: CGPoint, quick: Bool = false,
                     grab: () -> Void, move: (CGFloat, CGFloat) -> Void, end: (CGFloat, CGFloat) -> Void) {
        let d = t - at
        guard d > -0.12, d < long + 0.24 else { return }
        if d < 0 { Hand.it.at = a; Hand.it.down = ease(CGFloat(d + 0.12) / 0.1); return }
        s.once(key + "g", t, at, grab)
        if d <= long {
            let u = CGFloat(d / long), k = quick ? u * u * (1.6 - 0.6 * u) : ease(u), p = CGPoint(x: mix(a.x, b.x, k), y: mix(a.y, b.y, k))
            Hand.it.at = p; Hand.it.down = 1
            move(p.x - a.x, p.y - a.y)
        } else {
            s.once(key + "e", t, at + long) { let v: CGFloat = quick ? 1.4 / CGFloat(long) : 0; end((b.x - a.x) * v, (b.y - a.y) * v) }
            Hand.it.at = b; Hand.it.down = 1 - ease(CGFloat(d - long) / 0.2)
        }
    }

    static func film(_ name: String, _ mode: String, _ make: (ModelContext) -> Word, _ seconds: Double, start: (PileTrack) -> Void = { _ in },
                     _ script: (PileTrack, Script, Double) -> Void) throws {
        try? FileManager.default.createDirectory(atPath: out + name, withIntermediateDirectories: true)
        try page(mode, make) { track, shot in
            start(track)
            let s = Script(); var seen = (track.lifts, track.lands, track.ticks, track.cards.clicks), lit = false
            for f in 0..<Int(seconds * 60) {
                let t = Double(f) / 60
                script(track, s, t)
                LabClock.step(1.0 / 60)
                let now = (track.lifts, track.lands, track.ticks, track.cards.clicks)
                try shot(name + String(format: "/%04d.jpg", f))
                if now.0 != seen.0 { s.events.append((t, "Soft")) }
                if track.lands != seen.1 { s.events.append((t, "Firm")) }
                if now.2 != seen.2 { s.events.append((t, "Light")) }
                if now.3 != seen.3 { s.events.append((t, "Tick")) }
                if mode == "write", Lab.it.lit > 0, !lit { lit = true; s.events.append((t, "Soft")) }
                seen = (now.0, track.lands, now.2, now.3)
            }
            let text = "[" + s.events.map { String(format: "[%.3f,\"%@\"]", $0.0, $0.1) }.joined(separator: ",") + "]"
            try text.write(toFile: out + name + ".json", atomically: true, encoding: .utf8)
            print("FRAMES", name, Int(seconds * 60), text.prefix(150))
        }
    }

    static func big(_ kind: SectionMotif.Kind, _ time: CGFloat?, name: String, _ f: Int) {
        try? FileManager.default.createDirectory(atPath: out + name, withIntermediateDirectories: true)
        let r = ImageRenderer(content: EngravedMark(kind: kind).frame(width: 84, height: 84).environment(\.markTime, time).frame(width: 180, height: 180).background(Theme.tabCard).environment(\.colorScheme, .dark))
        r.scale = 2
        if let d = r.uiImage?.jpegData(compressionQuality: 0.93) { try? d.write(to: URL(fileURLWithPath: out + name + String(format: "/%04d.jpg", f))) }
    }

    static let wants = (ProcessInfo.processInfo.environment["PART"] ?? "").split(separator: ",").map(String.init)

    @Test func films() throws {
        for w in Self.wants {
            let bits = w.split(separator: "-").map(String.init), new = bits[1] == "new"
            switch bits[0] {
            case "sheets":
                try Self.film(w, new ? "sheets" : "", Self.temper, 5.0) { t, s, x in
                    Self.tap(x, 0.6, CGPoint(x: 120, y: 330)); s.once("o", x, 0.62) { t.open(0) }
                    Self.drag(s, "a", x, 1.6, 0.24, CGPoint(x: 285, y: 520), CGPoint(x: 120, y: 512), quick: true) { t.cards.grab(.across) } move: { d, _ in t.cards.drag(d) } end: { v, _ in t.cards.letGo(v, calm: false) }
                    if new { s.once("top", x, 2.6) { Lab.it.top = t.cards.section } }
                    Self.drag(s, "b", x, 3.0, 0.42, CGPoint(x: 190, y: 420), CGPoint(x: 194, y: 560)) { } move: { _, d in t.dragBack(d) } end: { _, v in t.letBack(v) }
                }
            case "foot":
                try Self.film(w, new ? "foot" : "", PageShots.sanguine, 5.0) { t, s, x in
                    Self.tap(x, 0.6, CGPoint(x: 120, y: 560)); s.once("o", x, 0.62) { t.open(2) }
                    Lab.it.picked = OpeningCurve.smooth(t.lift.value, 0.6, 1)
                    let stops: [(Double, Int)] = [(1.75, 1), (2.45, 2), (3.1, 4), (3.7, 5)]
                    @MainActor func spot(_ i: Int) -> CGPoint { let r = Lab.it.rects[i] ?? .zero; return CGPoint(x: 48 + r.midX, y: 313 + r.midY + 4) }
                    if new, x > 1.55, x < 4.5 {
                        Hand.it.down = x < 1.75 ? Self.ease(CGFloat(x - 1.55) / 0.12) : 1 - Self.ease(CGFloat(x - 4.2) / 0.2)
                        var p = spot(1)
                        for k in 1..<stops.count { let u = CGFloat((x - stops[k].0 + 0.2) / 0.26); if u > 0 { let q = spot(stops[k].1); p = CGPoint(x: Self.mix(p.x, q.x, Self.ease(u)), y: Self.mix(p.y, q.y, Self.ease(u))) } }
                        Hand.it.at = p
                    }
                    for (k, stop) in stops.enumerated() { s.once("p\(k)", x, stop.0) { Lab.from = Lab.to; Lab.to = stop.1; if new { s.events.append((x, "Tick")) } } }
                    if let on = stops.last(where: { $0.0 <= x }) { Lab.it.pick = spring(CGFloat(x - on.0), 0.26, 4) } else { Lab.it.pick = 0 }
                }
            case "write":
                let line = "I stayed sanguine, even after the exam."
                try Self.film(w, new ? "write" : "", PageShots.sanguine, 6.2, start: { $0.scroll.jump(to: $0.reach) }) { t, s, x in
                    guard new else { return }
                    Self.tap(x, 0.6, CGPoint(x: 240, y: 520)); s.once("o", x, 0.62) { t.open(5) }
                    let up = spring(CGFloat(x - 0.66), 0.42, 3), down = spring(CGFloat(x - 4.3), 0.36, 3)
                    Lab.it.close = x < 4.3 ? up : 1 - down; Hand.it.keys = Lab.it.close
                    Lab.it.caret = x > 0.9 && x < 4.3 && (x > 1.3 && x < 3.5 || Int(x * 2) % 2 == 1)
                    let n = min(line.count, max(0, Int((x - 1.35) / 0.042)))
                    let was = Lab.it.typed.count; Lab.it.typed = String(line.prefix(n))
                    if n != was, let c = Lab.it.typed.last { Hand.it.hot = c == " " ? "space" : String(c) } else if n == line.count { Hand.it.hot = "" }
                    Lab.it.lit = OpeningCurve.smooth(CGFloat(x - 1.35 - 17 * 0.042), 0, 0.28)
                    Self.tap(x, 4.2, CGPoint(x: 78, y: 448)); Lab.it.doneDown = x > 4.08 && x < 4.24
                    s.once("c", x, 4.3) { t.close() }
                }
            case "rise":
                try Self.film(w, new ? "rise" : "", PageShots.sanguine, 5.6) { t, s, x in
                    Self.drag(s, "a", x, 0.6, 0.55, CGPoint(x: 210, y: 600), CGPoint(x: 206, y: 455)) { t.grab() } move: { _, d in t.drag(d) } end: { _, v in t.letGo(v, calm: false) }
                    Self.tap(x, 2.0, CGPoint(x: 120, y: 470)); s.once("o", x, 2.02) { t.open(2) }
                    Self.drag(s, "b", x, 3.2, 0.42, CGPoint(x: 190, y: 420), CGPoint(x: 194, y: 560)) { } move: { _, d in t.dragBack(d) } end: { _, v in t.letBack(v) }
                    Self.drag(s, "c", x, 4.4, 0.5, CGPoint(x: 206, y: 420), CGPoint(x: 210, y: 610)) { t.grab() } move: { _, d in t.drag(d) } end: { _, v in t.letGo(v, calm: false) }
                }
            case "loose":
                var lag = [CGFloat](repeating: 0, count: 6), vel = lag, was: CGFloat = 0, anchor: CGFloat = 480, top: CGFloat = 0
                try Self.film(w, new ? "loose" : "", Self.temper, 5.0) { t, s, x in
                    Self.drag(s, "a", x, 0.6, 0.26, CGPoint(x: 230, y: 610), CGPoint(x: 224, y: 430), quick: true) { t.grab() } move: { _, d in t.drag(d) } end: { _, v in t.letGo(v, calm: false) }
                    Self.drag(s, "b", x, 2.9, 0.26, CGPoint(x: 220, y: 360), CGPoint(x: 226, y: 560), quick: true) { t.grab() } move: { _, d in t.drag(d) } end: { _, v in t.letGo(v, calm: false) }
                    guard new else { return }
                    if x > 0.6, x < 0.86 || x > 2.9 && x < 3.16 { anchor = Hand.it.at.y }
                    let d = t.scroll.value - was; was = t.scroll.value; top = max(top, lag.map(abs).max() ?? 0); if x > 4.9 { print("FRAMES lag", top) }
                    let plan = PilePlan(page: CGSize(width: 375, height: 558), box: CGSize(width: 327, height: 470), texts: (0..<6).map { t.texts[$0] ?? 0 })
                    for i in 0..<6 {
                        let y = plan.rest(i).middle.y - 470 * PilePlan.small / 2 + 40 + 222 - t.scroll.value
                        lag[i] += d * min(0.5, abs(y - anchor) / 850)
                        for _ in 0..<8 { let h: CGFloat = 1.0 / 480, w: CGFloat = 2 * .pi * 1.55; vel[i] += (-w * w * lag[i] - 2 * 0.72 * w * vel[i]) * h; lag[i] += vel[i] * h }
                        Lab.it.sway[i] = .init(x: 0, y: lag[i], lean: Double(lag[i]) * (i % 2 == 0 ? 0.035 : -0.035))
                    }
                }
            case "marks":
                var land: [Int: Double] = [:]
                try Self.film(w, new ? "marks" : "", PageShots.sanguine, 6.6) { t, s, x in
                    Self.tap(x, 0.6, CGPoint(x: 120, y: 330)); s.once("o", x, 0.62) { t.open(0) }
                    for (k, at) in [1.9, 2.9, 3.9, 4.9].enumerated() {
                        Self.drag(s, "s\(k)", x, at, 0.22, CGPoint(x: 285, y: 560), CGPoint(x: 120, y: 552), quick: true) { t.cards.grab(.across) } move: { d, _ in t.cards.drag(d) } end: { v, _ in t.cards.letGo(v, calm: false) }
                    }
                    let i = t.cards.section
                    if new, t.isOpen, t.lift.value > 0.93, abs(t.cards.at - CGFloat(i)) < 0.07, land[i] == nil { land[i] = x }
                    Lab.it.marks = land.mapValues { CGFloat(x - $0) }
                    let f = Int((x * 60).rounded()), kinds: [SectionMotif.Kind] = [.definitions, .definitions, .synonyms, .antonyms, .origin]
                    if new { Self.big(kinds[i], Lab.it.marks[i], name: "glass", f) }
                }
            default: break
            }
        }
    }
}
