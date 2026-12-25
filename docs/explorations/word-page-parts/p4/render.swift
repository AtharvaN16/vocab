import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: Double) -> Color { Color(.sRGB, red: w, green: w, blue: w) }

let page = g(0.06), control = g(0.18), stackNear = g(0.105), stackFar = g(0.085)
let ink = g(0.88), ink3 = g(0.56), ink4 = g(0.40)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])

struct Entry { let key, word: String; let defs: [String]; let example: String }
let entries = [
  Entry(key: "short", word: "Lambent", defs: ["Glowing or flickering softly over a surface.", "Lightly brilliant, especially of wit."],
        example: "A lambent flame played over the logs."),
  Entry(key: "long", word: "Perspicacious", defs: ["Having a ready insight into and understanding of things; mentally sharp."],
        example: "A perspicacious critic saw through the plot at once."),
]
let cardRect = CGRect(x: 24, y: 178, width: 327, height: 458)
let deckText = CGPoint(x: 56, y: 210)
let pageText = CGPoint(x: 32, y: 150)
let cardInner: CGFloat = 263
let nextCard = CGRect(x: 24, y: 584, width: 327, height: 458)

let titleFont = NSFont.systemFont(ofSize: 44, weight: .heavy)
func measure(_ s: String) -> CGFloat {
  ceil((s as NSString).size(withAttributes: [.font: titleFont, .kern: -1.1]).width)
}
let speakerGap = ("\u{00A0}\u{00A0}" as NSString).size(withAttributes: [.font: titleFont]).width
let speakerGlyph: CGFloat = {
  let img = NSImage(systemSymbolName: "speaker.wave.2.fill", accessibilityDescription: nil)!
    .withSymbolConfiguration(.init(pointSize: 24, weight: .semibold))!
  return img.size.width
}()
let speakerRoom = speakerGap + speakerGlyph
func fitScale(_ word: String, _ width: CGFloat) -> CGFloat { min(1, (width - 4) / measure(word)) }
func speakerLift(_ s: CGFloat) -> CGFloat {
  (NSFont.systemFont(ofSize: 44 * s, weight: .heavy).capHeight - NSFont.systemFont(ofSize: 24, weight: .semibold).capHeight) / 2
}

struct WordRow: View {
  let e: Entry; let s: CGFloat; let word: Bool; let speaker: Bool
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: speakerGap * s) {
      Text(e.word).font(.system(size: 44 * s, weight: .heavy)).tracking(-1.1 * s).foregroundStyle(ink)
        .lineLimit(1).opacity(word ? 1 : 0)
      Image(systemName: "speaker.wave.2.fill").font(.system(size: 24, weight: .semibold)).foregroundStyle(ink3)
        .offset(y: -speakerLift(s)).opacity(speaker ? 1 : 0)
    }
    .fixedSize()
  }
}

