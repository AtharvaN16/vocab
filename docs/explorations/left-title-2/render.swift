import SwiftUI
import AppKit

/* Draws only the header, for every place of the keys, title size, count and name. The two keys are cut from round 1, which is the app's own drawing. Run: swift render.swift <today-0.png> <out> */
@MainActor enum Lab {
    static var place = "plus", size: CGFloat = 24, count = "off", name = "All words", total = 128
    static var gear = NSImage(), plus = NSImage()
}
func grey(_ w: Double) -> Color { Color(.sRGB, white: w, opacity: 1) }

struct Bar: View {
    var gear: some View { Image(nsImage: Lab.gear).resizable().frame(width: 48, height: 48) }
    var plus: some View { Image(nsImage: Lab.plus).resizable().frame(width: 48, height: 48).offset(x: 4) }
    static func wide(_ text: String, _ size: CGFloat) -> CGFloat { (text as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: size, weight: .bold)]).width }
    var fitted: CGFloat {
        let side: CGFloat = ["beside": 211, "plus": 215, "own": 327, "one": 271][Lab.place]!
        func fits(_ size: CGFloat) -> Bool {
            let gap: CGFloat = size > 28 ? 9 : 7, arrows: CGFloat = size > 28 ? 18 : 15
            return ceil(Self.wide(Lab.name, size)) + gap + arrows + (Lab.count == "beside" ? gap + ceil(Self.wide("\(Lab.total)", size)) + 10 : 0) <= side
        }
        return stride(from: Lab.size, through: 20, by: -1).first(where: fits) ?? 20
    }
    static func line(_ size: CGFloat) -> CGFloat { [24: 29, 28: 34, 32: 38, 36: 43][size]! }
    static var height: CGFloat {
        let low: CGFloat = Lab.count == "below" ? 18 : 0
        if Lab.place == "own" { return 56 + line(Lab.size) + low }
        return low == 0 || Lab.size == 24 ? 48 : ceil(24 + line(Lab.size) / 2 + low)
    }
    var block: some View {
        let size = fitted
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: size > 28 ? 9 : 7) {
                Text(Lab.name).font(.system(size: size, weight: .bold)).foregroundStyle(grey(0.88)).lineLimit(1)
                if Lab.count == "beside" { Text("\(Lab.total)").font(.system(size: size, weight: .bold).monospacedDigit()).foregroundStyle(grey(0.40)).fixedSize() }
                Image(systemName: "chevron.up.chevron.down").font(.system(size: size > 28 ? 17 : 14, weight: .heavy)).foregroundStyle(grey(0.40))
            }
            if Lab.count == "below" { Text("\(Lab.total) words").font(.system(size: 15, weight: .medium).monospacedDigit()).foregroundStyle(grey(0.56)).lineLimit(1) }
        }
    }
    var placed: some View {
        let hangs = Lab.count == "below" && fitted > 26
        return block.frame(height: hangs ? nil : 48).padding(.top, hangs ? 24 - Self.line(max(28, [24, 28, 32, 36].min { abs($0 - fitted) < abs($1 - fitted) }!)) / 2 : 0)
    }
    var body: some View {
        Group {
            switch Lab.place {
            case "beside": HStack(alignment: .top, spacing: 0) { gear.offset(x: -4).padding(.trailing, 12); placed; Spacer(minLength: 8); plus }
            case "plus": HStack(alignment: .top, spacing: 0) { placed; Spacer(minLength: 8); HStack(spacing: 8) { gear.offset(x: 4); plus } }
            case "one": HStack(alignment: .top, spacing: 0) { placed; Spacer(minLength: 8); plus }
            default: VStack(alignment: .leading, spacing: 8) { HStack { gear.offset(x: -4); Spacer(); plus }; block }
            }
        }
        .frame(width: 327, height: 128, alignment: .topLeading)
        .padding(.horizontal, 24)
    }
}

MainActor.assumeIsolated {
    let out = CommandLine.arguments[2] + "/"
    let deck = NSBitmapImageRep(data: try! Data(contentsOf: URL(fileURLWithPath: CommandLine.arguments[1])))!.cgImage!
    func cut(_ x: Int) -> NSImage { NSImage(cgImage: deck.cropping(to: CGRect(x: x, y: 104, width: 96, height: 96))!, size: CGSize(width: 48, height: 48)) }
    Lab.gear = cut(40); Lab.plus = cut(614)
    var heights: [String: CGFloat] = [:]
    for place in ["beside", "plus", "own", "one"] { for size in [24, 28, 32, 36] { for count in ["off", "below", "beside"] {
        Lab.place = place; Lab.size = CGFloat(size); Lab.count = count
        heights["\(place)-\(size)-\(count)"] = Bar.height
        for (i, (name, total)) in [("All words", 128), ("Rhetoric and style", 34), ("Words from Middlemarch", 61)].enumerated() {
            Lab.name = name; Lab.total = total
            if Bar().fitted == 20 { print("smallest size, may be cut:", place, size, count, name) }
            let r = ImageRenderer(content: Bar().environment(\.colorScheme, .dark)); r.scale = 2
            try! NSBitmapImageRep(cgImage: r.cgImage!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "\(place)-\(size)-\(count)-\(i).png"))
        }
    } } }
    try! JSONEncoder().encode(heights).write(to: URL(fileURLWithPath: out + "heights.json"))
}
