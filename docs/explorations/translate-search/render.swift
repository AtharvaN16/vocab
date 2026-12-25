import SwiftUI
import AppKit

func g(_ w: CGFloat) -> Color { Color(white: w) }
func rgb(_ h: UInt32) -> Color { Color(red: Double(h >> 16 & 255) / 255, green: Double(h >> 8 & 255) / 255, blue: Double(h & 255) / 255) }
let ink = g(0.88), ink5 = g(0.26), control = g(0.18)
let out = URL(fileURLWithPath: CommandLine.arguments[1])

enum Theme {
  static let raisedTop = g(0.25), raisedBottom = g(0.19)
  static let holdRing = Color(red: 1, green: 0.624, blue: 0.039)
  static let addKey = rgb(0x1B4429), addTick = rgb(0x5EE08A)
}

struct Cross: Shape {
  func path(in r: CGRect) -> Path {
    Path { p in p.move(to: CGPoint(x: r.midX, y: r.minY)); p.addLine(to: CGPoint(x: r.midX, y: r.maxY)); p.move(to: CGPoint(x: r.minX, y: r.midY)); p.addLine(to: CGPoint(x: r.maxX, y: r.midY)) }
  }
}
struct Tick: Shape {
  func path(in r: CGRect) -> Path {
    Path { p in p.move(to: CGPoint(x: r.minX + 0.02 * r.width, y: r.minY + 0.55 * r.height)); p.addLine(to: CGPoint(x: r.minX + 0.36 * r.width, y: r.minY + 0.88 * r.height)); p.addLine(to: CGPoint(x: r.maxX, y: r.minY + 0.14 * r.height)) }
  }
}
struct Mic: View {
  var body: some View {
    ZStack {
      Circle().fill(control)
      ZStack {
        MicWaveShape(progress: 0).stroke(style: StrokeStyle(lineWidth: 2.2 * 22 / 24, lineCap: .round, lineJoin: .round))
        MicWaveShape(progress: 0, capsuleOnly: true).fill()
      }.foregroundStyle(ink).frame(width: 22, height: 22)
    }.frame(width: 44, height: 44)
  }
}

@MainActor func save(_ v: some View, _ name: String) {
  let r = ImageRenderer(content: v.environment(\.colorScheme, .dark)); r.scale = 4
  try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name + ".png"))
}

@main struct Main {
  @MainActor static func main() {
    save(Mic(), "mic")
    for (n, c) in [("on", ink), ("off", ink5)] {
      save(Image(systemName: "magnifyingglass").font(.system(size: 16, weight: .semibold)).foregroundStyle(c).frame(width: 20, height: 20), "lens-\(n)")
      save(SparkleShape().fill(c).frame(width: 16, height: 16).frame(width: 20, height: 20), "spark-\(n)")
    }
    let round = StrokeStyle(lineWidth: 2.2, lineCap: .round, lineJoin: .round)
    save(ZStack { RaisedFace(shape: Circle()); Cross().stroke(ink, style: round).frame(width: 11, height: 11) }.frame(width: 28, height: 28).padding(6), "add-plus")
    save(RaisedRing(progress: 0).frame(width: 28, height: 28).padding(6), "add-ring")
    save(ZStack { RaisedKey(fill: Theme.addKey); Tick().stroke(Theme.addTick, style: StrokeStyle(lineWidth: 2.8, lineCap: .round, lineJoin: .round)).frame(width: 13, height: 13) }.frame(width: 28, height: 28).padding(6), "add-tick")
  }
}
