import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: Double) -> Color { Color(.sRGB, red: w, green: w, blue: w) }

let page = g(0.06), control = g(0.18), stackNear = g(0.105), stackFar = g(0.085)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])

struct Meaning { let text: String; let uses: [String] }
struct Entry { let key, word: String; let meanings: [Meaning]; var defs: [String] { meanings.map(\.text) } }
let entries = [
  Entry(key: "short", word: "Lambent", meanings: [
    Meaning(text: "Glowing or flickering softly over a surface.",
            uses: ["The lambent candlelight softened every face at the table.", "A lambent flame played over the logs."]),
    Meaning(text: "Lightly brilliant, especially of wit.",
            uses: ["Her lambent wit kept the whole dinner laughing.", "His letters have a lambent humour, quick and never cruel."])]),
  Entry(key: "long", word: "Perspicacious", meanings: [
    Meaning(text: "Having a ready insight into and understanding of things; mentally sharp.",
            uses: ["A perspicacious critic saw through the plot at once.", "Only one perspicacious juror noticed the missing hour."])]),
]
let cardRect = CGRect(x: 24, y: 178, width: 327, height: 458)
let deckText = CGPoint(x: 56, y: 210)
let inner: CGFloat = 263

func measure(_ s: String) -> CGFloat {
  ceil((s as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 44, weight: .heavy), .kern: -1.1]).width)
}
func deckScale(_ word: String) -> CGFloat { min(1, (inner - 4) / measure(word)) }

struct Word: View {
  let e: Entry
  var body: some View {
    let s = deckScale(e.word)
    Text(e.word).font(.system(size: 44 * s, weight: .heavy)).tracking(-1.1 * s).foregroundStyle(ink).lineLimit(1).fixedSize()
  }
}

struct Speaker: View {
  var size: CGFloat = 24
  var body: some View { Image(systemName: "speaker.wave.2.fill").font(.system(size: size, weight: .semibold)).foregroundStyle(ink3) }
}

struct Def: View {
  let text: String; let size: CGFloat; let width: CGFloat
  var body: some View {
    Text(text).font(.system(size: size, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3)
      .frame(width: width, alignment: .leading).fixedSize(horizontal: false, vertical: true)
  }
}

struct Use: View {
  let e: Entry; let text: String; let size: CGFloat; let width: CGFloat
  var body: some View {
    let r = text.range(of: e.word, options: .caseInsensitive)!
    Text("\(Text(String(text[..<r.lowerBound])))\(Text(String(text[r])).foregroundStyle(ink))\(Text(String(text[r.upperBound...])))")
      .font(.system(size: size, weight: .heavy)).tracking(-size / 32).foregroundStyle(ink3)
      .frame(width: width, alignment: .leading).fixedSize(horizontal: false, vertical: true)
  }
}

struct Label: View {
  var body: some View {
    HStack(spacing: 10) {
      SectionMotif(kind: .examples, size: 24, still: true, drawn: true).frame(width: 24, height: 24)
      Text("Example").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink2)
    }
  }
}

struct Mark<Content: View>: View {
  let i: Int; let font: Font; let spacing: CGFloat
  @ViewBuilder let content: Content
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: spacing) {
      Text("(m)").font(font).hidden()
        .overlay(alignment: .leading) { Text("(\(Array("abcdefghij")[i]))").font(font).foregroundStyle(ink4).fixedSize() }
      content
    }
  }
}

struct Body22: View {
  let text: Text
  var body: some View { text.font(.system(size: 22, weight: .medium)).tracking(-0.3).foregroundStyle(g(0.65)).fixedSize(horizontal: false, vertical: true) }
}

struct StatusBar: View {
  var body: some View {
    HStack {
      Text("9:41").font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
      Spacer()
      HStack(spacing: 6) { Image(systemName: "cellularbars"); Image(systemName: "wifi"); Image(systemName: "battery.100") }
        .font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
    }
    .padding(.horizontal, 32).frame(width: 375, height: 44).offset(y: 4)
  }
}

struct RoundKey<Content: View>: View {
  var size: CGFloat = 44; var fill: Color = control
  @ViewBuilder let content: Content
  var body: some View { ZStack { Circle().fill(fill); content }.frame(width: size, height: size) }
}

struct PageKeys: View {
  var body: some View {
    ZStack(alignment: .topLeading) {
      RoundKey { Image(systemName: "xmark").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink) }.offset(x: 20)
      RoundKey { SparkleShape().fill(ink).frame(width: 22, height: 22) }.offset(x: 207)
      RoundKey { FilledIcon(glyph: BookmarkIcon(), lineWidth: 2).foregroundStyle(ink).frame(width: 19, height: 19) }.offset(x: 259)
      RoundKey { FilledIcon(glyph: EditIcon(), lineWidth: 2).foregroundStyle(ink).frame(width: 19, height: 19) }.offset(x: 311)
    }
    .frame(width: 375, height: 44, alignment: .topLeading)
  }
}

