import SwiftUI
import AppKit

extension Color { init(uiColor: NSColor) { self.init(nsColor: uiColor) } }
func g(_ w: CGFloat) -> Color { Color(white: w) }
let page = g(0.06), tray = g(0.105)
let ink = g(0.88), ink2 = g(0.74), ink3 = g(0.56), ink4 = g(0.40)
let dir = URL(fileURLWithPath: CommandLine.arguments[1])
let grain: NSImage = { let i = NSImage(contentsOf: dir.appendingPathComponent("grain.png"))!; i.size = NSSize(width: 128, height: 128); return i }()

typealias Face = (word: String, line: String?)
struct Option { let key: String; let cards: [Face?] }

let options: [Option] = [
  Option(key: "picked", cards: [("No words yet", "Collection empty."), ("Pull down", "On a card to add it to a collection.")]),
  Option(key: "blank", cards: [nil, nil, nil]),
]

struct Col { let name: String; let n: Int; let icon: AnyView; let words: [Face] }
func mark(_ c: CollectionColor) -> AnyView { AnyView(CollectionMark(color: c, size: 24)) }
let guideIcon = AnyView(Image(systemName: "questionmark.circle.fill").font(.system(size: 18, weight: .heavy))
  .symbolRenderingMode(.palette).foregroundStyle(page, ink2).frame(width: 24, height: 24))
let poetry = Col(name: "Poetry", n: 2, icon: mark(.green), words: [("Gossamer", "Very light, thin and delicate."), ("Plangent", "Loud, deep and mournful in sound.")])
let travel = Col(name: "Travel", n: 0, icon: mark(.teal), words: [])
let guide = Col(name: "Gesture guide", n: 6, icon: guideIcon, words: [("Swipe", "Left or right for the next word."), ("Swipe up", "To ask AI about the word."), ("Pull down", "On a card to add it to a collection."), ("Hold", "To favorite or delete it.")])

let W: CGFloat = 60, H = W * 457 / 325, S = W / 325
let tilts: [[Double]] = [[], [-3], [-5, 4], [-6, 2, -3], [-7, 3, -2, 6]]
let drops: [[CGFloat]] = [[], [0], [2, 0], [3, -1, 2], [4, -1, 1, 3]]

struct MiniCard: View {
  let face: Face?
  var body: some View {
    ZStack(alignment: .topLeading) {
      Image(nsImage: grain).resizable(resizingMode: .tile)
      Color.white.opacity(0.09)
      if let face {
        VStack(alignment: .leading, spacing: 14) {
          Text(face.word).font(.system(size: 44, weight: .heavy)).tracking(-1.1).foregroundStyle(ink)
            .lineLimit(1).minimumScaleFactor(32.0 / 44.0).padding(.bottom, 6)
          if let line = face.line {
            Text(line).font(.system(size: 30, weight: .semibold)).tracking(-0.3).foregroundStyle(ink3)
          }
        }.padding(32)
      }
    }
    .frame(width: 325, height: 457, alignment: .topLeading)
    .scaleEffect(S, anchor: .topLeading)
    .frame(width: W, height: H, alignment: .topLeading)
    .clipShape(RoundedRectangle(cornerRadius: 28 * S, style: .continuous))
    .compositingGroup()
    .shadow(color: .black.opacity(0.35), radius: 1, y: 0.5)
    .shadow(color: .black.opacity(0.5), radius: 7, y: 4)
  }
}

struct Fan: View {
  let faces: [Face?]; var empty = false
  var body: some View {
    let n = faces.count, step = W * 0.86
    ZStack(alignment: .topLeading) {
      ForEach(0..<n, id: \.self) { i in
        MiniCard(face: faces[i])
          .rotationEffect(.degrees(tilts[n][i]))
          .offset(x: CGFloat(i) * step, y: drops[n][i])
          .zIndex(empty ? Double(n - i) : Double(i))
      }
    }
    .frame(width: CGFloat(n - 1) * step + W, height: H, alignment: .topLeading)
    .compositingGroup()
  }
}

let tileShape = RoundedRectangle(cornerRadius: 28, style: .continuous)

struct Tile: View {
  let c: Col; let faces: [Face?]; let dim: Double
  var body: some View {
    ZStack(alignment: .top) {
      HStack(spacing: 8) {
        c.icon.frame(width: 24, height: 24)
        HStack(spacing: 6) {
          Text(c.name).foregroundStyle(ink)
          Text(c.n.formatted()).monospacedDigit().foregroundStyle(ink4)
        }
        .font(.system(size: 20, weight: .semibold))
      }
      .padding(.top, 22)
      Fan(faces: faces, empty: c.n == 0).padding(.top, 72)
    }
    .frame(width: 327, height: 72 + H + 34)
    .background(tray, in: tileShape)
    .clipShape(tileShape)
    .opacity(c.n == 0 ? dim : 1)
  }
}

struct List: View {
  let o: Option; let dim: Double
  var body: some View {
    VStack(spacing: 10) {
      Tile(c: poetry, faces: poetry.words.map { Optional($0) }, dim: dim)
      Tile(c: travel, faces: o.cards, dim: dim)
      Tile(c: guide, faces: Array(guide.words.prefix(4)).map { Optional($0) }, dim: dim)
    }
    .padding(.top, 140).padding(.bottom, 40)
    .frame(width: 375)
    .background(page)
  }
}

struct Close: View {
  let o: Option; let dim: Double
  var body: some View {
    Fan(faces: o.cards, empty: true).opacity(dim).padding(24).background(tray)
  }
}

@MainActor func save<V: View>(_ v: V, _ name: String, scale: CGFloat) {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = scale
  guard let cg = r.cgImage else { print("fail", name); return }
  try! NSBitmapImageRep(cgImage: cg).representation(using: .jpeg, properties: [.compressionFactor: 0.9])!
    .write(to: dir.appendingPathComponent("img/\(name).jpg"))
}

@main struct R { @MainActor static func main() {
  for o in options { for d in [0.5, 0.65, 0.8, 1.0] {
    let tag = "\(o.key)-\(Int(d * 100))"
    save(List(o: o, dim: d), "list-\(tag)", scale: 3)
    save(Close(o: o, dim: d), "close-\(tag)", scale: 6)
  } }
  print("done")
} }
