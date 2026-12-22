import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: CGFloat) -> Color { Color(white: w) }
let page = g(0.06), tray = g(0.13), control = g(0.18)
let ink = g(0.88), ink3 = g(0.56), ink4 = g(0.40)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOf: dir.appendingPathComponent("grain-dark.png"))!; i.size = NSSize(width: 128, height: 128); return i }()

enum Texture: String, CaseIterable { case off, grain, noise, surface, grid, ruled }
enum Style: String { case fan, sudoku }
enum Contrast: String, CaseIterable { case today, middle, deeper, brighter, rim, shadow, colour, mix }
struct Opt { var contrast = Contrast.today; var even = false; var paper = false; var texture = Texture.off; var style = Style.fan; var lift: CGFloat = 0.09; var meaning = true; var marks = true }
var opt = Opt()

struct Col { let name: String; let n: Int; let icon: AnyView; let words: [(String, String)]; var tint: Color? = nil }
func mark(_ c: CollectionColor) -> AnyView { AnyView(CollectionMark(color: c, size: 24)) }
func motif(_ k: SectionMotif.Kind) -> AnyView { AnyView(SectionMotif(kind: k, size: 24, still: true, drawn: true).frame(width: 24, height: 24)) }
let cols: [Col] = [
  Col(name: "All words", n: 27, icon: motif(.allWords), words: [("Lambent", "Brushing or flickering gently over a surface."), ("Petrichor", "The smell of earth after rain."), ("Liminal", "At a boundary or threshold."), ("Sonorous", "Deep and full in sound.")], tint: Color(red: 0.996, green: 0.878, blue: 0.533)),
  Col(name: "Favorites", n: 3, icon: motif(.favorites), words: [("Halcyon", "Calm and peaceful, often of a time past."), ("Ineffable", "Too great to be put into words."), ("Lambent", "Brushing or flickering gently over a surface.")], tint: Color(red: 0.894, green: 0.6, blue: 0.686)),
  Col(name: "Literary", n: 13, icon: mark(.orange), words: [("Ephemeral", "Lasting a very short time."), ("Susurrus", "A soft murmuring or rustling sound."), ("Palimpsest", "Something reused but still showing its past."), ("Limerence", "The state of being infatuated with another.")], tint: CollectionColor.orange.fill),
  Col(name: "GRE", n: 8, icon: mark(.yellow), words: [("Laconic", "Using very few words."), ("Obdurate", "Stubbornly refusing to change one's mind."), ("Pellucid", "Translucently clear in meaning or style."), ("Recondite", "Little known; obscure.")], tint: CollectionColor.yellow.fill),
  Col(name: "Poetry", n: 2, icon: mark(.green), words: [("Gossamer", "Very light, thin and delicate."), ("Plangent", "Loud, deep and mournful in sound.")], tint: CollectionColor.green.fill),
  Col(name: "Travel", n: 0, icon: mark(.teal), words: [], tint: CollectionColor.teal.fill),
  Col(name: "Gesture guide", n: 6, icon: AnyView(Image(systemName: "questionmark.circle.fill").font(.system(size: 18, weight: .heavy)).symbolRenderingMode(.palette).foregroundStyle(g(0.06), g(0.74)).frame(width: 24, height: 24)), words: [("Swipe", "Right to keep, left to let go."), ("Swipe up", "To ask AI about the word."), ("Pull down", "To keep it in a collection."), ("Hold", "To favorite or edit.")]),
]

struct FullCard: View {
  let word: String?; let def: String?
  var body: some View {
    ZStack(alignment: .topLeading) {
      if opt.paper { g(0.93) } else {
        Image(nsImage: grain).resizable(resizingMode: .tile)
        Color.white.opacity(opt.contrast == .brighter || opt.contrast == .mix ? 0.13 : opt.lift)
      }
      if let word {
        VStack(alignment: .leading, spacing: 14) {
          Text(word).font(.system(size: 44, weight: .heavy)).tracking(-1.1).foregroundStyle(opt.paper ? g(0.08) : ink)
            .lineLimit(1).minimumScaleFactor(0.7).padding(.bottom, 6)
          if opt.meaning, let def {
            Text(def).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(opt.paper ? g(0.42) : ink3)
          }
        }.padding(32)
      }
    }
    .frame(width: 325, height: 457, alignment: .topLeading)
  }
}

