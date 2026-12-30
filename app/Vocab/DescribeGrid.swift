import QuartzCore
import SwiftUI

struct DescribePose: Equatable {
    var x: CGFloat
    var y: CGFloat
    var lean = 0.0
    var scale: CGFloat = 1
}

struct DescribeLayout: Equatable {
    var size = CGSize(width: 375, height: 812)
    var insets = EdgeInsets(top: 44, leading: 0, bottom: 34, trailing: 0)
    var cardWidth = MiniFan.fullCard.width

    static let key: CGFloat = 56
    static let cross: CGFloat = 22
    static let reach: CGFloat = 24

    static func current(cardWidth: CGFloat) -> DescribeLayout {
        let window = KeyWindow.metrics
        return DescribeLayout(size: window.size, insets: window.insets, cardWidth: cardWidth)
    }

    var unit: CGFloat { size.width / 375 }
    var card: CGSize {
        let width = 157.5 * unit
        return CGSize(width: width, height: width * MiniFan.fullCard.height / MiniFan.fullCard.width)
    }
    var gap: CGFloat { 12 * unit }
    var step: CGFloat { card.height + gap }
    var top: CGFloat { insets.top + 86 }
    var corner: CGFloat { 28 * card.width / cardWidth }
    var keyY: CGFloat { size.height - max(insets.bottom + 6, 16) - Self.key / 2 }
    var keyWidth: CGFloat { 187 * unit }
    var textY: CGFloat { keyY - 51 }
    var solid: CGFloat { keyY - 68 }
    var clear: CGFloat { keyY - 154 }
    var end: CGFloat { keyY - 76 }
    var away: CGFloat { 430 * unit }
    var line: CGFloat { insets.top + StackMetrics.listTop }
    var growing: Int { top + card.height + step <= clear ? 4 : 2 }

    func slot(column: Int, row: Int) -> DescribePose {
        DescribePose(x: 24 * unit + card.width / 2 + CGFloat(column) * (card.width + gap),
                     y: top + card.height / 2 + CGFloat(row) * step)
    }
}

@MainActor @Observable
final class DescribeCard: Identifiable {
    nonisolated let id: Int
    let word: DescribedWord
    var pose: DescribePose
    var alpha = 0.0
    var lift = 0.0
    var cross = 0.0
    var crossed = false
    var pressed = false
    var raised = false
    var growing = false
    var parked = false
    @ObservationIgnored var live: DescribePose
    @ObservationIgnored var raises = 0

    init(id: Int, word: DescribedWord, pose: DescribePose) {
        self.id = id
        self.word = word
        self.pose = pose
        live = pose
    }
}

@MainActor @Observable
final class DescribeGrid {
    struct Run: Equatable {
        var description: String
        var seen: [String] = []
        var exhausted = false
    }

    struct Shelf: Equatable {
        var run = 0
        var columns: [[Int]] = [[], []]
        var thrown: [Int: CGFloat] = [:]
        var scroll: CGFloat = 0

        var ids: [Int] { columns.flatMap(\.self).sorted() }

        mutating func add(_ ids: [Int]) {
            for id in ids { columns[columns[0].count <= columns[1].count ? 0 : 1].append(id) }
        }

        mutating func take(_ id: Int) {
            for c in columns.indices { columns[c].removeAll { $0 == id } }
            while abs(columns[0].count - columns[1].count) > 1 {
                let long = columns[0].count > columns[1].count ? 0 : 1
                columns[1 - long].append(columns[long].removeLast())
            }
        }
    }

    private(set) var cards: [DescribeCard] = []
    private(set) var runs: [Run] = []
    private(set) var shelf = Shelf()
    private(set) var past: [Shelf] = []
    private(set) var arms = 0
    private(set) var landing: [Int] = []
    var band = 0
    let scroll = Glide(0, grain: 0.05)

