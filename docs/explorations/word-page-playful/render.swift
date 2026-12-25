import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: Double) -> Color { Color(.sRGB, red: w, green: w, blue: w) }

let wordPage = g(0.08), card = g(0.13), control = g(0.18), quietControl = g(0.15), highlight = g(0.23)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40), ink5 = g(0.26), inkBody = g(0.65), inkAction = g(0.65)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])

struct Parts: Hashable {
  var bold = false, count = false, dotted = false, solid = false, chevron = false
  var key: String { [bold ? "b" : "", count ? "c" : "", dotted ? "d" : "", solid ? "s" : "", chevron ? "v" : ""].joined() }
}

enum Sec: Int, CaseIterable {
  case definition, examples, synonyms, antonyms, origin
  var name: String { ["definition", "examples", "synonyms", "antonyms", "origin"][rawValue] }
  var label: String { ["Definition", "Examples", "Synonyms", "Antonyms", "Origin"][rawValue] }
  var motif: SectionMotif.Kind { [.definitions, .examples, .synonyms, .antonyms, .origin][rawValue] }
}

let word = "Petulance"
let definition = "Childish impatience or sulkiness; testiness."
let examples = ["His petulance at being kept waiting annoyed everyone.", "She answered with a flash of petulance, then apologised."]
let synonyms = ["Peevishness", "Pique", "Sulkiness", "Testiness", "Huffiness"], saved: Set<String> = ["Peevishness"]
let roots = ["Petulant", "Compete", "Appetite"]

let cardX: CGFloat = 24, cardY: CGFloat = 231, cardW: CGFloat = 327, cardH: CGFloat = 501
let inset: CGFloat = 32

struct ExampleWord: TextAttribute {}
struct Highlight: TextRenderer {
  func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
    for line in layout { for run in line where run[ExampleWord.self] != nil {
      let r = run.typographicBounds.rect.insetBy(dx: -4, dy: 0)
      ctx.fill(Path(roundedRect: r, cornerRadius: 7, style: .continuous), with: .color(highlight))
    } }
    for line in layout { ctx.draw(line) }
  }
}

struct DashedRun: TextAttribute {}
struct InlineActions: TextRenderer {
  let dotted: Bool
  func draw(layout: Text.Layout, in ctx: inout GraphicsContext) {
    for line in layout { for run in line {
      ctx.draw(run)
      if run[DashedRun.self] != nil {
        let b = run.typographicBounds
        let y = b.origin.y + 4.5
        var p = Path(); p.move(to: CGPoint(x: b.rect.minX + (dotted ? 1 : 0), y: y)); p.addLine(to: CGPoint(x: b.rect.maxX, y: y))
        let style = dotted ? StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 5]) : StrokeStyle(lineWidth: 1.5, dash: [4, 3])
        ctx.stroke(p, with: .color(dotted ? ink4 : ink5), style: style)
      }
    } }
  }
}

func exampleText(_ s: String) -> Text {
  let quoted = "“\(s)”"
  guard let r = quoted.range(of: "petulance") else { return Text(quoted) }
  return Text("\(Text(String(quoted[..<r.lowerBound])))\(Text(String(quoted[r])).foregroundStyle(ink).customAttribute(ExampleWord()))\(Text(String(quoted[r.upperBound...])))")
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
  @ViewBuilder let content: Content
  var body: some View { ZStack { Circle().fill(control); content }.frame(width: 44, height: 44) }
}

struct TopBar: View {
  let p: Parts
  var body: some View {
    ZStack(alignment: .topLeading) {
      RoundKey {
        Image(systemName: p.chevron ? "chevron.down" : "xmark").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink)
          .offset(y: p.chevron ? 1 : 0)
      }.offset(x: 20)
      RoundKey { SparkleShape().fill(ink).frame(width: 22, height: 22) }.offset(x: 207)
      RoundKey { FilledIcon(glyph: BookmarkIcon(), lineWidth: 2).foregroundStyle(ink).frame(width: 19, height: 19) }.offset(x: 259)
      RoundKey { FilledIcon(glyph: EditIcon(), lineWidth: 2).foregroundStyle(ink).frame(width: 19, height: 19) }.offset(x: 311)
    }
    .frame(width: 375, height: 44, alignment: .topLeading)
  }
}

