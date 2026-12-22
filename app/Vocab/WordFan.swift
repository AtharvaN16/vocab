import SwiftUI
import SwiftData

struct WordFan: Identifiable, Equatable {
    let id = UUID()
    let anchor: CGRect
    let title: String
    let titleFrame: CGRect
    let keyX: CGFloat
    var words: [String]
    var current: Int
    var pressed = false
    var shown = true
    var picked: Int?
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
    @ObservationIgnored var keyboard: CGFloat = 0
    var editSeed: String?
    var renaming = false
    @ObservationIgnored var editStart: CGFloat?
    @ObservationIgnored var editEnd: CGFloat?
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

func deckCounterText(i: Int, count: Int) -> Text {
    Text(verbatim: (i + 1).formatted() + "/" + count.formatted()).foregroundStyle(.ink2)
}

struct DeckCounter: View {
    let i: Int
    let count: Int

    var body: some View {
        HStack(spacing: 8) {
            deckCounterText(i: i, count: count)
                .font(.system(size: 34, weight: Theme.titleWeight).monospacedDigit())
                .contentTransition(.identity)
            Image(systemName: "chevron.up.chevron.down")
                .font(.system(size: 20, weight: Theme.glyphWeight))
                .foregroundStyle(.ink4)
                .accessibilityHidden(true)
        }
    }
}

struct WordFanOverlay: View {
    let fan: WordFan
    let touch: WordFanTouch
    let scope: DeckScope?
    let close: () -> Void
    let pick: (Int) -> Void
    let refresh: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void
    @State private var appeared = false
    @State private var query = ""
    @State private var scroll: FanScroll
    @State private var geo = FanGeometry()
    @State private var results: FanResults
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
    private static let key: CGFloat = 48
    static let titleSize: CGFloat = 24
    private static let gap: CGFloat = 8
    private static let edge: CGFloat = 24

    init(fan: WordFan, touch: WordFanTouch, scope: DeckScope?, close: @escaping () -> Void,
         pick: @escaping (Int) -> Void, refresh: @escaping () -> Void,
         deleted: @escaping (Set<PersistentIdentifier>) -> Void) {
        self.fan = fan
        self.touch = touch
        self.scope = scope
        self.close = close
        self.pick = pick
        self.refresh = refresh
        self.deleted = deleted
        _scroll = State(initialValue: FanScroll(ScrollPosition(id: fan.current, anchor: UnitPoint(x: 0, y: 0.55))))
        _results = State(initialValue: Self.match(fan.words, ""))
    }

    private static func match(_ words: [String], _ q: String) -> FanResults {
        guard !q.isEmpty else {
            let all = Array(words.indices)
            return FanResults(shown: all, display: all, slot: nil)
        }
        let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]
        var starts: [Int] = [], rest: [Int] = []
        for i in words.indices where words[i].range(of: q, options: options) != nil {
            if words[i].range(of: q, options: options.union(.anchored)) != nil { starts.append(i) } else { rest.append(i) }
        }
        let shown = starts + rest
        let display = Array(shown.reversed())
        let slot = Dictionary(uniqueKeysWithValues: display.enumerated().map { ($1, $0) })
        return FanResults(shown: shown, display: display, slot: slot)
    }

