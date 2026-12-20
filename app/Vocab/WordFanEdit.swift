import SwiftUI
import SwiftData

struct FanEditLayout {
    let size: CGSize
    let titleCenter: CGPoint
    let titleWidth: CGFloat
    let fieldWidth: CGFloat
    let keyX: CGFloat
    let listTop: CGFloat
    let listHeight: CGFloat
    let barTop: CGFloat
    let left: CGFloat
}

struct FanEditor: View {
    let scope: DeckScope?
    let seed: String?
    let touch: WordFanTouch
    let layout: FanEditLayout
    let done: () -> Void
    let deleted: (Set<PersistentIdentifier>) -> Void

    @Environment(\.modelContext) private var context
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Query(sort: \Word.createdAt, order: .reverse) private var allWords: [Word]

    @State private var rows: [Word] = []
    @State private var selection: Set<PersistentIdentifier> = []
    @State private var position = ScrollPosition(idType: PersistentIdentifier.self)
    @State private var dragging: PersistentIdentifier?
    @State private var dragStart = 0
    @State private var dragTarget = 0
    @State private var dragY: CGFloat = 0
    @State private var lifts = 0
    @State private var removals = 0
    @State private var pendingDelete: [Word] = []
    @State private var sortOpen = false
    @State private var renaming = false
    @State private var renameText = ""
    @State private var shownCount = 0
    @FocusState private var renameFocused: Bool

    private static let rowHeight: CGFloat = 44
    private static let key = Theme.headerKey
    private static let edge: CGFloat = 24
    private static let swap = Animation.strongEaseOut(0.2)
    private static let morph = Animation.strongEaseOut(0.32)

    private var collection: WordCollection? {
        if case .collection(let c) = scope { return c }
        return nil
    }

    private var editScope: DeckScope { scope ?? .all }
    private var allSelected: Bool { !rows.isEmpty && selection.count == rows.count }
    private var selectedWords: [Word] { rows.filter { selection.contains($0.persistentModelID) } }

