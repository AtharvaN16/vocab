import SwiftUI
import SwiftData

struct WordFan: Identifiable, Equatable {
    let id = UUID()
    let anchor: CGRect
    let title: String
    let titleFrame: CGRect
    let keyX: CGFloat
    let pill: CGRect?
    let card: CGRect
    let layers: Int
    var words: [String]
    var names: [String: String] = [:]
    var current: Int
    var shown = true
    var picked: Int?

    static func names(of words: [Word]) -> [String: String] {
        var names: [String: String] = [:]
        for word in words where word.language.isForeign { names[word.token] = word.title }
        return names
    }

    @MainActor
    func wall(in box: CGRect = CGRect(origin: .zero, size: KeyWindow.metrics.size), lift: CGFloat = 0, count: Int) -> WordWall {
        WordWall(page: box.size, deck: card.offsetBy(dx: -box.minX, dy: -box.minY), head: titleFrame.midY - box.minY,
                 bar: anchor.midY - box.minY + lift, count: count)
    }
}

@Observable @MainActor
final class WordFanTouch {
    var finger: CGPoint?
    var moved = false
    var hovered: Int?
    var fieldLit = false
    var focusRequests = 0
    var ticks = 0
    var fan: WordFan?
    var holding = false
    var editing = false
    @ObservationIgnored let undo = DeckUndo()
    @ObservationIgnored var keyboard: CGFloat = 0
    var editSeed: String?
    var renaming = false
    @ObservationIgnored var editStart: CGFloat?
    @ObservationIgnored var editEnd: CGFloat?
    @ObservationIgnored let zoom = WordZoom()
    @ObservationIgnored let shelf = WordShelf()
}

private struct ScrollSpan: Equatable {
    var offset: CGFloat = 0
    var content: CGFloat = 0
    var container: CGFloat = 0
    var maxOffset: CGFloat { max(0, content - container) }
}

@Observable @MainActor
private final class FanScroll {
    var position: ScrollPosition

    init(_ position: ScrollPosition) {
        self.position = position
    }
}

private struct FanResults {
    let count: Int
    let shown: [Int]
    let display: [Int]
    let slot: [Int: Int]?

    func index(of j: Int) -> Int? {
        if let slot { return slot[j] }
        return j >= 0 && j < display.count ? j : nil
    }
}

@Observable @MainActor
private final class FanReorder {
    var dragging: Int?
    var start = 0
    var target = 0
    var y: CGFloat = 0
    var lifts = 0
    @ObservationIgnored var travel: CGFloat = 0
    @ObservationIgnored var finger: CGFloat?
    @ObservationIgnored var scrollStart: CGFloat = 0
    @ObservationIgnored var lastStep: Date?

    func shift(for j: Int, pitch: CGFloat) -> CGFloat {
        guard dragging != nil else { return 0 }
        if start < target, j > start, j <= target { return -pitch }
        if start > target, j >= target, j < start { return pitch }
        return 0
    }
}

private final class FanGeometry {
    var scroll = ScrollSpan()
    var listFrame: CGRect = .zero
    var fieldFrame: CGRect = .zero
    var lastStep: Date?
}

private struct FanTracker: View {
    let touch: WordFanTouch
    let move: (CGPoint?) -> Void
    let step: (Date) -> Void