struct DeckTop: View {
  var body: some View {
    ZStack {
      Text("All words").font(.system(size: 24, weight: .bold)).foregroundStyle(ink)
      HStack {
        RoundKey(size: 48) { Image(systemName: "ellipsis").font(.system(size: 18, weight: .heavy)).foregroundStyle(ink) }
        Spacer()
        RoundKey(size: 48, fill: ink) {
          PlusCrossShape(progress: 0).stroke(page, style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round))
            .frame(width: 20, height: 20)
        }
      }
      .padding(.horizontal, 24)
    }
    .frame(width: 375, height: 44)
  }
}

struct DeckBottom: View {
  var body: some View {
    HStack {
      HStack(spacing: 8) {
        Text("\(Text("1").foregroundStyle(ink))\(Text("/16").foregroundStyle(ink3))")
          .font(.system(size: 34, weight: .heavy).monospacedDigit())
        Image(systemName: "chevron.up.chevron.down").font(.system(size: 20, weight: .heavy)).foregroundStyle(ink4)
      }
      Spacer()
      Text("Study").font(.system(size: 18, weight: .semibold)).foregroundStyle(ink)
        .padding(.horizontal, 24).frame(height: 48).background(control, in: Capsule())
    }
    .padding(.horizontal, 24).frame(width: 375, height: 64)
  }
}

struct TodayPage: View {
  let e: Entry
  var body: some View {
    ZStack(alignment: .topLeading) {
      g(0.08)
      HStack(alignment: .firstTextBaseline, spacing: 14) {
        Text(e.word).font(.system(size: 40, weight: .heavy)).tracking(-1.1).foregroundStyle(ink).lineLimit(1).minimumScaleFactor(32 / 40)
        Image(systemName: "speaker.wave.2.fill").font(.system(size: 24, weight: .semibold)).foregroundStyle(ink3).offset(y: -6).fixedSize()
      }
      .frame(width: 311, alignment: .leading).offset(x: 32, y: 124)
      ZStack(alignment: .topLeading) {
        RoundedRectangle(cornerRadius: 28, style: .continuous).fill(g(0.13)).shadow(color: .black.opacity(0.35), radius: 20, y: 10)
        VStack(alignment: .leading, spacing: 28) {
          Text(e.defs.count == 1 ? "Definition" : "Definitions").font(.system(size: 26, weight: .semibold)).foregroundStyle(g(0.74))
          if e.defs.count == 1 { Body22(text: Text(e.defs[0])) }
          else {
            VStack(alignment: .leading, spacing: 32) {
              ForEach(Array(e.defs.enumerated()), id: \.offset) { i, d in Mark(i: i, font: .system(size: 15), spacing: 6) { Body22(text: Text(d)) } }
            }
          }
        }
        .frame(width: 263, alignment: .leading).offset(x: 32, y: 22)
      }
      .frame(width: 327, height: 501, alignment: .topLeading).offset(x: 24, y: 231)
      PageKeys().offset(y: 52)
    }
  }
}


@MainActor func size<V: View>(_ v: V) -> CGSize {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = 1
  return r.cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

@MainActor func balanced(_ full: CGFloat, _ make: (CGFloat) -> some View) -> CGFloat {
  let h = size(make(full)).height
  var w = full
  while w - 4 > full * 0.6, size(make(w - 4)).height == h { w -= 4 }
  return w
}

var frames: [String: [Double]] = [:]

@MainActor func save<V: View>(_ v: V, _ name: String, at p: CGPoint = .zero, scale: CGFloat = 3) {
  let r = ImageRenderer(content: ZStack(alignment: .topLeading) { v.offset(x: p.x, y: p.y) }
    .frame(width: 375, height: 812, alignment: .topLeading).clipped().environment(\.colorScheme, .dark))
  r.scale = scale
  guard let cg = r.cgImage else { print("fail", name); return }
  let w = cg.width, h = cg.height
  var px = [UInt8](repeating: 0, count: w * h * 4)
  let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
  ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
  var x0 = w, x1 = -1, y0 = h, y1 = -1
  for y in 0..<h { for x in 0..<w where px[(y * w + x) * 4 + 3] > 0 { x0 = min(x0, x); x1 = max(x1, x); y0 = min(y0, y); y1 = max(y1, y) } }
  let s = Int(scale)
  x0 = x0 / s * s; y0 = y0 / s * s; x1 = min(w, (x1 / s + 1) * s); y1 = min(h, (y1 / s + 1) * s)
  let cut = ctx.makeImage()!.cropping(to: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0))!
  try! NSBitmapImageRep(cgImage: cut).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name + ".png"))
  frames[name] = [Double(x0 / s), Double(y0 / s), Double((x1 - x0) / s), Double((y1 - y0) / s)]
}

