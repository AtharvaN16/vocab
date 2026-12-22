import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }

struct RGB { var r, g, b: Double }
func rgb(_ v: UInt32) -> RGB { RGB(r: Double(v >> 16 & 0xFF) / 255, g: Double(v >> 8 & 0xFF) / 255, b: Double(v & 0xFF) / 255) }
func grey(_ w: Double) -> RGB { RGB(r: w, g: w, b: w) }
func col(_ c: RGB) -> Color { Color(.sRGB, red: c.r, green: c.g, blue: c.b) }
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { RGB(r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t) }
func scale(_ a: RGB, _ k: Double) -> RGB { RGB(r: a.r * k, g: a.g * k, b: a.b * k) }
func g(_ w: Double) -> Color { col(grey(w)) }

let wordPage = g(0.098), control = g(0.18)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOf: dir.appendingPathComponent("grain.png"))!; i.size = NSSize(width: 128, height: 128); return i }()

enum Sec: String, CaseIterable { case definition, synonyms, antonyms, origin
  var kind: SectionMotif.Kind { switch self { case .definition: .definitions; case .synonyms: .synonyms; case .antonyms: .antonyms; case .origin: .origin } }
  var label: String { switch self { case .definition: "Definition"; case .synonyms: "Synonyms"; case .antonyms: "Antonyms"; case .origin: "Origin" } }
  var tone: UInt32 { switch self { case .definition: 0x6F8DF5; case .synonyms: 0x6CC99D; case .antonyms: 0xEE5A66; case .origin: 0xE2906A } }
  var hi: UInt32 { switch self { case .definition: 0xA9C6FF; case .synonyms: 0xBDEED2; case .antonyms: 0xFFC2C6; case .origin: 0xFFD6C2 } }
}
enum Look: String, CaseIterable { case text, tiles }

struct Palette {
  let surface = g(0.185), inner = g(0.24), label = ink2, body = ink, mid = ink3, faint = ink4, block = g(0.85), blockInk = g(0.12)
  init(_ s: Sec, strength: Double) {}
}

let word = "Lambent"
let def1 = "Glowing or flickering softly over a surface."
let synonyms = ["Luminous", "Flickering", "Glowing", "Radiant", "Shimmering"], savedSyn = "Luminous"
let antonyms = ["Dull", "Leaden", "Flat"]

func example(_ base: Color, _ hi: Color) -> Text {
  Text("“The \(Text("lambent").foregroundStyle(hi)) candlelight softened every face at the table.”").foregroundStyle(base)
}

struct Grain: View {
  var opacity = 0.5
  var body: some View { Image(nsImage: grain).resizable(resizingMode: .tile).blendMode(.overlay).opacity(opacity) }
}

struct Motif: View {
  let sec: Sec; var size: CGFloat = 30
  var body: some View { SectionMotif(kind: sec.kind, size: size, still: true, drawn: true).frame(width: size, height: size) }
}

struct StatusBar: View {
  var body: some View {
    HStack {
      Text("9:41").font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
      Spacer()
      HStack(spacing: 6) { Image(systemName: "cellularbars"); Image(systemName: "wifi"); Image(systemName: "battery.100") }
        .font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
    }
    .padding(.horizontal, 32).frame(width: 375, height: 44).offset(y: 6)
  }
}

struct RoundKey<Content: View>: View {
  var size: CGFloat = 44; var fill: Color = control
  @ViewBuilder let content: Content
  var body: some View { ZStack { Circle().fill(fill); content }.frame(width: size, height: size) }
}

struct TopBar: View {
  var body: some View {
    ZStack(alignment: .topLeading) {
      RoundKey { Image(systemName: "xmark").font(.system(size: 18, weight: .heavy)).foregroundStyle(ink) }.offset(x: 20)
      RoundKey { Image(systemName: "sparkle").font(.system(size: 19, weight: .heavy)).foregroundStyle(ink) }.offset(x: 207)
      RoundKey { FilledIcon(glyph: BookmarkIcon(), lineWidth: 1.6).foregroundStyle(ink).frame(width: 19, height: 19) }.offset(x: 259)
      RoundKey { FilledIcon(glyph: EditIcon(), lineWidth: 1.6).foregroundStyle(ink).frame(width: 19, height: 19) }.offset(x: 311)
    }
    .frame(width: 375, height: 44, alignment: .topLeading)
  }
}

struct Pager: View {
  let n: Int; var active = 0; let on: Color; let onInk: Color; let off: Color
  var body: some View {
    HStack(spacing: 2) {
      ForEach(0..<n, id: \.self) { i in
        Text("\(i + 1)").font(.system(size: 15, weight: .heavy)).monospacedDigit()
          .foregroundStyle(i == active ? onInk : off)
          .frame(width: 30, height: 26)
          .background { if i == active { Capsule().fill(on) } }
      }
    }
  }
}

struct Flow: Layout {
  var h: CGFloat = 14, v: CGFloat = 6
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    let w = proposal.width ?? 300; var x: CGFloat = 0, y: CGFloat = 0, line: CGFloat = 0
    for s in subviews { let z = s.sizeThatFits(.unspecified); if x > 0 && x + z.width > w { x = 0; y += line + v; line = 0 }; x += z.width + h; line = max(line, z.height) }
    return CGSize(width: w, height: y + line)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    var x = b.minX, y = b.minY, line: CGFloat = 0
    for s in subviews { let z = s.sizeThatFits(.unspecified); if x > b.minX && x + z.width > b.maxX { x = b.minX; y += line + v; line = 0 }; s.place(at: CGPoint(x: x, y: y), proposal: .unspecified); x += z.width + h; line = max(line, z.height) }
  }
}