    var body: some View {
        TimelineView(.animation(paused: touch.finger == nil)) { context in
            Color.clear.onChange(of: context.date) { _, date in step(date) }
        }
        .onChange(of: touch.finger) { _, finger in move(finger) }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

struct WordFanOverlay: View {
    let fan: WordFan
    let touch: WordFanTouch
    let scope: DeckScope?
    let stack: StackZoom
    let pinch: StackPinch
    let close: () -> Void
    let pick: (Int) -> Void
    let refresh: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    @State private var appeared = false
    @State private var showsList: Bool
    @State private var showsCards: Bool
    @State private var eye: WallEye
    @State private var wallPosition: ScrollPosition
    @State private var query = ""
    @State private var scroll: FanScroll
    @State private var geo = FanGeometry()
    @State private var matched: FanResults
    @State private var keyboard: CGFloat = 0
    @State private var fieldReady = false
    @State private var titleWidth: CGFloat = 0
    @State private var sortOpen = false
    @State private var reorder = FanReorder()
    @State private var order: [String]?
    @State private var pending = false
    @State private var drops = 0
    @FocusState private var focused: Bool
    @Environment(\.pageCover) private var pageCover
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let rowHeight: CGFloat = 44
    private static let key = DeckKeys.side
    private static let headerKey = Theme.headerKey
    static let titleSize: CGFloat = 24
    private static let gap: CGFloat = 8

    private var zoom: WordZoom { touch.zoom }

    init(fan: WordFan, touch: WordFanTouch, scope: DeckScope?, stack: StackZoom, pinch: StackPinch, close: @escaping () -> Void,
         pick: @escaping (Int) -> Void, refresh: @escaping () -> Void,
         deleted: @escaping (Set<PersistentIdentifier>) -> Void) {
        self.fan = fan
        self.touch = touch
        self.scope = scope
        self.stack = stack
        self.pinch = pinch
        self.close = close
        self.pick = pick
        self.refresh = refresh
        self.deleted = deleted
        _scroll = State(initialValue: FanScroll(ScrollPosition(id: fan.current, anchor: UnitPoint(x: 0, y: 0.55))))
        _matched = State(initialValue: Self.match(fan.words, "", names: fan.names))
        _showsList = State(initialValue: !touch.zoom.cards)
        _showsCards = State(initialValue: touch.zoom.cards)
        let wall = fan.wall(count: fan.words.count), start = wall.scroll(for: fan.current)
        _eye = State(initialValue: WallEye(scroll: start, band: wall.band(start)))
        _wallPosition = State(initialValue: ScrollPosition(y: start))
    }

    private static func match(_ words: [String], _ q: String, names: [String: String]) -> FanResults {
        guard !q.isEmpty else {
            let all = Array(words.indices)
            return FanResults(count: words.count, shown: all, display: all, slot: nil)
        }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        var starts: [Int] = [], rest: [Int] = []
        for i in words.indices {
            let title = WordKey.title(ofToken: words[i])
            let named = names[words[i]] ?? title
            guard named.range(of: q, options: options) != nil else { continue }
            if title.range(of: q, options: options.union(.anchored)) != nil
                || named.range(of: q, options: options.union(.anchored)) != nil { starts.append(i) } else { rest.append(i) }
        }
        let shown = starts + rest
        let display = Array(shown.reversed())
        let slot = Dictionary(uniqueKeysWithValues: display.enumerated().map { ($1, $0) })
        return FanResults(count: words.count, shown: shown, display: display, slot: slot)
    }

    private var visible: Bool { appeared && fan.shown }
    private var editing: Bool { touch.editing && visible }
    private var choosing: Bool { visible && fan.picked == nil && !touch.editing }
    private var isCollection: Bool { if case .collection = scope { true } else { false } }
    private var keyOn: Bool { isCollection || visible }
    private var trimmed: String { query.trimmingCharacters(in: .whitespaces) }
    private var slot: Bool {
        let scope = scope ?? .all
        return !scope.isLessons && scope.sort == .custom && fan.words.count > 1
    }
    private var handles: Bool { slot && trimmed.isEmpty }
    private var words: [String] { order ?? fan.words }
    private var current: Int {
        guard let order, fan.words.indices.contains(fan.current),
              let i = order.firstIndex(of: fan.words[fan.current]) else { return fan.current }
        return i
    }

    private var results: FanResults {
        matched.count == words.count ? matched : Self.match(words, trimmed, names: fan.names)
    }
    private var shown: [Int] { results.shown }
    private var display: [Int] { results.display }

    var body: some View {
        let shown = results.shown
        GeometryReader { geo in
            let box = geo.frame(in: .global)
            let rowMid = fan.anchor.midY - box.minY
            let lift = keyboard > 0 && !touch.editing
                ? min(0, box.height - keyboard - 8 - (rowMid + Self.key / 2)) : 0
            let titleMid = CGPoint(x: fan.titleFrame.midX - box.minX, y: fan.titleFrame.midY - box.minY)
            let keyX = fan.keyX > 0 ? fan.keyX - box.minX : box.width - 20 - Self.headerKey / 2
            let leftX = box.width - keyX
            let fieldWidth = max(120, 2 * min(titleMid.x - leftX - Self.headerKey / 2 - 10,
                                              keyX - Self.headerKey / 2 - 10 - titleMid.x))
            let listTop = titleMid.y
            let listHeight = max(Self.rowHeight, rowMid + lift + Self.key / 2 + FanListMask.below - listTop)
            let left = fan.anchor.minX - box.minX
            let barLeft = left + Self.key + Self.gap
            let barWidth = box.width - left - barLeft - Self.key - Self.gap
            let pillMid = (fan.pill?.midX ?? box.midX) - box.minX - barLeft
            let pill = CGRect(x: pillMid - DeckKeys.shuffle.width / 2, y: 0,
                              width: DeckKeys.shuffle.width, height: DeckKeys.shuffle.height)
            let wall = fan.wall(in: box, lift: lift, count: shown.count)
            let seat = shown.firstIndex(of: current)
            ZStack(alignment: .topLeading) {
                WordFog(zoom: zoom, stack: stack)
                ZStack {
                    if visible {
                        StandInFog()
                            .contentShape(Rectangle())
                            .onTapGesture(perform: leave)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                }
                .animation(.strongEaseOut(0.35), value: visible)
                if showsCards {
                    WordWallView(wall: wall, order: shown.map { words[$0] }, current: seat, layers: fan.layers, shelf: touch.shelf,
                                 zoom: zoom, stack: stack, eye: eye, usable: choosing,
                                 pick: { choose(shown[$0]) }, hold: { startEdit($0) }, position: $wallPosition)
                        .opacity(editing ? 0 : 1)
                        .animation(Self.swap, value: editing)
                }
                if showsList {
                    list(first: shown.first, height: listHeight)
                        .frame(width: box.width, height: listHeight)
                        .offset(x: editing && !reduceMotion && slot ? -Self.handleWidth : 0, y: listTop)
                        .opacity(editing ? 0 : 1)
                        .animation(Self.swap, value: editing)
                        .modifier(WordListSide(cards: zoom.cards))
                        .modifier(WordListFade(zoom: zoom, stack: stack))
                        .allowsHitTesting(!zoom.cards)
                        .accessibilityHidden(zoom.cards)
                }
                if showsCards, showsList, !reduceMotion, words.indices.contains(current), let seat, wall.sees(seat, scroll: eye.scroll),
                   !WallTitle.wraps(touch.shelf.mini(words[current]).word, card: wall.card.width) {
                    WordTravel(title: touch.shelf.mini(words[current]).word.capitalizedFirst, cards: zoom.cards,
                               card: titleSpot(wall, seat)) { rowSpot(current, in: box) }
                }
                ZStack(alignment: .topLeading) {
                    title(maxWidth: fieldWidth - 40)
                        .position(titleMid)
                    ObservedLeaf { sortKey }
                        .position(x: leftX, y: titleMid.y)
                    ObservedLeaf { editKey }
                        .position(x: keyX, y: titleMid.y)
                    ObservedLeaf { bottomRow(width: barWidth, pill: pill) }
                        .offset(x: left, y: rowMid - DeckKeys.shuffle.height / 2 + lift)
                        .animation(.interpolatingSpring(mass: 3, stiffness: 1000, damping: 500), value: lift)
                }
                .modifier(WordChromeFade(stack: stack))
                FanSortMenu(scope: scope ?? .all, open: $sortOpen, size: box.size,
                            top: titleMid.y + Self.headerKey / 2 + 8, leading: leftX - Self.headerKey / 2, picked: refresh)
                ZStack(alignment: .topLeading) {
                    if editing {
                        FanEditor(scope: scope, seed: touch.editSeed, touch: touch,
                                  layout: FanEditLayout(size: box.size, titleCenter: titleMid,
                                                        titleWidth: titleWidth, fieldWidth: fieldWidth,
                                                        keyX: keyX, listTop: listTop,
                                                        listHeight: max(Self.rowHeight, rowMid + Self.key / 2
                                                                        + FanListMask.below - listTop),
                                                        barTop: rowMid - Self.key / 2, left: left),
                                  done: endEdit, deleted: deleted)
                            .transition(.blurFade)
                    }
                }
                .animation(Self.swap, value: editing)
            }
        }
        .ignoresSafeArea()
        .gesture(pinch)
        .modifier(WordFanGate(open: fan.shown, zoom: zoom, stack: stack))
        .onAppear {
            appeared = true
            zoom.mounted = true
        }
        .task {
            try? await Task.sleep(for: .seconds(0.5))
            fieldReady = true
        }
        .modifier(ObservedChange(value: { zoom.pinching }) { _, on in if on { clearSearch() } })
        .onChange(of: visible, initial: true) { _, v in
            if !zoom.driving { withAnimation(.strongEaseOut(0.35)) { pageCover?(v ? .dim : nil) } }
            if v { rewind() } else { focused = false; sortOpen = false; commitOrder() }
        }
        .onDisappear(perform: commitOrder)
        .onChange(of: touch.focusRequests) { focusField() }
        .onChange(of: fan.words) {
            if !pending { order = nil }
            matched = Self.match(words, trimmed, names: fan.names)
        }
        .onChange(of: trimmed) { _, q in
            matched = Self.match(words, q, names: fan.names)
            touch.hovered = nil
            seatWall(on: q.isEmpty ? current : 0)
            if q.isEmpty { scroll.position.scrollTo(id: current, anchor: UnitPoint(x: 0, y: 0.55)) }
            else { scroll.position.scrollTo(edge: .bottom) }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillChangeFrameNotification)) { n in
            guard let end = n.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else { return }
            let height = max(0, KeyWindow.metrics.size.height - end.minY)
            touch.keyboard = height
            if !touch.editing { keyboard = height }
        }
        .onChange(of: touch.editing) { _, on in
            if !on { keyboard = touch.keyboard }
        }
        .background(FanTracker(touch: touch, move: { track($0, haptic: true) }, step: scrollStep))
        .background(FanDragScroller(reorder: reorder, step: dragScrollStep))
        .sensoryFeedback(.impact(weight: .medium), trigger: appeared) { _, now in now }
        .sensoryFeedback(.selection, trigger: touch.ticks)
        .sensoryFeedback(.impact(weight: .light), trigger: reorder.lifts)
        .modifier(FanReorderHaptic(reorder: reorder))
        .sensoryFeedback(.selection, trigger: touch.fieldLit) { _, now in now }
        .sensoryFeedback(.impact(weight: .medium), trigger: touch.editing) { _, now in now && touch.editSeed != nil }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private func seatWall(on slot: Int?) {
        let wall = fan.wall(count: shown.count), goal = wall.scroll(for: slot ?? 0)
        eye.scroll = goal
        eye.band = wall.band(goal)
        wallPosition.scrollTo(y: goal)
    }

    private func titleSpot(_ wall: WordWall, _ seat: Int) -> CGPoint {
        let home = wall.home(seat, scrolled: eye.scroll)
        return CGPoint(x: home.x - wall.card.width / 2 + WallTitle.side, y: home.y - wall.card.height / 2 + 19)
    }

    private func rowSpot(_ j: Int, in box: CGRect) -> CGPoint? {
        let list = geo.listFrame, scroll = geo.scroll
        guard let k = results.index(of: j), list.height > 0, scroll.container > 0 else { return nil }
        let content = max(scroll.content, scroll.container)
        let top = max(FanListMask.padTop, content - FanListMask.padBottom - CGFloat(max(display.count, 1)) * Self.rowHeight)
        let y = list.minY - box.minY + top - scroll.offset + (CGFloat(k) + 0.5) * Self.rowHeight
        guard y > list.minY - box.minY + 24, y < list.maxY - box.minY - FanListMask.under else { return nil }
        return CGPoint(x: 24 + (slot ? Self.handleWidth : 0), y: y)
    }

    private func turnView() {
        commitOrder()
        focused = false
        let toCards = !zoom.cards
        zoom.take()
        if toCards {
            seatWall(on: shown.firstIndex(of: current))
            showsCards = true
        } else {
            showsList = true
        }
        Task { @MainActor in
            await Task.yield()
            if !toCards { scroll.position.scrollTo(id: current, anchor: UnitPoint(x: 0, y: 0.55)) }
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : .linear(duration: WordZoom.turn)) { zoom.show(cards: toCards) }
        }
    }

    private func clearSearch() {
        focused = false
        if !query.isEmpty { query = "" }
    }

    private func leave() {
        if zoom.leaving { return zoom.settle(to: 1) }
        focused = false
        if zoom.cards, results.index(of: current) == nil { query = "" }
        close()
    }

    private static let swap = Animation.strongEaseOut(0.2)
    static let handleWidth: CGFloat = 28

    private func rewind() {
        if query.isEmpty { scroll.position.scrollTo(id: current, anchor: UnitPoint(x: 0, y: 0.55)) } else { query = "" }
    }

    private func startEdit(_ seed: String?) {
        guard choosing else { return }
        commitOrder()
        touch.editStart = trimmed.isEmpty && !zoom.cards ? geo.scroll.offset : nil
        touch.editEnd = nil
        focused = false
        query = ""
        touch.hovered = nil
        touch.editSeed = seed
        touch.renaming = false
        touch.editing = true
    }

    private static let slide = Animation.spring(duration: 0.3, bounce: 0)

    private func lift(_ j: Int, at finger: CGFloat) {
        guard reorder.dragging == nil, handles else { return }
        reorder.y = 0
        reorder.travel = 0
        reorder.finger = finger
        reorder.scrollStart = geo.scroll.offset
        reorder.lastStep = nil
        reorder.start = j
        reorder.target = j
        withAnimation(.strongEaseOut(0.2)) { reorder.dragging = j }
        reorder.lifts += 1
    }

    private func dragRow(by dy: CGFloat, at finger: CGFloat) {
        guard reorder.dragging != nil else { return }
        reorder.travel = dy
        reorder.finger = finger
        follow()
    }

    private func follow() {
        let dy = reorder.travel + geo.scroll.offset - reorder.scrollStart
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { reorder.y = dy }
        let slot = reorder.start + Int((dy / Self.rowHeight).rounded())
        let target = min(max(slot, 0), words.count - 1)
        if target != reorder.target {
            withAnimation(Self.slide) { reorder.target = target }
        }
    }

    private func dragScrollStep(_ date: Date) {
        let last = reorder.lastStep
        reorder.lastStep = date
        guard reorder.dragging != nil, let y = reorder.finger, let last, geo.listFrame.height > 0 else { return }
        let dt = date.timeIntervalSince(last)
        guard dt > 0, dt < 0.1 else { return }
        let top = geo.listFrame.minY + 40, bottom = geo.listFrame.maxY - FanListMask.under
        var speed: CGFloat = 0
        if y < top + 72 { speed = -600 * min(1, (top + 72 - y) / 72) }
        else if y > bottom - 44 { speed = 600 * min(1, (y - bottom + 44) / 44) }
        guard speed != 0 else { return }
        let next = min(max(0, geo.scroll.offset + speed * dt), geo.scroll.maxOffset)
        guard next != geo.scroll.offset else { return }
        scroll.position.scrollTo(y: next)
        geo.scroll.offset = next
        follow()
    }

    private func dropRow() {
        guard reorder.dragging != nil else { return }
        reorder.finger = nil
        let from = reorder.start, to = reorder.target
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if to != from { reorderLocally(from: from, to: to) }
            reorder.y -= CGFloat(to - from) * Self.rowHeight
            reorder.start = to
            reorder.target = to
            reorder.dragging = to
        }
        drops += 1
        let run = drops
        withAnimation(Self.slide) {
            reorder.dragging = nil
        } completion: {
            if run == drops { commitOrder() }
        }
    }

    private func moveRow(_ j: Int, by step: Int) {
        let to = j + step
        guard handles, reorder.dragging == nil, words.indices.contains(j), words.indices.contains(to) else { return }
        reorderLocally(from: j, to: to)
        commitOrder()
    }

    private func reorderLocally(from: Int, to: Int) {
        var texts = words
        texts.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to)
        order = texts
        pending = true
    }

