import SwiftUI
import AppKit

func g(_ w: CGFloat) -> Color { Color(white: w) }
let page = g(0.06), card = g(0.13), control = g(0.18)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40), ink5 = g(0.26)
let W: CGFloat = 327, H: CGFloat = 327 * 1.4
let out = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOfFile: CommandLine.arguments[2])!; i.size = NSSize(width: 128, height: 128); return i }()
let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)

struct Entry { let word: String, definition: String }
let words: [(String, Entry)] = [
  ("lambent", Entry(word: "Lambent", definition: "Brushing or flickering gently over a surface.")),
  ("susurrus", Entry(word: "Susurrus", definition: "A soft murmuring or rustling sound.")),
  ("pellucid", Entry(word: "Pellucid", definition: "Translucently clear in meaning or style.")),
  ("petrichor", Entry(word: "Petrichor", definition: "The smell of earth after rain.")),
  ("halcyon", Entry(word: "Halcyon", definition: "Calm and peaceful, often of a time past.")),
  ("laconic", Entry(word: "Laconic", definition: "Using very few words.")),
  ("ineffable", Entry(word: "Ineffable", definition: "Too great to be put into words.")),
  ("aplomb", Entry(word: "Aplomb", definition: "Self-confidence; poise; composure.")),
  ("limpid", Entry(word: "Limpid", definition: "Clear and transparent.")),
  ("elegiac", Entry(word: "Elegiac", definition: "Sad in a gentle, thoughtful way.")),
  ("wistful", Entry(word: "Wistful", definition: "Full of a vague, gentle longing.")),
]

struct Light: View {
  var body: some View {
    let stops = stride(from: 0.0, through: 1.0, by: 0.125).map { t -> Gradient.Stop in
      let s = 1 - t; return .init(color: .white.opacity(0.05 * s * s * (3 - 2 * s)), location: t) }
    GeometryReader { p in
      let w = p.size.width, h = p.size.height, r = 0.95 * hypot(w, h)
      RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: r)
        .frame(width: r * 2, height: r * 2).position(x: w / 2, y: h / 2).offset(x: -0.3 * w, y: -0.3 * h)
    }
    .overlay {
      shape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.08), location: 0), .init(color: .white.opacity(0), location: 0.4)],
                                        startPoint: UnitPoint(x: 0.5 - 0.3536, y: 0.5 - 0.3536), endPoint: UnitPoint(x: 0.5 + 0.3536, y: 0.5 + 0.3536)), lineWidth: 1)
    }
  }
}
struct DeckPaper: View {
  var body: some View {
    ZStack { Image(nsImage: grain).resizable(resizingMode: .tile); Light() }.frame(width: W, height: H).clipShape(shape)
  }
}
struct SheetPaper: View {
  var body: some View {
    ZStack { Image(nsImage: grain).resizable(resizingMode: .tile); Color.white.opacity((0.18 - 0.13) / (1 - 0.13)) }
      .clipShape(shape).overlay { shape.strokeBorder(.white.opacity(0.1), lineWidth: 1.5 / 0.72) }.frame(width: W, height: H)
  }
}
struct WaitPaper: View {
  var body: some View {
    shape.fill(.white.opacity(0.045)).overlay { shape.strokeBorder(.white.opacity(0.1), lineWidth: 1.5 / 0.52) }.frame(width: W, height: H)
  }
}
struct Title: View {
  let e: Entry
  var body: some View {
    Text(e.word).font(.system(size: 44, weight: .heavy)).tracking(-1.1).foregroundStyle(ink).lineLimit(1).padding(.bottom, 6)
      .padding(32).frame(width: W, height: H, alignment: .topLeading)
  }
}
struct Meaning: View {
  let e: Entry
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(e.word).font(.system(size: 44, weight: .heavy)).tracking(-1.1).lineLimit(1).padding(.bottom, 6).hidden()
      Text(e.definition).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(32).frame(width: W, height: H, alignment: .topLeading)
  }
}
struct Foot: View {
  var body: some View {
    Text("+2 more").font(.system(size: 15, weight: .medium)).foregroundStyle(ink4).padding(.bottom, 28).frame(width: W, height: H, alignment: .bottom)
  }
}

