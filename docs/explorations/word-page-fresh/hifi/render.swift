import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }

struct RGB { var r, g, b: Double }
func rgb(_ v: UInt32) -> RGB { RGB(r: Double(v >> 16 & 0xFF) / 255, g: Double(v >> 8 & 0xFF) / 255, b: Double(v & 0xFF) / 255) }
func grey(_ w: Double) -> RGB { RGB(r: w, g: w, b: w) }
func col(_ c: RGB) -> Color { Color(.sRGB, red: c.r, green: c.g, blue: c.b) }
func mix(_ a: RGB, _ b: RGB, _ t: Double) -> RGB { RGB(r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t) }
func g(_ w: Double) -> Color { col(grey(w)) }

let page = g(0.06), card = g(0.13), control = g(0.18), cardControl = g(0.24)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40), ink5 = g(0.26), inkBody = g(0.65)
let lilac = col(rgb(0xA89ACC))
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOf: dir.appendingPathComponent("grain.png"))!; i.size = NSSize(width: 128, height: 128); return i }()

enum Sec: String, CaseIterable { case definition, synonyms, antonyms, origin
  var kind: SectionMotif.Kind { switch self { case .definition: .definitions; case .synonyms: .synonyms; case .antonyms: .antonyms; case .origin: .origin } }
  var label: String { switch self { case .definition: "Definition"; case .synonyms: "Synonyms"; case .antonyms: "Antonyms"; case .origin: "Origin" } }
  var tone: UInt32 { switch self { case .definition: 0x6F8DF5; case .synonyms: 0x6CC99D; case .antonyms: 0xEE5A66; case .origin: 0xE2906A } }
  var plate: (surface: UInt32, ink: UInt32) {
    switch self {
    case .definition: (0x1A2160, 0xC9D8FF)
    case .synonyms: (0x0F3A2A, 0xC6F2D9)
    case .antonyms: (0x4A0F1A, 0xFFC9CD)
    case .origin: (0x4A2210, 0xFFDCC8)
    }
  }
  var count: Int { switch self { case .definition: 2; case .synonyms: 5; case .antonyms: 3; case .origin: 1 } }
}
enum Dir: String, CaseIterable { case specimen, plate, board }

let word = "Lambent", say = "LAM·buhnt"
let def1 = "Glowing or flickering softly over a surface."
let synonyms = ["Luminous", "Flickering", "Glowing", "Radiant", "Shimmering"], savedSyn = "Luminous"
let antonyms = ["Dull", "Leaden", "Flat"]

func example(_ base: Color, _ hi: Color) -> Text {
  Text("“The ").foregroundStyle(base) + Text("lambent").foregroundStyle(hi) + Text(" candlelight softened every face at the table.”").foregroundStyle(base)
}

struct Grain: View {
  var opacity = 0.5
  var body: some View { Image(nsImage: grain).resizable(resizingMode: .tile).blendMode(.overlay).opacity(opacity) }
}

struct Motif: View {
  let sec: Sec; var size: CGFloat = 24
  var body: some View { SectionMotif(kind: sec.kind, size: size, still: true, drawn: true).frame(width: size, height: size) }
}

struct GhostMark: View {
  let sec: Sec; let size: CGFloat; let fill: Color
  var body: some View {
    Ghost(kind: sec.kind).fill(fill)
      .frame(width: 48, height: 48, alignment: .topLeading)
      .scaleEffect(size / 48, anchor: .topLeading)
      .frame(width: size, height: size, alignment: .topLeading)
  }
}