    private func commitOrder() {
        guard pending, let order else { return }
        pending = false
        (scope ?? .all).setCustomOrder(order)
        refresh()
    }

    private func choose(_ j: Int) {
        if zoom.cards { focused = false }
        commitOrder()
        pick(j)
    }

    private func endEdit() {
        touch.editing = false
        touch.editSeed = nil
        touch.renaming = false
        refresh()
        if let y = touch.editEnd { scroll.position.scrollTo(y: y) }
        touch.editStart = nil
        touch.editEnd = nil
    }

    private var prompt: String {
        let count = fan.words.count
        return "Search \(count.formatted())" + (count < 1000 ? count == 1 ? " word" : " words" : "")
    }

    private func focusField() {
        fieldReady = true
        DispatchQueue.main.async { focused = true }
    }

    private func title(maxWidth: CGFloat) -> some View {
        Text(scope?.title ?? fan.title)
            .font(.system(size: Self.titleSize, weight: .bold))
            .foregroundStyle(.ink)
            .lineLimit(1)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { titleWidth = $0 }
            .modifier(UndoTitle(undo: touch.undo))
            .frame(maxWidth: maxWidth)
            .opacity(touch.renaming ? 0 : 1)
            .allowsHitTesting(false)
            .accessibilityAddTraits(.isHeader)
    }