struct Status: View {
  var body: some View {
    ZStack(alignment: .topLeading) {
      Text("9:41").font(.system(size: 16, weight: .semibold)).foregroundStyle(ink).frame(width: 80).offset(x: 9, y: 14)
      HStack(spacing: 5) {
        Image(systemName: "cellularbars"); Image(systemName: "wifi"); Image(systemName: "battery.100")
      }.font(.system(size: 14, weight: .semibold)).foregroundStyle(ink).frame(width: 80, alignment: .trailing).offset(x: 281, y: 15)
    }.frame(width: 375, height: 44, alignment: .topLeading)
  }
}
struct Chrome: View {
  let title: String
  let back: Bool
  var body: some View {
    ZStack(alignment: .topLeading) {
      page
      ZStack {
        Text(title).font(.system(size: 20, weight: .bold)).foregroundStyle(ink)
        HStack {
          ZStack { Circle().fill(control); Image(systemName: back ? "chevron.left" : "ellipsis").font(.system(size: 18, weight: .heavy)).foregroundStyle(ink) }.frame(width: 48, height: 48)
          Spacer()
        }.padding(.horizontal, 20)
      }.frame(width: 375, height: 48).offset(y: 52)
      Text("Study").font(.system(size: 18, weight: .semibold)).foregroundStyle(ink).padding(.horizontal, 24).frame(height: 48)
        .background(control, in: Capsule()).frame(width: 351, alignment: .trailing).offset(y: 722)
    }.frame(width: 375, height: 812)
  }
}
struct Counter: View {
  let i: Int, n: Int
  var body: some View {
    HStack(spacing: 8) {
      Text(verbatim: "\(i)/\(n)").font(.system(size: 34, weight: .heavy).monospacedDigit()).foregroundStyle(ink2)
      Image(systemName: "chevron.up.chevron.down").font(.system(size: 20, weight: .heavy)).foregroundStyle(ink4)
    }.frame(width: 190, height: 48, alignment: .leading)
  }
}

struct Panel: View {
  func tab(_ title: String, on: Bool, @ViewBuilder icon: () -> some View) -> some View {
    HStack(spacing: 7) { icon(); Text(title).font(.system(size: 19, weight: .semibold)).tracking(-0.2) }
      .foregroundStyle(on ? ink : ink5).padding(.horizontal, 16).frame(maxWidth: .infinity).frame(height: 44)
      .background { if on { RoundedRectangle(cornerRadius: 20, style: .continuous).fill(control) } }
  }
  var body: some View {
    ZStack(alignment: .top) {
      RoundedRectangle(cornerRadius: 32, style: .continuous).fill(.black)
      RoundedRectangle(cornerRadius: 24, style: .continuous).fill(card).padding(.horizontal, 8).padding(.bottom, 8).padding(.top, 68)
      EqualWidthHStack(spacing: 4) {
        tab("Search", on: true) { Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold)) }
        tab("Ask AI", on: false) { SparkleShape().fill(ink5).frame(width: 16, height: 16) }
      }
      .frame(maxWidth: .infinity, alignment: .leading).padding(.top, 12).padding(.horizontal, 12)
      ZStack {
        Circle().fill(control)
        ZStack {
          MicWaveShape(progress: 0).stroke(style: StrokeStyle(lineWidth: 2.2 * 22 / 24, lineCap: .round, lineJoin: .round))
          MicWaveShape(progress: 0, capsuleOnly: true).fill()
        }.foregroundStyle(ink).frame(width: 22, height: 22)
      }.frame(width: 44, height: 44).padding(20).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
    }.frame(width: 359, height: 396.36)
  }
}

