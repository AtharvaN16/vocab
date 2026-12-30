// Draws the new cards, keys and the misspelled word, light and dark: swiftc -parse-as-library pieces.swift, then <binary> <AppIcon.png> <folder>. No window.
import SwiftUI
@main struct Main {
    @MainActor static func main() throws {
        let icon = NSImage(contentsOfFile: CommandLine.arguments[1])!, out = CommandLine.arguments[2]
        var sizes: [String: [Double]] = [:]
        for dark in [false, true] {
            let ink: Color = dark ? Color(white: 0.93) : .black, soft = Color(white: dark ? 0.62 : 0.36), grey = Color(red: 0.47, green: 0.47, blue: 0.5).opacity(dark ? 0.36 : 0.2), key: Color = dark ? .white : .black
            func save(_ view: some View, _ name: String) throws {
                let r = ImageRenderer(content: view); r.scale = 3; let c = r.cgImage!
                sizes[name] = [Double(c.width) / 3, Double(c.height) / 3]
                try NSBitmapImageRep(cgImage: c).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out + "/" + name + (dark ? "D" : "") + ".png"))
            }
            func card(_ word: String, _ text: Text, foot: String? = nil) -> some View {
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 9) {
                        Image(nsImage: icon).resizable().interpolation(.high).frame(width: 28, height: 28).clipShape(RoundedRectangle(cornerRadius: 6.5, style: .continuous))
                        Text(word).font(.system(size: 20, weight: .heavy)).tracking(-0.5).foregroundStyle(soft)
                        Spacer()
                    }
                    .frame(height: 28)
                    text.font(.system(size: 28, weight: .semibold)).tracking(-0.3).foregroundStyle(ink).fixedSize(horizontal: false, vertical: true)
                    if let foot { Text(foot).font(.system(size: 17, weight: .medium)).foregroundStyle(soft).frame(height: 22) }
                }
                .padding(.horizontal, 14).padding(.top, 5).padding(.bottom, 12).frame(width: 335, alignment: .leading)
            }
            func two(_ a: String, _ b: String) -> Text { Text(a + "\n") + Text(b).foregroundStyle(soft) }
            try save(card("Caprice", two("No connection.", "Add it for later.")), "none")
            try save(card("Capprice", two("Word not found.", "Look up the definition.")), "miss")
            try save(card("Caprice", Text("An impulsive, seemingly unmotivated action, change of mind, or notion."), foot: "closest to capprice"), "close")
            func keys(_ last: String) -> some View {
                HStack(spacing: 12) {
                    Text("Cancel").foregroundStyle(key).frame(maxWidth: .infinity).frame(height: 46).background(grey, in: Capsule())
                    Text(last).foregroundStyle(.white).frame(maxWidth: .infinity).frame(height: 46).background(dark ? Color(red: 0.04, green: 0.52, blue: 1) : Color(red: 0, green: 0.478, blue: 1), in: Capsule())
                }
                .font(.system(size: 17, weight: .medium)).frame(width: 335)
            }
            try save(keys("Look up"), "cancelLook")
            try save(HStack { Text("capprice").foregroundStyle(key); Spacer(); Image(systemName: "xmark.circle.fill").foregroundStyle(Color(white: 0.6)) }.font(.system(size: 17)).padding(.leading, 18).padding(.trailing, 14).frame(width: 335, height: 46).background(Color(white: dark ? 0.25 : 1), in: Capsule()), "fieldMiss")
            try save(Image(systemName: "arrow.up.forward").font(.system(size: 14, weight: .heavy)).foregroundStyle(key).frame(width: 36, height: 36).background(grey, in: Circle()), "openArrow")
            try save(Image(systemName: "chevron.forward").font(.system(size: 13, weight: .heavy)).foregroundStyle(soft).frame(width: 14, height: 28), "openName")
            try save(HStack(spacing: 7) { Text("Open in Rune"); Image(systemName: "arrow.up.forward").font(.system(size: 14, weight: .bold)) }.font(.system(size: 17, weight: .medium)).foregroundStyle(key).frame(width: 335, height: 46).background(grey, in: Capsule()), "openRow")
        }
        let wide = { (s: String, size: Double, w: NSFont.Weight, track: Double) in NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: w), .kern: track]).size().width }
        sizes["-word"] = [wide("Caprice", 20, .heavy, -0.5), wide("Capprice", 20, .heavy, -0.5), wide("Capprice", 17, .regular, 0)]
        print(String(data: try JSONSerialization.data(withJSONObject: sizes, options: .sortedKeys), encoding: .utf8)!)
    }
}
