import SwiftData
import SwiftUI

struct WordWall: Equatable {
    struct Look: Equatable {
        var scale: CGFloat
        var at: CGPoint
        var from: CGPoint
        var near: CGFloat = 0

        func place(_ center: CGPoint) -> CGPoint {
            let away = spread(center)
            return CGPoint(x: at.x + (center.x + away.width - from.x) * scale,
                           y: at.y + (center.y + away.height - from.y) * scale)
        }

        func spread(_ center: CGPoint) -> CGSize {
            CGSize(width: (center.x - from.x) * WordWall.apart.width * near,
                   height: (center.y - from.y) * WordWall.apart.height * near)
        }

        var slide: CGSize { CGSize(width: at.x - from.x * scale, height: at.y - from.y * scale) }
    }

    var page: CGSize
    var deck: CGRect
    var head: CGFloat
    var bar: CGFloat
    var count: Int

    static let columns = 3
    static let gap: CGFloat = 10
    static let ratio: CGFloat = 1.4
    static let side: CGFloat = 24
    static let topRoom: CGFloat = 56
    static let footRoom: CGFloat = 56
    static let rest: CGFloat = 0.51
    static let apart = CGSize(width: 0.06, height: 0.4)
    private static let farOff: CGFloat = 0.6

    var card: CGSize {
        let width = (page.width - 2 * Self.side - CGFloat(Self.columns - 1) * Self.gap) / CGFloat(Self.columns)
        return CGSize(width: width, height: width * Self.ratio)
    }
    var corner: CGFloat { 28 * card.width / max(deck.width, 1) }
    var grown: CGFloat { max(1, deck.width / card.width) }
    var step: CGFloat { card.height + Self.gap }
    var rows: Int { (count + Self.columns - 1) / Self.columns }
    var top: CGFloat { head + Self.topRoom }
    var foot: CGFloat { bar - Self.footRoom }
    var most: CGFloat { max(0, top + CGFloat(rows) * step - Self.gap - foot) }
    var height: CGFloat { page.height + most }

    func home(_ slot: Int) -> CGPoint {
        CGPoint(x: Self.side + card.width / 2 + CGFloat(slot % Self.columns) * (card.width + Self.gap),
                y: top + card.height / 2 + CGFloat(slot / Self.columns) * step)
    }

    func home(_ slot: Int, scrolled scroll: CGFloat) -> CGPoint {
        let home = home(slot)
        return CGPoint(x: home.x, y: home.y - scroll)
    }

    func scroll(for slot: Int) -> CGFloat {
        min(max(0, home(slot).y - page.height * Self.rest), most)
    }

    func band(_ scroll: CGFloat) -> Int {
        Int((scroll / step).rounded(.down))
    }

    func slots(near band: Int) -> Range<Int> {
        let tall = Int((page.height / step).rounded(.up)) + 1
        let first = min(max(0, (band - 1) * Self.columns), count)
        return first..<max(first, min(count, (band + tall) * Self.columns))
    }

    func middle(_ scroll: CGFloat) -> Int? {
        guard count > 0 else { return nil }
        let row = Int(((scroll + page.height * Self.rest - top) / step).rounded(.down))
        return min(max(0, row) * Self.columns + 1, count - 1)
    }

    func sees(_ slot: Int, scroll: CGFloat) -> Bool {
        let y = home(slot, scrolled: scroll).y
        return y > top - card.height / 2 && y < foot
    }

    func fromDeck(_ slot: Int, scroll: CGFloat, progress p: CGFloat, nudge: CGSize = .zero) -> (wall: Look, card: CGPoint) {
        let home = home(slot, scrolled: scroll)
        let seat = CGPoint(x: home.x, y: min(max(home.y, -card.height * Self.farOff), page.height + card.height * Self.farOff))
        let scale = pow(grown, 1 - p)
        let f = grown > 1 ? (grown - scale) / (grown - 1) : p
        let at = CGPoint(x: deck.midX + nudge.width + (seat.x - deck.midX - nudge.width) * f,
                         y: deck.midY + nudge.height + (seat.y - deck.midY - nudge.height) * f)
        let near = pow(1 - min(1, max(0, p)), 3)
        return (Look(scale: scale, at: at, from: seat, near: near),
                CGPoint(x: at.x, y: at.y + (home.y - seat.y) * Self.window(0.35, 1, p)))
    }

    func toFan(_ slot: Int, scroll: CGFloat, target: CGPoint, progress c: CGFloat) -> Look {
        let home = home(slot, scrolled: scroll)
        let u = min(1, max(0, c))
        let width = card.width * pow(MiniFan.width / card.width, u)
        let go = (card.width - width) / (card.width - MiniFan.width)
        return Look(scale: width / card.width,
                    at: CGPoint(x: home.x + (target.x - home.x) * go, y: home.y + (target.y - home.y) * go), from: home)
    }

    static func window(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }
}

struct WordHand {
    struct Pose: Equatable {
        var at: CGPoint
        var scale: CGFloat
        var lean: Double
    }

    let tile: StackTile
    let slot: CGRect
    let from: Int

    static let gathered: ClosedRange<CGFloat> = 0...0.5
    static let opens: ClosedRange<CGFloat> = 0.3...1

    init?(tile: StackTile?, slot: CGRect, current: Int?) {
        guard let tile, let current, !tile.minis.isEmpty, slot != .zero else { return nil }
        self.tile = tile
        self.slot = slot
        from = current - tile.top
    }

    func holds(_ i: Int) -> Bool { i >= from && i < from + tile.minis.count }

    func seat(_ i: Int) -> CGPoint {
        let n = tile.minis.count, own = MiniFan.center(of: i, count: n, fan: tile.fan)
        return CGPoint(x: slot.minX + (slot.width - MiniFan.fanWidth(n)) / 2 + own.x, y: slot.minY + StackMetrics.cardsTop + own.y)
    }

    func pose(_ i: Int, in wall: WordWall, scroll: CGFloat, progress c: CGFloat) -> Pose {
        let u = min(1, max(0, c)), lead = seat(tile.top), own = seat(i)
        let look = wall.toFan(from + tile.top, scroll: scroll, target: lead, progress: c)
        let home = wall.home(from + i, scrolled: scroll)
        let out = 1 - StackZoom.window(Self.gathered, u), open = StackZoom.window(Self.opens, u)
        let grown = look.scale * wall.card.width / MiniFan.width
        let near = StackZoom.squeeze(c)
        let x = look.at.x + (home.x - look.from.x) * look.scale * out + (own.x - lead.x) * grown * open
        let y = look.at.y + (home.y - look.from.y) * look.scale * out + (own.y - lead.y) * grown * open
        return Pose(at: CGPoint(x: slot.midX + (x - slot.midX) * near, y: slot.midY + (y - slot.midY) * near),
                    scale: look.scale * near, lean: MiniFan.tilt(i, of: tile.minis.count, fan: tile.fan) * Double(open))
    }

    func depth(_ i: Int) -> Double {
        i == tile.top ? Double(tile.minis.count) : Double(tile.minis.count - 1 - i)
    }
}

@MainActor
final class WordShelf {
    private var words: [String: Word] = [:]
    private let memory = StackMiniMemory()

    func fill(_ list: [Word]) {
        words = Dictionary(list.map { ($0.token, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func forget(_ ids: Set<PersistentIdentifier>) {
        words = words.filter { !ids.contains($0.value.persistentModelID) }
    }

    func word(_ token: String) -> Word? { words[token] }

    func mini(_ token: String) -> StackMini {
        words[token].map(memory.mini) ?? StackMini(word: WordKey.title(ofToken: token), meaning: nil)
    }
}
