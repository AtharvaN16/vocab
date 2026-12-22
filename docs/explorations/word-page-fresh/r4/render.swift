import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: Double) -> Color { Color(.sRGB, white: w) }

let wordPage = g(0.098), control = g(0.18), card = g(0.185), inner = g(0.24)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40), ink5 = g(0.26)
let lilac = Color(.sRGB, red: 0xA8 / 255.0, green: 0x9A / 255.0, blue: 0xCC / 255.0)
let red = Color(.sRGB, red: 0.93, green: 0.36, blue: 0.40)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOf: dir.appendingPathComponent("grain.png"))!; i.size = NSSize(width: 128, height: 128); return i }()

struct Entry { let word: String; let defs: [(String, [String])] }
let lambent = Entry(word: "Lambent", defs: [
  ("Glowing or flickering softly over a surface.", ["The lambent candlelight softened every face at the table.", "Lambent flames licked the edges of the grate."]),
  ("Light and brilliant in wit or style.", ["Her lambent humour kept the long dinner alive."]),
])
let loamy = Entry(word: "Loamy", defs: [
  ("Made up of loam or possessing loam-like qualities, often used to describe fertile, well-balanced soil with good water retention.", ["The loamy soil along the river grew the best tomatoes in the valley."]),
  ("Earthy in smell or feel.", []),
])

func defSize(_ s: String) -> CGFloat { s.count <= 70 ? 32 : s.count <= 140 ? 26 : 22 }

func example(_ s: String, _ word: String, base: Color, hi: Color) -> Text {
  guard let r = s.range(of: word, options: .caseInsensitive) else { return Text("“\(s)”").foregroundStyle(base) }
  return Text("“\(String(s[..<r.lowerBound]))\(Text(String(s[r])).foregroundStyle(hi))\(String(s[r.upperBound...]))”").foregroundStyle(base)
}

struct Balanced: Layout {
  var maxWidth: CGFloat; var on: Bool
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let s = subviews.first else { return .zero }
    let w = min(proposal.width ?? maxWidth, maxWidth)
    let base = s.sizeThatFits(ProposedViewSize(width: w, height: nil))
    guard on else { return CGSize(width: w, height: base.height) }
    var lo = w * 0.4, hi = w
    for _ in 0..<16 { let mid = (lo + hi) / 2; if s.sizeThatFits(ProposedViewSize(width: mid, height: nil)).height > base.height + 0.5 { lo = mid } else { hi = mid } }
    return CGSize(width: hi, height: base.height)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    subviews.first?.place(at: b.origin, proposal: ProposedViewSize(width: b.width, height: b.height))
  }
}

struct Grain: View {
  var opacity = 0.45
  var body: some View { Image(nsImage: grain).resizable(resizingMode: .tile).blendMode(.overlay).opacity(opacity) }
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

struct ReadBar: View {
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

struct EditBar: View {
  var body: some View {
    ZStack {
      Text("Edit").font(.system(size: 17, weight: .bold)).foregroundStyle(ink)
      HStack { Spacer(); Text("Done").font(.system(size: 17, weight: .bold)).foregroundStyle(g(0.1)).padding(.horizontal, 20).frame(height: 44).background(Capsule().fill(ink)) }
        .padding(.horizontal, 20)
    }
    .frame(width: 375, height: 44)
  }
}

struct Pager: View {
  let n: Int; var active = 0; var addSlot = false
  var body: some View {
    HStack(spacing: 2) {
      ForEach(0..<n, id: \.self) { i in
        Text("\(i + 1)").font(.system(size: 15, weight: .heavy)).monospacedDigit()
          .foregroundStyle(i == active ? card : ink4)
          .frame(width: 30, height: 26)
          .background { if i == active { Capsule().fill(ink) } }
      }
      if addSlot {
        Image(systemName: "plus").font(.system(size: 12, weight: .heavy)).foregroundStyle(ink4)
          .frame(width: 30, height: 26)
          .background(Capsule().strokeBorder(ink5, style: StrokeStyle(lineWidth: 1.8, lineCap: .round, dash: [0.1, 5])))
          .padding(.leading, 4)
      }
    }
  }
}

struct Label: View {
  var body: some View {
    HStack(spacing: 10) {
      SectionMotif(kind: .definitions, size: 24, still: true, drawn: true).frame(width: 24, height: 24)
      Text("Definition").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink2)
    }
  }
}

struct Dotted<Content: View>: View {
  @ViewBuilder let content: Content
  var body: some View {
    content.frame(maxWidth: .infinity, minHeight: 50)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(ink5, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 7])))
  }
}

struct Reading: View {
  let e: Entry; let width: CGFloat; let balanced: Bool; var guide = false
  var body: some View {
    let (d, ex) = e.defs[0]
    ZStack(alignment: .topLeading) {
      wordPage; Grain()
      HStack(spacing: 16) {
        Text(e.word).font(.system(size: 40, weight: .heavy)).tracking(-1.1).foregroundStyle(ink)
        Image(systemName: "speaker.wave.2.fill").font(.system(size: 21, weight: .semibold)).foregroundStyle(ink3)
      }
      .offset(x: 32, y: 124)
      ZStack(alignment: .topLeading) {
        card; Grain(opacity: 0.35)
        if guide { Rectangle().fill(Color(.sRGB, red: 0.9, green: 0.3, blue: 0.3, opacity: 0.18)).frame(width: 1.5, height: 500).offset(x: 22 + width) }
        Label().offset(x: 22, y: 26)
        VStack(alignment: .leading, spacing: 22) {
          Balanced(maxWidth: width, on: balanced) {
            Text(d).font(.system(size: defSize(d), weight: .heavy)).tracking(defSize(d) > 30 ? -1 : -0.7).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
          }
          if let x = ex.first {
            Balanced(maxWidth: width, on: balanced) {
              example(x, e.word, base: ink3, hi: ink).font(.system(size: 20, weight: .semibold)).lineSpacing(3).fixedSize(horizontal: false, vertical: true)
            }
          }
        }
        .offset(x: 22, y: 80)
        Pager(n: e.defs.count).offset(x: 16, y: 500 - 26 - 20)
      }
      .frame(width: 343, height: 500, alignment: .topLeading)
      .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
      .offset(x: 16, y: 231)
      Circle().fill(ink3).frame(width: 12, height: 12).offset(x: 356, y: 238)
      StatusBar(); ReadBar().offset(y: 52)
    }
  }
}

