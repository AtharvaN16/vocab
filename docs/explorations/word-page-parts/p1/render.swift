import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: Double) -> Color { Color(.sRGB, red: w, green: w, blue: w) }

let wordPage = g(0.08), card = g(0.13), control = g(0.18)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40), inkBody = g(0.65)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])

struct Entry { let word, respell, def: String }
let short = Entry(word: "Lambent", respell: "LAM·buhnt", def: "Glowing or flickering softly over a surface.")
let long = Entry(word: "Perspicacious", respell: "pur·spi·KAY·shuhs", def: "Having a ready insight into and understanding of things; mentally sharp.")


struct Balanced: Layout {
  let maxWidth: CGFloat
  func width(_ sub: LayoutSubview) -> CGFloat {
    let h0 = sub.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil)).height
    var w = maxWidth
    while w > 100 && sub.sizeThatFits(ProposedViewSize(width: w - 1, height: nil)).height <= h0 + 0.5 { w -= 1 }
    return w
  }
  func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
    guard let sub = subviews.first else { return .zero }
    let w = width(sub)
    return CGSize(width: w, height: sub.sizeThatFits(ProposedViewSize(width: w, height: nil)).height)
  }
  func placeSubviews(in b: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
    guard let sub = subviews.first else { return }
    sub.place(at: CGPoint(x: b.midX, y: b.minY), anchor: .top, proposal: ProposedViewSize(width: b.width, height: nil))
  }
}

enum Option: String, CaseIterable { case today, cardface, page, centred }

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

struct Speaker: View {
  var size: CGFloat = 24
  var body: some View { Image(systemName: "speaker.wave.2.fill").font(.system(size: size, weight: .semibold)).foregroundStyle(ink3) }
}

struct WordLine: View {
  let e: Entry; let size: CGFloat; let width: CGFloat
  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 14) {
      Text(e.word).font(.system(size: size, weight: .heavy)).tracking(-size * 0.025).foregroundStyle(ink)
        .lineLimit(1).minimumScaleFactor(32 / 44)
      Speaker().offset(y: -6).fixedSize()
    }
    .frame(width: width, alignment: .leading)
  }
}

struct Phone: View {
  let o: Option; let e: Entry
  var body: some View {
    ZStack(alignment: .topLeading) {
      wordPage
      switch o {
      case .today:
        WordLine(e: e, size: 40, width: 311).offset(x: 32, y: 124)
        ZStack(alignment: .topLeading) {
          RoundedRectangle(cornerRadius: 28, style: .continuous).fill(card).shadow(color: .black.opacity(0.35), radius: 20, y: 10)
          VStack(alignment: .leading, spacing: 28) {
            Text("Definition").font(.system(size: 26, weight: .semibold)).foregroundStyle(ink2)
            Text(e.def).font(.system(size: 22, weight: .medium)).tracking(-0.3).foregroundStyle(inkBody).fixedSize(horizontal: false, vertical: true)
          }
          .frame(width: 263, alignment: .leading).offset(x: 32, y: 22)
        }
        .frame(width: 327, height: 501, alignment: .topLeading).offset(x: 24, y: 231)
      case .cardface:
        ZStack(alignment: .topLeading) {
          RoundedRectangle(cornerRadius: 28, style: .continuous).fill(card).shadow(color: .black.opacity(0.35), radius: 20, y: 10)
          VStack(alignment: .leading, spacing: 14) {
            WordLine(e: e, size: 44, width: 263)
            Balanced(maxWidth: 263) { Text(e.def).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3) }
          }
          .frame(width: 263, alignment: .leading).offset(x: 32, y: 32)
        }
        .frame(width: 327, height: 458, alignment: .topLeading).offset(x: 24, y: 136)
      case .page:
        VStack(alignment: .leading, spacing: 14) {
          WordLine(e: e, size: 44, width: 311)
          Balanced(maxWidth: 311) { Text(e.def).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3) }
        }
        .offset(x: 32, y: 150)
      case .centred:
        VStack(spacing: 0) {
          Text(e.word).font(.system(size: 52, weight: .heavy)).tracking(-1.3).foregroundStyle(ink)
            .lineLimit(1).minimumScaleFactor(32 / 52).frame(width: 331)
          HStack(spacing: 8) {
            Text(e.respell).font(.system(size: 15, weight: .medium)).foregroundStyle(ink3)
            Speaker(size: 13)
          }
          .padding(.horizontal, 14).frame(height: 32).background(control, in: Capsule()).padding(.top, 14)
          Balanced(maxWidth: 300) { Text(e.def).font(.system(size: 26, weight: .semibold)).tracking(-0.26).foregroundStyle(ink3)
            .multilineTextAlignment(.center).lineSpacing(2) }.padding(.top, 30)
        }
        .frame(width: 375).offset(y: 250)
      }
      StatusBar()
      TopBar().offset(y: 52)
    }
  }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.frame(width: 375, height: 812).clipped().environment(\.colorScheme, .dark))
  r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  try! NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.88])!
    .write(to: dir.appendingPathComponent(name + ".jpg"))
}

@main struct Render { @MainActor static func main() {
  for o in Option.allCases {
    save(Phone(o: o, e: short), "\(o.rawValue)-short")
    save(Phone(o: o, e: long), "\(o.rawValue)-long")
  }
  print("done")
} }