    private var editKey: some View {
        Button { startEdit(nil) } label: {
            CircleKey {
                FilledIcon(glyph: EditIcon(), lineWidth: 2)
                    .frame(width: 19, height: 19)
                    .modifier(GlyphSwap(on: !editing, reduce: reduceMotion))
                    .animation(Self.swap, value: editing)
            }
        }
        .buttonStyle(PressStyle())
        .scaleEffect(reduceMotion ? 1 : 0.9 + 0.1 * zoom.shown(Self.keysIn, otherwise: keyOn))
        .opacity(zoom.shown(Self.keysIn, otherwise: keyOn))
        .animation(keyOn ? .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.12)
                   : .easeOut(duration: 0.12).delay(reduceMotion ? 0 : 0.04), value: keyOn)
        .allowsHitTesting(choosing && !sortOpen)
        .accessibilityHidden(editing)
        .accessibilityLabel("Edit words")
    }

    private var sortKey: some View {
        Button {
            commitOrder()
            withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Self.swap) { sortOpen = true }
        } label: {
            CircleKey {
                Image(systemName: "arrow.up.arrow.down")
                    .font(.system(size: 17, weight: .black))
                    .modifier(GlyphSwap(on: !editing, reduce: reduceMotion))
                    .animation(Self.swap, value: editing)
            }
        }
        .buttonStyle(PressStyle())
        .scaleEffect(reduceMotion ? 1 : 0.9 + 0.1 * zoom.shown(Self.keysIn, otherwise: visible))
        .opacity(zoom.shown(Self.keysIn, otherwise: visible))
        .animation(visible ? .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.12)
                   : .easeOut(duration: 0.12).delay(reduceMotion ? 0 : 0.04), value: visible)
        .allowsHitTesting(choosing)
        .accessibilityHidden(editing)
        .accessibilityLabel("Sort")
        .accessibilityValue((scope ?? .all).sort.title)
    }

    private func bottomRow(width: CGFloat, pill: CGRect) -> some View {
        HStack(spacing: Self.gap) {
            Button(action: leave) {
                DeckKey { closeGlyph }
            }
            .buttonStyle(PressStyle())
            .scaleEffect((appeared || zoom.driving) && !touch.holding ? 1 : 0.94)
            .animation(.spring(duration: 0.2, bounce: 0), value: appeared && !touch.holding)
            .scaleEffect(editing && !reduceMotion ? 0.9 : 1)
            .opacity(editing ? 0 : 1)
            .animation(editing ? Self.swap : .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.04), value: editing)
            .allowsHitTesting(choosing)
            .accessibilityHidden(editing)
            .accessibilityLabel("Close")
            searchBar(width: width, pill: pill)
            viewKey
        }
    }

    private var viewKey: some View {
        let on = zoom.shown(Self.signIn, otherwise: visible)
        return Button(action: turnView) {
            DeckKey {
                ZStack {
                    if fan.pill != nil {
                        CollectionsGlyph()
                            .modifier(GlyphSwapLook(t: 1 - zoom.shown(Self.signOut, otherwise: visible), reduce: reduceMotion))
                    }
                    ZStack {
                        WordViewGlyph(cards: false).modifier(GlyphSwap(on: zoom.cards, reduce: reduceMotion))
                        WordViewGlyph(cards: true).modifier(GlyphSwap(on: !zoom.cards, reduce: reduceMotion))
                    }
                    .modifier(GlyphSwapLook(t: on, reduce: reduceMotion))
                }
            }
        }
        .buttonStyle(PressStyle())
        .opacity(editing ? 0 : fan.pill == nil ? on : 1)
        .animation(editing ? Self.swap : .strongEaseOut(0.3), value: editing)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .strongEaseOut(0.25), value: visible)
        .allowsHitTesting(choosing)
        .accessibilityHidden(editing)
        .accessibilityLabel(zoom.cards ? "Show as a list" : "Show as cards")
    }

    private static let keysIn: ClosedRange<CGFloat> = 0.35...0.75
    private static let signOut: ClosedRange<CGFloat> = 0...0.45
    private static let signIn: ClosedRange<CGFloat> = 0.4...0.85
    private static let shuffleOut: ClosedRange<CGFloat> = 0...0.35
    private static let fieldIn: ClosedRange<CGFloat> = 0.5...0.95

    private var closeGlyph: some View {
        let cross = zoom.shown(0...1, otherwise: visible)
        return ZStack {
            if reduceMotion {
                CardsCrossGlyph(cross: 0).compositingGroup().opacity(1 - cross)
                CardsCrossGlyph(cross: 1).compositingGroup().opacity(cross)
            } else {
                CardsCrossGlyph(cross: cross)
            }
        }
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.36, bounce: 0), value: visible)
    }

    private func searchBar(width: CGFloat, pill: CGRect) -> some View {
        let height = DeckKeys.shuffle.height
        let bar = CGRect(x: 0, y: (height - Self.key) / 2, width: width, height: Self.key)
        let grown = reduceMotion ? 1 : zoom.shown(0...1, otherwise: visible)
        let field = zoom.shown(Self.fieldIn, otherwise: visible), gone = zoom.shown(Self.shuffleOut, otherwise: visible)
        return ZStack(alignment: .leading) {
            (touch.fieldLit ? Theme.highlight : Theme.control)
                .animation(.linear(duration: 0.12), value: touch.fieldLit)
            searchField
                .frame(width: width, alignment: .leading)
                .opacity(field)
                .animation(visible ? .strongEaseOut(0.25).delay(reduceMotion ? 0 : 0.08) : .easeOut(duration: 0.1), value: visible)
                .offset(x: pill.minX * (1 - grown))
            if fan.pill != nil, !reduceMotion {
                ShuffleGlyph()
                    .foregroundStyle(.ink)
                    .modifier(UndoLabel(undo: touch.undo))
                    .blur(radius: 4 * gone)
                    .opacity(1 - gone)
                    .animation(visible ? .easeOut(duration: 0.1) : .strongEaseOut(0.2).delay(0.04), value: visible)
                    .position(x: pill.midX, y: height / 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .frame(width: width, height: height)
        .clipShape(PillToBar(progress: grown, pill: pill, bar: bar))
        .animation(.strongEaseOut(visible ? 0.42 : 0.34), value: visible)
        .opacity(barShown ? 1 : 0)
        .animation(barShown ? .strongEaseOut(0.2) : .easeOut(duration: 0.15), value: barShown)
        .background {
            if fan.pill != nil, reduceMotion {
                ShuffleGlyph()
                    .foregroundStyle(.ink)
                    .frame(width: pill.width, height: pill.height)
                    .background(Theme.control, in: Capsule())
                    .compositingGroup()
                    .opacity(1 - gone)
                    .animation(.easeOut(duration: 0.15), value: visible)
                    .position(x: pill.midX, y: height / 2)
            }
        }
        .contentShape(Capsule())
        .onTapGesture(perform: focusField)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [geo] in geo.fieldFrame = $0 }
        .allowsHitTesting(choosing)
    }

    private var barShown: Bool {
        if touch.editing { return false }
        return visible || (fan.pill != nil && !reduceMotion)
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.ink)
            if fieldReady {
                TextField("", text: $query, prompt: Text(prompt).foregroundStyle(.ink4))
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.ink)
                    .focused($focused)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                    .submitLabel(.search)
                    .onSubmit {
                        if !trimmed.isEmpty, let first = shown.first { choose(first) }
                    }
            } else {
                Text(prompt)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(.ink4)
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 20)
    }

    private func list(first: Int?, height: CGFloat) -> some View {
        FanList(scroll: scroll, geo: geo, choosing: choosing, reorder: reorder,
                rows: FanListRows(words: words, names: fan.names, results: results, first: first, current: current,
                                  picked: fan.picked, choosing: choosing, visible: visible,
                                  searching: !trimmed.isEmpty, slot: slot, handles: handles, height: height,
                                  below: Int(height * 0.45 / Self.rowHeight), touch: touch, reorder: reorder,
                                  pick: choose, edit: { startEdit($0) },
                                  lift: lift, drag: dragRow, drop: dropRow, move: moveRow))
    }

    private func rowAt(_ y: CGFloat) -> Int? {
        let listFrame = geo.listFrame, scroll = geo.scroll
        guard listFrame.height > 0, y >= listFrame.minY + 24, y <= listFrame.maxY - FanListMask.under else { return nil }
        let display = self.display
        let content = max(scroll.content, scroll.container)
        let lead = content - FanListMask.padBottom - CGFloat(max(display.count, 1)) * Self.rowHeight
        let top = max(FanListMask.padTop, lead)
        let k = Int(((y - listFrame.minY + scroll.offset - top) / Self.rowHeight).rounded(.down))
        return k >= 0 && k < display.count ? display[k] : nil
    }

    private func track(_ finger: CGPoint?, haptic: Bool) {
        guard let finger, choosing else {
            if touch.hovered != nil { touch.hovered = nil }
            if touch.fieldLit { touch.fieldLit = false }
            return
        }
        let onField = touch.moved && geo.fieldFrame.insetBy(dx: 0, dy: -6).contains(finger)
        if touch.fieldLit != onField { touch.fieldLit = onField }
        let hit = onField ? nil : rowAt(finger.y)
        if touch.hovered != hit {
            touch.hovered = hit
            if haptic, hit != nil { touch.ticks += 1 }
        }
    }

    private func scrollStep(_ date: Date) {
        let last = geo.lastStep
        geo.lastStep = date
        guard let y = touch.finger?.y, let last, choosing, geo.listFrame.height > 0 else { return }
        let dt = date.timeIntervalSince(last)
        guard dt > 0, dt < 0.1 else { return }
        let top = geo.listFrame.minY + 40, bottom = geo.listFrame.maxY - FanListMask.under
        var speed: CGFloat = 0
        if y >= top && y < top + 72 { speed = -600 * (1 - (y - top) / 72) }
        else if y > bottom - 44 && y <= bottom { speed = 600 * (1 - (bottom - y) / 44) }
        guard speed != 0 else { return }
        let next = min(max(0, geo.scroll.offset + speed * dt), geo.scroll.maxOffset)
        guard next != geo.scroll.offset else { return }
        scroll.position.scrollTo(y: next)
        geo.scroll.offset = next
        track(touch.finger, haptic: false)
    }
}

