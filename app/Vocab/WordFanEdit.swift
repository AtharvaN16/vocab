import SwiftUI
import SwiftData

struct FanEditLayout {
    let size: CGSize
    let titleCenter: CGPoint
    let listTop: CGFloat
    let listHeight: CGFloat
    let barTop: CGFloat
    let left: CGFloat
}

struct FanEditor: View {
    let scope: DeckScope?
    let seed: String?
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
    @FocusState private var renameFocused: Bool

    private static let rowHeight: CGFloat = 44
    private static let key = Theme.headerKey
    private static let edge: CGFloat = 24
    private static let corner: CGFloat = 18
    private static let swap = Animation.strongEaseOut(0.2)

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
            ZStack {
                if !selection.isEmpty && !renaming { selectAllChip.transition(.blurFade) }
            }
            .animation(.strongEaseOut(0.15), value: selection.isEmpty)
            .position(x: layout.size.width / 2, y: layout.barTop - 30)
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
        if let seed, let word = rows.first(where: { $0.text == seed }) {
            selection = [word.persistentModelID]
            position.scrollTo(id: word.persistentModelID, anchor: UnitPoint(x: 0, y: 0.55))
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
        let right = layout.size.width - Self.corner - Self.key / 2
        let leftKey = Self.corner + Self.key / 2
        return ZStack(alignment: .topLeading) {
            if renaming {
                Button(action: cancelRename) {
                    CircleKey { Image(systemName: "xmark").font(.system(size: 16, weight: Theme.glyphWeight)) }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Cancel rename")
                .position(x: leftKey, y: mid.y)
                .transition(.blurFade)
                renameField
                    .frame(width: layout.size.width - 2 * (Self.corner + Self.key + 10), height: Self.key)
                    .position(x: layout.size.width / 2, y: mid.y)
                    .transition(.blurFade)
                Button(action: commitRename) {
                    CircleKey(inked: 1) { Image(systemName: "checkmark").font(.system(size: 17, weight: Theme.glyphWeight)) }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Save name")
                .position(x: right, y: mid.y)
                .transition(.blurFade)
            } else {
                namePill
                    .position(x: mid.x, y: mid.y)
                    .transition(.blurFade)
                Button { withAnimation(reduceMotion ? .easeOut(duration: 0.15) : Self.swap) { sortOpen = true } } label: {
                    CircleKey { Image(systemName: "arrow.up.arrow.down").font(.system(size: 17, weight: .black)) }
                }
                .buttonStyle(PressStyle())
                .accessibilityLabel("Sort")
                .accessibilityValue(editScope.sort.title)
                .position(x: right, y: mid.y)
                .transition(.blurFade)
            }
        }
        .animation(Self.swap, value: renaming)
    }

    @ViewBuilder private var namePill: some View {
        let title = Text(editScope.title)
            .font(.system(size: 20, weight: Theme.titleWeight))
            .lineLimit(1)
        if collection != nil {
            Button(action: beginRename) {
                title
                    .foregroundStyle(.ink2)
                    .padding(.horizontal, 20)
                    .frame(height: 38)
                    .overlay {
                        Capsule().strokeBorder(Color.ink5, style: StrokeStyle(lineWidth: 1.5, dash: [9, 6]))
                    }
                    .frame(maxWidth: layout.size.width - 2 * (Self.corner + Self.key + 10))
                    .frame(height: 44)
                    .contentShape(Capsule())
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel(editScope.title)
            .accessibilityHint("Rename collection")
            .accessibilityAddTraits(.isHeader)
        } else {
            title.foregroundStyle(.ink).accessibilityAddTraits(.isHeader)
        }
    }

    private var selectAllChip: some View {
        Button {
            selection = allSelected ? [] : Set(rows.map(\.persistentModelID))
        } label: {
            Text(allSelected ? "Deselect all" : "Select all")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.ink2)
                .padding(.horizontal, 12)
                .frame(height: 26)
                .background(Theme.control, in: Capsule())
                .frame(height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(PressStyle())
    }

    private var renameField: some View {
        TextField("", text: $renameText, prompt: Text("Collection name").foregroundStyle(.ink4))
            .capped($renameText, at: TextLimit.collectionName)
            .font(.system(size: 20, weight: Theme.titleWeight))
            .foregroundStyle(.ink)
            .multilineTextAlignment(.center)
            .submitLabel(.done)
            .focused($renameFocused)
            .onSubmit(commitRename)
            .padding(.horizontal, 18)
            .frame(maxHeight: .infinity)
            .background(Theme.control, in: Capsule())
    }

    private func beginRename() {
        guard let c = collection else { return }
        renameText = c.name
        renaming = true
        DispatchQueue.main.async { renameFocused = true }
    }

    private func cancelRename() {
        renameFocused = false
        renaming = false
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
            .padding(.top, 40)
            .padding(.bottom, 20)
            .frame(minHeight: layout.listHeight, alignment: .bottom)
        }
        .scrollPosition($position, anchor: UnitPoint(x: 0, y: 0.55))
        .scrollIndicators(.hidden)
        .scrollDisabled(dragging != nil)
        .mask {
            VStack(spacing: 0) {
                LinearGradient(stops: EasedFade.fadeIn, startPoint: .top, endPoint: .bottom).frame(height: 88)
                Color.black
                LinearGradient(stops: EasedFade.fadeOut, startPoint: .top, endPoint: .bottom).frame(height: 28)
            }
        }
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
        let n = selection.count
        return HStack(spacing: 8) {
            Button(action: finish) {
                CircleKey(inked: 1) { Image(systemName: "checkmark").font(.system(size: 17, weight: Theme.glyphWeight)) }
            }
            .buttonStyle(PressStyle())
            .accessibilityLabel("Done")
            ZStack(alignment: .trailing) {
                if n > 0 {
                    HStack(spacing: 8) {
                        if collection != nil {
                            Button(action: remove) {
                                Text("Remove from collection")
                                    .font(.headline)
                                    .foregroundStyle(Theme.page)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.85)
                                    .padding(.horizontal, 16)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: Self.key)
                                    .background(Color.ink, in: Capsule())
                                    .contentShape(Capsule())
                            }
                            .buttonStyle(PressStyle(pressedScale: 0.97))
                            .accessibilityLabel("Remove \(countLabel) from \(editScope.title)")
                            Button { pendingDelete = selectedWords } label: {
                                trash
                                    .frame(width: Self.key, height: Self.key)
                                    .background(Theme.deleteSolid, in: Circle())
                                    .contentShape(Circle())
                            }
                            .buttonStyle(PressStyle())
                            .accessibilityLabel("Delete \(countLabel) from the app")
                        } else {
                            Spacer(minLength: 0)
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
                    }
                    .transition(.blurFade)
                }
            }
            .frame(maxWidth: .infinity)
            .animation(.strongEaseOut(0.2), value: n > 0)
        }
        .frame(width: layout.size.width - layout.left - Self.edge)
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
        ZStack(alignment: .topTrailing) {
            if sortOpen {
                Color.clear
                    .contentShape(Rectangle())
                    .onTapGesture { closeSort() }
                    .accessibilityHidden(true)
                sortPanel
                    .transition(.modifier(active: SortPop(on: false, reduce: reduceMotion),
                                          identity: SortPop(on: true, reduce: reduceMotion)))
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
    }

    private var sortPanel: some View {
            VStack(spacing: 0) {
                ForEach(WordSort.allCases) { s in sortRow(s) }
            }
            .padding(6)
            .frame(width: 232)
            .background(Theme.control, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .padding(.top, layout.titleCenter.y + Self.key / 2 + 8)
            .padding(.trailing, Self.corner)
    }

    private func sortRow(_ s: WordSort) -> some View {
        let chosen = editScope.sort == s
        return Button {
            editScope.setSort(s)
            rows = editScope.words(from: allWords)
            closeSort()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: Self.sortSymbol(s))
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

    private static func sortSymbol(_ s: WordSort) -> String {
        switch s {
        case .custom: "hand.draw.fill"
        case .newest: "clock.fill"
        case .oldest: "clock.arrow.circlepath"
        case .alphabetical: "textformat.abc"
        }
    }

    private func closeSort() {
        withAnimation(reduceMotion ? .easeOut(duration: 0.12) : .strongEaseOut(0.15)) { sortOpen = false }
    }
}

private struct SortPop: ViewModifier {
    let on: Bool
    let reduce: Bool

    func body(content: Content) -> some View {
        content
            .scaleEffect(on || reduce ? 1 : 0.95, anchor: .topTrailing)
            .opacity(on ? 1 : 0)
    }
}