struct Key: View {
  let title: String, ink: Color, fill: Color, symbol: String?
  var sparkle = false
  var body: some View {
    HStack(spacing: 8) {
      if let symbol { Image(systemName: symbol) }
      if sparkle { SparkleShape().fill(LinearGradient(colors: [Color(red: 0xE0/255, green: 0xDB/255, blue: 0xF0/255), Color(red: 0x86/255, green: 0x77/255, blue: 0xB4/255)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 20, height: 20) }
      Text(title)
    }
    .font(.system(size: 17, weight: .semibold)).foregroundStyle(ink).frame(width: 158.5, height: 52).background(fill, in: Capsule())
  }
}
struct Toast: View {
  let text: String
  var body: some View {
    HStack(spacing: 8) { Image(systemName: "checkmark").font(.system(size: 14, weight: .bold)); Text(text) }
      .font(.system(size: 15, weight: .semibold)).foregroundStyle(page).padding(.horizontal, 18).padding(.vertical, 4).frame(minHeight: 44)
      .background(ink, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
      .shadow(color: .black.opacity(0.12), radius: 16, y: 6).frame(width: 375, height: 110)
  }
}

struct Keyboard: View {
  func key(_ s: String, _ w: CGFloat, size: CGFloat = 23, symbol: Bool = false, fill: Color = g(0.27)) -> some View {
    ZStack {
      RoundedRectangle(cornerRadius: 8, style: .continuous).fill(fill)
      if symbol { Image(systemName: s).font(.system(size: size, weight: .regular)) } else { Text(s).font(.system(size: size)) }
    }.foregroundStyle(.white).frame(width: w, height: 42)
  }
  func row(_ s: String) -> some View { HStack(spacing: 6) { ForEach(Array(s.map(String.init).enumerated()), id: \.offset) { key($0.element, 30.8) } } }
  var body: some View {
    ZStack(alignment: .top) {
      UnevenRoundedRectangle(topLeadingRadius: 26, topTrailingRadius: 26, style: .continuous).fill(g(0.105))
      HStack { Spacer(); Rectangle().fill(g(0.2)).frame(width: 1, height: 24); Spacer(); Rectangle().fill(g(0.2)).frame(width: 1, height: 24); Spacer() }.padding(.top, 13)
      VStack(spacing: 12) {
        row("qwertyuiop"); row("asdfghjkl")
        HStack(spacing: 0) { key("shift", 42, size: 18, symbol: true); Spacer(); row("zxcvbnm"); Spacer(); key("delete.left", 42, size: 18, symbol: true) }.padding(.horizontal, 6.5)
        HStack(spacing: 6) { key("123", 40, size: 16); key("face.smiling", 40, size: 20, symbol: true); key("", 178); key("magnifyingglass", 86, size: 19, symbol: true, fill: Color(red: 0, green: 0.48, blue: 1)) }
      }.padding(.top, 52)
      HStack { Image(systemName: "globe"); Spacer(); Image(systemName: "mic") }.font(.system(size: 25, weight: .regular)).foregroundStyle(g(0.8)).padding(.horizontal, 29).padding(.top, 281)
    }.frame(width: 375, height: 335)
  }
}

@MainActor func save(_ v: some View, _ name: String, _ scale: CGFloat = 3) {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = scale
  let rep = NSBitmapImageRep(cgImage: r.cgImage!)
  try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name + ".png"))
}

@main struct Main {
  @MainActor static func main() {
    save(DeckPaper(), "deck-paper"); save(SheetPaper(), "sheet-paper"); save(WaitPaper(), "wait-paper")
    save(shape.fill(g(0.105)).frame(width: W - 36, height: H), "plate-near"); save(shape.fill(g(0.085)).frame(width: W - 72, height: H), "plate-far")
    save(Status(), "status"); save(Chrome(title: "All words", back: false), "chrome-all"); save(Chrome(title: "Literary", back: true), "chrome-lit")
    save(Panel(), "panel"); save(Keyboard(), "keyboard", 2); save(Foot(), "foot")
    save(UnevenRoundedRectangle(topLeadingRadius: 32, topTrailingRadius: 32, style: .continuous).fill(card).frame(width: 359, height: 300), "sheet-top")
    save(UnevenRoundedRectangle(bottomLeadingRadius: 32, bottomTrailingRadius: 32, style: .continuous).fill(card).frame(width: 359, height: 300), "sheet-bottom")
    save(Key(title: "Cancel", ink: ink, fill: control, symbol: nil), "key-cancel")
    save(Key(title: "Ask AI", ink: ink, fill: control, symbol: nil, sparkle: true), "key-ask")
    save(Key(title: "Add", ink: ink4, fill: control, symbol: "plus"), "key-off")
    save(Key(title: "Add", ink: page, fill: ink, symbol: "plus"), "key-add")
    save(Key(title: "Added", ink: page, fill: ink, symbol: "checkmark"), "key-added")
    save(Toast(text: "Word saved"), "toast-saved"); save(Toast(text: "Added to Literary"), "toast-lit")
    for (id, e) in words { save(Title(e: e), "title-\(id)"); save(Meaning(e: e), "mean-\(id)") }
    for n in 34...39 { save(Counter(i: 12, n: n), "c-12-\(n)"); save(Counter(i: 1, n: n), "c-1-\(n)") }
    for n in 8...13 { save(Counter(i: 4, n: n), "c-4-\(n)"); save(Counter(i: 1, n: n), "c-1-\(n)") }
  }
}