struct StatusBar: View {
  var body: some View {
    HStack {
      Text("9:41").font(.system(size: 17, weight: .semibold)).foregroundStyle(ink)
      Spacer()
      HStack(spacing: 6) {
        Image(systemName: "cellularbars"); Image(systemName: "wifi"); Image(systemName: "battery.100")
      }.font(.system(size: 15, weight: .semibold)).foregroundStyle(ink)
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
    HStack(spacing: 0) {
      RoundKey { Image(systemName: "xmark").font(.system(size: 17, weight: .heavy)).foregroundStyle(ink) }
      Spacer()
      HStack(spacing: 0) {
        Image(systemName: "sparkle").font(.system(size: 18, weight: .heavy)).foregroundStyle(lilac).frame(width: 46, height: 44)
        FilledIcon(glyph: BookmarkIcon(), lineWidth: 1.6).foregroundStyle(ink).frame(width: 19, height: 19).frame(width: 42, height: 44)
        FilledIcon(glyph: EditIcon(), lineWidth: 1.6).foregroundStyle(ink).frame(width: 19, height: 19).frame(width: 46, height: 44)
      }
      .padding(.horizontal, 4)
      .background(Capsule().fill(control))
    }
    .padding(.horizontal, 16).frame(width: 375)
  }
}

struct Pager: View {
  let n: Int; var active = 0; var on: Color = ink; var onInk: Color = page; var off: Color = ink4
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

struct EdgeDot: View {
  var body: some View { Circle().fill(ink3).frame(width: 12, height: 12) }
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

// MARK: Specimen

struct Specimen: View {
  let sec: Sec
  var body: some View {
    let ghostFill = col(mix(grey(0.13), rgb(sec.tone), 0.10))
    ZStack(alignment: .topLeading) {
      page
      VStack(alignment: .leading, spacing: 10) {
        Text(word).font(.system(size: 68, weight: .heavy)).tracking(-2.6).foregroundStyle(ink).lineLimit(1)
        HStack(spacing: 10) {
          RoundKey(size: 34) { Image(systemName: "speaker.wave.2.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(ink2) }
          Text(say).font(.system(size: 18, weight: .semibold)).tracking(0.4).foregroundStyle(ink3)
        }
      }
      .offset(x: 24, y: 112)

      ZStack(alignment: .topLeading) {
        card
        Grain()
        GhostMark(sec: sec, size: 330, fill: ghostFill).offset(x: 343 - 196, y: 488 - 214)
        HStack(spacing: 9) {
          Motif(sec: sec, size: 22)
          Text(sec.label).font(.system(size: 15, weight: .bold)).foregroundStyle(ink3)
        }
        .offset(x: 22, y: 24)
        body(sec).frame(width: 343 - 44, alignment: .topLeading).offset(x: 22, y: 76)
        if sec == .definition { Pager(n: 2).offset(x: 18, y: 488 - 26 - 20) }
      }
      .frame(width: 343, height: 488, alignment: .topLeading)
      .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
      .offset(x: 16, y: 262)

      EdgeDot().offset(x: 375 - 4 - 6, y: 500)
      StatusBar()
      TopBar().offset(y: 50)
    }
  }

  @ViewBuilder func body(_ s: Sec) -> some View {
    switch s {
    case .definition:
      VStack(alignment: .leading, spacing: 22) {
        Text(def1).font(.system(size: 29, weight: .bold)).tracking(-0.8).lineSpacing(1).foregroundStyle(ink)
        example(ink3, ink).font(.system(size: 19, weight: .medium)).lineSpacing(3)
      }
    case .synonyms, .antonyms:
      let list = s == .synonyms ? synonyms : antonyms
      VStack(alignment: .leading, spacing: 4) {
        ForEach(list, id: \.self) { w in
          HStack {
            Text(w).font(.system(size: 28, weight: .bold)).tracking(-0.7).foregroundStyle(w == savedSyn ? ink : ink3)
            Spacer()
            if w == savedSyn {
              Image(systemName: "checkmark.circle.fill").font(.system(size: 22, weight: .bold)).foregroundStyle(ink4)
            } else {
              RoundKey(size: 32, fill: cardControl) { Image(systemName: "plus").font(.system(size: 13, weight: .heavy)).foregroundStyle(ink2) }
            }
          }
          .frame(height: 48)
        }
      }
    case .origin:
      VStack(alignment: .leading, spacing: 6) {
        Text("Latin").font(.system(size: 15, weight: .bold)).foregroundStyle(ink4)
        Text("Lambere").font(.system(size: 46, weight: .heavy)).tracking(-1.6).foregroundStyle(ink)
        Text("“To lick”").font(.system(size: 22, weight: .semibold)).foregroundStyle(ink3)
        Text("The light seems to lick the surface it touches.").font(.system(size: 19, weight: .medium)).lineSpacing(3).foregroundStyle(ink3).padding(.top, 18)
      }
    }
  }
}

// MARK: Plate

struct Plate: View {
  let sec: Sec
  var body: some View {
    let s = rgb(sec.plate.surface), i = rgb(sec.plate.ink)
    let surface = col(s), hi = col(i), mid = col(mix(s, i, 0.62)), low = col(mix(s, i, 0.34)), ghost = col(mix(s, i, 0.06))
    ZStack(alignment: .topLeading) {
      page
      VStack(spacing: 10) {
        Text(word).font(.system(size: 50, weight: .heavy)).tracking(-1.6).foregroundStyle(ink)
        HStack(spacing: 8) {
          Image(systemName: "speaker.wave.2.fill").font(.system(size: 14, weight: .bold)).foregroundStyle(ink3)
          Text(say).font(.system(size: 17, weight: .semibold)).tracking(0.4).foregroundStyle(ink3)
        }
      }
      .frame(width: 375).offset(y: 112)

      ZStack(alignment: .topLeading) {
        surface
        Grain(opacity: 0.35)
        GhostMark(sec: sec, size: 400, fill: ghost).offset(x: 343 - 230, y: 530 - 250)
        HStack(spacing: 10) {
          GhostMark(sec: sec, size: 24, fill: hi)
          Text(sec.label).font(.system(size: 17, weight: .heavy)).foregroundStyle(hi)
        }
        .frame(width: 343 - 48, alignment: .leading).offset(x: 24, y: 26)
        body(sec, hi: hi, mid: mid, low: low).frame(width: 343 - 48, alignment: .topLeading).offset(x: 24, y: 84)
        if sec == .definition { Pager(n: 2, on: hi, onInk: surface, off: low).offset(x: 20, y: 530 - 26 - 22) }
      }
      .frame(width: 343, height: 530, alignment: .topLeading)
      .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
      .offset(x: 16, y: 226)

      EdgeDot().offset(x: 375 - 4 - 6, y: 485)
      StatusBar()
      TopBar().offset(y: 50)
    }
  }

  @ViewBuilder func body(_ s: Sec, hi: Color, mid: Color, low: Color) -> some View {
    switch s {
    case .definition:
      VStack(alignment: .leading, spacing: 24) {
        Text(def1).font(.system(size: 32, weight: .heavy)).tracking(-1).lineSpacing(0).foregroundStyle(hi)
        example(mid, hi).font(.system(size: 20, weight: .semibold)).lineSpacing(3)
      }
    case .synonyms, .antonyms:
      let list = s == .synonyms ? synonyms : antonyms
      Flow(h: 14, v: 2) {
        ForEach(list, id: \.self) { w in
          Text(w).font(.system(size: 36, weight: .heavy)).tracking(-1.2).foregroundStyle(w == savedSyn ? hi : mid)
        }
      }
    case .origin:
      VStack(alignment: .leading, spacing: 4) {
        Text("Lambere").font(.system(size: 60, weight: .heavy)).tracking(-2.2).foregroundStyle(hi)
        Text("Latin, “to lick”").font(.system(size: 22, weight: .bold)).foregroundStyle(mid)
        Text("The light seems to lick the surface it touches.").font(.system(size: 20, weight: .semibold)).lineSpacing(3).foregroundStyle(mid).padding(.top, 22)
      }
    }
  }
}

// MARK: Board

struct DotGrid: View {
  var body: some View {
    Canvas { ctx, size in
      let step: CGFloat = 14
      var y = step / 2
      while y < size.height {
        var x = step / 2
        while x < size.width { ctx.fill(Path(ellipseIn: CGRect(x: x - 1, y: y - 1, width: 2, height: 2)), with: .color(.white.opacity(0.06))); x += step }
        y += step
      }
    }
  }
}

struct Cell<Content: View>: View {
  var fill: Color = control; var dotted = false
  @ViewBuilder let content: Content
  var body: some View {
    content.frame(maxWidth: .infinity, minHeight: 60, alignment: .leading).padding(.horizontal, 16)
      .background {
        let r = RoundedRectangle(cornerRadius: 16, style: .continuous)
        if dotted { r.strokeBorder(ink5, style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [0.1, 7])) } else { r.fill(fill) }
      }
  }
}

struct Board: View {
  let sec: Sec
  var body: some View {
    ZStack(alignment: .topLeading) {
      page
      VStack(spacing: 12) {
        Text(word).font(.system(size: 46, weight: .heavy)).tracking(-1.4).foregroundStyle(ink)
        HStack(spacing: 8) {
          Image(systemName: "speaker.wave.2.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(ink2)
          Text(say).font(.system(size: 16, weight: .semibold)).tracking(0.3).foregroundStyle(ink2)
        }
        .padding(.horizontal, 14).frame(height: 34).background(Capsule().fill(control))
      }
      .frame(width: 375).offset(y: 108)

      ZStack(alignment: .topLeading) {
        card
        Grain(opacity: 0.4)
        DotGrid()
        HStack(spacing: 10) {
          Motif(sec: sec, size: 26)
          Text(sec.label).font(.system(size: 22, weight: .heavy)).foregroundStyle(ink2)
          Spacer()
          if sec == .definition {
            (Text("1").foregroundStyle(ink) + Text("/2").foregroundStyle(ink4)).font(.system(size: 22, weight: .heavy)).monospacedDigit()
          }
        }
        .frame(width: 343 - 40).offset(x: 20, y: 22)
        body(sec).frame(width: 343 - 32, alignment: .topLeading).offset(x: 16, y: 80)
      }
      .frame(width: 343, height: 440, alignment: .topLeading)
      .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
      .offset(x: 16, y: 212)

      HStack(spacing: 0) {
        ForEach(Sec.allCases, id: \.self) { k in
          VStack(spacing: 8) {
            ZStack {
              Circle().fill(k == sec ? ink : control)
              if k == sec { GhostMark(sec: k, size: 28, fill: page) } else { Motif(sec: k, size: 28) }
            }
            .frame(width: 60, height: 60)
            Text("\(k.count)").font(.system(size: 15, weight: .heavy)).monospacedDigit().foregroundStyle(k == sec ? ink2 : ink4)
          }
          .frame(maxWidth: .infinity)
        }
      }
      .frame(width: 343).offset(x: 16, y: 676)

      StatusBar()
      TopBar().offset(y: 50)
    }
  }

  @ViewBuilder func body(_ s: Sec) -> some View {
    switch s {
    case .definition:
      VStack(alignment: .leading, spacing: 16) {
        Text(def1).font(.system(size: 26, weight: .bold)).tracking(-0.6).foregroundStyle(ink).padding(.horizontal, 4)
        Cell(fill: control) {
          example(ink3, ink).font(.system(size: 18, weight: .medium)).lineSpacing(2).padding(.vertical, 16)
        }
      }
    case .synonyms, .antonyms:
      let list = s == .synonyms ? synonyms : antonyms
      let cols = [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)]
      LazyVGrid(columns: cols, spacing: 10) {
        ForEach(list, id: \.self) { w in
          Cell(fill: w == savedSyn ? cardControl : control) {
            Text(w).font(.system(size: 19, weight: .heavy)).tracking(-0.3).foregroundStyle(w == savedSyn ? ink : ink3).lineLimit(1).minimumScaleFactor(0.8)
          }
        }
        Cell(dotted: true) {
          HStack(spacing: 8) { Image(systemName: "plus").font(.system(size: 14, weight: .heavy)); Text("Add").font(.system(size: 19, weight: .heavy)) }.foregroundStyle(ink4)
        }
      }
    case .origin:
      VStack(alignment: .leading, spacing: 10) {
        Cell(fill: control) {
          VStack(alignment: .leading, spacing: 2) {
            Text("Latin").font(.system(size: 14, weight: .bold)).foregroundStyle(ink4)
            Text("Lambere").font(.system(size: 34, weight: .heavy)).tracking(-1).foregroundStyle(ink)
            Text("“To lick”").font(.system(size: 19, weight: .semibold)).foregroundStyle(ink3)
          }.padding(.vertical, 16)
        }
        Text("The light seems to lick the surface it touches.").font(.system(size: 18, weight: .medium)).lineSpacing(2).foregroundStyle(ink3).padding(.horizontal, 4).padding(.top, 6)
        Cell(dotted: true) {
          Text("No same-root words").font(.system(size: 17, weight: .bold)).foregroundStyle(ink4)
        }.padding(.top, 8)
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
  for s in Sec.allCases {
    save(Specimen(sec: s), "specimen-" + s.rawValue)
    save(Plate(sec: s), "plate-" + s.rawValue)
    save(Board(sec: s), "board-" + s.rawValue)
  }
  print("done")
} }