@main struct Render { @MainActor static func main() {
  save(StatusBar(), "status")
  save(DeckTop(), "deck-top", at: CGPoint(x: 0, y: 52))
  save(DeckBottom(), "deck-bottom", at: CGPoint(x: 0, y: 706))
  save(RoundKey { Image(systemName: "xmark").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink) }, "key-close", at: CGPoint(x: 20, y: 52))
  save(RoundKey { SparkleShape().fill(ink).frame(width: 22, height: 22) }, "key-ask", at: CGPoint(x: 207, y: 52))
  save(RoundKey { FilledIcon(glyph: BookmarkIcon(), lineWidth: 2).foregroundStyle(ink).frame(width: 19, height: 19) }, "key-save", at: CGPoint(x: 259, y: 52))
  save(RoundKey { FilledIcon(glyph: EditIcon(), lineWidth: 2).foregroundStyle(ink).frame(width: 19, height: 19) }, "key-edit", at: CGPoint(x: 311, y: 52))
  save(Label(), "lift-label", at: CGPoint(x: 56, y: 257))
  let stayGlyph = size(Speaker())
  save(Speaker(), "stay-spk", at: CGPoint(x: 319 - stayGlyph.width, y: 698 - stayGlyph.height / 2))

  var words: [String: Any] = [:]
  for e in entries {
    let s = deckScale(e.word), deckH = size(Word(e: e)).height, k = e.key
    save(Word(e: e), "word-\(k)", at: deckText)
    save(Def(text: e.defs[0], size: 30 * max(22.0 / 30.0, s), width: inner), "def-\(k)", at: CGPoint(x: deckText.x, y: deckText.y + deckH + 20))
    save(TodayPage(e: e), "today-\(k)", scale: 2)

    let wordW = measure(e.word) / 44
    let liftSize = min(40, 44 * (311 - 44) / measure(e.word))
    let g24 = size(Speaker()), g17 = size(Speaker(size: 17))
    save(Speaker(), "lift-spk-\(k)", at: CGPoint(x: 32 + wordW * liftSize + 14, y: 124 + liftSize * 0.6 - g24.height / 2 + 1))
    save(Speaker(size: 17), "fill-spk-\(k)", at: CGPoint(x: 32 + wordW * 22 + 10, y: 132 + 22 * 0.6 - g17.height / 2 + 0.5))

    let stayDefY = deckText.y + deckH + 20
    let stayMax = e.defs.map { size(Def(text: $0, size: 20, width: inner)).height }.max()!
    var n = 0
    for (j, m) in e.meanings.enumerated() {
      let small = balanced(inner) { Def(text: m.text, size: 20, width: $0) }
      let d = Def(text: m.text, size: 20, width: small), h = size(d).height
      save(d, "lift-def-\(k)-\(j)", at: CGPoint(x: 56, y: 668 - h))
      save(d, "stay-def-\(k)-\(j)", at: CGPoint(x: 56, y: stayDefY))
      let wide = balanced(311) { Def(text: m.text, size: 20, width: $0) }
      let f = Def(text: m.text, size: 20, width: wide)
      save(f, "fill-def-\(k)-\(j)", at: CGPoint(x: 32, y: 732 - size(f).height))
      for u in m.uses {
        let w32 = balanced(inner) { Use(e: e, text: u, size: 32, width: $0) }
        save(Use(e: e, text: u, size: 32, width: w32), "lift-use-\(k)-\(n)", at: CGPoint(x: 56, y: 309))
        save(Use(e: e, text: u, size: 32, width: w32), "stay-use-\(k)-\(n)", at: CGPoint(x: 56, y: stayDefY + stayMax + 36))
        let w40 = balanced(311) { Use(e: e, text: u, size: 40, width: $0) }
        save(Use(e: e, text: u, size: 40, width: w40), "fill-use-\(k)-\(n)", at: CGPoint(x: 32, y: 184))
        n += 1
      }
    }
    words[k] = ["word": e.word, "s": s, "lift": liftSize / (44 * s), "fill": 22 / (44 * s), "deckDef": 30 * max(22.0 / 30.0, s), "defY": stayDefY,
                "of": e.meanings.enumerated().flatMap { j, m in m.uses.map { _ in j } }, "uses": e.meanings.flatMap(\.uses), "defs": e.defs]
  }
  let json = try! JSONSerialization.data(withJSONObject: ["frames": frames, "words": words], options: [.sortedKeys])
  try! ("window.P6=" + String(data: json, encoding: .utf8)! + ";").write(to: dir.appendingPathComponent("m.js"), atomically: true, encoding: .utf8)
  print(frames.count, "layers")
} }