struct Dots: View {
  let n: Int; var current = 0
  var body: some View {
    HStack(spacing: 0) {
      ForEach(0..<n, id: \.self) { i in
        Capsule().fill(i == current ? ink : ink5).frame(width: i == current ? 22 : 7, height: 7).padding(.horizontal, 7).frame(height: 22)
      }
    }
  }
}

struct PlusKey: View {
  var body: some View {
    ZStack {
      RaisedFace(shape: Circle())
      MorphGlyph(lines: .plus).stroke(ink, style: StrokeStyle(lineWidth: 2.2, lineCap: .round)).frame(width: 11, height: 11)
    }.frame(width: 28, height: 28)
  }
}

struct WordPill: View {
  let text: String; let isSaved: Bool; let p: Parts
  var body: some View {
    if isSaved {
      Text(text).font(.system(size: 15, weight: .semibold))
        .foregroundStyle(p.solid ? g(0.1) : ink)
        .padding(.horizontal, 18).frame(height: 44)
        .background(p.solid ? ink : quietControl, in: Capsule())
    } else {
      HStack(spacing: 8) { PlusKey(); Text(text) }
        .font(.system(size: 15, weight: .semibold)).foregroundStyle(ink3)
        .padding(.leading, 8).padding(.trailing, 18).frame(height: 44)
        .background(quietControl, in: Capsule())
    }
  }
}

struct DottedPill: View {
  let w: CGFloat
  var body: some View {
    Capsule().strokeBorder(ink5, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 7])).frame(width: w, height: 44)
  }
}

struct Flow: Layout {
  var h: CGFloat = 10, v: CGFloat = 10
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = proposal.width ?? (cardW - inset * 2); var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
    for s in subviews { let z = s.sizeThatFits(.unspecified); if x > 0 && x + z.width > w { x = 0; y += line + v; line = 0 }; x += z.width + h; line = max(line, z.height) }
    return CGSize(width: w, height: y + line)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x = b.minX, y = b.minY, line: CGFloat = 0
    for s in subviews { let z = s.sizeThatFits(.unspecified); if x > b.minX && x + z.width > b.maxX { x = b.minX; y += line + v; line = 0 }; s.place(at: CGPoint(x: x, y: y), proposal: .unspecified); x += z.width + h; line = max(line, z.height) }
  }
}

func body22(_ t: Text) -> some View {
  t.font(.system(size: 22, weight: .medium)).tracking(-0.3).foregroundStyle(inkBody).fixedSize(horizontal: false, vertical: true)
}

struct Page: View {
  let sec: Sec; let p: Parts
  var pages: Int { sec == .examples ? examples.count : 0 }
  var countText: (Int, Int)? {
    guard p.count else { return nil }
    switch sec {
    case .examples: return (1, examples.count)
    case .synonyms: return (synonyms.filter { saved.contains($0) }.count, synonyms.count)
    default: return nil
    }
  }