    @ObservationIgnored var layout: DescribeLayout
    @ObservationIgnored var calm = false
    @ObservationIgnored var open = false
    @ObservationIgnored private var grip: Grip?
    @ObservationIgnored private var touched = false
    @ObservationIgnored private var moves = 0

    static let frame = 0.03
    static let rise = 0.36
    static let wave = [0, 0.03, 0.05, 0.06]
    static let overFades = 5000.0

    init(layout: DescribeLayout = DescribeLayout()) { self.layout = layout }

    var run: Run? { runs[safe: shelf.run] }
    var kept: [DescribeCard] { shelf.ids.map { cards[$0] } }
    var canUndo: Bool { !past.isEmpty }
    var canFindMore: Bool { run?.exhausted == false }
    var isEmpty: Bool { shelf.columns.allSatisfy(\.isEmpty) }

    var furthest: CGFloat {
        guard let rows = shelf.columns.map(\.count).max(), rows > 0 else { return 0 }
        return max(0, layout.slot(column: 0, row: rows - 1).y + layout.card.height / 2 + 6 - layout.end)
    }

    func seen(for description: String) -> [String] {
        guard let run, run.description.lowercased() == description.lowercased() else { return [] }
        return run.seen
    }

    func deal(_ words: [DescribedWord], for description: String) {
        let seen = seen(for: description)
        if !runs.isEmpty { push() }
        runs.append(Run(description: description, seen: seen + words.map(\.text)))
        shelf = Shelf(run: runs.count - 1)
        moves += 1
        touched = false
        for card in cards where !card.parked {
            card.alpha = 0
            card.parked = true
        }
        scroll.jump(to: 0)
        grow(append(words))
    }

    func add(_ words: [DescribedWord]) {
        push()
        runs[shelf.run].seen += words.map(\.text)
        let ids = append(words)
        rise(ids, after: 0)
        guard let first = ids.first, let slot = slot(of: first) else { return }
        let target = min(furthest, max(0, slot.y - 330 * layout.unit))
        guard abs(target - scroll.value) > 30 else { return }
        if calm { scroll.jump(to: target) } else { scroll.go(to: target, response: 0.75) }
    }

    func exhaust() {
        guard runs.indices.contains(shelf.run) else { return }
        runs[shelf.run].exhausted = true
    }

    func remove(_ id: Int, toward side: CGFloat, velocity: CGFloat = 0) {
        guard shelf.columns.contains(where: { $0.contains(id) }) else { return }
        push()
        let old = shelf
        shelf.take(id)
        shelf.thrown[id] = side
        let card = cards[id]
        aim(.spring(duration: Self.rise, bounce: 0), skip: [id], waits: waits(from: old))
        if calm || side == 0 {
            withAnimation(.strongEaseOut(0.16)) { card.alpha = 0 }
            if !calm { withAnimation(.spring(duration: 0.3, bounce: 0)) { card.pose.scale = 0.9 } }
        } else {
            let travel = goal(card).x - card.live.x
            let speed = abs(travel) > 1 ? min(30, max(0, Double(velocity / travel))) : 0
            withAnimation(.interpolatingSpring(duration: 0.42, bounce: 0, initialVelocity: speed)) { card.pose = goal(card) }
        }
        settleScroll()
    }

    func undo() {
        guard canUndo, let before = past.popLast() else { return }
        let swapped = before.run != shelf.run
        let back = Set(before.ids).subtracting(shelf.ids).min()
        shelf = before
        guard swapped else {
            aim(.spring(duration: 0.46, bounce: 0))
            return back.map(show) ?? settleScroll()
        }
        let all = Set(before.ids + before.thrown.keys)
        aim(.spring(duration: 0.46, bounce: 0), skip: all)
        let turn = moves
        for id in all { cards[id].parked = false }
        after(0.1) { grid in
            guard grid.moves == turn else { return }
            grid.scroll.jump(to: min(before.scroll, grid.furthest))
            grid.aim(.spring(duration: 0.46, bounce: 0))
        }
    }