struct Mini: View {
  let word: (String, String)?; let w: CGFloat
  var body: some View {
    let s = w / 325
    FullCard(word: word?.0, def: word?.1)
      .scaleEffect(s, anchor: .topLeading)
      .frame(width: w, height: w * 457 / 325, alignment: .topLeading)
      .overlay {
        if opt.contrast == .rim || opt.contrast == .mix {
          ZStack {
            RadialGradient(colors: [.white.opacity(0.07), .clear], center: .topLeading, startRadius: 0, endRadius: w * 1.3)
            RoundedRectangle(cornerRadius: 28 * s, style: .continuous)
              .strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.22), location: 0), .init(color: .white.opacity(0), location: 0.45)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 0.75)
          }
        }
      }
      .clipShape(RoundedRectangle(cornerRadius: 28 * s, style: .continuous))
      .compositingGroup()
      .opacity(word == nil ? 0.5 : 1)
  }
}

struct Dots: View {
  var body: some View {
    Canvas { ctx, size in
      let step: CGFloat = 13
      var y = step / 2 + 3
      while y < size.height {
        var x = (size.width.truncatingRemainder(dividingBy: step)) / 2 + step / 2 - 6.5
        while x < size.width { ctx.fill(Path(ellipseIn: CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8)), with: .color(.white.opacity(0.07))); x += step }
        y += step
      }
    }
  }
}

let tileShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

struct LightPool: View {
  var body: some View {
    let stops = stride(from: 0.0, through: 1.0, by: 0.125).map { t -> Gradient.Stop in
      let s = 1 - t; return .init(color: .white.opacity(0.05 * s * s * (3 - 2 * s)), location: t) }
    GeometryReader { g in
      let w = g.size.width, h = g.size.height, r = 0.95 * hypot(w, h)
      RadialGradient(stops: stops, center: .center, startRadius: 0, endRadius: r)
        .frame(width: r * 2, height: r * 2).position(x: w / 2, y: h / 2).offset(x: -0.3 * w, y: -0.3 * h)
    }
    .overlay {
      tileShape.strokeBorder(LinearGradient(stops: [.init(color: .white.opacity(0.08), location: 0), .init(color: .white.opacity(0), location: 0.4)],
                                            startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
    }
  }
}

struct EdgeFade: ViewModifier {
  func body(content: Content) -> some View {
    content.mask(RadialGradient(stops: [.init(color: .white, location: 0), .init(color: .white.opacity(0.55), location: 0.6), .init(color: .clear, location: 1)],
                                center: .center, startRadius: 0, endRadius: 230))
  }
}

struct Grid: View {
  var body: some View {
    Canvas { ctx, size in
      let step: CGFloat = 18
      var path = Path()
      var x = (size.width.truncatingRemainder(dividingBy: step)) / 2
      while x <= size.width { path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height)); x += step }
      var y = (size.height.truncatingRemainder(dividingBy: step)) / 2
      while y <= size.height { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += step }
      ctx.stroke(path, with: .color(.white.opacity(0.045)), lineWidth: 0.75)
    }
    .modifier(EdgeFade())
  }
}

struct Speckle: View {
  var body: some View {
    Canvas { ctx, size in
      var seed: UInt64 = 0x9E3779B97F4A7C15
      func r() -> CGFloat { seed = seed &* 6364136223846793005 &+ 1442695040888963407; return CGFloat(seed >> 33) / CGFloat(1 << 31) }
      for _ in 0..<Int(size.width * size.height / 9) {
        let x = r() * size.width, y = r() * size.height, v = r()
        let c: Color = v < 0.5 ? .white.opacity(0.03 + 0.05 * r()) : .black.opacity(0.08 + 0.1 * r())
        ctx.fill(Path(CGRect(x: x, y: y, width: 0.5, height: 0.5)), with: .color(c))
      }
    }
  }
}

