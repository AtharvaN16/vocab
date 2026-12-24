import SwiftUI
import AppKit

func g(_ w: CGFloat) -> Color { Color(white: w) }
let page = g(0.06), card = g(0.13), control = g(0.18)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40)
let W: CGFloat = 327, H: CGFloat = 327 * 1.4
let out = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOfFile: CommandLine.arguments[2])!; i.size = NSSize(width: 128, height: 128); return i }()
let shape = RoundedRectangle(cornerRadius: 28, style: .continuous)

let words: [(String, String)] = [
  ("Lambent", "Brushing or flickering gently over a surface."),
  ("Petrichor", "The smell of earth after rain."),
  ("Halcyon", "Calm and peaceful, often of a time past."),
  ("Ineffable", "Too great to be put into words."),
  ("Laconic", "Using very few words."),
  ("Susurrus", "A soft murmuring or rustling sound."),
  ("Pellucid", "Translucently clear in meaning or style."),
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
struct Surface: View {
  var body: some View {
    ZStack { Image(nsImage: grain).resizable(resizingMode: .tile); Light() }.frame(width: W, height: H).clipShape(shape)
  }
}
struct Face: View {
  let word: (String, String)
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(word.0).font(.system(size: 44, weight: .heavy)).tracking(-1.1).foregroundStyle(ink).lineLimit(1).padding(.bottom, 6)
      Text(word.1).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3).fixedSize(horizontal: false, vertical: true)
      Spacer(minLength: 0)
    }
    .padding(32).frame(width: W, height: H, alignment: .topLeading)
  }
}
struct Plus: Shape {
  func path(in r: CGRect) -> Path {
    let h = 3.5 * (1 + 2.0.squareRoot()) * r.width / 24
    var p = Path()
    p.move(to: CGPoint(x: r.midX - h, y: r.midY)); p.addLine(to: CGPoint(x: r.midX + h, y: r.midY))
    p.move(to: CGPoint(x: r.midX, y: r.midY - h)); p.addLine(to: CGPoint(x: r.midX, y: r.midY + h))
    return p
  }
}
struct Screen: View {
  var body: some View {
    ZStack(alignment: .topLeading) {
      page
      Text("9:41").font(.system(size: 16, weight: .semibold)).foregroundStyle(ink).offset(x: 33, y: 15)
      ZStack {
        Text("All words").font(.system(size: 20, weight: .bold)).foregroundStyle(ink)
        HStack {
          ZStack { Circle().fill(control); Image(systemName: "ellipsis").font(.system(size: 18, weight: .heavy)).foregroundStyle(ink) }.frame(width: 48, height: 48)
          Spacer()
          ZStack { Circle().fill(ink); Plus().stroke(style: StrokeStyle(lineWidth: 2.8, lineCap: .round)).foregroundStyle(page).frame(width: 20, height: 20) }.frame(width: 48, height: 48)
        }.padding(.horizontal, 20)
      }.frame(width: 375, height: 48).offset(y: 53)
      Text("Study").font(.system(size: 18, weight: .semibold)).foregroundStyle(ink).padding(.horizontal, 24).frame(height: 48)
        .background(control, in: Capsule()).frame(width: 351, alignment: .trailing).offset(y: 722)
    }.frame(width: 375, height: 812)
  }
}
struct Counter: View {
  let i: Int
  var body: some View {
    HStack(spacing: 8) {
      Text(verbatim: "\(i + 1)/\(words.count)").font(.system(size: 34, weight: .heavy).monospacedDigit()).foregroundStyle(ink2)
      Image(systemName: "chevron.up.chevron.down").font(.system(size: 20, weight: .heavy)).foregroundStyle(ink4)
    }.frame(width: 160, height: 48, alignment: .leading)
  }
}

@MainActor func save(_ v: some View, _ name: String, _ scale: CGFloat) {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = scale
  let rep = NSBitmapImageRep(cgImage: r.cgImage!)
  try! rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name + ".png"))
}

@main struct Main {
  @MainActor static func main() {
    save(Surface(), "surface", 3)
    save(shape.fill(g(0.105)).frame(width: W - 36, height: H * 0.89), "near", 3)
    save(shape.fill(g(0.085)).frame(width: W - 72, height: H * 0.78), "far", 3)
    save(shape.fill(page).frame(width: W, height: H), "veil", 3)
    save(Screen(), "screen", 3)
    for (i, w) in words.enumerated() { save(Face(word: w), "text-\(i)", 3); save(Counter(i: i), "count-\(i)", 3) }
  }
}