    func crosses(_ on: Bool) {
        withAnimation(.linear(duration: on ? 0.22 : 0.12)) {
            for card in cards where on || card.cross > 0 { card.cross = on ? 1 : 0 }
        }
    }

    func pull() {
        guard !calm, !touched, scroll.value == 0, let id = shelf.columns[1][safe: 1] else { return }
        lean(id, by: 72 * layout.unit, tilt: 3, out: .easeInOut(duration: 0.42), stay: 0.56, back: .spring(duration: 0.5, bounce: 0.18))
    }

    func nudge(_ id: Int) {
        guard !calm else { return }
        lean(id, by: 14, tilt: 1, out: .strongEaseOut(0.11), stay: 0.11, back: .spring(duration: 0.4, bounce: 0.2))
    }

    private func lean(_ id: Int, by reach: CGFloat, tilt: Double, out: Animation, stay: Double, back: Animation) {
        guard var leaned = slot(of: id) else { return }
        let card = cards[id], side: CGFloat = leaned.x < layout.size.width / 2 ? -1 : 1
        leaned.x += side * reach
        leaned.lean = Double(side) * tilt
        withAnimation(out) { card.pose = leaned }
        after(stay) { grid in
            guard card.pose == leaned, let home = grid.slot(of: id) else { return }
            withAnimation(back) { card.pose = home }
        }
    }

    func picked() -> [DescribeCard] {
        let all = kept
        func far(_ card: DescribeCard) -> CGFloat {
            let y = card.pose.y - scroll.value
            return max(0, layout.top + 46 - y, y - layout.end)
        }
        let near = all.sorted { (far($0), $0.id) < (far($1), $1.id) }.prefix(MiniFan.most).map(\.id).sorted()
        return near.map { cards[$0] } + all.filter { !near.contains($0.id) }
    }

    func pick() {
        open = false
        moves += 1
        landing = picked().prefix(MiniFan.most).map(\.id)
        withAnimation(.strongEaseOut(0.14)) {
            for card in cards where !landing.contains(card.id) { card.alpha = 0 }
        }
        crosses(false)
    }

    func leave(to tile: CGRect, fan: Int) {
        scroll.set(scroll.value)
        let n = landing.count
        let start = CGPoint(x: tile.midX - MiniFan.fanWidth(n) / 2, y: tile.minY + StackMetrics.cardsTop + scroll.value)
        for (i, id) in landing.enumerated() {
            let card = cards[id], spot = MiniFan.center(of: i, count: n, fan: fan)
            withAnimation(DescribeSession.shrink) {
                card.pose = DescribePose(x: start.x + spot.x, y: start.y + spot.y, lean: MiniFan.tilt(i, of: n, fan: fan),
                                         scale: MiniFan.width / layout.card.width)
            }
            withAnimation(.strongEaseOut(0.4)) { card.lift = 1 }
        }
    }

    func depth(of card: DescribeCard) -> Double {
        if let i = landing.firstIndex(of: card.id) { return Self.overFades + 100 - Double(i) }
        if card.growing { return Self.overFades + 50 - Double(card.id % 4) }
        if card.raised { return 3000 - Double(card.id) }
        if let side = shelf.thrown[card.id] { return side == 0 ? -1 : 2000 + Double(card.id) }
        for c in shelf.columns.indices {
            if let row = shelf.columns[c].firstIndex(of: card.id) { return Double(row * 2 + c) }
        }
        return -2
    }

    func isNear(_ card: DescribeCard) -> Bool {
        if card.parked { return false }
        if card.raised || card.growing || landing.contains(card.id) { return true }
        let half = layout.step / 2, y = card.pose.y - CGFloat(band) * half, reach = layout.card.height / 2 + 60
        return y + reach > 0 && y - half - reach < layout.size.height
    }