    var body: some View {
        ZStack(alignment: .topLeading) {
            list
                .frame(width: layout.size.width, height: layout.listHeight)
                .offset(y: layout.listTop)
            header
            bottomRow
                .offset(x: layout.left, y: layout.barTop)
                .opacity(renaming ? 0 : 1)
                .allowsHitTesting(!renaming)
                .animation(Self.swap, value: renaming)
            sortLayer
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .onAppear(perform: start)
        .onChange(of: editScope.words(from: allWords).map(\.persistentModelID)) { sync() }
        .sensoryFeedback(.selection, trigger: selection)
        .sensoryFeedback(.selection, trigger: dragTarget) { _, _ in dragging != nil }
        .sensoryFeedback(.impact(weight: .light), trigger: lifts)
        .sensoryFeedback(.impact(weight: .light), trigger: removals)
        .sheetConfirm(isPresented: Binding(get: { !pendingDelete.isEmpty },
                                           set: { if !$0 { pendingDelete = [] } }),
                      title: deleteTitle,
                      message: pendingDelete.count == 1
                        ? "It's removed from every collection, with its study history."
                        : "They're removed from every collection, with their study history.",
                      confirm: "Delete") { delete(pendingDelete) }
    }

    private func start() {
        rows = editScope.words(from: allWords)
        let seeded = seed.flatMap { s in rows.first { $0.text == s } }
        if let seeded { selection = [seeded.persistentModelID] }
        if let y = touch.editStart {
            position.scrollTo(y: y)
        } else if let seeded {
            position.scrollTo(id: seeded.persistentModelID, anchor: UnitPoint(x: 0, y: 0.55))
        } else {
            position.scrollTo(edge: .bottom)
        }
    }

    private func sync() {
        guard dragging == nil else { return }
        rows = editScope.words(from: allWords)
        selection.formIntersection(rows.map(\.persistentModelID))
    }

    private var header: some View {
        let mid = layout.titleCenter
        let leftX = layout.size.width - layout.keyX
        return ZStack(alignment: .topLeading) {
            if collection != nil {
                namePill.position(mid)
            }
            Button { renaming ? cancelRename() : openSort() } label: {
                CircleKey {
                    ZStack {
                        Image(systemName: "arrow.up.arrow.down")
                            .font(.system(size: 17, weight: .black))
                            .modifier(GlyphSwap(on: !renaming, reduce: reduceMotion))
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: Theme.glyphWeight))
                            .modifier(GlyphSwap(on: renaming, reduce: reduceMotion))
                    }
                }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(renaming ? "Cancel rename" : "Sort")
            .accessibilityValue(renaming ? "" : editScope.sort.title)
            .position(x: leftX, y: mid.y)
            Button { renaming ? commitRename() : finish() } label: {
                CircleKey(inked: 1) {
                    Image(systemName: "checkmark").font(.system(size: 17, weight: Theme.glyphWeight))
                }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(renaming ? "Save name" : "Done")
            .position(x: layout.keyX, y: mid.y)
        }
        .animation(Self.morph, value: renaming)
    }

    private var namePill: some View {
        let width = renaming ? layout.fieldWidth : min(layout.titleWidth + 40, layout.fieldWidth)
        return ZStack {
            DashCapsule(gap: renaming ? 0 : 6)
                .fill(Color.ink5)
                .animation(renaming || reduceMotion ? .strongEaseOut(0.18) : .strongEaseOut(0.24).delay(0.06),
                           value: renaming)
            Capsule()
                .fill(Theme.control)
                .opacity(renaming ? 1 : 0)
                .animation(renaming ? .strongEaseOut(0.22).delay(reduceMotion ? 0 : 0.08) : .easeOut(duration: 0.16),
                           value: renaming)
            if renaming { renameField.transition(.identity) }
        }
        .frame(width: width, height: renaming ? Self.key : 40)
        .animation(reduceMotion ? .easeOut(duration: 0.15) : .spring(duration: 0.4, bounce: 0.12), value: renaming)
        .contentShape(Capsule())
        .onTapGesture { if !renaming { beginRename() } }
        .accessibilityElement(children: renaming ? .contain : .ignore)
        .accessibilityLabel(editScope.title)
        .accessibilityHint(renaming ? "" : "Rename collection")
        .accessibilityAddTraits(renaming ? [] : .isButton)
        .accessibilityAction { if !renaming { beginRename() } }
    }

    private func toggleAll() {
        selection = allSelected ? [] : Set(rows.map(\.persistentModelID))
    }

    private func openSort() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Self.swap) { sortOpen = true }
    }

    private var renameField: some View {
        TextField("", text: $renameText, prompt: Text("Collection name").foregroundStyle(.ink4))
            .capped($renameText, at: TextLimit.collectionName)
            .font(.system(size: WordFanOverlay.titleSize, weight: .bold))
            .foregroundStyle(.ink)
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($renameFocused)
            .onSubmit(commitRename)
            .padding(.horizontal, 18)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func beginRename() {
        guard let c = collection else { return }
        renameText = c.name
        setTitleHidden(true)
        renaming = true
        DispatchQueue.main.async { renameFocused = true }
    }

    private func cancelRename() {
        renameFocused = false
        setTitleHidden(false)
        renaming = false
    }

    private func setTitleHidden(_ hidden: Bool) {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { touch.renaming = hidden }
    }

    private func commitRename() {
        if let c = collection {
            let name = renameText.trimmingCharacters(in: .whitespaces)
            if !name.isEmpty, name != c.name {
                c.name = name
                try? context.save()
            }
        }
        cancelRename()
    }

    private var list: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(Array(rows.enumerated()), id: \.element.persistentModelID) { i, word in
                    let lifted = dragging == word.persistentModelID
                    row(word)
                        .offset(y: lifted ? dragY : shift(for: i))
                        .scaleEffect(lifted ? 1.02 : 1, anchor: .leading)
                        .zIndex(lifted ? 1 : 0)
                        .id(word.persistentModelID)
                }
            }
            .scrollTargetLayout()
            .padding(.top, FanListMask.padTop)
            .padding(.bottom, FanListMask.padBottom)
            .frame(minHeight: layout.listHeight, alignment: .bottom)
        }
        .scrollPosition($position, anchor: UnitPoint(x: 0, y: 0.55))
        .scrollIndicators(.hidden)
        .scrollDisabled(dragging != nil)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            touch.editEnd = y
        }
        .mask { FanListMask() }
        .allowsHitTesting(!renaming)
    }

    private func row(_ word: Word) -> some View {
        let on = selection.contains(word.persistentModelID)
        let lifted = dragging == word.persistentModelID
        return HStack(spacing: 8) {
            grip(for: word, lifted: lifted)
            Text(word.text.capitalizedFirst)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(on || lifted ? Color.ink : Color.ink4)
                .lineLimit(1)
            Spacer(minLength: 8)
            Image(systemName: on ? "checkmark.circle.fill" : "circle")
                .font(.system(size: 22))
                .foregroundStyle(on ? Color.ink : Color.ink5)
                .frame(width: 44, height: 44)
        }
        .padding(.leading, 20)
        .padding(.trailing, Self.edge - 11)
        .frame(height: Self.rowHeight)
        .contentShape(Rectangle())
        .onTapGesture { toggle(word) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(word.text)
        .accessibilityAddTraits(on ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(named: "Move up") { move(word, by: -1) }
        .accessibilityAction(named: "Move down") { move(word, by: 1) }
    }

    private func toggle(_ word: Word) {
        let id = word.persistentModelID
        if selection.contains(id) { selection.remove(id) } else { selection.insert(id) }
    }

    private func grip(for word: Word, lifted: Bool) -> some View {
        GripDots()
            .foregroundStyle(lifted ? Color.ink2 : Color.ink4)
            .frame(width: 24, height: Self.rowHeight)
            .contentShape(Rectangle())
            .highPriorityGesture(
                HoldToDrag.gesture(onLift: { lift(word) }, onChanged: { value in
                    lift(word)
                    var t = Transaction()
                    t.disablesAnimations = true
                    withTransaction(t) { dragY = value.translation.height }
                    let slot = dragStart + Int((dragY / Self.rowHeight).rounded())
                    let target = min(max(slot, 0), rows.count - 1)
                    if target != dragTarget {
                        withAnimation(.smooth(duration: 0.2)) { dragTarget = target }
                    }
                }, onEnded: drop)
            )
            .accessibilityHidden(true)
    }

    private func lift(_ word: Word) {
        guard dragging == nil else { return }
        withAnimation(.smooth(duration: 0.15)) { dragging = word.persistentModelID }
        dragStart = rows.firstIndex(where: { $0.persistentModelID == word.persistentModelID }) ?? 0
        dragTarget = dragStart
        dragY = 0
        lifts += 1
    }

    private func shift(for i: Int) -> CGFloat {
        guard dragging != nil else { return 0 }
        if dragStart < dragTarget, i > dragStart, i <= dragTarget { return -Self.rowHeight }
        if dragStart > dragTarget, i >= dragTarget, i < dragStart { return Self.rowHeight }
        return 0
    }

    private func drop() {
        guard dragging != nil else { return }
        let from = dragStart, to = dragTarget
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if to != from { rows.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to) }
            dragY -= CGFloat(to - from) * Self.rowHeight
            dragStart = to
        }
        if to != from { editScope.setCustomOrder(rows.map(\.text)) }
        withAnimation(.smooth(duration: 0.25)) {
            dragY = 0
        } completion: {
            withAnimation(.smooth(duration: 0.15)) { dragging = nil }
        }
    }

    private func move(_ word: Word, by step: Int) {
        guard let i = rows.firstIndex(where: { $0.persistentModelID == word.persistentModelID }) else { return }
        let to = i + step
        guard rows.indices.contains(to) else { return }
        rows.move(fromOffsets: [i], toOffset: to > i ? to + 1 : to)
        editScope.setCustomOrder(rows.map(\.text))
    }

    private var bottomRow: some View {
        let on = !selection.isEmpty
        return HStack(spacing: 8) {
            Button(action: toggleAll) {
                Text(allSelected ? "Deselect all" : "Select all")
                    .font(.headline)
                    .foregroundStyle(.ink)
                    .lineLimit(1)
                    .contentTransition(.interpolate)
                    .padding(.horizontal, 22)
                    .frame(height: Self.key)
                    .background(Theme.control, in: Capsule())
                    .contentShape(Capsule())
            }
            .buttonStyle(PressStyle(pressedScale: 0.97))
            .animation(.strongEaseOut(0.2), value: allSelected)
            Spacer(minLength: 0)
            if on, collection != nil {
                Button(action: remove) {
                    Text("Remove \(shownCount.formatted())")
                        .font(.headline.monospacedDigit())
                        .contentTransition(.numericText(value: Double(shownCount)))
                        .foregroundStyle(Theme.page)
                        .lineLimit(1)
                        .padding(.horizontal, 22)
                        .frame(height: Self.key)
                        .background(Color.ink, in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(PressStyle(pressedScale: 0.97))
                .accessibilityLabel("Remove \(countLabel) from \(editScope.title)")
                .transition(Self.pop(anchor: .trailing, delay: 0.05, reduce: reduceMotion))
            }
            if on {
                Group {
                    if collection != nil {
                        Button { pendingDelete = selectedWords } label: {
                            trash
                                .frame(width: Self.key, height: Self.key)
                                .background(Theme.deleteSolid, in: Circle())
                                .contentShape(Circle())
                        }
                        .buttonStyle(PressStyle())
                    } else {
                        Button { pendingDelete = selectedWords } label: {
                            HStack(spacing: 8) {
                                trash
                                Text("Delete").font(.headline)
                            }
                            .foregroundStyle(.white)
                            .padding(.horizontal, 22)
                            .frame(height: Self.key)
                            .background(Theme.deleteSolid, in: Capsule())
                            .contentShape(Capsule())
                        }
                        .buttonStyle(PressStyle(pressedScale: 0.97))
                    }
                }
                .accessibilityLabel("Delete \(countLabel) from the app")
                .transition(Self.pop(anchor: collection != nil ? .center : .trailing, delay: 0, reduce: reduceMotion))
            }
        }
        .animation(.strongEaseOut(0.3), value: on)
        .animation(.strongEaseOut(0.2), value: shownCount)
        .frame(width: layout.size.width - layout.left - Self.edge)
        .onChange(of: selection.count, initial: true) { _, n in if n > 0 { shownCount = n } }
    }

    private static func pop(anchor: UnitPoint, delay: Double, reduce: Bool) -> AnyTransition {
        .asymmetric(
            insertion: .modifier(active: Pop(on: false, anchor: anchor, reduce: reduce),
                                 identity: Pop(on: true, anchor: anchor, reduce: reduce))
                .animation(.strongEaseOut(0.34).delay(reduce ? 0 : delay)),
            removal: .modifier(active: Pop(on: false, anchor: anchor, reduce: reduce),
                               identity: Pop(on: true, anchor: anchor, reduce: reduce))
                .animation(.easeOut(duration: 0.14)))
    }

    private var trash: some View {
        FilledIcon(glyph: TrashIcon())
            .frame(width: 18, height: 18)
            .foregroundStyle(.white)
    }

    private var countLabel: String { selection.count == 1 ? "1 word" : "\(selection.count) words" }

    private var deleteTitle: String {
        pendingDelete.count == 1 ? "Delete \u{201C}\(pendingDelete[0].text)\u{201D}?"
                                 : "Delete \(pendingDelete.count) words?"
    }

    private func finish() {
        if renaming { commitRename() }
        done()
    }

    private func remove() {
        guard let c = collection else { return }
        let ids = selection
        let id = c.persistentModelID
        for word in selectedWords {
            word.collections.removeAll { $0.persistentModelID == id }
        }
        withAnimation(.smooth(duration: 0.25)) { rows.removeAll { ids.contains($0.persistentModelID) } }
        selection = []
        try? context.save()
        removals += 1
    }

    private func delete(_ words: [Word]) {
        let ids = Set(words.map(\.persistentModelID))
        withAnimation(.smooth(duration: 0.25)) { rows.removeAll { ids.contains($0.persistentModelID) } }
        selection.subtract(ids)
        for word in words { context.delete(word) }
        try? context.save()
        deleted(ids)
    }

    private var sortLayer: some View {
        FanSortMenu(scope: editScope, open: $sortOpen, size: layout.size,
                    top: layout.titleCenter.y + Self.key / 2 + 8,
                    leading: layout.size.width - layout.keyX - Self.key / 2) {
            rows = editScope.words(from: allWords)
        }
    }
}

struct FanSortMenu: View {
    let scope: DeckScope
    @Binding var open: Bool
    let size: CGSize
    let top: CGFloat
    let leading: CGFloat
    let picked: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack(alignment: .topLeading) {
            if open {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture(perform: close)
                    .accessibilityHidden(true)
                panel
                    .transition(.modifier(active: SortPop(on: false, reduce: reduceMotion),
                                          identity: SortPop(on: true, reduce: reduceMotion)))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    private var panel: some View {
        VStack(spacing: 0) {
            ForEach(WordSort.allCases) { s in row(s) }
        }
        .padding(6)
        .frame(width: 232)
        .background(Theme.control, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
        .padding(.top, top)
        .padding(.leading, leading)
    }

    private func row(_ s: WordSort) -> some View {
        let chosen = scope.sort == s
        return Button {
            scope.setSort(s)
            picked()
            close()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: Self.symbol(s))
                    .font(.system(size: 17, weight: .heavy))
                    .frame(width: 24)
                Text(s.title)
                    .font(.system(size: 17, weight: .semibold))
                Spacer(minLength: 0)
            }
            .foregroundStyle(chosen ? Color.ink : Color.ink3)
            .padding(.horizontal, 14)
            .frame(height: 48)
            .background(chosen ? Theme.highlight : .clear, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private static func symbol(_ s: WordSort) -> String {
        switch s {
        case .custom: "hand.draw.fill"
        case .newest: "clock.fill"
        case .oldest: "clock.arrow.circlepath"
        case .alphabetical: "textformat.abc"
        }
    }

    private func close() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .strongEaseOut(0.15)) { open = false }
    }
}

nonisolated private struct DashCapsule: Shape {
    var gap: CGFloat

    var animatableData: CGFloat {
        get { gap }
        set { gap = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let line = Capsule().path(in: rect.insetBy(dx: 0.75, dy: 0.75))
        let gap = max(0, gap)
        let style = gap < 0.05 ? StrokeStyle(lineWidth: 1.5) : StrokeStyle(lineWidth: 1.5, dash: [15 - gap, gap])
        return line.strokedPath(style)
    }
}

private struct SortPop: ViewModifier {
    let on: Bool
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(on || reduce ? 1 : 0.95, anchor: .topLeading)
            .opacity(on ? 1 : 0)
    }
}

private struct Pop: ViewModifier {
    let on: Bool
    let anchor: UnitPoint
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(on || reduce ? 1 : 0.88, anchor: anchor)
            .blur(radius: on || reduce ? 0 : 5)
            .opacity(on ? 1 : 0)
    }
}