struct EditShell<Content: View>: View {
  @ViewBuilder let content: Content
  var body: some View {
    ZStack(alignment: .topLeading) {
      wordPage; Grain()
      ZStack(alignment: .topLeading) { card; Grain(opacity: 0.35); content }
        .frame(width: 343, height: 672, alignment: .topLeading)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .offset(x: 16, y: 112)
      StatusBar(); EditBar().offset(y: 52)
    }
  }
}

struct ToolKey: View {
  let symbol: String; var tint: Color = ink2
  var body: some View { RoundKey(size: 36, fill: inner) { Image(systemName: symbol).font(.system(size: 14, weight: .heavy)).foregroundStyle(tint) } }
}

struct EditInPlace: View {
  let e: Entry
  var body: some View {
    let (d, ex) = e.defs[0]
    EditShell {
      HStack {
        Label(); Spacer()
        HStack(spacing: 8) { ToolKey(symbol: "sparkle", tint: lilac); ToolKey(symbol: "trash.fill", tint: red) }
      }
      .frame(width: 343 - 40).offset(x: 22, y: 20)
      VStack(alignment: .leading, spacing: 10) {
        Text(d).font(.system(size: 28, weight: .heavy)).tracking(-0.8).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
          .padding(16).frame(maxWidth: .infinity, alignment: .leading)
          .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(inner))
        Text("Examples").font(.system(size: 15, weight: .heavy)).foregroundStyle(ink4).padding(.top, 14).padding(.leading, 4)
        ForEach(ex, id: \.self) { x in
          HStack(alignment: .top, spacing: 10) {
            example(x, e.word, base: ink3, hi: ink).font(.system(size: 18, weight: .semibold)).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
            Image(systemName: "xmark.circle.fill").font(.system(size: 18, weight: .bold)).foregroundStyle(ink4).padding(.top, 1)
          }
          .padding(16).background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(inner))
        }
        HStack(spacing: 8) {
          Dotted { HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .heavy)); Text("Add") .font(.system(size: 17, weight: .heavy)) }.foregroundStyle(ink3) }
          Dotted { HStack(spacing: 7) { Image(systemName: "sparkle").font(.system(size: 14, weight: .heavy)).foregroundStyle(lilac); Text("Generate").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink3) } }
        }
      }
      .frame(width: 343 - 32).offset(x: 16, y: 72)
      Pager(n: e.defs.count, addSlot: true).offset(x: 16, y: 672 - 26 - 20)
    }
  }
}

struct EditList: View {
  let e: Entry
  var body: some View {
    EditShell {
      Label().offset(x: 22, y: 26)
      VStack(alignment: .leading, spacing: 10) {
        ForEach(Array(e.defs.enumerated()), id: \.offset) { i, m in
          VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 12) {
              Text("\(i + 1)").font(.system(size: 15, weight: .heavy)).monospacedDigit().foregroundStyle(ink3).frame(width: 30, height: 26).background(Capsule().fill(control))
              Text(m.0).font(.system(size: 20, weight: .heavy)).tracking(-0.4).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true).padding(.top, 1)
              Spacer(minLength: 0)
              Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(ink3).frame(width: 30, height: 30).background(Circle().fill(control))
            }
            ForEach(m.1, id: \.self) { x in
              example(x, e.word, base: ink3, hi: ink2).font(.system(size: 16, weight: .semibold)).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.leading, 42).padding(.trailing, 30)
            }
          }
          .padding(14).frame(maxWidth: .infinity, alignment: .leading)
          .background(RoundedRectangle(cornerRadius: 18, style: .continuous).fill(inner))
        }
      }
      .frame(width: 343 - 32).offset(x: 16, y: 72)
      HStack(spacing: 8) {
        HStack(spacing: 7) { Image(systemName: "plus").font(.system(size: 13, weight: .heavy)); Text("Add").font(.system(size: 17, weight: .heavy)) }
          .foregroundStyle(ink).padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(inner))
        HStack(spacing: 7) { Image(systemName: "sparkle").font(.system(size: 14, weight: .heavy)).foregroundStyle(lilac); Text("Generate").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink) }
          .padding(.horizontal, 18).frame(height: 44).background(Capsule().fill(inner))
      }
      .frame(width: 343 - 32, alignment: .trailing).offset(x: 16, y: 672 - 44 - 16)
    }
  }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.frame(width: 375, height: 812).clipped().environment(\.colorScheme, .dark))
  r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  try! NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.88])!.write(to: dir.appendingPathComponent(name + ".jpg"))
}

@main struct Render { @MainActor static func main() {
  for (n, e) in [("short", lambent), ("long", loamy)] {
    for w: CGFloat in [299, 280, 260] { for b in [false, true] {
      save(Reading(e: e, width: w, balanced: b), "read-\(Int(w))-\(b ? "bal" : "rag")-\(n)")
    } }
    save(EditInPlace(e: e), "edit-place-\(n)")
    save(EditList(e: e), "edit-list-\(n)")
  }
  print("done")
} }