    private func slot(of id: Int) -> DescribePose? {
        for c in shelf.columns.indices {
            if let row = shelf.columns[c].firstIndex(of: id) { return layout.slot(column: c, row: row) }
        }
        return nil
    }

    private func goal(_ card: DescribeCard) -> DescribePose {
        guard let side = shelf.thrown[card.id] else { return slot(of: card.id) ?? card.pose }
        if side == 0 { return DescribePose(x: card.pose.x, y: card.pose.y, lean: 0, scale: 0.9) }
        return DescribePose(x: layout.size.width / 2 + side * layout.away, y: card.pose.y, lean: Double(side) * 13)
    }

    private func isOnShelf(_ card: DescribeCard) -> Bool {
        shelf.thrown[card.id] != nil || shelf.columns.contains { $0.contains(card.id) }
    }

    private func waits(from old: Shelf) -> [Int: Double] {
        var out: [Int: Double] = [:]
        for column in shelf.columns.indices {
            let moved = shelf.columns[column].enumerated().filter { old.columns[column].firstIndex(of: $1) != $0 }
            for (n, item) in moved.enumerated() { out[item.element] = Self.wave[min(n, Self.wave.count - 1)] }
        }
        return out
    }

    private func push() {
        shelf.scroll = scroll.value
        past.append(shelf)
    }

    private func append(_ words: [DescribedWord]) -> [Int] {
        let first = cards.count
        cards += words.enumerated().map { DescribeCard(id: first + $0, word: $1, pose: layout.slot(column: 0, row: 0)) }
        let ids = Array(first..<cards.count)
        shelf.add(ids)
        return ids
    }

    private func grow(_ ids: [Int]) {
        guard !calm else { return rise(ids, after: 0.1) }
        let first = ids.prefix(layout.growing), turn = moves
        for id in first {
            let card = cards[id]
            card.pose = DescribePose(x: layout.size.width / 2, y: layout.keyY, scale: 0.04)
            card.live = card.pose
            card.growing = true
        }
        for (i, id) in first.enumerated() {
            after(Self.frame + 0.01 + (i > 1 ? 0.07 : 0)) { grid in
                guard grid.moves == turn, let home = grid.slot(of: id) else { return }
                grid.cards[id].alpha = 1
                withAnimation(.spring(duration: 0.62, bounce: 0)) { grid.cards[id].pose = home }
            }
        }
        after(1.2) { grid in
            for id in first { grid.cards[id].growing = false }
        }
        rise(Array(ids.dropFirst(first.count)), after: 0.1 + 0.192 - Self.frame)
    }

    private func rise(_ ids: [Int], after wait: Double) {
        let turn = moves
        for (j, id) in ids.enumerated() {
            guard var spot = slot(of: id) else { continue }
            if !calm { spot.y += max(24, 40 - 4 * CGFloat(j)) }
            cards[id].pose = spot
            cards[id].live = spot
        }
        for (j, id) in ids.enumerated() {
            after(Self.frame + wait + (calm ? 0 : 0.03 * Double(min(j, 5)))) { grid in
                guard grid.moves == turn, let home = grid.slot(of: id) else { return }
                let card = grid.cards[id]
                withAnimation(.strongEaseOut(0.22)) { card.alpha = 1 }
                if !grid.calm { withAnimation(.spring(duration: 0.56, bounce: 0)) { card.pose = home } }
            }
        }
    }