    private var visible: Bool { appeared && fan.shown }
    private var editing: Bool { touch.editing && visible }
    private var choosing: Bool { visible && fan.picked == nil && !touch.editing }
    private var barOn: Bool { visible && !touch.editing }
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
            let keyX = fan.keyX > 0 ? fan.keyX - box.minX : box.width - Self.edge - Self.key / 2 + 6
            let leftX = box.width - keyX
            let fieldWidth = max(120, 2 * min(titleMid.x - leftX - Self.key / 2 - 10,
                                              keyX - Self.key / 2 - 10 - titleMid.x))
            let listTop = titleMid.y
            let listHeight = max(Self.rowHeight, rowMid + lift + Self.key / 2 + FanListMask.below - listTop)
            let left = fan.anchor.minX - box.minX
            let barWidth = box.width - left - Self.edge - Self.key - Self.gap
            ZStack(alignment: .topLeading) {
                ZStack {
                    if visible {
                        StandInFog()
                            .contentShape(Rectangle())
                            .onTapGesture(perform: close)
                            .accessibilityHidden(true)
                            .transition(.opacity)
                    }
                }
                .animation(.strongEaseOut(0.35), value: visible)
                list(first: shown.first, height: listHeight)
                    .frame(width: box.width, height: listHeight)
                    .offset(x: editing && !reduceMotion && slot ? -Self.handleWidth : 0, y: listTop)
                    .opacity(editing ? 0 : 1)
                    .animation(Self.swap, value: editing)
                title(maxWidth: fieldWidth - 40)
                    .position(titleMid)
                sortKey
                    .position(x: leftX, y: titleMid.y)
                editKey
                    .position(x: keyX, y: titleMid.y)
                counterStandIn
                    .frame(width: 240, alignment: .leading)
                    .position(x: left + 120, y: rowMid)
                ZStack {
                    if appeared && !fan.shown {
                        DeckCounter(i: fan.picked ?? current, count: fan.words.count)
                            .scaleEffect(touch.holding ? 0.94 : 1, anchor: .leading)
                            .animation(touch.holding ? .linear(duration: 0.35) : .strongEaseOut(0.12), value: touch.holding)
                            .frame(width: 240, alignment: .leading)
                            .transition(.asymmetric(insertion: .modifier(active: Emerge(t: 0, reduce: reduceMotion),
                                                                         identity: Emerge(t: 1, reduce: reduceMotion)),
                                                    removal: .identity))
                    }
                }
                .animation(.strongEaseOut(0.32).delay(reduceMotion ? 0 : 0.12), value: appeared && !fan.shown)
                .frame(width: 240, height: Self.key)
                .position(x: left + 120, y: rowMid)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                bottomRow(barWidth: barWidth)
                    .offset(x: left, y: rowMid - Self.key / 2 + lift)
                    .animation(.interpolatingSpring(mass: 3, stiffness: 1000, damping: 500), value: lift)
                FanSortMenu(scope: scope ?? .all, open: $sortOpen, size: box.size,
                            top: titleMid.y + Self.key / 2 + 8, leading: leftX - Self.key / 2, picked: refresh)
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
        .onAppear { appeared = true }
        .task {
            try? await Task.sleep(for: .seconds(0.5))
            fieldReady = true
        }
        .onChange(of: visible, initial: true) { _, v in
            withAnimation(.strongEaseOut(0.35)) { pageCover?(v ? .dim : nil) }
            if !v { focused = false; sortOpen = false; commitOrder() }
        }
        .onDisappear(perform: commitOrder)
        .onChange(of: touch.focusRequests) { focusField() }
        .onChange(of: fan.words) {
            if !pending { order = nil }
            results = Self.match(words, trimmed)
        }
        .onChange(of: trimmed) { _, q in
            results = Self.match(words, q)
            touch.hovered = nil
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

    private static let swap = Animation.strongEaseOut(0.2)
    static let handleWidth: CGFloat = 28

    private func startEdit(_ seed: String?) {
        guard choosing else { return }
        commitOrder()
        touch.editStart = trimmed.isEmpty ? geo.scroll.offset : nil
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
        "Search \(fan.words.count.formatted()) \(fan.words.count == 1 ? "word" : "words")"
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
        .scaleEffect(keyOn || reduceMotion ? 1 : 0.9)
        .opacity(keyOn ? 1 : 0)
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
        .scaleEffect(visible || reduceMotion ? 1 : 0.9)
        .opacity(visible ? 1 : 0)
        .animation(visible ? .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.12)
                   : .easeOut(duration: 0.12).delay(reduceMotion ? 0 : 0.04), value: visible)
        .allowsHitTesting(choosing)
        .accessibilityHidden(editing)
        .accessibilityLabel("Sort")
        .accessibilityValue((scope ?? .all).sort.title)
    }

    private var counterStandIn: some View {
        DeckCounter(i: fan.picked ?? current, count: fan.words.count)
            .scaleEffect(appeared && !reduceMotion ? 0.6 : fan.pressed ? 0.94 : 1, anchor: .leading)
            .offset(x: appeared && !reduceMotion ? 8 : 0)
            .blur(radius: appeared && !reduceMotion ? 4 : 0)
            .opacity(appeared ? 0 : 1)
            .animation(.strongEaseOut(0.28), value: appeared)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    private func bottomRow(barWidth: CGFloat) -> some View {
        HStack(spacing: Self.gap) {
            Button(action: close) {
                CircleKey { PlusCloseGlyph(morph: 1) }
            }
            .buttonStyle(PressStyle())
            .scaleEffect(visible || reduceMotion ? 1 : appeared ? 0.6 : 0.9)
            .animation(visible ? .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.04)
                       : .strongEaseOut(0.2).delay(reduceMotion ? 0 : 0.04), value: visible)
            .opacity(visible ? 1 : 0)
            .animation(visible ? .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.04)
                       : .easeOut(duration: 0.12).delay(reduceMotion ? 0 : 0.04), value: visible)
            .scaleEffect(editing && !reduceMotion ? 0.9 : 1)
            .opacity(editing ? 0 : 1)
            .animation(editing ? Self.swap : .strongEaseOut(0.3).delay(reduceMotion ? 0 : 0.04), value: editing)
            .allowsHitTesting(choosing)
            .accessibilityHidden(editing)
            .accessibilityLabel("Close")
            searchBar(width: barWidth)
        }
    }