  var body: some View {
    ZStack(alignment: .topLeading) {
      wordPage
      HStack(alignment: .firstTextBaseline, spacing: 17) {
        Text(word).font(.system(size: 40, weight: .heavy)).tracking(-1.1).foregroundStyle(ink)
        Image(systemName: "speaker.wave.2.fill").font(.system(size: 24, weight: .semibold)).foregroundStyle(ink3).offset(y: -6)
      }
      .offset(x: 32, y: 124)

      ZStack(alignment: .topLeading) {
        RoundedRectangle(cornerRadius: 28, style: .continuous).fill(card)
          .shadow(color: .black.opacity(0.35), radius: 20, y: 10)
        VStack(alignment: .leading, spacing: 28) {
          HStack(alignment: .firstTextBaseline) {
            Text(sec.label).font(.system(size: 26, weight: p.bold ? .bold : .semibold)).foregroundStyle(ink2)
            Spacer()
            if let c = countText {
              Text("\(Text("\(c.0)").foregroundStyle(ink2))\(Text("/\(c.1)").foregroundStyle(ink4))")
                .font(.system(size: 26, weight: p.bold ? .bold : .semibold)).monospacedDigit()
            }
          }
          content
        }
        .frame(width: cardW - inset * 2, alignment: .topLeading)
        .offset(x: inset, y: 22)
        if pages > 1 && !p.count {
          Dots(n: pages).offset(x: inset + 1, y: cardH - 16 - 22)
        }
      }
      .frame(width: cardW, height: cardH, alignment: .topLeading)
      .offset(x: cardX, y: cardY)

      let y = (cardY + 14) + CGFloat(sec.rawValue) * ((cardY + cardH + 8) - (cardY + 14)) / 4
      SectionMotif(kind: sec.motif, size: 18, still: true, drawn: true).frame(width: 18, height: 18)
        .position(x: 375 - 7 - 6, y: y)
      StatusBar()
      TopBar(p: p).offset(y: 52)
    }
  }

  @ViewBuilder var content: some View {
    switch sec {
    case .definition:
      body22(Text(definition))
    case .examples:
      body22(exampleText(examples[0])).textRenderer(Highlight())
    case .synonyms:
      Flow { ForEach(synonyms, id: \.self) { WordPill(text: $0, isSaved: saved.contains($0), p: p) } }.frame(width: cardW - inset * 2, alignment: .leading)
    case .antonyms:
      VStack(alignment: .leading, spacing: 24) {
        if p.dotted { HStack(spacing: 10) { DottedPill(w: 78); DottedPill(w: 96); DottedPill(w: 66) } }
        inline.font(.system(size: 22, weight: .medium)).tracking(-0.3).fixedSize(horizontal: false, vertical: true)
          .textRenderer(InlineActions(dotted: p.dotted))
      }
    case .origin:
      VStack(alignment: .leading, spacing: 40) {
        body22(Text("From Latin \(Text("petulantia").foregroundStyle(ink).fontWeight(.semibold)), ‘impudence’, from \(Text("petere").foregroundStyle(ink).fontWeight(.semibold)), ‘to aim at, attack’."))
        VStack(alignment: .leading, spacing: 16) {
          Text("Same root").font(.system(size: 15)).foregroundStyle(ink4)
          Flow { ForEach(roots, id: \.self) { WordPill(text: $0, isSaved: false, p: p) } }
        }
      }
    }
  }

  var inline: Text {
    func plain(_ s: String) -> Text { Text(s).foregroundStyle(ink4) }
    func action(_ s: String) -> Text { Text(s).foregroundStyle(inkAction).customAttribute(DashedRun()) }
    return Text("\(plain("No antonyms yet. "))\(action("Find"))\(plain(" antonyms or "))\(action("add"))\(plain(" your own"))")
  }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.frame(width: 375, height: 812).clipped().environment(\.colorScheme, .dark))
  r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  let rep = NSBitmapImageRep(cgImage: cg)
  try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.86])!.write(to: dir.appendingPathComponent(name + ".jpg"))
}

@main struct Render { @MainActor static func main() {
  for s in Sec.allCases {
    for b in [false, true] { for v in [false, true] {
      let extras: [Parts] = switch s {
      case .examples: [Parts(), Parts(count: true)]
      case .synonyms: [Parts(), Parts(count: true), Parts(solid: true), Parts(count: true, solid: true)]
      case .antonyms: [Parts(), Parts(dotted: true)]
      default: [Parts()]
      }
      for e in extras {
        var p = e; p.bold = b; p.chevron = v
        save(Page(sec: s, p: p), "\(s.name)-\(p.key.isEmpty ? "today" : p.key)")
      }
    } }
  }
  print("done")
} }