struct Ruled: View {
  var body: some View {
    Canvas { ctx, size in
      var path = Path()
      var y: CGFloat = 58
      while y < size.height - 8 { path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y)); y += 16 }
      ctx.stroke(path, with: .color(.white.opacity(0.045)), lineWidth: 0.75)
    }
  }
}

struct TrayFill: View {
  var body: some View {
    ZStack {
      switch opt.texture {
      case .off: tray
      case .grain: Image(nsImage: grain).resizable(resizingMode: .tile)
      case .surface: ZStack { Image(nsImage: grain).resizable(resizingMode: .tile); LightPool() }
      case .grid: ZStack { tray; Grid() }
      case .ruled: ZStack { tray; Ruled() }
      case .noise: ZStack { tray; Speckle() }
      }
    }
  }
}

struct DottedSlot: View {
  let w: CGFloat
  var body: some View {
    let s = w / 325
    RoundedRectangle(cornerRadius: 28 * s, style: .continuous)
      .strokeBorder(g(0.26), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 5]))
      .frame(width: w, height: w * 457 / 325)
  }
}
let tilts: [[Double]] = [[], [-3], [-5, 4], [-7, 2, 5], [-7, 3, -2, 6]]
let lifts: [[CGFloat]] = [[], [0], [2, 0], [4, -1, 3], [4, -1, 1, 3]]

struct FanTile: View {
  let c: Col
  var body: some View {
    let W: CGFloat = 60, H = W * 457 / 325
    let list: [(String, String)?] = c.words.isEmpty ? [nil, nil, nil] : Array(c.words.prefix(4)).map { Optional($0) }
    let n = list.count, step = W * 0.86
    let span = CGFloat(n - 1) * step + W
    ZStack(alignment: .top) {
      trayFill
      HStack(spacing: 8) {
        c.icon.frame(width: 24, height: 24)
        HStack(spacing: 6) {
          Text(c.name).foregroundStyle(ink)
          Text(c.n.formatted()).monospacedDigit().foregroundStyle(opt.contrast == .colour && c.tint != nil ? ink.opacity(0.45) : ink4)
        }
        .font(.system(size: 20, weight: .semibold))
      }.padding(.top, opt.even ? 16 : 22)
      ZStack(alignment: .topLeading) {
        ForEach(0..<n, id: \.self) { i in
          Mini(word: list[i], w: W)
            .shadow(color: .black.opacity(c.words.isEmpty ? 0 : 0.35), radius: 1, y: 0.5)
            .shadow(color: .black.opacity(c.words.isEmpty ? 0 : strong ? 0.75 : 0.5), radius: strong ? 11 : 7, y: strong ? 7 : 4)
            .rotationEffect(.degrees(c.words.isEmpty ? 0 : tilts[n][i]))
            .offset(x: CGFloat(i) * step, y: lifts[n][i])
            .zIndex(Double(i))
        }
      }
      .frame(width: span, height: H, alignment: .topLeading)
      .padding(.top, opt.even ? 66 : 72)
    }
    .frame(width: 327, height: (opt.even ? 66 : 72) + H + 28)
    .clipShape(tileShape)
    .opacity(c.n == 0 ? 0.4 : 1)
  }

  var strong: Bool { opt.contrast == .shadow || opt.contrast == .mix }

  @ViewBuilder var trayFill: some View {
    switch opt.contrast {
    case .middle: g(0.105)
    case .deeper, .mix: g(0.085)
    case .colour:
      if let t = c.tint { ZStack { page; t.opacity(0.2) } } else { tray }
    default: tray
    }
  }
}

let sTilts: [[Double]] = [[], [-2], [-2.5, 2], [-3, 1, 3], [-3, 1.5, -1, 2.5]]