    private func aim(_ motion: Animation, skip: Set<Int> = [], waits: [Int: Double] = [:]) {
        moves += 1
        let turn = moves
        for card in cards where !skip.contains(card.id) {
            guard isOnShelf(card) else {
                guard !card.parked else { continue }
                if card.alpha > 0 { withAnimation(.strongEaseOut(0.16)) { card.alpha = 0 } }
                after(0.3) { grid in if !grid.isOnShelf(card) { card.parked = true } }
                continue
            }
            let goal = goal(card), alpha = shelf.thrown[card.id] == 0 ? 0.0 : 1
            if card.raised, shelf.thrown[card.id] == nil { lower(card) }
            guard card.pose != goal || card.alpha != alpha else { continue }
            guard !calm else {
                fade(card, turn: turn)
                continue
            }
            if card.alpha != alpha { withAnimation(.strongEaseOut(alpha == 1 ? 0.2 : 0.16)) { card.alpha = alpha } }
            guard let wait = waits[card.id], wait > 0 else {
                withAnimation(motion) { card.pose = goal }
                continue
            }
            after(wait) { grid in
                guard grid.moves == turn else { return }
                withAnimation(motion) { card.pose = goal }
            }
        }
    }

    private func fade(_ card: DescribeCard, turn: Int) {
        withAnimation(.easeOut(duration: 0.1)) { card.alpha = 0 }
        after(0.12) { grid in
            guard grid.moves == turn else { return }
            card.pose = grid.goal(card)
            card.live = card.pose
            grid.after(Self.frame) { grid in
                guard grid.moves == turn, grid.shelf.thrown[card.id] == nil else { return }
                withAnimation(.easeOut(duration: 0.16)) { card.alpha = 1 }
            }
        }
    }

    private func show(_ id: Int) {
        guard let y = slot(of: id)?.y else { return }
        let half = layout.card.height / 2, now = scroll.value
        let target = min(furthest, max(0, y - now < layout.top + half - 20 ? y - layout.top - half
            : y - now + half > layout.end + 90 ? y + half - layout.end : now))
        guard abs(target - now) > 1 else { return }
        if calm { scroll.jump(to: target) } else { scroll.go(to: target, response: 0.5) }
    }

    private func settleScroll() {
        let end = furthest
        guard scroll.goal > end || scroll.value > end else { return }
        if calm { scroll.jump(to: end) } else { scroll.go(to: end, response: 0.5) }
    }

    private func raise(_ card: DescribeCard) {
        card.raises += 1
        card.raised = true
    }

    private func lower(_ card: DescribeCard) {
        card.raises += 1
        let turn = card.raises
        after(0.3) { _ in if card.raises == turn { card.raised = false } }
    }

    private func after(_ seconds: Double, _ act: @escaping (DescribeGrid) -> Void) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(seconds))
            if let self { act(self) }
        }
    }
}

extension DescribeGrid {
    fileprivate enum Way { case throwing, scrolling }

    fileprivate struct Grip {
        var start: CGPoint
        var card: DescribeCard?
        var onCross: Bool
        var from: DescribePose
        var scroll: CGFloat
        var way: Way?
        var slack = CGSize.zero
        var movedAt = CACurrentMediaTime()
        var armed = false
    }

    static let slop: CGFloat = 7
    static let line: CGFloat = 64

    func touch(at point: CGPoint) {
        guard grip == nil, open else { return }
        touched = true
        let rolling = scroll.coasting
        scroll.set(scroll.value)
        let card = rolling ? nil : hit(point), onCross = card.map { isOnCross(of: $0, point) } ?? false
        grip = Grip(start: point, card: card, onCross: onCross, from: card?.live ?? layout.slot(column: 0, row: 0), scroll: scroll.value)
        guard let card else { return }
        if onCross { withAnimation(.linear(duration: 0.06)) { card.crossed = true } }
        else { withAnimation(.strongEaseOut(0.1)) { card.pressed = true } }
    }