    private func searchBar(width: CGFloat) -> some View {
        let grown = barOn || reduceMotion
        return HStack(spacing: 8) {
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
        .padding(.horizontal, 18)
        .frame(width: width, height: Self.key, alignment: .leading)
        .background(touch.fieldLit ? Theme.highlight : Theme.control, in: Capsule())
        .clipShape(LeadingCapsule(width: grown ? width : Self.key))
        .animation(barOn ? .strongEaseOut(0.38).delay(reduceMotion ? 0 : 0.08) : .strongEaseOut(0.24), value: barOn)
        .opacity(barOn ? 1 : 0)
        .animation(barOn ? .strongEaseOut(0.38).delay(reduceMotion ? 0 : 0.08)
                   : .easeOut(duration: 0.12).delay(reduceMotion ? 0 : 0.04), value: barOn)
        .animation(.linear(duration: 0.12), value: touch.fieldLit)
        .frame(width: width, alignment: .leading)
        .contentShape(Capsule())
        .onTapGesture(perform: focusField)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { [geo] in geo.fieldFrame = $0 }
        .allowsHitTesting(choosing)
    }

    private func list(first: Int?, height: CGFloat) -> some View {
        FanList(scroll: scroll, geo: geo, choosing: choosing, reorder: reorder,
                rows: FanListRows(words: words, results: results, first: first, current: current,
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
        a.words == b.words && a.results.display == b.results.display && a.first == b.first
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
        return FanRowSlot(j: j, text: words[j].capitalizedFirst, touch: touch, reorder: reorder, picked: picked,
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

private struct Emerge: ViewModifier {
    let t: Double
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(reduce ? 1 : 0.5 + 0.5 * t, anchor: UnitPoint(x: 24.0 / 240, y: 0.5))
            .blur(radius: reduce ? 0 : 2 * (1 - t))
            .opacity(t)
    }
}

nonisolated private struct LeadingCapsule: Shape {
    var width: CGFloat

    var animatableData: CGFloat {
        get { width }
        set { width = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let w = min(max(width, rect.height), rect.width)
        return Capsule().path(in: CGRect(x: rect.minX, y: rect.minY, width: w, height: rect.height))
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
    static let under = Theme.headerKey + below
    static let padBottom = under + rest
    static let fadeBottom = padBottom + 8

    static let light: [Gradient.Stop] = EasedFade.stops { u in
        let cut = 1 - below / fadeBottom
        func smooth(_ t: Double) -> Double { let t = min(max(t, 0), 1); return t * t * (3 - 2 * t) }
        return u <= cut ? 1 - 0.7 * smooth(u / cut) : 0.3 * (1 - smooth((u - cut) / (1 - cut)))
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

private struct GlyphSwapLook: ViewModifier, Animatable {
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
        let hidden = early ? touch.fan?.shown == true : touch.fan != nil
        content
            .opacity(hidden ? 0 : 1)
            .animation(early ? .easeOut(duration: 0.15) : nil, value: hidden)
    }
}

struct FanHidden: ViewModifier {
    let touch: WordFanTouch

    func body(content: Content) -> some View {
        content.opacity(touch.fan == nil ? 1 : 0)
    }
}

struct CounterHoldLook: ViewModifier {
    let touch: WordFanTouch

    func body(content: Content) -> some View {
        let holding = touch.holding && touch.fan == nil
        content
            .scaleEffect(holding ? 0.94 : 1, anchor: .leading)
            .animation(holding ? .linear(duration: 0.35) : .strongEaseOut(0.12), value: holding)
            .opacity(touch.fan == nil ? 1 : 0)
    }
}

struct WordFanHost: ViewModifier {
    let touch: WordFanTouch
    let scope: DeckScope?
    let close: () -> Void
    let pick: (Int) -> Void
    let refresh: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void

    func body(content: Content) -> some View {
        content
            .pageOverlay(item: touch.fan) { fan in
                WordFanOverlay(fan: fan, touch: touch, scope: scope, close: close, pick: pick,
                               refresh: refresh, deleted: deleted)
            }
    }
}