private struct FanList: View {
    let scroll: FanScroll
    let geo: FanGeometry
    let choosing: Bool
    let reorder: FanReorder
    let rows: FanListRows

    var body: some View {
        ScrollView {
            rows.equatable()
        }
        .scrollDisabled(reorder.dragging != nil)
        .scrollPosition(Bindable(scroll).position, anchor: UnitPoint(x: 0, y: 0.55))
        .scrollIndicators(.hidden)
        .onScrollGeometryChange(for: ScrollSpan.self) { g in
            ScrollSpan(offset: g.contentOffset.y + g.contentInsets.top, content: g.contentSize.height,
                       container: g.containerSize.height)
        } action: { [geo] _, s in
            geo.scroll = s
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [geo] in geo.listFrame = $0 }
        .mask { FanListMask() }
        .allowsHitTesting(choosing)
    }
}

private struct FanListRows: View, Equatable {
    let words: [String]
    let names: [String: String]
    let results: FanResults
    let first: Int?
    let current: Int
    let picked: Int?
    let choosing: Bool
    let visible: Bool
    let searching: Bool
    let slot: Bool
    let handles: Bool
    let height: CGFloat
    let below: Int
    let touch: WordFanTouch
    let reorder: FanReorder
    let pick: (Int) -> Void
    let edit: (String) -> Void
    let lift: (Int, CGFloat) -> Void
    let drag: (CGFloat, CGFloat) -> Void
    let drop: () -> Void
    let move: (Int, Int) -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let font = Font.system(size: 22, weight: .semibold)
    private static let rowHeight: CGFloat = 44
    private static let edge: CGFloat = 24