struct SudokuTile: View {
  let c: Col
  var body: some View {
    let W: CGFloat = 64, H = W * 457 / 325
    let n = c.words.isEmpty ? 3 : min(4, c.words.count), gap: CGFloat = 8
    let span = CGFloat(n) * W + CGFloat(n - 1) * gap
    ZStack(alignment: .top) {
      TrayFill()
      HStack(alignment: .firstTextBaseline, spacing: 7) {
        c.icon.frame(width: 24, height: 24).alignmentGuide(.firstTextBaseline) { $0[.bottom] - 3 }.padding(.trailing, 2)
        Text(c.name).foregroundStyle(ink)
        Text(c.n.formatted()).monospacedDigit().foregroundStyle(g(0.30))
      }
      .font(.system(size: 22, weight: .heavy)).tracking(-0.4)
      .padding(.top, 22)
      ZStack(alignment: .topLeading) {
        ForEach(0..<n, id: \.self) { i in
          Group {
            if c.words.isEmpty { DottedSlot(w: W) } else {
              Mini(word: c.words[i], w: W)
                .shadow(color: .black.opacity(0.35), radius: 1, y: 0.5)
                .shadow(color: .black.opacity(0.45), radius: 6, y: 3)
                .rotationEffect(.degrees(sTilts[n][i]))
            }
          }
          .offset(x: CGFloat(i) * (W + gap))
        }
      }
      .frame(width: span, height: H, alignment: .topLeading)
      .padding(.top, 70)
    }
    .frame(width: 327, height: 70 + H + 34)
    .clipShape(tileShape)
  }
}

struct TodayTile: View {
  let c: Col
  var body: some View {
    HStack(spacing: 14) {
      c.icon.frame(width: 24, height: 24)
      Text(c.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
      Spacer()
      Text(c.n.formatted()).font(.system(size: 17)).monospacedDigit().foregroundStyle(ink4)
    }
    .padding(.horizontal, 24)
    .frame(width: 327, height: 100)
    .background(tray, in: tileShape)
    .opacity(c.n == 0 ? 0.4 : 1)
  }
}

struct ListView: View {
  let today: Bool
  var body: some View {
    VStack(spacing: 10) {
      ForEach(cols.indices, id: \.self) { i in
        if today { TodayTile(c: cols[i]) } else if opt.style == .sudoku { SudokuTile(c: cols[i]) } else { FanTile(c: cols[i]) }
      }
    }
    .padding(.top, 140).padding(.bottom, 60)
    .frame(width: 375)
    .background(page)
  }
}

struct Key<G: View>: View {
  @ViewBuilder let glyph: G
  var body: some View { ZStack { Circle().fill(control); glyph.foregroundStyle(ink) }.frame(width: 48, height: 48) }
}

struct Header: View {
  var body: some View {
    ZStack(alignment: .top) {
      LinearGradient(stops: (0...8).map { k in
        let t = Double(k) / 8
        let u = max(0, (t - 0.55) / 0.45)
        let s: Double = 1 - u * u * (3 - 2 * u)
        return .init(color: page.opacity(s), location: t)
      }, startPoint: .top, endPoint: .bottom)
      ZStack {
        Text("Collections").font(.system(size: 24, weight: .bold)).foregroundStyle(ink)
        HStack {
          Key { Image(systemName: "xmark").font(.system(size: 17, weight: .heavy)) }
          Spacer()
          Key { FilledIcon(glyph: EditIcon(), lineWidth: 2).frame(width: 18, height: 18) }
        }.padding(.horizontal, 24)
      }
      .frame(height: 44).padding(.top, 62)
    }
    .frame(width: 375, height: 140)
  }
}

@MainActor func save<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  let rep = NSBitmapImageRep(cgImage: cg)
  try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.9])!.write(to: dir.appendingPathComponent(name + ".jpg"))
  print(name, cg.width / 2, cg.height / 2)
}
@MainActor func savePNG<V: View>(_ v: V, _ name: String) {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = 2
  guard let cg = r.cgImage else { print("fail", name); return }
  try! NSBitmapImageRep(cgImage: cg).representation(using: .png, properties: [:])!.write(to: dir.appendingPathComponent(name + ".png"))
  print(name, cg.width / 2, cg.height / 2)
}

@main struct R { @MainActor static func main() {
  savePNG(Header(), "header")
  for even in [false, true] { for c in Contrast.allCases {
    opt = Opt(contrast: c, even: even)
    save(ListView(today: false), "con-\(c.rawValue)-\(even ? "even" : "today")")
  } }
} }