    func move(by d: CGSize) {
        guard var g = grip else { return }
        g.movedAt = CACurrentMediaTime()
        if g.way == nil {
            guard hypot(d.width, d.height) >= Self.slop else { return grip = g }
            g.way = g.card != nil && abs(d.width) > abs(d.height) ? .throwing : .scrolling
            g.slack = d
            if let card = g.card {
                loosen(card)
                if g.way == .throwing {
                    g.from = card.live
                    raise(card)
                }
            }
        }
        let dx = d.width - g.slack.width, dy = d.height - g.slack.height
        if g.way == .throwing, let card = g.card {
            card.pose = DescribePose(x: g.from.x + dx, y: g.from.y + dy * 0.12, lean: g.from.lean + Double(dx) * 0.045,
                                     scale: g.from.scale)
            let armed = abs(dx) > Self.line * layout.unit - (g.armed ? 8 : 0)
            if armed, !g.armed { arms += 1 }
            g.armed = armed
        } else {
            let y = g.scroll - dy, end = furthest
            scroll.set(y < 0 ? y * 0.4 : y > end ? end + (y - end) * 0.4 : y)
        }
        grip = g
    }

    func release(by d: CGSize, velocity: CGSize) {
        guard let g = grip else { return }
        grip = nil
        if let card = g.card { loosen(card) }
        let fresh = CACurrentMediaTime() - g.movedAt < 0.05, vx = fresh ? velocity.width : 0, vy = fresh ? velocity.height : 0
        switch g.way {
        case .throwing:
            guard let card = g.card else { return }
            let dx = d.width - g.slack.width, side: CGFloat = dx < 0 ? -1 : 1, along = vx * side
            if along > -200 && abs(dx) > Self.line * layout.unit || along > 500 && abs(dx) > 16 {
                if !g.armed { arms += 1 }
                remove(card.id, toward: side, velocity: vx)
            } else {
                put(card, back: vx)
            }
        case .scrolling:
            let y = scroll.value, end = furthest
            if y < 0 || y > end {
                scroll.go(to: min(max(y, 0), end), response: 0.5)
            } else if abs(vy) > 20 {
                scroll.coast(-vy, top: end, bounce: true)
            }
        case nil:
            guard let card = g.card else { return }
            if g.onCross { remove(card.id, toward: 0) } else { nudge(card.id) }
        }
    }

    func drop() {
        guard let g = grip else { return }
        grip = nil
        guard let card = g.card else { return }
        loosen(card)
        if g.way == .throwing { put(card, back: 0) }
    }

    func roll(by d: CGFloat) {
        scroll.go(to: min(max(scroll.value + d, 0), furthest), response: 0.4)
    }

    private func loosen(_ card: DescribeCard) {
        if card.pressed { withAnimation(.strongEaseOut(0.18)) { card.pressed = false } }
        if card.crossed { withAnimation(.linear(duration: 0.1)) { card.crossed = false } }
    }

    private func put(_ card: DescribeCard, back velocity: CGFloat) {
        let home = goal(card), travel = home.x - card.pose.x
        let speed = abs(travel) > 1 ? min(30, max(-30, Double(velocity / travel))) : 0
        withAnimation(.interpolatingSpring(duration: 0.34, bounce: 0, initialVelocity: speed)) { card.pose = home }
        lower(card)
    }

    func hit(_ point: CGPoint) -> DescribeCard? {
        shelf.ids.map { cards[$0] }.filter { isNear($0) && $0.alpha > 0 }.sorted { depth(of: $0) > depth(of: $1) }.first { card in
            let spot = local(point, in: card)
            return abs(spot.x) <= layout.card.width / 2 && abs(spot.y) <= layout.card.height / 2
        }
    }

    func isOnCross(of card: DescribeCard, _ point: CGPoint) -> Bool {
        let spot = local(point, in: card)
        return spot.x > layout.card.width / 2 - DescribeLayout.cross - DescribeLayout.reach
            && spot.y > layout.card.height / 2 - DescribeLayout.cross - DescribeLayout.reach
    }

    private func local(_ point: CGPoint, in card: DescribeCard) -> CGPoint {
        let pose = card.live, a = -pose.lean * .pi / 180
        let x = point.x - pose.x, y = point.y - pose.y + scroll.value
        return CGPoint(x: (x * cos(a) - y * sin(a)) / pose.scale, y: (x * sin(a) + y * cos(a)) / pose.scale)
    }
}