    static func == (a: FanListRows, b: FanListRows) -> Bool {
        a.words == b.words && a.names == b.names && a.results.display == b.results.display && a.first == b.first
            && a.current == b.current && a.picked == b.picked && a.choosing == b.choosing && a.visible == b.visible
            && a.searching == b.searching && a.slot == b.slot && a.handles == b.handles && a.height == b.height && a.below == b.below
            && a.touch === b.touch && a.reorder === b.reorder
    }

    var body: some View {
        let display = results.display
        let anchor = (results.index(of: current) ?? 0) + below
        LazyVStack(alignment: .leading, spacing: 0) {
            if display.isEmpty {
                Text("No words")
                    .font(Self.font)
                    .foregroundStyle(.ink5)
                    .padding(.leading, Self.edge)
                    .frame(height: Self.rowHeight)
            }
            ForEach(display, id: \.self) { j in
                row(j, rank: max(0, anchor - (results.index(of: j) ?? 0)))
                    .modifier(FanLiftOrder(reorder: reorder, j: j))
            }
        }
        .scrollTargetLayout()
        .padding(.top, FanListMask.padTop)
        .padding(.bottom, FanListMask.padBottom)
        .frame(minHeight: height, alignment: .bottom)
    }

    private func row(_ j: Int, rank: Int) -> some View {
        let on = choosing || (visible && picked == j)
        let step = Double(min(rank, 8)) / 8
        let delay = 0.06 + 0.12 * (1 - (1 - step) * (1 - step))
        let choosing = choosing
        let lift = lift
        let move = move
        return FanRowSlot(j: j, text: (names[words[j]] ?? WordKey.title(ofToken: words[j])).capitalizedFirst, touch: touch, reorder: reorder, picked: picked,
                          rest: picked == nil && (searching ? j == first : j == current),
                          on: on, shown: on || reduceMotion, delay: reduceMotion ? 0 : delay,
                          exit: picked == nil ? 0.18 : 0.12, current: j == current, slot: slot, handle: handles,
                          action: { if choosing { pick(j) } }, hold: { edit(words[j]) },
                          lift: { lift(j, $0) }, drag: drag, drop: drop,
                          moveUp: { move(j, -1) }, moveDown: { move(j, 1) })
            .id(j)
    }
}