struct Tile<Content: View>: View {
  let fill: Color; var dotted: Color? = nil; var minH: CGFloat = 54
  @ViewBuilder let content: Content
  var body: some View {
    content.frame(maxWidth: .infinity, minHeight: minH, alignment: .leading).padding(.horizontal, 16)
      .background {
        let r = RoundedRectangle(cornerRadius: 16, style: .continuous)
        if let dotted { r.strokeBorder(dotted, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 7])) } else { r.fill(fill) }
      }
  }
}

struct Page: View {
  let sec: Sec; let look: Look; let strength: Double
  var body: some View {
    let p = Palette(sec, strength: strength)
    ZStack(alignment: .topLeading) {
      wordPage
      Grain(opacity: 0.45)
      HStack(spacing: 16) {
        Text(word).font(.system(size: 40, weight: .heavy)).tracking(-1.1).foregroundStyle(ink)
        Image(systemName: "speaker.wave.2.fill").font(.system(size: 21, weight: .semibold)).foregroundStyle(ink3)
      }
      .offset(x: 32, y: 124)

      ZStack(alignment: .topLeading) {
        p.surface
        Grain(opacity: 0.35)
        HStack(spacing: 10) {
          Motif(sec: sec, size: 24)
          Text(sec.label).font(.system(size: 17, weight: .heavy)).foregroundStyle(p.label)
        }
        .offset(x: 22, y: 26)
        content(p).frame(width: 343 - 44, alignment: .topLeading).offset(x: 22, y: 80)
        if sec == .definition { Pager(n: 2, on: p.label, onInk: p.surface, off: p.faint).offset(x: 16, y: 500 - 26 - 20) }
      }
      .frame(width: 343, height: 500, alignment: .topLeading)
      .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
      .offset(x: 16, y: 231)

      Circle().fill(ink3).frame(width: 12, height: 12).offset(x: 356, y: 238)
      StatusBar()
      TopBar().offset(y: 52)
    }
  }

  @ViewBuilder func content(_ p: Palette) -> some View {
    switch (sec, look) {
    case (.definition, .text):
      VStack(alignment: .leading, spacing: 22) {
        Text(def1).font(.system(size: 32, weight: .heavy)).tracking(-1).foregroundStyle(p.body)
        example(p.mid, p.body).font(.system(size: 20, weight: .semibold)).lineSpacing(3)
      }
    case (.definition, .tiles):
      VStack(alignment: .leading, spacing: 18) {
        Text(def1).font(.system(size: 32, weight: .heavy)).tracking(-1).foregroundStyle(p.body)
        Tile(fill: p.inner) { example(p.mid, p.body).font(.system(size: 19, weight: .semibold)).lineSpacing(3).padding(.vertical, 16) }
      }
    case (.synonyms, .text), (.antonyms, .text):
      Flow(h: 14, v: 2) {
        ForEach(sec == .synonyms ? synonyms : antonyms, id: \.self) { w in
          Text(w).font(.system(size: 36, weight: .heavy)).tracking(-1.2).foregroundStyle(w == savedSyn ? p.body : p.mid)
        }
      }
    case (.synonyms, .tiles), (.antonyms, .tiles):
      VStack(spacing: 8) {
        ForEach(sec == .synonyms ? synonyms : antonyms, id: \.self) { w in
          let saved = w == savedSyn
          Tile(fill: saved ? p.block : p.inner) {
            HStack(spacing: 12) {
              if saved {
                Image(systemName: "checkmark.circle.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(p.blockInk)
              } else {
                Image(systemName: "plus.circle.fill").font(.system(size: 20, weight: .bold)).foregroundStyle(p.faint)
              }
              Text(w).font(.system(size: 20, weight: .heavy)).foregroundStyle(saved ? p.blockInk : p.mid)
            }
          }
        }
      }
    case (.origin, .text):
      VStack(alignment: .leading, spacing: 4) {
        Text("Lambere").font(.system(size: 60, weight: .heavy)).tracking(-2.2).foregroundStyle(p.body)
        Text("Latin, “to lick”").font(.system(size: 22, weight: .bold)).foregroundStyle(p.mid)
        Text("The light seems to lick the surface it touches.").font(.system(size: 20, weight: .semibold)).lineSpacing(3).foregroundStyle(p.mid).padding(.top, 22)
      }
    case (.origin, .tiles):
      VStack(alignment: .leading, spacing: 12) {
        Tile(fill: p.inner) {
          VStack(alignment: .leading, spacing: 2) {
            Text("Latin").font(.system(size: 14, weight: .bold)).foregroundStyle(p.faint)
            Text("Lambere").font(.system(size: 34, weight: .heavy)).tracking(-1).foregroundStyle(p.body)
            Text("“To lick”").font(.system(size: 18, weight: .semibold)).foregroundStyle(p.mid)
          }.padding(.vertical, 14)
        }
        Text("The light seems to lick the surface it touches.").font(.system(size: 19, weight: .medium)).lineSpacing(3).foregroundStyle(p.mid).padding(.horizontal, 4).padding(.top, 4)
        Tile(fill: .clear, dotted: p.faint) {
          Text("No same-root words").font(.system(size: 17, weight: .bold)).foregroundStyle(p.faint)
        }.padding(.top, 6)
      }
    }
  }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.frame(width: 375, height: 812).clipped().environment(\.colorScheme, .dark))
  r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  let rep = NSBitmapImageRep(cgImage: cg)
  try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.88])!.write(to: dir.appendingPathComponent(name + ".jpg"))
}

@main struct Render { @MainActor static func main() {
  for s in Sec.allCases { for l in Look.allCases { for (n, k) in [("grey", 0.0)] {
    save(Page(sec: s, look: l, strength: k), "\(l.rawValue)-\(n)-\(s.rawValue)")
  } } }
  print("done")
} }
