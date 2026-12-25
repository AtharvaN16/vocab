import SwiftUI

nonisolated enum RootLanguage {
    enum Piece: Equatable {
        case text(String)
        case root(String, Flag)
    }

    private static let names: [(Flag, [String])] = [
        (.vatican, ["Latin", "Late Latin", "Medieval Latin", "New Latin", "Modern Latin", "Vulgar Latin", "Classical Latin",
                    "Church Latin", "Ecclesiastical Latin", "Old Latin"]),
        (.greece, ["Greek", "Ancient Greek", "Late Greek", "Medieval Greek", "Byzantine Greek", "Koine Greek", "Modern Greek"]),
        (.france, ["French", "Old French", "Middle French", "Norman French", "Old North French", "Old Northern French",
                   "Anglo-French", "Anglo-Norman", "Norman"]),
        (.england, ["Old English", "Middle English", "Anglo-Saxon"]),
        (.germany, ["German", "Old High German", "Middle High German", "Low German", "Middle Low German", "Old Low German"]),
        (.norse, ["Old Norse", "Norse"]),
        (.italy, ["Italian", "Old Italian"]),
        (.spain, ["Spanish", "Old Spanish"]),
        (.india, ["Hindi", "Sanskrit"]),
        (.netherlands, ["Dutch", "Middle Dutch", "Old Dutch"]),
    ]

    private static let flags: [String: Flag] = Dictionary(uniqueKeysWithValues: names.flatMap { flag, list in list.map { ($0, flag) } })

    private static let finder: NSRegularExpression = {
        let all = flags.keys.sorted { $0.count > $1.count }.map(NSRegularExpression.escapedPattern(for:)).joined(separator: "|")
        return try! NSRegularExpression(pattern: "(?<![\\p{L}\\p{N}-])(?:\(all))(?![\\p{L}\\p{N}-])")
    }()

    private static let before = try! NSRegularExpression(pattern: "\\b(?:from|via|through|into|in|and|or)\\s+$", options: .caseInsensitive)
    private static let after = try! NSRegularExpression(pattern: "^(?:\\s+[\\p{L}’'-]+){0,2}\\s+[“\"‘(]?\\*")

    static func pieces(of text: String) -> [Piece] {
        let whole = text as NSString
        var out: [Piece] = [], at = 0
        var seen: Set<String> = []
        func add(_ range: NSRange) {
            let plain = whole.substring(with: range).replacingOccurrences(of: "*", with: "")
            if !plain.isEmpty { out.append(.text(plain)) }
        }
        for hit in finder.matches(in: text, range: NSRange(location: 0, length: whole.length)) {
            let name = whole.substring(with: hit.range), end = NSMaxRange(hit.range)
            let lead = whole.substring(to: hit.range.location), tail = whole.substring(from: end)
            guard let flag = flags[name], !seen.contains(name), matches(before, lead) || matches(after, tail) else { continue }
            seen.insert(name)
            add(NSRange(location: at, length: hit.range.location - at))
            out.append(.root(name, flag))
            at = end
        }
        add(NSRange(location: at, length: whole.length - at))
        return out
    }

    private static func matches(_ regex: NSRegularExpression, _ text: String) -> Bool {
        regex.firstMatch(in: text, range: NSRange(location: 0, length: (text as NSString).length)) != nil
    }
}

nonisolated struct RootTile: TextAttribute {
    let name: String
    let flag: Flag

    static let height: CGFloat = 32
    static let disc: CGFloat = 24
    static let inset: CGFloat = 4
    static let gap: CGFloat = 6
    static let trail: CGFloat = 10
    static let nameSize: CGFloat = 24
    static let nameFont = UIFont.systemFont(ofSize: nameSize, weight: .semibold)
    static let drop = (height - nameFont.lineHeight) / 2 - nameFont.descender

    var width: CGFloat {
        let kern: [NSAttributedString.Key: Any] = [.font: Self.nameFont, .kern: Theme.definitionTracking]
        return Self.inset + Self.disc + Self.gap + ceil((name as NSString).size(withAttributes: kern).width) + Self.trail
    }
}

struct RootTiles: TextRenderer {
    var displayPadding: EdgeInsets { EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0) }

    func draw(layout: Text.Layout, in context: inout GraphicsContext) {
        for line in layout {
            for run in line {
                if let tile = run[RootTile.self] {
                    draw(tile, at: run.typographicBounds.origin, in: context)
                } else {
                    context.draw(run)
                }
            }
        }
    }

    private func draw(_ tile: RootTile, at base: CGPoint, in context: GraphicsContext) {
        let box = CGRect(x: base.x, y: base.y + RootTile.drop - RootTile.height, width: tile.width, height: RootTile.height)
        context.fill(Path(roundedRect: box, cornerRadius: RootTile.height / 2), with: .color(Theme.tile))
        let ring = Flag.ring(RootTile.disc)
        let disc = CGRect(x: box.minX + RootTile.inset, y: box.minY + RootTile.inset, width: RootTile.disc, height: RootTile.disc)
            .insetBy(dx: ring / 2, dy: ring / 2)
        var clipped = context
        clipped.clip(to: Path(ellipseIn: disc))
        clipped.draw(Image(tile.flag.asset), in: disc)
        context.stroke(Path(ellipseIn: disc), with: .color(.ink), lineWidth: ring)
        context.draw(Text(tile.name).font(.system(size: RootTile.nameSize, weight: .semibold)).tracking(Theme.definitionTracking)
            .foregroundStyle(.ink), at: CGPoint(x: box.minX + RootTile.inset + RootTile.disc + RootTile.gap, y: box.midY), anchor: .leading)
    }
}

struct OriginText: View {
    let text: String

    var body: some View {
        RootLanguage.pieces(of: text)
            .reduce(Text(verbatim: "")) { out, piece in
                switch piece {
                case .text(let plain): Text("\(out)\(Text(verbatim: plain))")
                case .root(let name, let flag): Text("\(out)\(Self.room(for: RootTile(name: name, flag: flag)))")
                }
            }
            .font(Theme.sheetMeaningFont)
            .tracking(Theme.definitionTracking)
            .lineSpacing(Theme.sheetOriginSpacing)
            .foregroundStyle(.ink2)
            .textRenderer(RootTiles())
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text.replacingOccurrences(of: "*", with: ""))
    }

    private static func room(for tile: RootTile) -> Text {
        Text(Image(size: CGSize(width: tile.width, height: 1), label: Text(tile.name)) { _ in }).customAttribute(tile)
    }
}