private struct FanRowSlot: View {
    let j: Int
    let text: String
    let touch: WordFanTouch
    let reorder: FanReorder
    let picked: Int?
    let rest: Bool
    let on: Bool
    let shown: Bool
    let delay: Double
    let exit: Double
    let current: Bool
    let slot: Bool
    let handle: Bool
    let action: () -> Void
    let hold: () -> Void
    let lift: (CGFloat) -> Void
    let drag: (CGFloat, CGFloat) -> Void
    let drop: () -> Void
    let moveUp: () -> Void
    let moveDown: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let lit = touch.hovered == j
        let anyLit = touch.hovered != nil
        let lifted = reorder.dragging == j
        FanRow(text: text, bright: lit || picked == j || lifted || (!anyLit && rest), lit: lit, on: on,
               shown: shown, delay: delay, exit: exit, current: current, slot: slot, handle: handle, lifted: lifted,
               action: action, hold: hold, lift: lift, drag: drag, drop: drop, moveUp: moveUp, moveDown: moveDown)
            .equatable()
            .background {
                RaisedPlate()
                    .padding(.horizontal, 24)
                    .padding(.vertical, 4)
                    .opacity(lifted ? 1 : 0)
            }
            .scaleEffect(lifted && !reduceMotion ? 1.02 : 1)
            .modifier(FanReorderOffset(reorder: reorder, j: j, lifted: lifted))
    }
}

private struct FanLiftOrder: ViewModifier {
    let reorder: FanReorder
    let j: Int

    func body(content: Content) -> some View {
        content.zIndex(reorder.dragging == j ? 1 : 0)
    }
}

private struct FanReorderOffset: ViewModifier {
    let reorder: FanReorder
    let j: Int
    let lifted: Bool

    func body(content: Content) -> some View {
        content.offset(y: lifted ? reorder.y : reorder.shift(for: j, pitch: 44))
    }
}

private struct FanDragScroller: View {
    let reorder: FanReorder
    let step: (Date) -> Void

