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
    @State private var drag = FanDrag()
    @State private var lifts = 0
    @State private var removals = 0
    @State private var pendingDelete: [Word] = []
    @State private var renaming = false
    @State private var renameText = ""
    @State private var shownCount = 0
    @FocusState private var renameFocused: Bool

    private static let rowHeight: CGFloat = 44
    private static let key = Theme.headerKey
    private static let edge: CGFloat = 24
    private static let removeInset: CGFloat = 28
    private static let swap = Animation.strongEaseOut(0.2)
    private static let morph = Animation.strongEaseOut(0.24)

    private var collection: WordCollection? {
        if case .collection(let c) = scope { return c }
        return nil
    }

    private var editScope: DeckScope { scope ?? .all }
    private var renamable: Bool { collection.map { !$0.isFavorites } ?? false }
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
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .topLeading)
        .onAppear(perform: start)
        .onChange(of: editScope.words(from: allWords).map(\.persistentModelID)) { sync() }
        .sensoryFeedback(.selection, trigger: selection)
        .modifier(FanDragHaptic(drag: drag))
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
        guard drag.dragging == nil else { return }
        rows = editScope.words(from: allWords)
        selection.formIntersection(rows.map(\.persistentModelID))
    }

    private var header: some View {
        let mid = layout.titleCenter
        let leftX = layout.size.width - layout.keyX
        return ZStack(alignment: .topLeading) {
            if renamable {
                namePill.position(mid)
            }
            Button { renaming ? cancelRename() : toggleAll() } label: {
                CircleKey(inked: allSelected && !renaming ? 1 : 0) {
                    ZStack {
                        Image(systemName: "square.dashed.inset.filled")
                            .font(.system(size: 18, weight: .bold))
                            .modifier(GlyphSwap(on: !renaming, reduce: reduceMotion))
                        Image(systemName: "xmark")
                            .font(.system(size: 16, weight: Theme.glyphWeight))
                            .modifier(GlyphSwap(on: renaming, reduce: reduceMotion))
                    }
                }
                .animation(.strongEaseOut(0.2), value: allSelected)
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(renaming ? "Cancel rename" : allSelected ? "Deselect all" : "Select all")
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
        let rest = CGSize(width: min(layout.titleWidth + 40, layout.fieldWidth), height: 40)
        let open = CGSize(width: layout.fieldWidth, height: Self.key)
        return NamePillFace(progress: renaming ? 1 : 0, rest: rest, open: open, on: renaming, reduce: reduceMotion)
            .animation(reduceMotion ? .easeOut(duration: 0.15)
                       : .spring(duration: renaming ? 0.34 : 0.28, bounce: 0), value: renaming)
            .contentShape(Capsule())
            .onTapGesture { if !renaming { beginRename() } }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(editScope.title)
            .accessibilityHint(renaming ? "" : "Rename collection")
            .accessibilityAddTraits(renaming ? [] : .isButton)
            .accessibilityAction { if !renaming { beginRename() } }
            .accessibilityHidden(renaming)
            .overlay {
                if renaming {
                    renameField
                        .frame(width: open.width, height: open.height)
                        .transition(.identity)
                }
            }
    }

    private func toggleAll() {
        selection = allSelected ? [] : Set(rows.map(\.persistentModelID))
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
        guard renamable, let c = collection else { return }
        renameText = c.name
        setTitleHidden(true)
        renaming = true
        DispatchQueue.main.asyncAfter(deadline: .now() + (reduceMotion ? 0 : 0.3)) {
            if renaming { renameFocused = true }
        }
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
                ForEach(rows, id: \.persistentModelID) { word in
                    let lifted = drag.dragging == word.persistentModelID
                    row(word)
                        .modifier(FanDragOffset(drag: drag, id: word.persistentModelID, lifted: lifted,
                                                pitch: Self.rowHeight))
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
        .scrollDisabled(drag.dragging != nil)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { _, y in
            touch.editEnd = y
        }
        .mask { FanListMask() }
        .allowsHitTesting(!renaming)
    }

    private func row(_ word: Word) -> some View {
        let on = selection.contains(word.persistentModelID)
        let lifted = drag.dragging == word.persistentModelID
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
                    withTransaction(t) { drag.y = value.translation.height }
                    let slot = drag.start + Int((drag.y / Self.rowHeight).rounded())
                    let target = min(max(slot, 0), rows.count - 1)
                    if target != drag.target {
                        withAnimation(.smooth(duration: 0.2)) { drag.target = target }
                    }
                }, onEnded: drop)
            )
            .accessibilityHidden(true)
    }

    private func lift(_ word: Word) {
        guard drag.dragging == nil else { return }
        withAnimation(.smooth(duration: 0.15)) { drag.dragging = word.persistentModelID }
        reindex()
        drag.start = drag.slots[word.persistentModelID] ?? 0
        drag.target = drag.start
        drag.y = 0
        lifts += 1
    }

    private func reindex() {
        drag.slots = Dictionary(rows.enumerated().map { ($1.persistentModelID, $0) }, uniquingKeysWith: { a, _ in a })
    }

    private func drop() {
        guard drag.dragging != nil else { return }
        let from = drag.start, to = drag.target
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) {
            if to != from { rows.move(fromOffsets: [from], toOffset: to > from ? to + 1 : to) }
            drag.y -= CGFloat(to - from) * Self.rowHeight
            drag.start = to
        }
        if to != from { editScope.setCustomOrder(rows.map(\.text)) }
        withAnimation(.smooth(duration: 0.25)) {
            drag.y = 0
        } completion: {
            withAnimation(.smooth(duration: 0.15)) { drag.dragging = nil }
        }
    }

    private func move(_ word: Word, by step: Int) {
        guard let i = rows.firstIndex(where: { $0.persistentModelID == word.persistentModelID }) else { return }
        let to = i + step
        guard rows.indices.contains(to) else { return }
        rows.move(fromOffsets: [i], toOffset: to > i ? to + 1 : to)
        if drag.dragging != nil { reindex() }
        editScope.setCustomOrder(rows.map(\.text))
    }

    private var bottomRow: some View {
        let on = !selection.isEmpty
        let rowWidth = layout.size.width - layout.left - Self.edge
        let pillWidth = max(120, rowWidth - Self.key - 8 - 2 * Self.removeInset)
        return HStack(spacing: 8) {
            if collection != nil {
                if on {
                    removeButton
                        .frame(width: pillWidth)
                        .transition(Self.pop(anchor: .center, scale: 0.96, delay: 0, reduce: reduceMotion))
                    trashKey
                        .transition(Self.pop(anchor: .center, scale: 0.88, delay: 0.05, reduce: reduceMotion))
                }
            } else {
                Spacer(minLength: 0)
                if on {
                    deleteCapsule
                        .transition(Self.pop(anchor: .trailing, scale: 0.88, delay: 0, reduce: reduceMotion))
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: collection != nil ? .center : .trailing)
        .offset(x: collection != nil ? (Self.edge - layout.left) / 2 : 0)
        .animation(.strongEaseOut(0.3), value: on)
        .animation(.strongEaseOut(0.2), value: shownCount)
        .frame(width: rowWidth)
        .onChange(of: selection.count, initial: true) { _, n in if n > 0 { shownCount = n } }
    }

    private var removeButton: some View {
        Button(action: remove) {
            Text("Remove \(shownCount.formatted())")
                .font(.headline.monospacedDigit())
                .contentTransition(.numericText(value: Double(shownCount)))
                .foregroundStyle(Theme.page)
                .lineLimit(1)
                .frame(maxWidth: .infinity)
                .frame(height: Self.key)
                .background(Color.ink, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(PressStyle(pressedScale: 0.98))
        .accessibilityLabel("Remove \(countLabel) from \(editScope.title)")
    }

    private var trashKey: some View {
        Button { pendingDelete = selectedWords } label: {
            trash
                .frame(width: Self.key, height: Self.key)
                .background(Theme.deleteSolid, in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(PressStyle())
        .accessibilityLabel("Delete \(countLabel) from the app")
    }

    private var deleteCapsule: some View {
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
        .accessibilityLabel("Delete \(countLabel) from the app")
    }

    private static func pop(anchor: UnitPoint, scale: CGFloat, delay: Double, reduce: Bool) -> AnyTransition {
        .asymmetric(
            insertion: .modifier(active: Pop(on: false, anchor: anchor, scale: scale, reduce: reduce),
                                 identity: Pop(on: true, anchor: anchor, scale: scale, reduce: reduce))
                .animation(.strongEaseOut(0.3).delay(reduce ? 0 : delay)),
            removal: .modifier(active: Pop(on: false, anchor: anchor, scale: scale, reduce: reduce),
                               identity: Pop(on: true, anchor: anchor, scale: scale, reduce: reduce))
                .animation(.strongEaseOut(0.14)))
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
        if drag.dragging != nil { reindex() }
        selection = []
        try? context.save()
        removals += 1
    }

    private func delete(_ words: [Word]) {
        let ids = Set(words.map(\.persistentModelID))
        withAnimation(.smooth(duration: 0.25)) { rows.removeAll { ids.contains($0.persistentModelID) } }
        if drag.dragging != nil { reindex() }
        selection.subtract(ids)
        for word in words { context.delete(word) }
        try? context.save()
        deleted(ids)
    }
}

@Observable @MainActor
private final class FanDrag {
    var dragging: PersistentIdentifier?
    var start = 0
    var target = 0
    var y: CGFloat = 0
    @ObservationIgnored var slots: [PersistentIdentifier: Int] = [:]

    func shift(for id: PersistentIdentifier, pitch: CGFloat) -> CGFloat {
        guard dragging != nil, let i = slots[id] else { return 0 }
        if start < target, i > start, i <= target { return -pitch }
        if start > target, i >= target, i < start { return pitch }
        return 0
    }
}

private struct FanDragOffset: ViewModifier {
    let drag: FanDrag
    let id: PersistentIdentifier
    let lifted: Bool
    let pitch: CGFloat

    func body(content: Content) -> some View {
        content.offset(y: lifted ? drag.y : drag.shift(for: id, pitch: pitch))
    }
}

private struct FanDragHaptic: ViewModifier {
    let drag: FanDrag

    func body(content: Content) -> some View {
        content.sensoryFeedback(.selection, trigger: drag.target) { _, _ in drag.dragging != nil }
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

private struct NamePillFace: View, Animatable {
    var progress: CGFloat
    let rest: CGSize
    let open: CGSize
    let on: Bool
    let reduce: Bool

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        let close = Self.phase(progress, 0, 0.35)
        let grow = reduce ? (on ? 1 : 0) : Self.phase(progress, 0.12, 1)
        let fill = Self.phase(progress, 0.25, 0.9)
        ZStack {
            DashCapsule(gap: 6 * (1 - close)).fill(Color.ink5)
            Capsule().fill(Theme.control).opacity(fill)
        }
        .frame(width: rest.width + (open.width - rest.width) * grow,
               height: rest.height + (open.height - rest.height) * grow)
    }

    private static func phase(_ p: CGFloat, _ start: CGFloat, _ end: CGFloat) -> CGFloat {
        let t = min(1, max(0, (p - start) / (end - start)))
        return t * t * (3 - 2 * t)
    }
}

nonisolated struct DashCapsule: Shape {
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
    let scale: CGFloat
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(on || reduce ? 1 : scale, anchor: anchor)
            .blur(radius: on || reduce ? 0 : 5)
            .opacity(on ? 1 : 0)
    }
}