struct Def: View {
  let text: String; let size: CGFloat; let width: CGFloat
  var body: some View {
    Text(text).font(.system(size: size, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3)
      .frame(width: width, alignment: .leading).fixedSize(horizontal: false, vertical: true)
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

struct CardDefs: View {
  let e: Entry; let size: CGFloat; var width: CGFloat = cardInner
  var body: some View {
    if e.defs.count == 1 { Def(text: e.defs[0], size: size, width: width) }
    else {
      VStack(alignment: .leading, spacing: (size * 24 / 28).rounded()) {
        ForEach(Array(e.defs.enumerated()), id: \.offset) { i, d in
          Mark(i: i, font: .system(size: (size * 17 / 28).rounded()), spacing: 4) {
            Text(d).font(.system(size: size, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3).fixedSize(horizontal: false, vertical: true)
          }
        }
      }
      .frame(width: width, alignment: .leading)
    }
  }
}

struct Body22: View {
  let text: Text
  var body: some View { text.font(.system(size: 22, weight: .medium)).tracking(-0.3).foregroundStyle(g(0.65)).fixedSize(horizontal: false, vertical: true) }
}

func exampleText(_ e: Entry) -> Text {
  let q = "\u{201C}\(e.example)\u{201D}"
  guard let r = q.range(of: e.word, options: .caseInsensitive) else { return Text(q) }
  return Text("\(Text(String(q[..<r.lowerBound])))\(Text(String(q[r])).foregroundStyle(ink))\(Text(String(q[r.upperBound...])))")
}

struct NextCard: View {
  let e: Entry; var width: CGFloat = 263
  var body: some View {
    VStack(alignment: .leading, spacing: 28) {
      Text("Examples").font(.system(size: 26, weight: .semibold)).foregroundStyle(g(0.74))
      if e.defs.count > 1 { Mark(i: 0, font: .system(size: 15), spacing: 6) { Body22(text: exampleText(e)) } }
      else { Body22(text: exampleText(e)) }
    }
    .frame(width: width, alignment: .leading)
  }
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

struct Stack: View {
  var body: some View {
    ZStack(alignment: .topLeading) {
      RoundedRectangle(cornerRadius: 28, style: .continuous).fill(stackFar)
        .frame(width: cardRect.width - 72, height: cardRect.height).offset(x: cardRect.minX + 36, y: cardRect.minY + 22)
    }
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

struct BackFace: View {
  let e: Entry; let s: CGFloat
  var body: some View {
    VStack(alignment: .leading, spacing: 0) {
      WordRow(e: e, s: s, word: true, speaker: true)
      Spacer().frame(height: 20)
      if e.defs.count == 1 { Body22(text: Text(e.defs[0])) }
      else {
        VStack(alignment: .leading, spacing: 32) {
          ForEach(Array(e.defs.enumerated()), id: \.offset) { i, d in Mark(i: i, font: .system(size: 15), spacing: 6) { Body22(text: Text(d)) } }
        }
      }
      Spacer().frame(height: 44)
      NextCard(e: e)
    }
    .frame(width: cardInner, alignment: .leading)
  }
}

func canvas<V: View>(_ v: V, at p: CGPoint) -> some View {
  ZStack(alignment: .topLeading) { v.offset(x: p.x, y: p.y) }.frame(width: 375, height: 812, alignment: .topLeading)
}

@MainActor func size<V: View>(_ v: V) -> CGSize {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = 1
  return r.cgImage.map { CGSize(width: $0.width, height: $0.height) } ?? .zero
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.frame(width: 375, height: 812, alignment: .topLeading).clipped().environment(\.colorScheme, .dark))
  r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!
    .write(to: dir.appendingPathComponent(name + ".png"))
}

@main struct Render { @MainActor static func main() {
  save(canvas(StatusBar(), at: .zero), "status")
  save(canvas(DeckTop(), at: CGPoint(x: 0, y: 52)), "deck-top")
  save(canvas(DeckBottom(), at: CGPoint(x: 0, y: 706)), "deck-bottom")
  save(Stack(), "stack")
  save(canvas(PageKeys(), at: CGPoint(x: 0, y: 52)), "keys")
  var metrics: [String: [String: Double]] = [:]
  for e in entries {
    let sDeck = fitScale(e.word, cardInner)
    let sFace = fitScale(e.word, cardInner - speakerRoom)
    let deckSize = 30 * max(22.0 / 30.0, sDeck)
    let cardSize = e.defs.count > 1 ? max(22, (28 * sFace).rounded(.down)) : deckSize
    let hDeck = size(WordRow(e: e, s: sDeck, word: true, speaker: false)).height
    let hFace = size(WordRow(e: e, s: sFace, word: true, speaker: false)).height
    save(canvas(WordRow(e: e, s: sDeck, word: true, speaker: false), at: deckText), "word-\(e.key)")
    save(canvas(WordRow(e: e, s: sFace, word: false, speaker: true), at: deckText), "spk-\(e.key)")
    save(canvas(Def(text: e.defs[0], size: deckSize, width: cardInner), at: CGPoint(x: deckText.x, y: deckText.y + hDeck + 20)), "def-deck-\(e.key)")
    save(canvas(CardDefs(e: e, size: cardSize), at: CGPoint(x: deckText.x, y: deckText.y + hFace + 20)), "def-card-\(e.key)")
    save(canvas(NextCard(e: e), at: CGPoint(x: nextCard.minX + 32, y: nextCard.minY + 22)), "next-\(e.key)")
    save(TodayPage(e: e), "today-\(e.key)")
    save(canvas(BackFace(e: e, s: sFace), at: deckText), "back-\(e.key)")
    save(canvas(WordRow(e: e, s: sFace, word: false, speaker: true), at: pageText), "spk-page-\(e.key)")
    let pageDefY = pageText.y + hFace + 20
    save(canvas(CardDefs(e: e, size: cardSize, width: 311), at: CGPoint(x: pageText.x, y: pageDefY)), "def-page-\(e.key)")
    let hDefPage = size(CardDefs(e: e, size: cardSize, width: 311)).height
    save(canvas(NextCard(e: e, width: 311), at: CGPoint(x: pageText.x, y: pageDefY + hDefPage + 48)), "ex-page-\(e.key)")
    metrics[e.key] = ["sDeck": sDeck, "sFace": sFace, "hDeck": hDeck, "hFace": hFace, "deckSize": deckSize, "cardSize": cardSize,
                      "multi": e.defs.count > 1 ? 1 : 0]
  }
  let json = try! JSONSerialization.data(withJSONObject: metrics, options: [.prettyPrinted, .sortedKeys])
  try! json.write(to: dir.appendingPathComponent("metrics.json"))
  print(String(data: json, encoding: .utf8)!)
} }