    var body: some View {
        TimelineView(.animation(paused: reorder.dragging == nil)) { context in
            Color.clear.onChange(of: context.date) { _, date in step(date) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct FanReorderHaptic: ViewModifier {
    let reorder: FanReorder

    func body(content: Content) -> some View {
        content.sensoryFeedback(.selection, trigger: reorder.target) { _, _ in reorder.dragging != nil }
    }
}

private struct FanEntrance: ViewModifier {
    let on: Bool
    let shown: Bool
    let delay: Double
    let exit: Double

    func body(content: Content) -> some View {
        content
            .opacity(on ? 1 : 0)
            .blur(radius: shown ? 0 : 6)
            .offset(y: shown ? 0 : 12)
            .animation(on ? .spring(duration: 0.35, bounce: 0).delay(delay) : .easeOut(duration: exit), value: on)
    }
}

private struct FanRow: View, Equatable {
    let text: String
    let bright: Bool
    let lit: Bool
    let on: Bool
    let shown: Bool
    let delay: Double
    let exit: Double
    let current: Bool
    let slot: Bool
    let handle: Bool
    let lifted: Bool
    let action: () -> Void
    let hold: () -> Void
    let lift: (CGFloat) -> Void
    let drag: (CGFloat, CGFloat) -> Void
    let drop: () -> Void
    let moveUp: () -> Void
    let moveDown: () -> Void

    static func == (a: FanRow, b: FanRow) -> Bool {
        a.text == b.text && a.bright == b.bright && a.lit == b.lit && a.on == b.on && a.shown == b.shown
            && a.delay == b.delay && a.exit == b.exit && a.current == b.current && a.slot == b.slot && a.handle == b.handle
            && a.lifted == b.lifted
    }

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        label
            .overlay(alignment: .leading) { grip }
            .modifier(FanEntrance(on: on, shown: shown, delay: delay, exit: exit))
    }

    private var grip: some View {
        GripDots()
            .foregroundStyle(lifted ? Color.ink2 : Color.ink5)
            .frame(width: 44, height: 44)
            .contentShape(Rectangle())
            .gesture(RowHold(enabled: handle, onLift: lift, onChanged: drag, onEnded: drop))
            .padding(.leading, 24 + WordFanOverlay.handleWidth - 44)
            .opacity(handle ? 1 : 0)
            .animation(.strongEaseOut(0.2), value: handle)
            .allowsHitTesting(handle)
            .accessibilityHidden(true)
    }

    private var label: some View {
        Text(text)
            .font(.system(size: 22, weight: .semibold))
            .foregroundStyle(bright ? Color.ink : Color.ink4)
            .animation(.linear(duration: 0.12), value: bright)
            .lineLimit(1)
            .padding(.leading, 24)
            .padding(.trailing, slot ? 40 + WordFanOverlay.handleWidth : 40)
            .frame(height: 44)
            .offset(x: lit ? 6 : 0)
            .animation(.spring(duration: 0.2, bounce: 0), value: lit)
            .animation(reduceMotion ? nil : .strongEaseOut(0.2)) {
                $0.offset(x: slot ? WordFanOverlay.handleWidth : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture(perform: action)
            .onLongPressGesture(minimumDuration: 0.4, perform: hold)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction(named: "Edit words", hold)
            .modifier(FanMoveActions(on: handle, up: moveUp, down: moveDown))
            .accessibilityAddTraits(current ? .isSelected : [])
    }
}

private struct FanMoveActions: ViewModifier {
    let on: Bool
    let up: () -> Void
    let down: () -> Void

    func body(content: Content) -> some View {
        content.accessibilityActions {
            if on {
                Button("Move up", action: up)
                Button("Move down", action: down)
            }
        }
    }
}

struct FanListMask: View {
    static let fadeTop: CGFloat = 96
    static let padTop: CGFloat = 56
    static let below: CGFloat = 16
    static let rest: CGFloat = 28
    static let under = DeckKeys.side + below
    static let padBottom = under + rest
    static let fadeBottom = padBottom + 8

    static let light: [Gradient.Stop] = light(1)

    static func light(_ low: CGFloat) -> [Gradient.Stop] {
        EasedFade.stops { u in
            let cut = 1 - below / fadeBottom, left = max(0, 1 - 0.7 * low)
            func smooth(_ t: Double) -> Double { let t = min(max(t, 0), 1); return t * t * (3 - 2 * t) }
            return u <= cut ? max(0, 1 - 0.7 * low * smooth(u / cut)) : left * (1 - smooth((u - cut) / (1 - cut)))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            LinearGradient(stops: EasedFade.fadeIn, startPoint: .top, endPoint: .bottom).frame(height: Self.fadeTop)
            Color.black
            LinearGradient(stops: Self.light, startPoint: .top, endPoint: .bottom).frame(height: Self.fadeBottom)
        }
    }
}

struct GlyphSwap: ViewModifier {
    let on: Bool
    var reduce = false

    func body(content: Content) -> some View {
        content.modifier(GlyphSwapLook(t: on ? 1 : 0, reduce: reduce))
    }
}

struct GlyphSwapLook: ViewModifier, Animatable {
    var t: CGFloat
    let reduce: Bool

    var animatableData: CGFloat {
        get { t }
        set { t = newValue }
    }

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduce ? 1 : 0.6 + 0.4 * t)
            .blur(radius: reduce ? 0 : StackBlur.radius(4 * (1 - t), shown: t))
            .opacity(t)
    }
}

struct FanKeyHidden: ViewModifier {
    let touch: WordFanTouch
    let early: Bool

    func body(content: Content) -> some View {
        let hidden = early ? touch.fan?.shown == true : touch.fan != nil, zoom = touch.zoom
        content
            .opacity(1 - zoom.shown(WordZoom.chromeOut, otherwise: hidden))
            .animation(early && !zoom.driving ? .easeOut(duration: 0.15) : nil, value: hidden)
    }
}

struct FanHidden: ViewModifier {
    let touch: WordFanTouch

    func body(content: Content) -> some View {
        content.opacity(touch.fan.map { $0.shown ? 0 : StackMetrics.hiddenButTappable } ?? 1)
    }
}

struct ListKeyLook: ViewModifier {
    let touch: WordFanTouch

    func body(content: Content) -> some View {
        content
            .scaleEffect(touch.holding ? 0.94 : 1)
            .animation(.spring(duration: touch.holding ? 0.12 : 0.2, bounce: 0), value: touch.holding)
            .opacity(touch.fan == nil ? 1 : 0)
    }
}

private struct WordFanGate: ViewModifier {
    let open: Bool
    let zoom: WordZoom
    let stack: StackZoom

    func body(content: Content) -> some View {
        content.allowsHitTesting(open && !(zoom.leaving && zoom.progress < 0.15) && !stack.takesTouches)
    }
}

private struct WordChromeFade: ViewModifier {
    let stack: StackZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.modifier(StackFade(progress: stack.progress, reduceMotion: reduceMotion))
    }
}

private struct WordListFade: ViewModifier {
    let zoom: WordZoom
    let stack: StackZoom

    func body(content: Content) -> some View {
        let there = zoom.shown(WordZoom.rowsIn, otherwise: true)
        content
            .opacity(there * (1 - StackZoom.window(WordZoom.chromeOut, stack.clamped)))
            .offset(y: 12 * (1 - there))
    }
}

private struct WordListSide: ViewModifier, Animatable {
    var side: CGFloat

    init(cards: Bool) {
        side = cards ? 0 : 1
    }

    nonisolated var animatableData: CGFloat {
        get { side }
        set { side = newValue }
    }

    func body(content: Content) -> some View {
        content.opacity(WordWall.window(0.55, 1, side))
    }
}

private struct WordFog: View {
    let zoom: WordZoom
    let stack: StackZoom
    @Environment(\.pageCover) private var pageCover
    @Environment(\.pageCoverAmount) private var pageCoverAmount

    var body: some View {
        let amount = Double(zoom.shown(WordZoom.fogIn, otherwise: true) * (1 - StackZoom.window(WordZoom.fogOut, stack.clamped)))
        Color.clear
            .frame(width: 0, height: 0)
            .onChange(of: amount, initial: true) { _, now in
                guard zoom.driving || stack.active else { return }
                var still = Transaction()
                still.disablesAnimations = true
                withTransaction(still) {
                    pageCover?(.dim)
                    pageCoverAmount?(now)
                }
            }
            .accessibilityHidden(true)
    }
}

struct WordCardHost: ViewModifier {
    let zoom: WordZoom
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content.opacity(zoom.holdsCard && !reduceMotion ? 0 : 1)
    }
}

struct PinchedCard: ViewModifier {
    let stack: StackZoom
    let words: WordZoom

    func body(content: Content) -> some View {
        content
            .modifier(StackFadeHost(zoom: stack, card: true))
            .modifier(WordCardHost(zoom: words))
    }
}

struct WordFanHost: ViewModifier {
    let touch: WordFanTouch
    let scope: DeckScope?
    let stack: StackZoom
    let pinch: StackPinch
    let close: () -> Void
    let pick: (Int) -> Void
    let refresh: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    let passed: () -> Void

    func body(content: Content) -> some View {
        content
            .modifier(ObservedChange(value: { stack.settledOnStack && stack.origin != .deck }) { _, there in if there { passed() } })
            .pageOverlay(item: touch.fan) { fan in
                WordFanOverlay(fan: fan, touch: touch, scope: scope, stack: stack, pinch: pinch, close: close, pick: pick,
                               refresh: refresh, deleted: deleted)
            }
    }
}
